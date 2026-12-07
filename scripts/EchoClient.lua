--// ===================================================================
--//  ECHO SCULPTOR 4.0   |   StarterPlayer/StarterPlayerScripts/EchoClient
--//  HUD, effects, spectator, ghosts, heartbeat, footprints.
--// ===================================================================
local ECHO_BUILD = "2026-12-04d"   --// live-link probe: change this and the place follows
print("[Echo] build " .. ECHO_BUILD)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local RoundStateEvent = ReplicatedStorage:WaitForChild("RoundStateEvent")
local EchoEvent = ReplicatedStorage:WaitForChild("EchoEvent")
local EchoRevealEvent = ReplicatedStorage:WaitForChild("EchoRevealEvent")
local KnockbackEvent = ReplicatedStorage:WaitForChild("KnockbackEvent")
local ShopEvent = ReplicatedStorage:WaitForChild("ShopEvent")
local PopupEvent = ReplicatedStorage:WaitForChild("PopupEvent")
local TutorialEvent = ReplicatedStorage:WaitForChild("TutorialEvent")
local HeartbeatEvent = ReplicatedStorage:WaitForChild("HeartbeatEvent")
local GhostEvent = ReplicatedStorage:WaitForChild("GhostEvent")
local NoiseEvent = ReplicatedStorage:WaitForChild("NoiseEvent")
local ClapWaveEvent = ReplicatedStorage:WaitForChild("ClapWaveEvent")
local ModifierEvent = ReplicatedStorage:WaitForChild("ModifierEvent")
local FinaleEvent = ReplicatedStorage:WaitForChild("FinaleEvent")
local HudEvent = ReplicatedStorage:WaitForChild("HudEvent")
local GrabEvent = ReplicatedStorage:FindFirstChild("GrabEvent")

--// the clap is one per night, so the only clock left is the swing itself
local CLAP_COOLDOWN = 1.2

--// the body animation layer lives in EchoEffects.  It has to fire on the same
--// frame as the input, not one server round-trip later, so the two scripts talk
--// through a client-side bindable instead of through a remote.
local ActionEvent = playerGui:FindFirstChild("EchoActionEvent")
if not ActionEvent then
	ActionEvent = Instance.new("BindableEvent")
	ActionEvent.Name = "EchoActionEvent"
	ActionEvent.Parent = playerGui
end
local function action(kind, value)
	if ActionEvent then
		ActionEvent:Fire(kind, value)
	end
end

local state = {
	phase = "INTERMISSION",
	inRound = false,
	crouched = false,
	noise = 0,
	sonarLeft = nil,
	upgrades = {},
	coins = 0,
	modifier = "NONE",
	qReady = 0,
	eReady = 0,
	spectating = false,
	spectateIndex = 1,
	uiMode = false,
	tutorialOpen = true,
	shopOpen = false,
	roundRemain = nil,
	roundStamp = 0,
	beaconRemain = nil,
	sudden = false,
	act = 0,
	relief = false,
	clapUsed = false,
	xp = 0,
	rankName = "",
}

--// spectate functions are defined further down but used by round-state handlers
local startSpectating, stopSpectating, cycleSpectate
--// the touch pad is built near the input code, the HUD needs it earlier
local touchPad

--// ===================================================================
--//  tiny UI helpers
--// ===================================================================
local function uiSound(pitch)
	local snd = Instance.new("Sound")
	snd.SoundId = "rbxasset://sounds/clickfast.wav"
	snd.Volume = 0.35
	snd.PlaybackSpeed = pitch or 1
	snd.Parent = SoundService
	snd:Play()
	Debris:AddItem(snd, 3)
end

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		inst[k] = v
	end
	if parent then inst.Parent = parent end
	return inst
end

local function corner(inst, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, inst)
end

local function stroke(inst, col, trans)
	return new("UIStroke", { Color = col or Color3.fromRGB(0, 200, 255), Transparency = trans or 0.4, Thickness = 1 }, inst)
end

local function tween(inst, time, props, style)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local gui = new("ScreenGui", {
	Name = "EchoHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, playerGui)

--// ---------- crosshair ----------
local crosshair = new("Frame", {
	Name = "Crosshair",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
}, gui)
new("Frame", {
	Size = UDim2.fromOffset(3, 3),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(140, 245, 255),
	BorderSizePixel = 0,
	BackgroundTransparency = 0.1,
}, crosshair)
for _, dir in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
	local tick = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, dir[1] * 10, 0.5, dir[2] * 10),
		Size = (dir[1] == 0) and UDim2.fromOffset(1, 7) or UDim2.fromOffset(7, 1),
		BackgroundColor3 = Color3.fromRGB(140, 245, 255),
		BorderSizePixel = 0,
		BackgroundTransparency = 0.35,
	}, crosshair)
	tick.Name = "Tick"
end

--// ---------- health / noise / coins ----------
--// bleeding out: a red wash that breathes in as HP drops
local lowVig = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(180, 16, 16),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 12,
}, gui)
local crossScale = new("UIScale", { Scale = 1 }, crosshair)

local statPlate = new("Frame", {
	Position = UDim2.fromOffset(16, 14),
	Size = UDim2.fromOffset(320, 122),
	BackgroundColor3 = Color3.fromRGB(8, 11, 16),
	BackgroundTransparency = 0.42,
	BorderSizePixel = 0,
}, gui)
corner(statPlate, 10)
stroke(statPlate, Color3.fromRGB(0, 200, 255), 0.78)

local statPanel = new("Frame", {
	Position = UDim2.fromOffset(26, 24),
	Size = UDim2.fromOffset(300, 104),
	BackgroundTransparency = 1,
}, gui)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromOffset(60, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(150, 210, 245),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "HEALTH",
}, statPanel)

local hpTrack = new("Frame", {
	Position = UDim2.fromOffset(0, 18),
	Size = UDim2.fromOffset(280, 24),
	BackgroundColor3 = Color3.fromRGB(14, 18, 26),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
}, statPanel)
corner(hpTrack, 6)
stroke(hpTrack, Color3.fromRGB(90, 120, 160), 0.5)

local hpFill = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(60, 255, 140),
	BorderSizePixel = 0,
}, hpTrack)
corner(hpFill, 6)

local hpText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "100 / 100",
}, hpTrack)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.fromOffset(60, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(150, 210, 245),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "NOISE",
}, statPanel)

local noiseTrack = new("Frame", {
	Position = UDim2.fromOffset(0, 66),
	Size = UDim2.fromOffset(280, 10),
	BackgroundColor3 = Color3.fromRGB(14, 18, 26),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
}, statPanel)
corner(noiseTrack, 5)
local noiseFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.fromRGB(0, 200, 255),
	BorderSizePixel = 0,
}, noiseTrack)
corner(noiseFill, 5)

local coinLabel = new("TextLabel", {
	Position = UDim2.fromOffset(0, 82),
	Size = UDim2.fromOffset(280, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "◆ 50 COINS",
}, statPanel)

--// ---------- timer + message ----------
local coinScale = new("UIScale", { Scale = 1 }, coinLabel)

local timerLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(460, 56),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 48,
	TextColor3 = Color3.fromRGB(235, 245, 255),
	Text = "--:--",
	ZIndex = 32,
}, gui)
stroke(timerLabel, Color3.fromRGB(0, 0, 0), 0.6)
local phaseLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 62),
	Size = UDim2.fromOffset(460, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(140, 210, 245),
	Text = "WAITING",
	ZIndex = 32,
}, gui)
stroke(phaseLabel, Color3.fromRGB(0, 0, 0), 0.5)

local function clockText(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local messageLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 82),
	Size = UDim2.fromOffset(760, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(120, 230, 255),
	Text = "",
}, gui)
stroke(messageLabel, Color3.fromRGB(0, 0, 0), 0.5)

--// ---------- popups ----------
local popupHolder = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 112),
	Size = UDim2.fromOffset(820, 10),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, gui)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, popupHolder)

