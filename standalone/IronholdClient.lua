local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CELL, CELLS = 4, 24
local plr = Players.LocalPlayer
if not plr then
	return
end

local root = ReplicatedStorage:WaitForChild("Ironhold", 10)
if not root then
	return
end
local remotes = root:WaitForChild("Remotes", 10)
local placeRemote = remotes:WaitForChild("PlaceBuilding", 10)
local upgradeRemote = remotes:WaitForChild("UpgradeBuilding", 10)
local removeRemote = remotes:WaitForChild("RemoveBuilding", 10)
local hitRemote = remotes:WaitForChild("RegisterHit", 10)
local sync = remotes:WaitForChild("StateSync", 10)

if not (placeRemote and upgradeRemote and removeRemote and hitRemote and sync) then
	return
end

local BUTTONS = {
	{ Id = "Miner", Cost = 50, Fx = 2, Fy = 2 },
	{ Id = "Refinery", Cost = 180, Fx = 3, Fy = 2 },
	{ Id = "Forge", Cost = 420, Fx = 3, Fy = 3 },
	{ Id = "Wall", Cost = 90, Fx = 1, Fy = 1 },
	{ Id = "Turret", Cost = 240, Fx = 1, Fy = 1 },
}

local state = { Coins = 0, Origin = CFrame.new() }
local selected = nil
local hoverX, hoverY = nil, nil
local ghost = nil
local buttons = {}

local playerGui = plr:WaitForChild("PlayerGui", 10)
if not playerGui then
	warn("[IRONHOLD] PlayerGui missing - UI not created.")
	return
end

local gui = Instance.new("ScreenGui")
gui.Name = "IronholdUi"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local coinsLabel = Instance.new("TextLabel")
coinsLabel.BackgroundTransparency = 1
coinsLabel.Position = UDim2.fromOffset(16, 12)
coinsLabel.Size = UDim2.fromOffset(420, 24)
coinsLabel.Font = Enum.Font.GothamBold
coinsLabel.TextSize = 19
coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
coinsLabel.TextColor3 = Color3.fromRGB(255, 208, 92)
coinsLabel.Text = "Coins 0"
coinsLabel.Parent = gui

local waveLabel = Instance.new("TextLabel")
waveLabel.BackgroundTransparency = 1
waveLabel.AnchorPoint = Vector2.new(0.5, 0)
waveLabel.Position = UDim2.fromScale(0.5, 0)
waveLabel.Size = UDim2.fromOffset(320, 24)
waveLabel.Font = Enum.Font.GothamBold
waveLabel.TextSize = 17
waveLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
waveLabel.Text = "DAY 1:00"
waveLabel.Parent = gui

local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0)
barBack.Position = UDim2.new(0.5, 0, 0, 30)
barBack.Size = UDim2.fromOffset(260, 12)
barBack.BackgroundColor3 = Color3.fromRGB(52, 24, 24)
barBack.BorderSizePixel = 0
barBack.Parent = gui

local coreFill = Instance.new("Frame")
coreFill.Size = UDim2.fromScale(1, 1)
coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
coreFill.BorderSizePixel = 0
coreFill.Parent = barBack

local hint = Instance.new("TextLabel")
hint.BackgroundTransparency = 1
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 0, 48)
hint.Size = UDim2.fromOffset(420, 18)
hint.Font = Enum.Font.Gotham
hint.TextSize = 13
hint.TextColor3 = Color3.fromRGB(180, 186, 198)
hint.Text = "Pick a building, click the plot. Click an enemy to shoot. Right-click cancels."
hint.Parent = gui

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.fromScale(0.5, 1)
bar.Size = UDim2.fromOffset(580, 66)
bar.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
bar.BackgroundTransparency = 0.25
bar.BorderSizePixel = 0
bar.Parent = gui

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Padding = UDim.new(0, 6)
layout.Parent = bar

local function findSpec(id)
	for _, spec in ipairs(BUTTONS) do
		if spec.Id == id then
			return spec
		end
	end
	return nil
end

local function raycast(screenPos)
	local cam = workspace.CurrentCamera
	if not cam or not screenPos then
		return nil
	end
	local ray = cam:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = {}
	if ghost then
		table.insert(filter, ghost)
	end
	if plr.Character then
		table.insert(filter, plr.Character)
	end
	params.FilterDescendantsInstances = filter
	return workspace:Raycast(ray.Origin, ray.Direction * 400, params)
end

