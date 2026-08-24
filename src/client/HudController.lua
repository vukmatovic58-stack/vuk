--[[
	HudController - resources, daily reward and prestige.

	Presentation only. The buttons send intent; the server decides whether the action is
	legal and what it pays. Nothing here can grant anything.
]]

local HudController = {}

local gui
local lines = {}
local dailyButton
local prestigeButton
local remotes = nil
local lastSnapshot = nil

local function formatNumber(value)
	local text = tostring(math.floor((value or 0) + 0.5))
	while true do
		local replaced, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			break
		end
	end
	return text
end

local function formatRate(value)
	local v = value or 0
	if v <= 0 then
		return "+0/s"
	end
	if v < 10 then
		return ("+%.1f/s"):format(v)
	end
	return "+" .. formatNumber(v) .. "/s"
end

local function formatClock(seconds)
	local s = math.max(0, math.floor(seconds or 0))
	return ("%d:%02d:00"):format(math.floor(s / 3600), math.floor((s % 3600) / 60))
end

local function makeRow(parent, order, name, color)
	local row = Instance.new("TextLabel")
	row.Name = name
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -20, 0, 20)
	row.Font = Enum.Font.GothamMedium
	row.TextSize = 17
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = color
	row.Text = name .. "  0"
	row.LayoutOrder = order
	row.Parent = parent
	return row
end

local function makeButton(parent, order, name, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -20, 0, 30)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = Color3.fromRGB(245, 245, 245)
	button.Text = name
	button.LayoutOrder = order
	button.AutoButtonColor = true
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end

function HudController.init(player, remoteFolder)
	remotes = remoteFolder

	local playerGui = player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		warn("[Ironhold] HudController: PlayerGui missing, HUD not created.")
		return
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "IronholdHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Resources"
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromOffset(16, 16)
	frame.Size = UDim2.fromOffset(262, 196)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = frame

	lines.Coins = makeRow(frame, 1, "Coins", Color3.fromRGB(255, 208, 92))
	lines.Ore = makeRow(frame, 2, "Ore", Color3.fromRGB(176, 190, 205))
	lines.Ingots = makeRow(frame, 3, "Ingots", Color3.fromRGB(140, 214, 255))
	lines.Rate = makeRow(frame, 4, "Income", Color3.fromRGB(126, 211, 140))
	lines.Offline = makeRow(frame, 5, "Offline", Color3.fromRGB(206, 176, 255))

	dailyButton = makeButton(frame, 6, "Claim daily", Color3.fromRGB(58, 96, 150))
	prestigeButton = makeButton(frame, 7, "Prestige", Color3.fromRGB(126, 74, 150))

	local dailyRemote = remotes and remotes:WaitForChild("ClaimDaily", 10) or nil
	if dailyRemote then
		dailyButton.Activated:Connect(function()
			dailyRemote:FireServer()
		end)
	end

	local prestigeRemote = remotes and remotes:WaitForChild("RequestPrestige", 10) or nil
	if prestigeRemote then
		prestigeButton.Activated:Connect(function()
			prestigeRemote:FireServer()
		end)
	end

	local offlineRemote = remotes and remotes:WaitForChild("ClaimOfflineEarnings", 10) or nil
	if offlineRemote then
		lines.Offline.InputBegan = nil
		lines.Offline.Active = true
	end

	gui.Parent = playerGui
end

function HudController.update(state)
	if not lines.Coins then
		return
	end
	lastSnapshot = state

	local currency = state.Currency or {}
	local rates = state.Rates or {}
	local daily = state.Daily or {}
	local prestige = state.Prestige or {}
	local offline = state.OfflinePending or 0

	lines.Coins.Text = "Coins   " .. formatNumber(currency.Coins)
	lines.Ore.Text = "Ore   " .. formatNumber(currency.Ore)
	lines.Ingots.Text = "Ingots   " .. formatNumber(currency.Ingots)
	lines.Rate.Text = "Income   " .. formatRate(rates.Coins)

	if offline > 0 then
		lines.Offline.Text = "Offline   +" .. formatNumber(offline)
		lines.Offline.Visible = true
	else
		lines.Offline.Visible = false
	end

	if dailyButton then
		if daily.Enabled == false then
			dailyButton.Visible = false
		else
			dailyButton.Visible = true
			if daily.CanClaim then
				dailyButton.Text = "Claim daily  (streak " .. tostring(daily.Streak or 0) .. ")"
				dailyButton.AutoButtonColor = true
			else
				dailyButton.Text = "Daily in " .. formatClock(daily.SecondsUntil)
				dailyButton.AutoButtonColor = false
			end
		end
	end

	if prestigeButton then
		local multiplier = prestige.Multiplier or 1
		if prestige.CanPrestige then
			prestigeButton.Text = ("PRESTIGE  (x%.2f)"):format(multiplier)
			prestigeButton.AutoButtonColor = true
		else
			prestigeButton.Text = ("Prestige at wave %s  (x%.2f)"):format(
				tostring(prestige.RequiredWave or 25), multiplier)
			prestigeButton.AutoButtonColor = false
		end
	end
end

return HudController