local popupOrder = 0
local function popup(text, color)
	popupOrder = popupOrder + 1
	local lbl = new("TextLabel", {
		Size = UDim2.fromOffset(800, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = color or Color3.fromRGB(255, 255, 255),
		Text = text,
		LayoutOrder = popupOrder,
		TextTransparency = 1,
	}, popupHolder)
	stroke(lbl, Color3.fromRGB(0, 0, 0), 0.35)
	tween(lbl, 0.18, { TextTransparency = 0, TextSize = 16 }, Enum.EasingStyle.Back)
	task.delay(2.6, function()
		if not lbl.Parent then return end
		tween(lbl, 0.4, { TextTransparency = 1 })
		task.wait(0.45)
		lbl:Destroy()
	end)
end

--// ---------- ability bar ----------
local abilityBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(392, 84),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, abilityBar)

local slots = {}
local function makeSlot(key, name, order)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(88, 76),
		BackgroundColor3 = Color3.fromRGB(12, 16, 24),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, abilityBar)
	corner(holder, 8)
	stroke(holder, Color3.fromRGB(0, 200, 255), 0.55)
	local glow = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(52, 3),
		BackgroundColor3 = Color3.fromRGB(0, 240, 255),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, holder)
	corner(glow, 2)
	new("UIScale", { Scale = 1 }, holder)
	new("TextLabel", {
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(22, 18),
		BackgroundColor3 = Color3.fromRGB(0, 200, 255),
		BackgroundTransparency = 0.25,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = key,
	}, holder)
	local nameLbl = new("TextLabel", {
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.fromOffset(88, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(220, 240, 255),
		TextWrapped = true,
		Text = name,
	}, holder)
	local cd = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, holder)
	corner(cd, 8)
	local cdText = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "",
	}, holder)
	local badge = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -5, 0, 3),
		Size = UDim2.fromOffset(34, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(255, 214, 80),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	}, holder)
	slots[key] = { holder = holder, cd = cd, cdText = cdText, glow = glow, badge = badge }
	return holder
end

makeSlot("B", "CLAP", 1)
makeSlot("C", "CROUCH", 2)

--// the slot kicks when you press it and again when it comes back up
local function popSlot(key)
	local slot = slots[key]
	if not slot then return end
	local sc = slot.holder:FindFirstChildOfClass("UIScale")
	if sc then
		sc.Scale = 0.92
		tween(sc, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

--// ---------- modifier banner ----------
local banner = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromOffset(820, 70),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 30,
	TextColor3 = Color3.fromRGB(255, 230, 120),
	TextTransparency = 1,
	Text = "",
	ZIndex = 20,
}, gui)
local bannerSub = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(820, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(220, 230, 240),
	TextTransparency = 1,
	Text = "",
	ZIndex = 20,
}, gui)

local function showBanner(title, sub)
	banner.Text = title
	bannerSub.Text = sub or ""
	banner.TextTransparency = 0
	bannerSub.TextTransparency = 0
	task.delay(4, function()
		tween(banner, 0.7, { TextTransparency = 1 })
		tween(bannerSub, 0.7, { TextTransparency = 1 })
	end)
end

--// ===================================================================
--//  ECHO 5.0  |  the director, the climb, the sanctuary
--//  The server paces the night in three acts.  This is the part the player
--//  can see of it, plus the one number that outlives the session: XP.
--// ===================================================================
local DirectorEvent = ReplicatedStorage:FindFirstChild("DirectorEvent")
local RankEvent = ReplicatedStorage:FindFirstChild("RankEvent")

local ACT_ROMAN = { "I", "II", "III" }
local ACT_COLOR = {
	Color3.fromRGB(140, 210, 245),
	Color3.fromRGB(255, 196, 120),
	Color3.fromRGB(255, 96, 82),
}

--// rank chip, top left, always on: the climb is the reason to come back
local rankChip = new("Frame", {
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.fromOffset(18, 18),
	Size = UDim2.fromOffset(236, 52),
	BackgroundColor3 = Color3.fromRGB(10, 14, 20),
	BackgroundTransparency = 0.22,
	BorderSizePixel = 0,
	ZIndex = 3,
}, gui)
corner(rankChip, 8)
stroke(rankChip, Color3.fromRGB(255, 214, 80), 0.55)

local rankName = new("TextLabel", {
	Position = UDim2.fromOffset(12, 6),
	Size = UDim2.new(1, -24, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "SCULPTOR",
	ZIndex = 4,
}, rankChip)

local rankXP = new("TextLabel", {
	Position = UDim2.fromOffset(12, 24),
	Size = UDim2.new(1, -24, 0, 12),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(190, 205, 225),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "0 XP",
	ZIndex = 4,
}, rankChip)

local rankTrack = new("Frame", {
	Position = UDim2.fromOffset(12, 40),
	Size = UDim2.new(1, -24, 0, 4),
	BackgroundColor3 = Color3.fromRGB(40, 34, 16),
	BorderSizePixel = 0,
	ZIndex = 4,
}, rankChip)
corner(rankTrack, 2)
local rankFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 214, 80),
	BorderSizePixel = 0,
	ZIndex = 5,
}, rankTrack)
corner(rankFill, 2)

--// the act strip: three segments, one lit per act
local actStrip = new("Frame", {
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.fromOffset(18, 78),
	Size = UDim2.fromOffset(236, 40),
	BackgroundColor3 = Color3.fromRGB(10, 14, 20),
	BackgroundTransparency = 0.22,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 3,
}, gui)
corner(actStrip, 8)
stroke(actStrip, Color3.fromRGB(0, 200, 255), 0.6)
local actTitle = new("TextLabel", {
	Position = UDim2.fromOffset(12, 5),
	Size = UDim2.new(1, -24, 0, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(140, 210, 245),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "ACT I",
	ZIndex = 4,
}, actStrip)
local actBars = {}
for i = 1, 3 do
	local seg = new("Frame", {
		Position = UDim2.new(0, 12 + (i - 1) * 72, 0, 26),
		Size = UDim2.fromOffset(68, 5),
		BackgroundColor3 = Color3.fromRGB(38, 44, 56),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, actStrip)
	corner(seg, 2)
	actBars[i] = seg
end

--// the door prompt: only appears when an iron door is within reach
local doorChip = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -232),
	Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Color3.fromRGB(22, 18, 12),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 6,
}, gui)
corner(doorChip, 8)
stroke(doorChip, Color3.fromRGB(255, 170, 60), 0.2)
new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 200, 120),
	Text = "E · SLAM THE DOOR",
	ZIndex = 7,
}, doorChip)

player:GetAttributeChangedSignal("NearDoor"):Connect(function()
	doorChip.Visible = (player:GetAttribute("NearDoor") and state.inRound) and true or false
end)

--// the sanctuary: the one place that keeps its promise
local safeChip = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -186),
	Size = UDim2.fromOffset(300, 34),
	BackgroundColor3 = Color3.fromRGB(8, 26, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 6,
}, gui)
corner(safeChip, 8)
stroke(safeChip, Color3.fromRGB(120, 255, 190), 0.2)
new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(140, 255, 200),
	Text = "SANCTUARY · IT CANNOT REACH YOU",
	ZIndex = 7,
}, safeChip)

local function setRank(xp, name, nextName, base, goal)
	xp = tonumber(xp) or 0
	state.xp = xp
	state.rankName = tostring(name or "SCULPTOR")
	rankName.Text = state.rankName
	local hasNext = nextName ~= nil and nextName ~= ""
	if hasNext then
		rankXP.Text = xp .. " XP  ·  NEXT " .. tostring(nextName)
	else
		rankXP.Text = xp .. " XP  ·  MAX RANK"
	end
	local span = math.max(1, (goal or 0) - (base or 0))
	local frac = 1
	if hasNext then
		frac = math.clamp((xp - (base or 0)) / span, 0, 1)
	end
	rankFill.Size = UDim2.fromScale(frac, 1)