local function updateHoverFromScreen(screenPos)
	local hit = raycast(screenPos)
	if not hit then
		return
	end
	local rel = hit.Position - state.Origin.Position
	hoverX = math.floor(rel.X / CELL + (CELLS + 2) * 0.5)
	hoverY = math.floor(rel.Z / CELL + (CELLS + 2) * 0.5)
end

local function updateGhost()
	if not selected or not hoverX then
		if ghost then
			ghost.Transparency = 1
		end
		return
	end
	local spec = findSpec(selected)
	if not spec then
		return
	end
	if not ghost then
		ghost = Instance.new("Part")
		ghost.Name = "IronholdGhost"
		ghost.Anchored = true
		ghost.CanCollide = false
		ghost.CanQuery = false
		ghost.CanTouch = false
		ghost.Material = Enum.Material.Neon
		ghost.Transparency = 1
		ghost.Parent = workspace
	end
	local ox = (hoverX + (spec.Fx - 1) * 0.5) - (CELLS + 1) * 0.5
	local oz = (hoverY + (spec.Fy - 1) * 0.5) - (CELLS + 1) * 0.5
	ghost.Size = Vector3.new(spec.Fx * CELL - 0.4, 4, spec.Fy * CELL - 0.4)
	ghost.CFrame = state.Origin + Vector3.new(ox * CELL, 2, oz * CELL)
	ghost.Color = state.Coins >= spec.Cost and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(230, 80, 70)
	ghost.Transparency = 0.5
end

for i, spec in ipairs(BUTTONS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(108, 50)
	b.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 14
	b.TextColor3 = Color3.fromRGB(240, 240, 240)
	b.Text = spec.Id .. "\n" .. spec.Cost
	b.LayoutOrder = i
	b.AutoButtonColor = false
	b.Parent = bar
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	b.Activated:Connect(function()
		if selected == spec.Id then
			selected = nil
		else
			selected = spec.Id
			updateHoverFromScreen(UserInputService:GetMouseLocation())
		end
		updateGhost()
	end)
	buttons[spec.Id] = b
end

local function refreshButtons()
	for id, b in pairs(buttons) do
		local spec = findSpec(id)
		local afford = spec and state.Coins >= spec.Cost
		b.TextColor3 = afford and Color3.fromRGB(240, 240, 240) or Color3.fromRGB(120, 120, 120)
		b.BackgroundColor3 = id == selected and Color3.fromRGB(58, 96, 150) or Color3.fromRGB(34, 38, 48)
	end
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement or not selected then
		return
	end
	updateHoverFromScreen(input.Position)
	updateGhost()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		selected = nil
		updateGhost()
		refreshButtons()
		return
	end
	local click = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	if not click then
		return
	end

	local hit = raycast(input.Position)
	if not hit or not hit.Instance then
		return
	end

	local eid = hit.Instance:GetAttribute("Eid")
	if eid then
		hitRemote:FireServer(eid, hit.Position)
		return
	end

	local bid = hit.Instance:GetAttribute("Bid")
	if bid and not selected then
		if input.UserInputType == Enum.UserInputType.MouseButton1
			and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			removeRemote:FireServer(bid)
		else
			upgradeRemote:FireServer(bid)
		end
		return
	end

	if selected and hoverX then
		local spec = findSpec(selected)
		if spec and state.Coins >= spec.Cost then
			placeRemote:FireServer(selected, hoverX, hoverY)
		end
	end
end)

sync.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then
		return
	end
	state = data
	coinsLabel.Text = ("Coins %d   Ore %d   Ingots %d"):format(data.Coins or 0, data.Ore or 0, data.Ingots or 0)
	waveLabel.Text = ("WAVE %d  %s  %d:%02d"):format(
		data.Wave or 0, tostring(data.Phase or "Day"):upper(),
		math.floor((data.Time or 0) / 60), (data.Time or 0) % 60)

	local maxHp = data.CoreMax or 1
	if maxHp <= 0 then
		maxHp = 1
	end
	local ratio = math.clamp((data.CoreHp or 0) / maxHp, 0, 1)
	coreFill.Size = UDim2.fromScale(ratio, 1)
	if ratio > 0.6 then
		coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
	elseif ratio > 0.3 then
		coreFill.BackgroundColor3 = Color3.fromRGB(240, 196, 90)
	else
		coreFill.BackgroundColor3 = Color3.fromRGB(226, 92, 80)
	end

	refreshButtons()
	updateGhost()
end)

gui.Parent = playerGui
print("[IRONHOLD] Client online.")
