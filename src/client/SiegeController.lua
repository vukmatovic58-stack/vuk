--[[
	SiegeController - wave banner, Core health, and click-to-shoot.

	Presentation only. Damage is never computed here; the client sends the enemy uid
	and the clicked position, and the server decides what happens.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10
local RAY_DISTANCE = 400

local SiegeController = {}

local player = Players.LocalPlayer

local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local remotes = root:WaitForChild("Remotes", WAIT_TIMEOUT)
local registerHit = remotes:WaitForChild("RegisterHit", WAIT_TIMEOUT)

local banner
local phaseLabel
local coreBar
local coreFill
local hintText
local state = { Wave = { Phase = "Day", TimeLeft = 0, Wave = 0, CoreHp = 0, CoreMaxHp = 1 } }

local function formatTime(seconds)
	local s = math.max(0, math.floor(seconds or 0))
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local function buildRayFilter()
	local filter = {}
	if player.Character then
		table.insert(filter, player.Character)
	end
	return filter
end

local function createUi()
	local playerGui = player:WaitForChild("PlayerGui", WAIT_TIMEOUT)
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "IronholdSiege"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	banner = Instance.new("Frame")
	banner.Name = "WaveBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0)
	banner.Size = UDim2.fromOffset(320, 74)
	banner.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	banner.BackgroundTransparency = 0.2
	banner.BorderSizePixel = 0
	banner.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner

	phaseLabel = Instance.new("TextLabel")
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.Size = UDim2.new(1, 0, 0, 28)
	phaseLabel.Position = UDim2.fromOffset(0, 6)
	phaseLabel.Font = Enum.Font.GothamBold
	phaseLabel.TextSize = 18
	phaseLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
	phaseLabel.Text = "DAY  2:30"
	phaseLabel.Parent = banner

	local barBack = Instance.new("Frame")
	barBack.Name = "CoreBar"
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.new(0.5, 0, 0, 38)
	barBack.Size = UDim2.fromOffset(260, 14)
	barBack.BackgroundColor3 = Color3.fromRGB(52, 24, 24)
	barBack.BorderSizePixel = 0
	barBack.Parent = banner

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = barBack

	coreFill = Instance.new("Frame")
	coreFill.Name = "Fill"
	coreFill.Size = UDim2.fromScale(1, 1)
	coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
	coreFill.BorderSizePixel = 0
	coreFill.Parent = barBack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = coreFill

	coreBar = barBack

	hintText = Instance.new("TextLabel")
	hintText.BackgroundTransparency = 1
	hintText.Size = UDim2.new(1, 0, 0, 16)
	hintText.Position = UDim2.fromOffset(0, 55)
	hintText.Font = Enum.Font.Gotham
	hintText.TextSize = 12
	hintText.TextColor3 = Color3.fromRGB(180, 186, 198)
	hintText.Text = "Click enemies to shoot"
	hintText.Parent = banner

	gui.Parent = playerGui
end

local function onInputBegan(input, gameProcessed)
	if gameProcessed then
		return
	end

	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	if not isClick then
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local screen = input.Position
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildRayFilter()

	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if not result or not result.Instance then
		return
	end

	local enemyUid = result.Instance:GetAttribute("IronholdEnemyUid")
	if enemyUid then
		registerHit:FireServer(enemyUid, result.Position)
	end
end

function SiegeController.init()
	createUi()
	UserInputService.InputBegan:Connect(onInputBegan)
end

function SiegeController.update(snapshot)
	state.Wave = snapshot.Wave or state.Wave
	local wave = state.Wave

	if not phaseLabel then
		return
	end

	local phase = tostring(wave.Phase or "Day"):upper()
	phaseLabel.Text = ("WAVE %d  |  %s  %s"):format(
		wave.Wave or 0, phase, formatTime(wave.TimeLeft))

	local maxHp = wave.CoreMaxHp or 1
	if maxHp <= 0 then
		maxHp = 1
	end
	local ratio = math.clamp((wave.CoreHp or 0) / maxHp, 0, 1)
	coreFill.Size = UDim2.fromScale(ratio, 1)

	if ratio > 0.6 then
		coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
	elseif ratio > 0.3 then
		coreFill.BackgroundColor3 = Color3.fromRGB(240, 196, 90)
	else
		coreFill.BackgroundColor3 = Color3.fromRGB(226, 92, 80)
	end

	if wave.Phase == "Siege" then
		hintText.Text = "Click enemies to shoot"
	elseif wave.Phase == "Settle" then
		hintText.Text = tostring(wave.Result or "") .. " - rebuild and repair"
	else
		hintText.Text = "Build. The siege is coming."
	end
end

return SiegeController