end

if RankEvent then
	RankEvent.OnClientEvent:Connect(function(xp, name, nextName, base, goal, gained, reason)
		setRank(xp, name, nextName, base, goal)
		gained = tonumber(gained) or 0
		if gained > 0 then
			if reason == "WIN" then
				popup("+" .. gained .. " XP · YOU MADE IT OUT", Color3.fromRGB(255, 214, 80))
			elseif reason == "SURVIVE" then
				popup("+" .. gained .. " XP · YOU SURVIVED", Color3.fromRGB(140, 255, 200))
			elseif reason == "GRAB" then
				popup("+30 XP · BROKE FREE", Color3.fromRGB(120, 255, 190))
			end
		end
	end)
end

if DirectorEvent then
	DirectorEvent.OnClientEvent:Connect(function(act, title, relief)
		act = tonumber(act) or 1
		local changed = act ~= state.act
		state.act = act
		state.relief = relief and true or false
		local col = ACT_COLOR[act] or ACT_COLOR[1]
		actStrip.Visible = state.inRound
		actTitle.Text = "ACT " .. (ACT_ROMAN[act] or "I") .. " · " .. tostring(title or "")
		actTitle.TextColor3 = col
		for i, seg in ipairs(actBars) do
			seg.BackgroundColor3 = (i <= act) and col or Color3.fromRGB(38, 44, 56)
		end
		if changed and act > 1 then
			showBanner("ACT " .. (ACT_ROMAN[act] or "I") .. " · " .. tostring(title or ""), state.relief and "IT HAS LOST YOUR SCENT" or "IT IS GETTING FASTER")
		end
		if changed and act == 1 and state.inRound then
			showBanner("ACT I · THE HOUSE IS QUIET", "BEACON IS SOMEWHERE IN THE DARK")
		end
	end)
end

if player:GetAttribute("InSanctuary") ~= nil then
	safeChip.Visible = player:GetAttribute("InSanctuary") and true or false
end
player:GetAttributeChangedSignal("InSanctuary"):Connect(function()
	safeChip.Visible = player:GetAttribute("InSanctuary") and true or false
end)

--// ---------- tutorial modal ----------
local tutorial = new("Frame", {
	Name = "Tutorial",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	ZIndex = 30,
}, gui)

local tutPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(640, 470),
	BackgroundColor3 = Color3.fromRGB(12, 15, 22),
	BorderSizePixel = 0,
	ZIndex = 31,
}, tutorial)
corner(tutPanel, 12)
stroke(tutPanel, Color3.fromRGB(0, 200, 255), 0.2)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 26),
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 32,
	TextColor3 = Color3.fromRGB(140, 235, 255),
	Text = "ECHO SCULPTOR",
	ZIndex = 32,
}, tutPanel)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 74),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(150, 165, 185),
	Text = "A black house. Six players. One beacon. No light.",
	ZIndex = 32,
}, tutPanel)

local tutText = new("TextLabel", {
	Position = UDim2.fromOffset(44, 110),
	Size = UDim2.new(1, -88, 0, 260),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(220, 232, 245),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	ZIndex = 32,
	Text = table.concat({
		"B  ·  CLAP — ONCE A NIGHT. 30 damage, huge knockback, and for four seconds you can see the whole house. It also tells the thing exactly where you are.",
		"",
		"DOORS  ·  three iron doors split the house. Press E at one to slam it: it stops the thing for nine seconds - and it stops whoever is behind you.",
		"",
		"C  ·  CROUCH — slower, quieter, and it keeps you out of its line of sight. Your noise bar fills when you sprint.",
		"",
		"SHOP  ·  walk to the lit terminal - or to THE KEEPER by the gate - and press E to buy upgrades.",
		"",
		"One beacon, somewhere in the dark. Stand on it and hold it for 25 seconds to win.\nNothing steps on it by accident, and nothing else on the floor is it.",
		"",
		"The thing hunts. It hears you, it sees you if you stand tall, and it is faster than you are. Break the line, shut a door, or spend the clap.",
	}, "\n"),
}, tutPanel)

local tutButton = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -28),
	Size = UDim2.fromOffset(320, 46),
	BackgroundColor3 = Color3.fromRGB(0, 190, 255),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 17,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "ENTER THE HOUSE",
	ZIndex = 33,
}, tutPanel)
corner(tutButton, 8)

--// ---------- shop panel (E opens it, click a card to buy) ----------
local SHOP_ORANGE = Color3.fromRGB(255, 122, 0)
local SHOP_PANEL = Color3.fromRGB(38, 40, 46)
local SHOP_CARD = Color3.fromRGB(48, 51, 58)

local SHOP_LIST = {
	{ key = "LongSight", name = "LONG SIGHT", price = 200, desc = "The clap reveal lasts 6 seconds instead of 4", tag = "REV", color = Color3.fromRGB(0, 200, 255) },
	{ key = "DoubleJump", name = "DOUBLE JUMP", price = 300, desc = "Jump a second time in mid-air", tag = "JMP", color = Color3.fromRGB(60, 255, 140) },
	{ key = "DoorSense", name = "DOOR SENSE", price = 400, desc = "Doors stay shut 16s instead of 9s", tag = "DR", color = Color3.fromRGB(255, 110, 200) },
	{ key = "SilentSoles", name = "SILENT SOLES", price = 160, desc = "No footprints, half the noise", tag = "SNK", color = Color3.fromRGB(170, 150, 255) },
	{ key = "RichVein", name = "RICH VEIN", price = 180, desc = "Every coin you touch is worth double", tag = "2X", color = Color3.fromRGB(255, 214, 80) },
	{ key = "SwiftFeet", name = "SWIFT FEET", price = 300, desc = "Move 15% faster, in and out of the house", tag = "SPD", color = Color3.fromRGB(120, 255, 200) },
	{ key = "SteadyNerves", name = "STEADY NERVES", price = 320, desc = "Doors you slam never alert the thing", tag = "Q", color = Color3.fromRGB(90, 190, 255) },
	{ key = "IronSkin", name = "IRON SKIN", price = 350, desc = "130 max health instead of 100", tag = "HP", color = Color3.fromRGB(255, 120, 120) },
}

--// dark, clickable backdrop behind the shop
local shopBack = new("TextButton", {
	Name = "ShopBack",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 26,
}, gui)

local shop = new("Frame", {
	Name = "Shop",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(780, 600),
	BackgroundColor3 = SHOP_PANEL,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 28,
}, gui)
corner(shop, 10)
stroke(shop, Color3.fromRGB(0, 0, 0), 0.4)

local shopBlur = Lighting:FindFirstChild("EchoShopBlur")
if not shopBlur then
	shopBlur = Instance.new("BlurEffect")
	shopBlur.Name = "EchoShopBlur"
	shopBlur.Size = 0
	shopBlur.Parent = Lighting
end

--// ---------- header: name left, balance right, close far right ----------
local shopHead = new("Frame", {
	Size = UDim2.new(1, 0, 0, 88),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shop)
corner(shopHead, 10)
new("Frame", {
	Position = UDim2.new(0, 0, 1, -14),
	Size = UDim2.new(1, 0, 0, 14),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shopHead)
new("TextLabel", {
	Position = UDim2.fromOffset(24, 12),
	Size = UDim2.fromOffset(300, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 32,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "SHOP",
	ZIndex = 30,
}, shopHead)
new("TextLabel", {
	Position = UDim2.fromOffset(24, 52),
	Size = UDim2.fromOffset(360, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(94, 42, 0),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "UPGRADES LAST ALL SESSION",
	ZIndex = 30,
}, shopHead)

local coinPill = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -84, 0, 24),
	Size = UDim2.fromOffset(160, 40),
	BackgroundColor3 = Color3.fromRGB(38, 40, 46),
	BorderSizePixel = 0,
	ZIndex = 30,
}, shopHead)
corner(coinPill, 20)
local shopCoins = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	Text = "◆ 50",
	ZIndex = 31,
}, coinPill)

local shopClose = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 22),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = Color3.fromRGB(38, 40, 46),
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	ZIndex = 30,
}, shopHead)
corner(shopClose, 6)
shopClose.MouseEnter:Connect(function()
	tween(shopClose, 0.12, { BackgroundColor3 = Color3.fromRGB(58, 61, 69) })
end)
shopClose.MouseLeave:Connect(function()
	tween(shopClose, 0.12, { BackgroundColor3 = Color3.fromRGB(38, 40, 46) })
end)

--// ---------- scrollable item grid ----------
local body = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 96),
	Size = UDim2.new(1, 0, 1, -96),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = Color3.fromRGB(92, 96, 106),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 28,
}, shop)
new("UIPadding", {
	PaddingLeft = UDim.new(0, 20),
	PaddingRight = UDim.new(0, 20),
	PaddingTop = UDim.new(0, 12),
	PaddingBottom = UDim.new(0, 16),
}, body)
new("UIGridLayout", {
	CellSize = UDim2.fromOffset(345, 170),
	CellPadding = UDim2.fromOffset(14, 14),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, body)

local shopRows = {}

local function popCard(card, amount, backTime)
	local sc = card:FindFirstChildOfClass("UIScale")
	if not sc then return end
	tween(sc, 0.07, { Scale = amount })
	task.delay(0.08, function()
		if sc.Parent then
			tween(sc, backTime or 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
end

for i, item in ipairs(SHOP_LIST) do
	local card = new("Frame", {
		Size = UDim2.fromOffset(345, 170),
		BackgroundColor3 = SHOP_CARD,
		BorderSizePixel = 0,
		LayoutOrder = i,
		ZIndex = 29,
	}, body)
	corner(card, 8)
	local cstroke = stroke(card, Color3.fromRGB(0, 0, 0), 0.55)
	new("UIScale", { Scale = 1 }, card)

	local icon = new("Frame", {
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(84, 84),
		BackgroundColor3 = item.color,
		BorderSizePixel = 0,
		ZIndex = 30,
	}, card)
	corner(icon, 10)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(20, 22, 26),
		Text = item.tag,
		ZIndex = 31,
	}, icon)

	new("TextLabel", {
		Position = UDim2.fromOffset(110, 12),
		Size = UDim2.fromOffset(220, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(240, 244, 250),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = item.name,
		ZIndex = 30,
	}, card)

	new("TextLabel", {
		Position = UDim2.fromOffset(110, 34),
		Size = UDim2.fromOffset(220, 42),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(178, 184, 196),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = item.desc,
		ZIndex = 30,
	}, card)

	local priceLbl = new("TextLabel", {
		Position = UDim2.fromOffset(110, 80),
		Size = UDim2.fromOffset(220, 28),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(255, 214, 80),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "◆ " .. tostring(item.price),
		ZIndex = 30,
	}, card)

	local buy = new("TextButton", {
		Position = UDim2.fromOffset(14, 120),
		Size = UDim2.fromOffset(317, 42),
		BackgroundColor3 = SHOP_ORANGE,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "BUY",
		ZIndex = 31,
	}, card)
	corner(buy, 6)

	card.MouseEnter:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1.02 }) end
		tween(cstroke, 0.12, { Transparency = 0.15 })
	end)
	card.MouseLeave:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1 }) end
		tween(cstroke, 0.12, { Transparency = 0.55 })
	end)
	buy.MouseButton1Down:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.06, { Scale = 0.98 }) end
	end)
	buy.MouseButton1Up:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1.02 }) end
	end)

	buy.MouseButton1Click:Connect(function()
		if state.upgrades[item.key] then
			uiSound(0.75)
			popup("ALREADY OWNED", Color3.fromRGB(160, 170, 185))
			return
		end
		local short = item.price - math.floor(state.coins or 0)
		if short > 0 then
			uiSound(0.55)
			popup("NEED ◆ " .. tostring(short) .. " MORE", Color3.fromRGB(255, 120, 120))
			popCard(card, 0.97, 0.16)
			return
		end
		uiSound(1.25)
		popCard(card, 1.05, 0.24)
		ShopEvent:FireServer("Buy", item.key)
	end)

	shopRows[item.key] = { card = card, buy = buy, price = priceLbl, stroke = cstroke }
end

local function refreshShop()
	shopCoins.Text = "◆ " .. tostring(math.floor(state.coins or 0))
	for _, item in ipairs(SHOP_LIST) do
		local row = shopRows[item.key]
		if row then
			if state.upgrades[item.key] then
				row.buy.Text = "✓ OWNED"
				row.buy.BackgroundColor3 = Color3.fromRGB(46, 66, 54)
				row.buy.TextColor3 = Color3.fromRGB(122, 232, 162)
				row.price.TextColor3 = Color3.fromRGB(108, 148, 124)
				row.card.BackgroundColor3 = Color3.fromRGB(38, 46, 44)
				if row.stroke then tween(row.stroke, 0.15, { Color = Color3.fromRGB(90, 220, 150), Transparency = 0.45 }) end
			elseif (state.coins or 0) >= item.price then
				row.buy.Text = "BUY"
				row.buy.BackgroundColor3 = SHOP_ORANGE
				row.buy.TextColor3 = Color3.fromRGB(255, 255, 255)
				row.price.TextColor3 = Color3.fromRGB(255, 214, 80)
				row.card.BackgroundColor3 = SHOP_CARD
				if row.stroke then tween(row.stroke, 0.15, { Color = Color3.fromRGB(255, 190, 120), Transparency = 0.25 }) end
			else
				row.buy.Text = "NEED ◆ " .. tostring(item.price - math.floor(state.coins or 0))
				row.buy.BackgroundColor3 = Color3.fromRGB(58, 61, 70)
				row.buy.TextColor3 = Color3.fromRGB(150, 156, 170)
				row.price.TextColor3 = Color3.fromRGB(140, 146, 160)
				row.card.BackgroundColor3 = SHOP_CARD
				if row.stroke then tween(row.stroke, 0.15, { Color = Color3.fromRGB(0, 0, 0), Transparency = 0.62 }) end
			end
		end
	end
end

local spectateBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(560, 60),
	BackgroundColor3 = Color3.fromRGB(10, 14, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 22,
}, gui)
corner(spectateBar, 10)
stroke(spectateBar, Color3.fromRGB(255, 90, 90), 0.4)

local watchBtn = new("TextButton", {
	Position = UDim2.fromOffset(10, 10),
	Size = UDim2.fromOffset(150, 40),
	BackgroundColor3 = Color3.fromRGB(200, 60, 60),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "WATCH",
	ZIndex = 23,
}, spectateBar)
corner(watchBtn, 6)

local prevBtn = new("TextButton", {
	Position = UDim2.fromOffset(170, 10),
	Size = UDim2.fromOffset(44, 40),
	BackgroundColor3 = Color3.fromRGB(40, 46, 58),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(230, 240, 255),
	Text = "◀",
	ZIndex = 23,
}, spectateBar)
corner(prevBtn, 6)

local nextBtn = new("TextButton", {
	Position = UDim2.fromOffset(222, 10),
	Size = UDim2.fromOffset(44, 40),
	BackgroundColor3 = Color3.fromRGB(40, 46, 58),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(230, 240, 255),
	Text = "▶",
	ZIndex = 23,
}, spectateBar)
corner(nextBtn, 6)

local watchLabel = new("TextLabel", {
	Position = UDim2.fromOffset(276, 10),
	Size = UDim2.new(1, -286, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(235, 245, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "NOT WATCHING",
	ZIndex = 23,
}, spectateBar)

--// ---------- ghost panel ----------
local ghostPanel = new("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -24, 0.5, 0),
	Size = UDim2.fromOffset(238, 300),
	BackgroundColor3 = Color3.fromRGB(8, 10, 16),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 22,
}, gui)
corner(ghostPanel, 10)
stroke(ghostPanel, Color3.fromRGB(170, 150, 255), 0.35)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 10),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(170, 150, 255),
	Text = "GHOST POWERS",
	ZIndex = 23,
}, ghostPanel)
new("TextLabel", {
	Position = UDim2.fromOffset(0, 30),
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(140, 150, 170),
	Text = "Spend coins to haunt the living",
	ZIndex = 23,
}, ghostPanel)

local GHOST_ACTIONS = {
	{ id = "Creak", label = "CREAK A DOOR", cost = 10, color = Color3.fromRGB(190, 170, 255) },
	{ id = "Flicker", label = "FLICKER LIGHTS", cost = 15, color = Color3.fromRGB(255, 230, 150) },
	{ id = "Knock", label = "KNOCK A WALL", cost = 25, color = Color3.fromRGB(130, 220, 255) },
	{ id = "Whisper", label = "WHISPER", cost = 20, color = Color3.fromRGB(255, 150, 190) },
}
for i, act in ipairs(GHOST_ACTIONS) do
	local b = new("TextButton", {
		Position = UDim2.fromOffset(14, 58 + (i - 1) * 56),
		Size = UDim2.new(1, -28, 0, 48),
		BackgroundColor3 = Color3.fromRGB(22, 24, 34),
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = act.color,
		Text = act.label .. "  ·  " .. act.cost .. " ◆",
		ZIndex = 23,
	}, ghostPanel)
	corner(b, 6)
	stroke(b, act.color, 0.7)
	b.MouseButton1Click:Connect(function()
		uiSound(1.15)
		GhostEvent:FireServer(act.id)
	end)
end

--// ===================================================================
--//  UI mode helpers
--// ===================================================================
--// first person only inside the house, on a live round. Lobby = third person.
local camFirst = false
local function refreshCamera(forceClassic)
	local first = (not forceClassic) and state.inRound and state.phase == "ACTIVE"
		and not state.shopOpen and not state.tutorialOpen and not state.spectating
	if first ~= camFirst then
		camFirst = first
		player.CameraMode = first and Enum.CameraMode.LockFirstPerson or Enum.CameraMode.Classic
		UserInputService.MouseIconEnabled = not first
	end
	state.uiMode = not first
end

local function applyUiMode(on)
	refreshCamera(on)
end

local tutorialClosed = false

local function fadeTutorial(on)
	tutorial.Visible = true
	if on then
		tutorial.BackgroundTransparency = 0.35
		tutPanel.BackgroundTransparency = 0
	else
		tween(tutorial, 0.3, { BackgroundTransparency = 1 })
		tween(tutPanel, 0.3, { BackgroundTransparency = 1 })
	end
	for _, d in ipairs(tutPanel:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextTransparency = 0
			if not on then
				tween(d, 0.25, { TextTransparency = 1 })
			end
		end
	end
	if not on then
		task.delay(0.32, function()
			if not state.tutorialOpen and tutorial and tutorial.Parent then
				tutorial.Visible = false
			end
		end)
	end
end

local function closeTutorial(notifyServer)
	state.tutorialOpen = false
	fadeTutorial(false)
	if notifyServer and not tutorialClosed then
		tutorialClosed = true
		TutorialEvent:FireServer("Done")
	end
	if not state.shopOpen and not state.spectating then
		applyUiMode(false)
	end
end

local function openTutorial()
	state.tutorialOpen = true
	tutButton.Text = "BACK TO THE HOUSE"
	fadeTutorial(true)
	if not state.shopOpen and not state.spectating then
		applyUiMode(true)
	end
end

tutButton.MouseButton1Click:Connect(function()
	uiSound(1.1)
	closeTutorial(true)
end)

--// never lose the tutorial just because you tapped the screen
local helpButton = new("TextButton", {
	Name = "HelpButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -164, 0, 24),
	Size = UDim2.fromOffset(126, 34),
	BackgroundColor3 = Color3.fromRGB(52, 56, 66),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(225, 232, 245),
	Text = "HOW TO PLAY",
	ZIndex = 20,
}, gui)
corner(helpButton, 6)
stroke(helpButton, Color3.fromRGB(140, 210, 245), 0.55)
helpButton.MouseButton1Click:Connect(function()
	uiSound(1.05)
	if state.tutorialOpen then
		closeTutorial(false)
	else
		openTutorial()
	end
end)
--// the server force-shuts the modal if it stayed open too long
TutorialEvent.OnClientEvent:Connect(function(action)
	if action == "Open" then
		openTutorial()
	elseif action == "Close" then
		closeTutorial(false)
	end
end)

local setShop

ShopEvent.OnClientEvent:Connect(function(upg)
	if upg == "__open" then
		uiSound(1.05)
		--// setShop is assigned further down the file; a prompt fired during the
		--// first frames used to hit a nil call and kill this whole connection
		if setShop then setShop(true) end
		return
	end
	if type(upg) ~= "table" then return end
	state.upgrades = upg
	refreshShop()
end)
ShopEvent:FireServer("Sync")

function setShop(open)
	if (state.shopOpen and true or false) == open then return end
	state.shopOpen = open
	if open then
		refreshShop()
		shopBack.Visible = true
		shop.Visible = true
		shop.Size = UDim2.fromOffset(742, 566)
		tween(shop, 0.2, { Size = UDim2.fromOffset(780, 600) }, Enum.EasingStyle.Back)
		tween(shopBack, 0.18, { BackgroundTransparency = 0.45 })
		tween(shopBlur, 0.2, { Size = 14 })
		for idx, item in ipairs(SHOP_LIST) do
			local row = shopRows[item.key]
			if row then
				local sc = row.card:FindFirstChildOfClass("UIScale")
				if sc then
					sc.Scale = 0.9
					task.delay(idx * 0.035, function()
						if sc.Parent then
							tween(sc, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
						end
					end)
				end
			end
		end
		uiSound(1.05)
		applyUiMode(true)
	else
		tween(shopBack, 0.12, { BackgroundTransparency = 1 })
		tween(shopBlur, 0.15, { Size = 0 })
		shop.Visible = false
		shopBack.Visible = false
		uiSound(0.8)
		if not state.tutorialOpen and not state.spectating then
			applyUiMode(false)
		end
	end
end
shopClose.MouseButton1Click:Connect(function()
	setShop(false)
end)
shopBack.MouseButton1Click:Connect(function()
	setShop(false)
end)

--// ===================================================================
--//  round state
--// ===================================================================
RoundStateEvent.OnClientEvent:Connect(function(phase, timeLeft, msg, beaconRem, isSudden)
	state.phase = phase
	state.beaconRemain = beaconRem
	state.sudden = isSudden and true or false
	if phase == "INTERMISSION" then
		state.roundRemain = nil
		phaseLabel.Text = "NEXT ROUND IN"
		phaseLabel.TextColor3 = Color3.fromRGB(140, 210, 245)
		timerLabel.Text = clockText(timeLeft)
		timerLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
		messageLabel.Text = "Walk to the lit terminal in the lobby and press E to buy upgrades"
		abilityBar.Visible = false
		ghostPanel.Visible = false
		spectateBar.Visible = false
		if touchPad then touchPad.Visible = false end
		actStrip.Visible = false
		safeChip.Visible = false
		state.noise = 0
		state.sonarLeft = nil
	elseif phase == "PAUSED" then
		phaseLabel.Text = "PAUSED"
		phaseLabel.TextColor3 = Color3.fromRGB(255, 210, 90)
		timerLabel.Text = clockText(timeLeft)
		timerLabel.TextColor3 = Color3.fromRGB(255, 210, 90)
		messageLabel.Text = msg or "Tutorial open"
	elseif phase == "ACTIVE" then
		--// you can be yanked out of the lobby mid-purchase: close the shop, or
		--// its frame and a locked camera sit over the whole round
		if state.shopOpen then setShop(false) end
		state.roundRemain = timeLeft
		state.roundStamp = os.clock()
		state.clapUsed = false
		timerLabel.Text = clockText(timeLeft)
		timerLabel.TextColor3 = (timeLeft <= 20) and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(235, 245, 255)
		messageLabel.Text = msg or ""
		local mine = player:GetAttribute("InRound")
		abilityBar.Visible = mine and true or false
		if touchPad then touchPad.Visible = mine and true or false end
		ghostPanel.Visible = (not mine) and true or false
		spectateBar.Visible = (not mine) and true or false
		if state.spectating and not mine then
			watchBtn.Text = "STOP"
		end
	elseif phase == "ENDED" then
		if state.shopOpen then setShop(false) end
		state.roundRemain = nil
		state.beaconRemain = nil
		phaseLabel.Text = "ROUND OVER"
		phaseLabel.TextColor3 = Color3.fromRGB(255, 230, 130)
		timerLabel.Text = clockText(timeLeft or 0)
		timerLabel.TextColor3 = Color3.fromRGB(255, 230, 130)
		messageLabel.Text = msg or ""
		abilityBar.Visible = false
		ghostPanel.Visible = false
		spectateBar.Visible = false
		if touchPad then touchPad.Visible = false end
		actStrip.Visible = false
		safeChip.Visible = false
		--// the body layer needs to know it was YOU who came out alive.
		--// NOBODY is tested first and the name is matched as a whole word: a
		--// player called "IT" or "OUT" used to match inside that sentence and
		--// get a victory pose for a round nobody survived.
		local text = string.upper(tostring(msg or ""))
		local myName = string.upper(player.Name)
		local nameHit = false
		for word in string.gmatch(text, "[%u%d_]+") do
			if word == myName then
				nameHit = true
				break
			end
		end
		if string.find(text, "NOBODY MADE IT OUT", 1, true) then
			action("Lost")
		elseif nameHit or string.find(text, "YOU ", 1, true) then
			action("Win")
		end
		if state.spectating then
			stopSpectating()
		end
	end
end)

ModifierEvent.OnClientEvent:Connect(function(id, name, desc)
	state.modifier = id
	if id ~= "NONE" then
		showBanner("MODIFIER · " .. tostring(name), desc or "")
	else
		showBanner("NEXT ROUND", desc or "")
	end
	if name and string.find(string.upper(tostring(name)), "NAMELESS") then
		state.modifier = "MIRROR"
	end
end)

FinaleEvent.OnClientEvent:Connect(function(kind, value)
	if kind == "DETONATION" then
		showBanner("THE BEACON DETONATED", "Everyone is exposed for " .. tostring(value or 20) .. "s")
	elseif kind == "ENDED" then
		showBanner("ROUND OVER", "")
	end
end)

GhostEvent.OnClientEvent:Connect(function(action)
	if action == "Creak" then
		popup("A DOOR CREAKS SOMEWHERE", Color3.fromRGB(190, 175, 255))
	elseif action == "Flicker" then
		popup("THE LIGHTS FLICKER", Color3.fromRGB(255, 235, 180))
	elseif action == "Knock" then
		popup("SOMEONE KNOCKS...", Color3.fromRGB(200, 230, 255))
	end
end)

PopupEvent.OnClientEvent:Connect(function(text)
	popup(tostring(text))
end)

HudEvent.OnClientEvent:Connect(function(noise, crouched, pingLeft)
	state.noise = noise or 0
	state.crouched = crouched and true or false
	--// nil means "no limit this round"; a number is how many pings are left
	state.sonarLeft = (type(pingLeft) == "number") and pingLeft or nil
end)


--// ===================================================================
--//  spectating
--// ===================================================================
local spectateConn = nil
local spectateTarget = nil

local function spectateCandidates()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr:GetAttribute("InRound") and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				table.insert(list, plr)
			end
		end
	end
	return list
end

local function updateWatchLabel()
	if spectateTarget then
		watchLabel.Text = "WATCHING: " .. spectateTarget.Name
	else
		local list = spectateCandidates()
		watchLabel.Text = "WATCH · " .. tostring(#list) .. " ALIVE"
	end
end

stopSpectating = function()
	state.spectating = false
	spectateTarget = nil
	if spectateConn then
		spectateConn:Disconnect()
		spectateConn = nil
	end
	camera.CameraType = Enum.CameraType.Custom
	--// spectating turns the icon off; refreshCamera only writes on a change,
	--// so it has to be put back by hand or the cursor is gone for the session
	UserInputService.MouseIconEnabled = true
	refreshCamera()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	watchBtn.Text = "WATCH"
	updateWatchLabel()
end

startSpectating = function()
	local list = spectateCandidates()
	if #list == 0 then
		popup("NOBODY IS STILL ALIVE", Color3.fromRGB(255, 160, 160))
		return
	end
	state.spectating = true
	state.spectateIndex = 1
	spectateTarget = list[1]
	watchBtn.Text = "STOP"
	player.CameraMode = Enum.CameraMode.Classic
	UserInputService.MouseIconEnabled = false
	camera.CameraType = Enum.CameraType.Scriptable
	if spectateConn then spectateConn:Disconnect() end
	spectateConn = RunService.RenderStepped:Connect(function(dt)
		if not state.spectating then return end
		local t = spectateTarget
		if not t or not t.Character then
			local list2 = spectateCandidates()
			if #list2 == 0 then
				stopSpectating()
				return
			end
			spectateTarget = list2[1]
			t = spectateTarget
		end
		local root = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local look = root.CFrame.LookVector
		local goal = CFrame.lookAt(root.Position + Vector3.new(0, 1.6, 0), root.Position + Vector3.new(0, 1.6, 0) + look * 12)
		camera.CFrame = camera.CFrame:Lerp(goal, math.clamp(dt * 7, 0, 1))
	end)
	updateWatchLabel()
end

cycleSpectate = function(dir)
	local list = spectateCandidates()
	if #list == 0 then return end
	state.spectateIndex = ((state.spectateIndex - 1 + dir) % #list) + 1
	spectateTarget = list[state.spectateIndex]
	updateWatchLabel()
end

watchBtn.MouseButton1Click:Connect(function()
	uiSound(1.0)
	if state.spectating then
		stopSpectating()
	else
		startSpectating()
	end
end)
prevBtn.MouseButton1Click:Connect(function()
	uiSound(0.9)
	if not state.spectating then startSpectating() end
	cycleSpectate(-1)
end)
nextBtn.MouseButton1Click:Connect(function()
	uiSound(1.1)
	if not state.spectating then startSpectating() end
	cycleSpectate(1)
end)

RunService.Heartbeat:Connect(function()
	if state.phase == "ACTIVE" then
		spectateBar.Visible = not state.inRound
		if not state.spectating then
			updateWatchLabel()
		end
	end
end)

--// nobody has a name tag, ever: you only know who someone is by where they are
task.spawn(function()
	while true do
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				if hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
					hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
				if hum.NameDisplayDistance ~= 0 then hum.NameDisplayDistance = 0 end
				if hum.HealthDisplayDistance ~= 0 then hum.HealthDisplayDistance = 0 end
			end
		end
		task.wait(0.5)
	end
end)


--// ===================================================================
--//  per-frame HUD
--// ===================================================================
local smoothHp = 100
local coinsShown = -1
local bobPhase = 0
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hp = hum and hum.Health or 0
	local maxHp = hum and hum.MaxHealth or 100

	--// head bob: the camera rides the body instead of gliding over the floor.
	--// deliberately tiny and damped - the point is weight, not nausea
	if hum and hum.Health > 0 then
		local root = char:FindFirstChild("HumanoidRootPart")
		local vel = root and root.AssemblyLinearVelocity
		local spd = vel and math.sqrt(vel.X * vel.X + vel.Z * vel.Z) or 0
		local run01 = math.clamp((spd - 3) / 15, 0, 1)
		bobPhase = bobPhase + dt * (6.2 + run01 * 7.5)
		local amp = 0.028 + run01 * 0.062
		local target = Vector3.new(math.sin(bobPhase * 0.5) * amp * 0.8, math.sin(bobPhase) * amp, 0)
		local offset = hum.CameraOffset or Vector3.zero
		hum.CameraOffset = offset:Lerp(target, math.min(1, dt * 10))
	elseif hum then
		local offset = hum.CameraOffset or Vector3.zero
		hum.CameraOffset = offset:Lerp(Vector3.zero, math.min(1, dt * 6))
	end
	smoothHp = smoothHp + ((hp - smoothHp) * math.min(1, dt * 10))

	local frac = math.clamp(smoothHp / math.max(1, maxHp), 0, 1)
	hpFill.Size = UDim2.fromScale(frac, 1)
	hpFill.BackgroundColor3 = Color3.fromHSV(frac * 0.33, 0.85, 1)
	hpText.Text = math.floor(hp + 0.5) .. " / " .. math.floor(maxHp)

	noiseFill.Size = UDim2.fromScale(math.clamp(state.noise / 100, 0, 1), 1)
	noiseFill.BackgroundColor3 = (state.noise > 75) and Color3.fromRGB(255, 90, 70) or Color3.fromRGB(0, 200, 255)

	local ls = player:FindFirstChild("leaderstats")
	local coins = ls and ls:FindFirstChild("Coins")
	if coins then
		state.coins = coins.Value
		--// this block runs every frame: only repaint when the total moves
		if coins.Value ~= coinsShown then
			local gained = coinsShown >= 0 and coins.Value > coinsShown
			coinsShown = coins.Value
			coinLabel.Text = "◆ " .. tostring(coins.Value) .. " COINS"
			if state.shopOpen then refreshShop() end
			if gained then
				coinScale.Scale = 1.22
				tween(coinScale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end
	end

	state.inRound = player:GetAttribute("InRound") and true or false

	-- cooldown sweeps
	local now = os.clock()
	--// the clock keeps ticking on its own between server beats
	if state.phase == "ACTIVE" and state.roundRemain then
		local left = math.max(0, state.roundRemain - (now - state.roundStamp))
		timerLabel.Text = clockText(left)
		timerLabel.TextColor3 = (left <= 20) and Color3.fromRGB(255, 96, 96) or Color3.fromRGB(235, 245, 255)
		if state.beaconRemain then
			phaseLabel.Text = "BEACON · " .. tostring(math.max(0, math.floor(state.beaconRemain + 0.5))) .. "s TO WIN"
			phaseLabel.TextColor3 = Color3.fromRGB(60, 255, 140)
		elseif state.sudden then
			phaseLabel.Text = "SUDDEN DEATH"
			phaseLabel.TextColor3 = Color3.fromRGB(255, 110, 110)
		else
			phaseLabel.Text = "ROUND TIME"
			phaseLabel.TextColor3 = Color3.fromRGB(140, 210, 245)
		end
	end
	local function paint(key, ready, total)
		local slot = slots[key]
		if not slot then return end
		local rem = math.max(0, ready - now)
		if rem > 0 then
			slot.cd.Size = UDim2.fromScale(1, math.clamp(rem / total, 0, 1))
			slot.cd.Visible = true
			slot.cdText.Text = string.format("%.1f", rem)
			slot.glow.BackgroundTransparency = 1
			slot.cooling = true
		else
			slot.cd.Size = UDim2.fromScale(1, 0)
			slot.cdText.Text = ""
			slot.glow.BackgroundTransparency = 0.45
			if slot.cooling then
				slot.cooling = false
				local sc = slot.holder:FindFirstChildOfClass("UIScale")
				if sc then
					sc.Scale = 1.1
					tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
				end
			end
		end
	end
	paint("B", state.eReady, CLAP_COOLDOWN)

	--// one clap a night: the badge is the whole resource system
	if slots.B.badge then
		if state.clapUsed then
			slots.B.badge.Text = "SPENT"
			slots.B.badge.TextColor3 = Color3.fromRGB(255, 96, 86)
		else
			slots.B.badge.Text = "1"
			slots.B.badge.TextColor3 = Color3.fromRGB(255, 214, 80)
		end
	end

	slots.C.holder.BackgroundColor3 = state.crouched and Color3.fromRGB(30, 70, 90) or Color3.fromRGB(12, 16, 24)

	if state.spectating then
		crosshair.Visible = false
	else
		crosshair.Visible = true
	end
	local tight = state.crouched and 0.84 or 1
	crossScale.Scale = (1 + math.clamp(state.noise / 100, 0, 1) * 0.45) * tight
	local danger = (hum and hp > 0 and state.inRound) and math.clamp((35 - hp) / 35, 0, 1) or 0
	if danger > 0 then
		local pulse = 0.5 + 0.5 * math.sin(now * 6)
		lowVig.BackgroundTransparency = 1 - (0.05 + 0.10 * danger * pulse)
	elseif lowVig.BackgroundTransparency ~= 1 then
		lowVig.BackgroundTransparency = 1
	end
	refreshCamera()
end)

--// ===================================================================
--//  input
--// ===================================================================
--// the door: slam it shut behind you, or on the person behind you
local function doGate()
	if not state.inRound or state.phase ~= "ACTIVE" then return end
	--// nothing to "ready": the door answers immediately, and flashing the
	--// crouch slot here made people think they had crouched
	uiSound(0.8)
	EchoEvent:FireServer("Gate")
end

local function doClap()
	if not state.inRound or state.phase ~= "ACTIVE" then return end
	if state.clapUsed then
		popup("YOUR CLAP IS SPENT", Color3.fromRGB(255, 170, 170))
		return
	end
	if os.clock() < state.eReady then return end
	state.eReady = os.clock() + CLAP_COOLDOWN
	state.clapUsed = true
	popSlot("B")
	action("Clap")
	EchoEvent:FireServer("Clap", camera.CFrame.LookVector)
end

local function toggleCrouch()
	if not state.inRound then return end
	state.crouched = not state.crouched
	popSlot("C")
	action("Crouch", state.crouched)
	EchoEvent:FireServer("Crouch", state.crouched)
end

--// ===================================================================
--//  TOUCH CONTROLS
--//  Without these the game is keyboard only, and every phone and tablet that
--//  joins leaves inside ten seconds.  Same functions as Q / B / C.
--// ===================================================================
if UserInputService.TouchEnabled then
	touchPad = new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -118),
		Size = UDim2.fromOffset(240, 78),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, touchPad)
	local function touchButton(label, order, fn)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(74, 74),
			BackgroundColor3 = Color3.fromRGB(14, 22, 32),
			BackgroundTransparency = 0.12,
			BorderSizePixel = 0,
			AutoButtonColor = true,
			Font = Enum.Font.GothamBlack,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(224, 244, 255),
			Text = label,
			LayoutOrder = order,
		}, touchPad)
		corner(b, 37)
		stroke(b, Color3.fromRGB(0, 210, 255), 0.35)
		b.Activated:Connect(function()
			uiSound(1.1)
			fn()
		end)
		return b
	end
	touchButton("CLAP", 1, doClap)
	touchButton("CROUCH", 2, toggleCrouch)
	touchButton("DOOR", 3, doGate)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	local key = input.KeyCode
	if key == Enum.KeyCode.Q then
		doGate()
	elseif key == Enum.KeyCode.E then
		if state.tutorialOpen then
			closeTutorial(true)
		elseif state.shopOpen then
			setShop(false)
		elseif state.inRound and player:GetAttribute("NearDoor") then
			doGate()
		end
	elseif key == Enum.KeyCode.B then
		doClap()
	elseif key == Enum.KeyCode.C then
		toggleCrouch()
	elseif key == Enum.KeyCode.Escape and state.shopOpen then
		setShop(false)
		-- handled by JumpRequest
	elseif key == Enum.KeyCode.Left and state.spectating then
		cycleSpectate(-1)
	elseif key == Enum.KeyCode.Right and state.spectating then
		cycleSpectate(1)
	elseif key == Enum.KeyCode.Escape and state.spectating then
		stopSpectating()
	end
end)


--// double jump
local jumpsUsed = 0
local function resetJumps()
	jumpsUsed = 0
end
local humConn = nil
local function watchHumanoid(char)
	if humConn then humConn:Disconnect() end
	local hum = char:WaitForChild("Humanoid", 6)
	if not hum then return end
	resetJumps()
	humConn = hum.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running then
			resetJumps()
		end
	end)
	camera.CameraSubject = hum
end
if player.Character then watchHumanoid(player.Character) end
player.CharacterAdded:Connect(function(char)
	watchHumanoid(char)
	if state.spectating then stopSpectating() end
end)

UserInputService.JumpRequest:Connect(function()
	if not state.upgrades.DoubleJump or not state.inRound then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return end
	--// the ground jump fires this event too.  counting it as the air jump made
	--// DOUBLE JUMP silently replace the normal jump and never grant a second one
	local hState = hum:GetState()
	if hState ~= Enum.HumanoidStateType.Freefall and hState ~= Enum.HumanoidStateType.Jumping then return end
	if jumpsUsed >= 1 then return end
	jumpsUsed = jumpsUsed + 1
	local vel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(vel.X, 52, vel.Z)
	task.delay(0.55, resetJumps)
end)

--// ===================================================================
--//  youngest player experience + first person lock
--// ===================================================================
applyUiMode(true)
task.wait(0.5)
if not state.tutorialOpen then
	applyUiMode(false)
end

player:GetAttributeChangedSignal("InRound"):Connect(function()
	local was = state.inRound
	state.inRound = player:GetAttribute("InRound") and true or false
	if state.inRound and state.spectating then
		stopSpectating()
	end
	--// dropped out of a live round with no health left = you died, say so
	if was and not state.inRound and state.phase == "ACTIVE" then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			showBanner("YOU DIED", "WATCH THE OTHERS · OR HAUNT THEM FOR COINS")
		end
	end
end)

--// ===================================================================
--//  THE GRAB  -  tap-the-circles escape QTE (Squid Game style)
--//  The watcher holds you for 20s. Tap 12 circles before the clock
--//  hits zero or the server kills you.
--// ===================================================================
local grabGui = new("ScreenGui", {
	Name = "EchoGrabUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 80,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local grabDim = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(22, 3, 5),
	BackgroundTransparency = 0.42,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 1,
}, grabGui)

local grabHead = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 48),
	Size = UDim2.fromOffset(700, 130),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 4,
}, grabGui)

local grabTitle = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 40,
	TextColor3 = Color3.fromRGB(255, 86, 66),
	Text = "IT'S GOT YOU",
	ZIndex = 4,
}, grabHead)
stroke(grabTitle, Color3.fromRGB(0, 0, 0), 0.5)

local grabSub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(245, 205, 200),
	Text = "TAP THE CIRCLES TO BREAK FREE",
	ZIndex = 4,
}, grabHead)
stroke(grabSub, Color3.fromRGB(0, 0, 0), 0.5)

local grabTimer = new("TextLabel", {
	Position = UDim2.fromOffset(0, 76),
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 30,
	TextColor3 = Color3.fromRGB(255, 210, 205),
	Text = "25.0s",
	ZIndex = 4,
}, grabHead)
stroke(grabTimer, Color3.fromRGB(0, 0, 0), 0.5)

local circleLayer = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 3,
}, grabGui)

local barWrap = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -120),
	Size = UDim2.fromOffset(560, 30),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 4,
}, grabGui)

local barTrack = new("Frame", {
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(40, 12, 14),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ZIndex = 4,
}, barWrap)
corner(barTrack, 15)
stroke(barTrack, Color3.fromRGB(255, 70, 56), 0.35)

local barFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 70, 56),
	BorderSizePixel = 0,
	ZIndex = 5,
}, barTrack)
corner(barFill, 15)

local barText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "BREAK FREE  0 / 12",
	ZIndex = 6,
}, barTrack)
stroke(barText, Color3.fromRGB(0, 0, 0), 0.4)

local GRAB_NEED = 12
local grabTaps = 0
local grabRunning = false
local grabDeadline = 0

local function updateGrabBar()
	barFill.Size = UDim2.fromScale(math.clamp(grabTaps / GRAB_NEED, 0, 1), 1)
	barText.Text = "BREAK FREE  " .. grabTaps .. " / " .. GRAB_NEED
end

local spawnGrabCircle  -- forward declared, the tap handler respawns them

local function stopGrabUi()
	if not grabRunning then return end
	grabRunning = false
	for _, c in ipairs(circleLayer:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	grabDim.Visible = false
	grabHead.Visible = false
	barWrap.Visible = false
	circleLayer.Visible = false
end

--// if the End message is ever missed (death, respawn, lag) the overlay dies with you
player.CharacterAdded:Connect(function()
	stopGrabUi()
end)

spawnGrabCircle = function()
	if not grabRunning then return end
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.13 + math.random() * 0.74, 0.26 + math.random() * 0.42),
		Size = UDim2.fromOffset(94, 94),
		BackgroundColor3 = Color3.fromRGB(255, 46, 40),
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 25,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "TAP",
		ZIndex = 7,
	}, circleLayer)
	corner(b, 47)
	stroke(b, Color3.fromRGB(255, 255, 255), 0.3)
	local sc = new("UIScale", { Scale = 0 }, b)
	tween(sc, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
	local claimed = false
	b.Activated:Connect(function()
		if claimed or not grabRunning then return end
		claimed = true
		grabTaps = grabTaps + 1
		uiSound(1.6)
		updateGrabBar()
		tween(sc, 0.1, { Scale = 1.35 })
		b:Destroy()
		if grabTaps >= GRAB_NEED then
			action("Struggle")
			if GrabEvent then GrabEvent:FireServer("Escape") end
			stopGrabUi()
		else
			spawnGrabCircle()
		end
	end)
	-- the circle only lives for a moment; missing it costs time, not progress
	task.delay(1.2, function()
		if claimed or not b.Parent then return end
		claimed = true
		tween(sc, 0.28, { Scale = 0 })
		task.delay(0.3, function()
			if b.Parent then b:Destroy() end
			if grabRunning then spawnGrabCircle() end
		end)
	end)
end

local function startGrabUi(duration)
	if grabRunning then return end
	grabRunning = true
	grabTaps = 0
	grabDeadline = os.clock() + (duration or 25)
	updateGrabBar()
	grabDim.Visible = true
	grabHead.Visible = true
	barWrap.Visible = true
	circleLayer.Visible = true
	grabTimer.Text = string.format("%.1fs", duration or 25)
	if state.shopOpen then setShop(false) end
	uiSound(0.55)
	spawnGrabCircle()
	task.delay(0.16, spawnGrabCircle)
end

if not GrabEvent then
	GrabEvent = ReplicatedStorage:WaitForChild("GrabEvent", 120)
end

if GrabEvent then
	GrabEvent.OnClientEvent:Connect(function(kind, arg)
		if kind == "Start" then
			action("Grabbed", true)
			startGrabUi(tonumber(arg) or 25)
		elseif kind == "End" then
			action("Grabbed", false)
			stopGrabUi()
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(0.08)
		if grabRunning then
			local left = math.max(0, grabDeadline - os.clock())
			grabTimer.Text = string.format("%.1fs", left)
			grabTimer.TextColor3 = (left < 5) and Color3.fromRGB(255, 60, 50) or Color3.fromRGB(255, 210, 205)
			if left <= 0 then
				stopGrabUi()
			end
		end
	end
end)
