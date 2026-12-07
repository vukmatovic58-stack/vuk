--// ===================================================================
--//  ECHO SCULPTOR 4.0   |   ServerScriptService/EchoWorld
--//  Builds the lobby, the dark arena and the Watcher. Runs first.
--// ===================================================================
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// ---------- world cleanup ----------
Players.RespawnTime = 1.5
local bp = Workspace:FindFirstChild("Baseplate")
if bp then bp:Destroy() end
for _, o in ipairs(Workspace:GetChildren()) do
	if o:IsA("SpawnLocation") then o:Destroy() end
end
pcall(function() Lighting.Technology = Enum.Technology.Future end)
Lighting.ClockTime = 0

--// ===== THE DARK =====
--// One rule drives every number in this file: lit at arm's length, gone by 45
--// studs. Ambient light is zero, so the ONLY light in the house comes from
--// bulbs, doorways and the emergency strips - and fog erases anything further
--// than that. 8 studs: readable. 20: a silhouette. 40+: gone.
pcall(function()
	Lighting.Brightness = 0.32
	Lighting.Ambient = Color3.fromRGB(6, 7, 9)
	Lighting.OutdoorAmbient = Color3.fromRGB(5, 6, 8)
	Lighting.EnvironmentDiffuseScale = 0.16
	Lighting.EnvironmentSpecularScale = 0.2
	Lighting.ExposureCompensation = -0.2
	Lighting.FogColor = Color3.fromRGB(6, 7, 9)
	Lighting.FogStart = 8
	Lighting.FogEnd = 70
end)
local bloom = Instance.new("BloomEffect")
bloom.Intensity, bloom.Size, bloom.Threshold, bloom.Parent = 0.55, 22, 1.25, Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Contrast, cc.Saturation, cc.Brightness, cc.Parent = 0.18, -0.05, -0.02, Lighting
local atmo = Instance.new("Atmosphere")
atmo.Density, atmo.Haze, atmo.Glare = 0.16, 0.9, 0.04
atmo.Color, atmo.Decay = Color3.fromRGB(60, 66, 78), Color3.fromRGB(24, 26, 32)
atmo.Parent = Lighting

--// realistic light needs three things Roblox does not give you by default:
--// soft shadows, environment bounce, and a lens that reacts to bright sources.
--// all of it is guarded because a published place can run an older engine build.
pcall(function()
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.55
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.65
end)
pcall(function()
	local dof = Lighting:FindFirstChild("EchoDOF") or Instance.new("DepthOfFieldEffect")
	dof.Name = "EchoDOF"
	dof.NearIntensity, dof.FarIntensity = 0.04, 0.22
	dof.FocusDistance, dof.InFocusRadius = 34, 22
	dof.Parent = Lighting
	local rays = Lighting:FindFirstChild("EchoRays") or Instance.new("SunRaysEffect")
	rays.Name = "EchoRays"
	rays.Intensity, rays.Spread = 0.09, 0.5
	rays.Parent = Lighting
end)

local function makePart(parent, name, size, pos, mat, col)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position = name, size, pos
	p.Anchored, p.Material, p.Color = true, mat, col
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

--// ===================================================================
--//  LOBBY  (100 x 100 at Y = 60 - the waiting room, rebuilt)
--//  One clear route: spawn -> ready pads -> the gate to the house.
--//  Everything else lives at the sides: shop, board, campfire, climb.
--// ===================================================================
local lobby = Instance.new("Folder")
lobby.Name, lobby.Parent = "Lobby", Workspace

local DARKWALL = Color3.fromRGB(30, 34, 42)
local FLOORCOL = Color3.fromRGB(44, 38, 34)
local trimCol = Color3.fromRGB(0, 160, 220)

makePart(lobby, "LobbyFloor", Vector3.new(100, 2, 100), Vector3.new(0, 60, 0), Enum.Material.WoodPlanks, FLOORCOL)
makePart(lobby, "LobbyTrimN", Vector3.new(96, 0.24, 1.4), Vector3.new(0, 61.06, -48), Enum.Material.Neon, trimCol)
makePart(lobby, "LobbyTrimS", Vector3.new(96, 0.24, 1.4), Vector3.new(0, 61.06, 48), Enum.Material.Neon, trimCol)
makePart(lobby, "LobbyTrimW", Vector3.new(1.4, 0.24, 96), Vector3.new(-48, 61.06, 0), Enum.Material.Neon, trimCol)
makePart(lobby, "LobbyTrimE", Vector3.new(1.4, 0.24, 96), Vector3.new(48, 61.06, 0), Enum.Material.Neon, trimCol)
--// ===== OPEN SKY =====
--// The lobby is a floating plaza, not a room: no walls, no ceiling, the night
--// sky behind it and the house visible across the dark. Four corner masts
--// carry the light now (the ceiling panels went with the ceiling), a low
--// parapet stops accidents and an invisible wall stops everything else.
local PARAPET = Color3.fromRGB(38, 42, 52)
makePart(lobby, "ParapetN", Vector3.new(100, 2.4, 1.2), Vector3.new(0, 62.4, -49.4), Enum.Material.Slate, PARAPET)
makePart(lobby, "ParapetS", Vector3.new(100, 2.4, 1.2), Vector3.new(0, 62.4, 49.4), Enum.Material.Slate, PARAPET)
makePart(lobby, "ParapetW", Vector3.new(1.2, 2.4, 100), Vector3.new(-49.4, 62.4, 0), Enum.Material.Slate, PARAPET)
makePart(lobby, "ParapetE", Vector3.new(1.2, 2.4, 100), Vector3.new(49.4, 62.4, 0), Enum.Material.Slate, PARAPET)
for _, spec in ipairs({
	{ "BarrierN", Vector3.new(102, 26, 1), Vector3.new(0, 74, -50.4) },
	{ "BarrierS", Vector3.new(102, 26, 1), Vector3.new(0, 74, 50.4) },
	{ "BarrierW", Vector3.new(1, 26, 102), Vector3.new(-50.4, 74, 0) },
	{ "BarrierE", Vector3.new(1, 26, 102), Vector3.new(50.4, 74, 0) },
}) do
	local wall = makePart(lobby, spec[1], spec[2], spec[3], Enum.Material.SmoothPlastic, PARAPET)
	wall.Transparency, wall.CanCollide, wall.CanQuery = 1, true, false
end

--// four masts, the lobby's only light now that there is no ceiling
for _, p in ipairs({ Vector3.new(-42, 0, -42), Vector3.new(42, 0, -42), Vector3.new(-42, 0, 42), Vector3.new(42, 0, 42) }) do
	local mast = makePart(lobby, "Mast", Vector3.new(1.6, 22, 1.6), p + Vector3.new(0, 72, 0), Enum.Material.Metal, Color3.fromRGB(28, 32, 40))
	mast.CanCollide = false
	local head = makePart(lobby, "LampHead", Vector3.new(2.6, 1.2, 2.6), p + Vector3.new(0, 83.4, 0), Enum.Material.Neon, Color3.fromRGB(255, 240, 214))
	head.Transparency, head.CanCollide = 0.2, false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 236, 206), 70, 1.5, head
end

--// two strands of bulbs across the plaza. static: they never flicker
for _, line in ipairs({ { -42, -42, 42, -42 }, { -42, 42, 42, 42 } }) do
	local ax, az, bx, bz = line[1], line[2], line[3], line[4]
	for i = 0, 14 do
		local k = i / 14
		local sag = math.sin(k * math.pi) * 3.2
		local bulb = makePart(lobby, "StrandBulb", Vector3.new(0.5, 0.5, 0.5),
			Vector3.new(ax + (bx - ax) * k, 84.4 - sag, az + (bz - az) * k),
			Enum.Material.Neon, Color3.fromRGB(255, 214, 150))
		bulb.Shape = Enum.PartType.Ball
		bulb.Transparency, bulb.CanCollide, bulb.CanQuery, bulb.CastShadow = 0.15, false, false, false
	end
end

--// a dark disc in the middle of the floor, so the spawn reads as a stage
local stage = Instance.new("Part")
stage.Name = "StageDisc"
stage.Shape = Enum.PartType.Cylinder
stage.Size = Vector3.new(0.3, 34, 34)
stage.CFrame = CFrame.new(0, 61.15, 20) * CFrame.Angles(0, 0, math.rad(90))
stage.Anchored, stage.CanCollide, stage.Material = true, false, Enum.Material.SmoothPlastic
stage.Color = Color3.fromRGB(18, 22, 30)
stage.Parent = lobby
for i = 1, 24 do
	local a = (i / 24) * math.pi * 2
	local tick = makePart(lobby, "StageTick", Vector3.new(1.4, 0.12, 0.5), Vector3.new(math.cos(a) * 17.2, 61.34, 20 + math.sin(a) * 17.2), Enum.Material.Neon, Color3.fromRGB(0, 190, 255))
	tick.CFrame = CFrame.new(tick.Position) * CFrame.Angles(0, -a, 0)
	tick.Transparency = 0.25
	tick.CanCollide = false
end

local spawnLoc = Instance.new("SpawnLocation")
spawnLoc.Name = "LobbySpawn"
spawnLoc.Size, spawnLoc.CFrame = Vector3.new(14, 1, 14), CFrame.new(0, 61.5, 26)
spawnLoc.Anchored, spawnLoc.Neutral, spawnLoc.Duration = true, true, 0
spawnLoc.Transparency, spawnLoc.CanCollide, spawnLoc.Parent = 1, false, lobby

--// ---------- THE GATE  (dead ahead of the spawn - the way in) ----------
local gate = Instance.new("Model")
gate.Name = "TheGate"
gate.Parent = lobby

makePart(gate, "GatePillarL", Vector3.new(3.4, 22, 3.4), Vector3.new(-12.5, 72, -46), Enum.Material.Slate, Color3.fromRGB(34, 38, 48))
makePart(gate, "GatePillarR", Vector3.new(3.4, 22, 3.4), Vector3.new(12.5, 72, -46), Enum.Material.Slate, Color3.fromRGB(34, 38, 48))
makePart(gate, "GateLintel", Vector3.new(31, 3.4, 3.4), Vector3.new(0, 81.5, -46), Enum.Material.Slate, Color3.fromRGB(34, 38, 48))
local gateVoid = makePart(gate, "GateVoid", Vector3.new(21, 18, 1), Vector3.new(0, 71.5, -47.4), Enum.Material.SmoothPlastic, Color3.fromRGB(6, 6, 9))
gateVoid.CanCollide = true
makePart(gate, "GateRimL", Vector3.new(0.4, 18, 0.4), Vector3.new(-10.4, 71.5, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
makePart(gate, "GateRimR", Vector3.new(0.4, 18, 0.4), Vector3.new(10.4, 71.5, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
makePart(gate, "GateRimT", Vector3.new(21, 0.4, 0.4), Vector3.new(0, 80.4, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
local gateGlow = makePart(gate, "GateGlow", Vector3.new(16, 0.5, 0.5), Vector3.new(0, 79.2, -44.6), Enum.Material.Neon, Color3.fromRGB(255, 60, 50))
gateGlow.Transparency = 0.35
local gateLight = Instance.new("PointLight")
gateLight.Color, gateLight.Range, gateLight.Brightness, gateLight.Parent = Color3.fromRGB(255, 60, 50), 34, 1.4, gateGlow

local gateSignPart = makePart(gate, "GateSign", Vector3.new(30, 6, 0.6), Vector3.new(0, 86.5, -46.6), Enum.Material.SmoothPlastic, Color3.fromRGB(14, 16, 20))
local gateFace = Instance.new("SurfaceGui")
gateFace.Face = Enum.NormalId.Back
gateFace.CanvasSize = Vector2.new(600, 120)
gateFace.LightInfluence = 0
gateFace.Parent = gateSignPart
local gateTitle = Instance.new("TextLabel")
gateTitle.Size = UDim2.new(1, 0, 0.62, 0)
gateTitle.BackgroundTransparency = 1
gateTitle.Font = Enum.Font.GothamBlack
gateTitle.TextScaled = true
gateTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
gateTitle.Text = "THE HOUSE"
gateTitle.Parent = gateFace
local gateSub = Instance.new("TextLabel")
gateSub.Position = UDim2.fromScale(0, 0.64)
gateSub.Size = UDim2.new(1, 0, 0.3, 0)
gateSub.BackgroundTransparency = 1
gateSub.Font = Enum.Font.GothamBold
gateSub.TextScaled = true
gateSub.TextColor3 = Color3.fromRGB(255, 96, 84)
gateSub.Text = "DOORS OPEN WHEN THE ROUND STARTS"
gateSub.Parent = gateFace

--// ---------- READY PADS  (stand here while you wait) ----------
local padModel = Instance.new("Model")
padModel.Name = "ReadyPads"
padModel.Parent = lobby
local pads = {}
for i = 1, 8 do
	local x = -28 + (i - 1) * 8
	local pad = makePart(padModel, "Pad" .. i, Vector3.new(6, 0.4, 6), Vector3.new(x, 61.2, -33), Enum.Material.Neon, Color3.fromRGB(0, 120, 170))
	pad.Transparency = 0.4
	pads[i] = pad
	pad.Touched:Connect(function(hit)
		local hum = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		pad.Color = Color3.fromRGB(255, 140, 30)
		pad.Transparency = 0.05
	end)
	pad.TouchEnded:Connect(function(hit)
		local hum = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		pad.Color = Color3.fromRGB(0, 120, 170)
		pad.Transparency = 0.4
	end)
end

--// ---------- CAMPFIRE  (where people sit and wait) ----------
local fire = Instance.new("Model")
fire.Name = "Campfire"
fire.Parent = lobby
for i = 1, 8 do
	local a = (i / 8) * math.pi * 2
	makePart(fire, "Stone", Vector3.new(1.8, 1.1, 1.8), Vector3.new(-28 + math.cos(a) * 4.4, 61.4, 26 + math.sin(a) * 4.4), Enum.Material.Cobblestone, Color3.fromRGB(52, 52, 58))
end
local fireCore = makePart(fire, "FireCore", Vector3.new(2.6, 1.4, 2.6), Vector3.new(-28, 61.9, 26), Enum.Material.Neon, Color3.fromRGB(255, 138, 40))
local fireLight = Instance.new("PointLight")
fireLight.Color, fireLight.Range, fireLight.Brightness, fireLight.Parent = Color3.fromRGB(255, 150, 60), 34, 2.2, fireCore
for i = 0, 3 do
	local a = (i / 4) * math.pi * 2 + 0.4
	local log = makePart(fire, "Seat", Vector3.new(6, 0.8, 1.6), Vector3.new(-28 + math.cos(a) * 7.6, 61.6, 26 + math.sin(a) * 7.6), Enum.Material.Wood, Color3.fromRGB(64, 44, 30))
	log.CFrame = CFrame.new(log.Position) * CFrame.Angles(0, -a, 0)
end
--// no fire flicker: the lobby is deliberately still. one fixed value.
fireLight.Brightness = 2.0

--// ---------- THE CLIMB  (something to do while you wait) ----------
local climb = Instance.new("Model")
climb.Name = "TheClimb"
climb.Parent = lobby
local steps = {
	Vector3.new(-34, 62.4, 32),
	Vector3.new(-40, 64.4, 24),
	Vector3.new(-44, 66.4, 14),
	Vector3.new(-40, 68.4, 4),
	Vector3.new(-34, 70.4, -6),
}
for i, pos in ipairs(steps) do
	local step = makePart(climb, "Step" .. i, Vector3.new(7, 0.6, 7), pos, Enum.Material.Metal, Color3.fromRGB(40, 46, 56))
	step.Material = Enum.Material.SmoothPlastic
	local rim = makePart(climb, "StepRim" .. i, Vector3.new(7.4, 0.2, 7.4), pos + Vector3.new(0, 0.3, 0), Enum.Material.Neon, Color3.fromRGB(0, 200, 255))
	rim.Transparency = 0.25
end
local topDeck = makePart(climb, "TopDeck", Vector3.new(14, 0.6, 14), Vector3.new(-28, 71.4, -16), Enum.Material.SmoothPlastic, Color3.fromRGB(30, 34, 44))
makePart(climb, "TopRim", Vector3.new(14.4, 0.2, 14.4), Vector3.new(-28, 71.75, -16), Enum.Material.Neon, Color3.fromRGB(255, 200, 60))
local trophy = makePart(climb, "Trophy", Vector3.new(2, 3, 2), Vector3.new(-28, 73.6, -16), Enum.Material.Neon, Color3.fromRGB(255, 214, 90))
local trophyLight = Instance.new("PointLight")
trophyLight.Color, trophyLight.Range, trophyLight.Brightness, trophyLight.Parent = Color3.fromRGB(255, 210, 120), 26, 1.6, trophy
local trophyBoard = Instance.new("BillboardGui")
trophyBoard.Adornee = trophy
trophyBoard.Size = UDim2.fromOffset(420, 90)
trophyBoard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
trophyBoard.MaxDistance = 90
trophyBoard.AlwaysOnTop = false
trophyBoard.Parent = trophy
local trophyText = Instance.new("TextLabel")
trophyText.Size = UDim2.fromScale(1, 1)
trophyText.BackgroundTransparency = 1
trophyText.Font = Enum.Font.GothamBlack
trophyText.TextScaled = true
trophyText.TextColor3 = Color3.fromRGB(255, 224, 140)
trophyText.TextStrokeTransparency = 0.4
trophyText.Text = "YOU CLIMBED IT BLINDFOLDED NEXT TIME"
trophyText.Parent = trophyBoard

--// ===================================================================
--//  THE KEEPER  (the NPC: talk to him, he opens the shop)
--//  Every hit lobby puts a person between the spawn and the counter. He is
--//  static on purpose - nothing in this lobby animates.
--// ===================================================================
local keeper = Instance.new("Model")
keeper.Name = "TheKeeper"
keeper.Parent = lobby

local KEEP_X, KEEP_Z = 19, -34
local CLOTH = Color3.fromRGB(34, 30, 44)
local SKIN = Color3.fromRGB(78, 82, 96)

makePart(keeper, "Robe", Vector3.new(5.6, 7, 3.2), Vector3.new(KEEP_X, 64.2, KEEP_Z), Enum.Material.Fabric, CLOTH)
makePart(keeper, "Skirt", Vector3.new(6.6, 1.4, 4), Vector3.new(KEEP_X, 61.4, KEEP_Z), Enum.Material.Fabric, CLOTH)
local keepChest = makePart(keeper, "Chest", Vector3.new(4.4, 3.4, 2.4), Vector3.new(KEEP_X, 68.2, KEEP_Z), Enum.Material.Fabric, CLOTH)
local keepHead = makePart(keeper, "Head", Vector3.new(2.3, 2.3, 2.3), Vector3.new(KEEP_X, 70.9, KEEP_Z), Enum.Material.SmoothPlastic, SKIN)
keepHead.Shape = Enum.PartType.Ball
local hood = makePart(keeper, "Hood", Vector3.new(3.1, 3.1, 2.6), Vector3.new(KEEP_X, 71.1, KEEP_Z - 0.5), Enum.Material.Fabric, CLOTH)
hood.Shape = Enum.PartType.Ball
for _, ex in ipairs({ -0.5, 0.5 }) do
	local eye = makePart(keeper, "KeeperEye", Vector3.new(0.34, 0.18, 0.12), Vector3.new(KEEP_X + ex, 71.0, KEEP_Z + 1.16), Enum.Material.Neon, Color3.fromRGB(150, 235, 255))
	eye.CanCollide = false
end
for _, ax in ipairs({ -2.9, 2.9 }) do
	local arm = makePart(keeper, "Arm", Vector3.new(1.1, 4.6, 1.1), Vector3.new(KEEP_X + ax, 66.6, KEEP_Z), Enum.Material.Fabric, CLOTH)
	arm.CFrame = CFrame.new(KEEP_X + ax, 66.6, KEEP_Z) * CFrame.Angles(0, 0, ax * -0.06)
end
local lantern = makePart(keeper, "Lantern", Vector3.new(1.2, 1.6, 1.2), Vector3.new(KEEP_X + 3.1, 63.4, KEEP_Z + 0.7), Enum.Material.Neon, Color3.fromRGB(255, 196, 120))
lantern.Transparency = 0.15
local lanternLight = Instance.new("PointLight")
lanternLight.Color, lanternLight.Range, lanternLight.Brightness = Color3.fromRGB(255, 186, 120), 30, 1.7
lanternLight.Parent = lantern

for _, p in ipairs(keeper:GetChildren()) do
	if p:IsA("BasePart") then
		p.Anchored, p.CanCollide = true, false
		p.CanTouch, p.CanQuery = false, false
	end
end

local keepTag = Instance.new("BillboardGui")
keepTag.Adornee = keepHead
keepTag.Size = UDim2.fromOffset(340, 96)
keepTag.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
keepTag.MaxDistance = 70
keepTag.AlwaysOnTop = false
keepTag.Parent = keepHead
local keepName = Instance.new("TextLabel")
keepName.Size = UDim2.new(1, 0, 0.6, 0)
keepName.BackgroundTransparency = 1
keepName.Font = Enum.Font.GothamBlack
keepName.TextScaled = true
keepName.TextColor3 = Color3.fromRGB(235, 248, 255)
keepName.TextStrokeTransparency = 0.4
keepName.Text = "THE KEEPER"
keepName.Parent = keepTag
local keepHint = Instance.new("TextLabel")
keepHint.Position = UDim2.fromScale(0, 0.62)
keepHint.Size = UDim2.new(1, 0, 0.34, 0)
keepHint.BackgroundTransparency = 1
keepHint.Font = Enum.Font.GothamBold
keepHint.TextScaled = true
keepHint.TextColor3 = Color3.fromRGB(0, 205, 255)
keepHint.Text = "E  ·  TALK / SHOP"
keepHint.Parent = keepTag

local KEEPER_LINES = {
	"The house drinks sound. Walk, do not run.",
	"Something in there hears every footstep. It has no eyes.",
	"Crouch and it walks past you. Sprint and it does not.",
	"The beacon is the only way out. Hold it and count to twenty five.",
	"That ping in your pocket? Nobody else can hear it. Use it.",
	"A clap buys you a wall bounce. It also buys you attention.",
	"Ghosts spend coins too. Watch who is not in the house.",
	"Upgrades last the whole session. Buy early, buy ugly.",
	"Nine upgrades. The good ones are the quiet ones.",
	"Nobody has ever climbed the trophy deck blindfolded. Prove me wrong.",
}

local keepPrompt = Instance.new("ProximityPrompt")
keepPrompt.ActionText = "TALK"
keepPrompt.ObjectText = "THE KEEPER"
keepPrompt.KeyboardKeyCode = Enum.KeyCode.E
keepPrompt.HoldDuration = 0
keepPrompt.MaxActivationDistance = 13
keepPrompt.RequiresLineOfSight = false
keepPrompt.Parent = keepChest
keepPrompt.Triggered:Connect(function(plr)
	local PopupEvent = ReplicatedStorage:FindFirstChild("PopupEvent")
	if PopupEvent then
		PopupEvent:FireClient(plr, KEEPER_LINES[math.random(1, #KEEPER_LINES)])
	end
	local ShopEvent = ReplicatedStorage:FindFirstChild("ShopEvent")
	if ShopEvent then
		ShopEvent:FireClient(plr, "__open")
	end
end)

--// ===================================================================
--//  THE SHOP KIOSK  (walk up, press E, the panel opens)
--// ===================================================================
for _, obj in ipairs(Workspace:GetChildren()) do
	if obj:IsA("Model") and string.find(string.lower(obj.Name), "shop") then
		obj:Destroy()
	end
end

local kiosk = Instance.new("Model")
kiosk.Name = "ShopKiosk"
kiosk.Parent = lobby

--// THE SHOP TERMINAL. Black steel, one cyan line, a glass case with the
--// upgrades floating in it. It reads in the dark because it is lit from under
--// the canopy - not because it is painted a bright colour.
local STEEL = Color3.fromRGB(18, 21, 27)
local STEEL_HI = Color3.fromRGB(36, 41, 51)
local HOLO = Color3.fromRGB(0, 205, 255)
local HOLO_WARM = Color3.fromRGB(255, 196, 140)

local counter = makePart(kiosk, "Counter", Vector3.new(26, 4.2, 9), Vector3.new(30, 63.1, -42.5), Enum.Material.Metal, STEEL)
makePart(kiosk, "CounterTop", Vector3.new(28, 0.6, 11), Vector3.new(30, 65.5, -42.5), Enum.Material.Metal, STEEL_HI)
local lip = makePart(kiosk, "CounterLip", Vector3.new(26, 0.18, 0.4), Vector3.new(30, 65.32, -36.9), Enum.Material.Neon, HOLO)
lip.Transparency = 0.1
local kick = makePart(kiosk, "CounterKick", Vector3.new(24, 0.12, 0.3), Vector3.new(30, 61.35, -37.1), Enum.Material.Neon, HOLO)
kick.Transparency = 0.4

--// the backboard keeps its name: the KioskFace SurfaceGui hangs off it
local backboard = makePart(kiosk, "Backboard", Vector3.new(28, 11, 0.8), Vector3.new(30, 72, -48.2), Enum.Material.Metal, STEEL)
local rimT = makePart(kiosk, "BoardRimT", Vector3.new(28, 0.22, 0.3), Vector3.new(30, 77.3, -47.4), Enum.Material.Neon, HOLO)
rimT.Transparency, rimT.CanCollide = 0.25, false
local rimB = makePart(kiosk, "BoardRimB", Vector3.new(28, 0.22, 0.3), Vector3.new(30, 66.7, -47.4), Enum.Material.Neon, HOLO)
rimB.Transparency, rimB.CanCollide = 0.55, false

--// the display case: glass, three shelves, nine floating holograms
local caseGlass = makePart(kiosk, "CaseGlass", Vector3.new(25, 9.6, 8), Vector3.new(30, 70.7, -45.2), Enum.Material.Glass, Color3.fromRGB(120, 190, 215))
caseGlass.Transparency = 0.88
caseGlass.CanCollide, caseGlass.CanQuery, caseGlass.CastShadow = false, false, false
makePart(kiosk, "CasePostL", Vector3.new(0.5, 9.6, 0.5), Vector3.new(17.8, 70.7, -41.4), Enum.Material.Metal, STEEL_HI)
makePart(kiosk, "CasePostR", Vector3.new(0.5, 9.6, 0.5), Vector3.new(42.2, 70.7, -41.4), Enum.Material.Metal, STEEL_HI)

local holoCubes = {}
local SHELF_Y = { 68.2, 71.1, 74.0 }
local HOLO_COLS = {
	Color3.fromRGB(0, 205, 255), Color3.fromRGB(70, 255, 150), Color3.fromRGB(255, 110, 200),
	Color3.fromRGB(170, 150, 255), Color3.fromRGB(255, 214, 80), Color3.fromRGB(120, 255, 210),
	Color3.fromRGB(255, 120, 120), Color3.fromRGB(90, 190, 255), Color3.fromRGB(255, 200, 60),
}
for row, y in ipairs(SHELF_Y) do
	local shelf = makePart(kiosk, "Shelf_" .. row, Vector3.new(23, 0.18, 6.6), Vector3.new(30, y - 1.0, -45.2), Enum.Material.Metal, STEEL_HI)
	shelf.CanCollide, shelf.CanQuery = false, false
	for col = 1, 3 do
		local hx = 30 + (col - 2) * 7.2
		local cube = Instance.new("Part")
		cube.Name = "Holo_" .. row .. "_" .. col
		cube.Size = Vector3.new(1.5, 1.5, 1.5)
		cube.Material = Enum.Material.Neon
		cube.Color = HOLO_COLS[(row - 1) * 3 + col]
		cube.Transparency = 0.15
		cube.Anchored, cube.CanCollide = true, false
		cube.CanTouch, cube.CanQuery, cube.CastShadow = false, false, false
		cube.CFrame = CFrame.new(hx, y, -45.2)
		cube.Parent = kiosk
		holoCubes[#holoCubes + 1] = { part = cube, base = Vector3.new(hx, y, -45.2), spd = 0.5 + row * 0.16 }
	end
end

--// canopy: one warm cone down onto the counter so the shop is a place, not a prop
local canopy = makePart(kiosk, "Canopy", Vector3.new(28, 0.5, 10), Vector3.new(30, 78.6, -43.5), Enum.Material.Metal, STEEL)
canopy.CanCollide = false
local canopyGlow = makePart(kiosk, "CanopyGlow", Vector3.new(24, 0.15, 7), Vector3.new(30, 78.3, -43.5), Enum.Material.Neon, HOLO_WARM)
canopyGlow.Transparency, canopyGlow.CanCollide = 0.35, false
local spot = Instance.new("SpotLight")
spot.Face, spot.Angle, spot.Range = Enum.NormalId.Bottom, 95, 32
spot.Brightness, spot.Color, spot.Shadows = 2.4, Color3.fromRGB(255, 206, 158), true
spot.Parent = canopyGlow

--// floor ring: a footprint you can read from the gate
local shopRing = Instance.new("Part")
shopRing.Name = "ShopRing"
shopRing.Shape = Enum.PartType.Cylinder
shopRing.Size = Vector3.new(0.4, 30, 30)
shopRing.CFrame = CFrame.new(30, 61.08, -41.5) * CFrame.Angles(0, 0, math.rad(90))
shopRing.Anchored, shopRing.CanCollide = true, false
shopRing.CanTouch, shopRing.CanQuery, shopRing.CastShadow = false, false, false
shopRing.Material, shopRing.Color = Enum.Material.Neon, HOLO
shopRing.Transparency = 0.82
shopRing.Parent = kiosk

local face = Instance.new("SurfaceGui")
face.Name = "KioskFace"
face.Face = Enum.NormalId.Back
face.CanvasSize = Vector2.new(560, 220)
face.LightInfluence = 0
face.Parent = backboard
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0.62, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(235, 250, 255)
title.Text = "SHOP"
title.Parent = face
local sub = Instance.new("TextLabel")
sub.Position = UDim2.fromScale(0, 0.64)
sub.Size = UDim2.new(1, 0, 0.3, 0)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.GothamBold
sub.TextScaled = true
sub.TextColor3 = HOLO
sub.Text = "PRESS  E"
sub.Parent = face

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "OPEN SHOP"
prompt.ObjectText = "ECHO SCULPTOR"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.HoldDuration = 0
prompt.MaxActivationDistance = 14
prompt.RequiresLineOfSight = false
prompt.Style = Enum.ProximityPromptStyle.Default
prompt.Parent = counter
prompt.Triggered:Connect(function(plr)
	local ShopEvent = ReplicatedStorage:FindFirstChild("ShopEvent")
	if ShopEvent then
		ShopEvent:FireClient(plr, "__open")
	end
end)

--// ---------- TOP ECHOES BOARD  (live coin leaderboard) ----------
local boardAnchor = makePart(lobby, "BoardAnchor", Vector3.new(1, 1, 1), Vector3.new(46, 74, 4), Enum.Material.SmoothPlastic, Color3.fromRGB(10, 12, 16))
boardAnchor.Transparency = 1
boardAnchor.CanCollide = false
boardAnchor.CanQuery = false

local boardGui = Instance.new("BillboardGui")
boardGui.Name = "TopEchoes"
boardGui.Adornee = boardAnchor
boardGui.Size = UDim2.fromOffset(430, 330)
boardGui.MaxDistance = 140
boardGui.AlwaysOnTop = false
boardGui.Parent = boardAnchor

local boardFrame = Instance.new("Frame")
boardFrame.Size = UDim2.fromScale(1, 1)
boardFrame.BackgroundColor3 = Color3.fromRGB(14, 17, 24)
boardFrame.BackgroundTransparency = 0.15
boardFrame.BorderSizePixel = 0
boardFrame.Parent = boardGui
local boardCorner = Instance.new("UICorner")
boardCorner.CornerRadius = UDim.new(0, 12)
boardCorner.Parent = boardFrame
local boardStroke = Instance.new("UIStroke")
boardStroke.Color = Color3.fromRGB(0, 190, 255)
boardStroke.Transparency = 0.4
boardStroke.Thickness = 2
boardStroke.Parent = boardFrame
local boardTitle = Instance.new("TextLabel")
boardTitle.Position = UDim2.fromOffset(0, 12)
boardTitle.Size = UDim2.new(1, 0, 0, 34)
boardTitle.BackgroundTransparency = 1
boardTitle.Font = Enum.Font.GothamBlack
boardTitle.TextSize = 26
boardTitle.TextColor3 = Color3.fromRGB(255, 214, 80)
boardTitle.Text = "TOP ECHOES"
boardTitle.Parent = boardFrame
local boardRows = {}
for i = 1, 7 do
	local row = Instance.new("TextLabel")
	row.Position = UDim2.fromOffset(24, 50 + (i - 1) * 34)
	row.Size = UDim2.new(1, -48, 0, 30)
	row.BackgroundTransparency = 1
	row.Font = Enum.Font.GothamBold
	row.TextSize = 19
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = (i == 1) and Color3.fromRGB(255, 226, 140) or Color3.fromRGB(200, 215, 235)
	row.Text = "---"
	row.Parent = boardFrame
	boardRows[i] = row
end

task.spawn(function()
	while true do
		local list = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			local ls = plr:FindFirstChild("leaderstats")
			local coins = ls and ls:FindFirstChild("Coins")
			if coins then
				table.insert(list, { name = plr.Name, coins = coins.Value })
			end
		end
		table.sort(list, function(a, b)
			return a.coins > b.coins
		end)
		for i = 1, 7 do
			local row = boardRows[i]
			if row and row.Parent then
				local entry = list[i]
				if entry then
					row.Text = i .. ".  " .. entry.name .. "    " .. tostring(entry.coins) .. " coins"
				else
					row.Text = i .. ".  ---"
				end
			end
		end
		task.wait(2)
	end
end)

--// ---------- loose crates (things to shove around) ----------
local crates = Instance.new("Model")
crates.Name = "Crates"
crates.Parent = lobby
for i = 1, 6 do
	local c = Instance.new("Part")
	c.Name = "Crate" .. i
	c.Size = Vector3.new(2.4, 2.4, 2.4)
	c.Position = Vector3.new(38 + (i % 2) * 2.6, 62.6 + math.floor((i - 1) / 2) * 2.5, 32 + ((i % 3) - 1) * 2.6)
	c.Material = Enum.Material.WoodPlanks
	c.Color = Color3.fromRGB(88, 62, 38)
	c.Anchored = false
	c.CanCollide = true
	c.Parent = crates
end

--// ---------- something nobody is supposed to find ----------
local alcove = makePart(lobby, "Alcove", Vector3.new(1, 9, 9), Vector3.new(-48.4, 66, -30), Enum.Material.SmoothPlastic, Color3.fromRGB(8, 8, 11))
alcove.CanCollide = false
local glyph = makePart(lobby, "Glyph", Vector3.new(0.4, 3.4, 0.4), Vector3.new(-47.4, 66, -30), Enum.Material.Neon, Color3.fromRGB(178, 120, 255))
glyph.CanCollide = false
local glyphGui = Instance.new("BillboardGui")
glyphGui.Adornee = glyph
glyphGui.Size = UDim2.fromOffset(300, 60)
glyphGui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
glyphGui.MaxDistance = 30
glyphGui.AlwaysOnTop = false
glyphGui.Parent = glyph
local glyphText = Instance.new("TextLabel")
glyphText.Size = UDim2.fromScale(1, 1)
glyphText.BackgroundTransparency = 1
glyphText.Font = Enum.Font.GothamBold
glyphText.TextScaled = true
glyphText.TextColor3 = Color3.fromRGB(198, 156, 255)
glyphText.TextStrokeTransparency = 0.5
glyphText.Text = "IT COUNTED YOUR STEPS TOO"
glyphText.Parent = glyphGui

--// ===================================================================
--//  ARENA  (200 x 360, pitch black, scalable)
--// ===================================================================
local arena = Instance.new("Model")
arena.Name = "HouseMap"
arena.Parent = Workspace

local floorPart = makePart(arena, "HouseFloor", Vector3.new(200, 2, 360), Vector3.new(0, 0, -160), Enum.Material.WoodPlanks, Color3.fromRGB(70, 50, 35))
makePart(arena, "HouseCeiling", Vector3.new(200, 2, 360), Vector3.new(0, 26, -160), Enum.Material.SmoothPlastic, Color3.fromRGB(25, 28, 36))
makePart(arena, "WallBack", Vector3.new(200, 26, 2), Vector3.new(0, 13, 20), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 38, 48))
makePart(arena, "WallFront", Vector3.new(200, 26, 2), Vector3.new(0, 13, -340), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 38, 48))
makePart(arena, "WallLeft", Vector3.new(2, 26, 360), Vector3.new(-100, 13, -160), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 38, 48))
makePart(arena, "WallRight", Vector3.new(2, 26, 360), Vector3.new(100, 13, -160), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 38, 48))

for i, pos in ipairs({ Vector3.new(-88, 6, -10), Vector3.new(88, 6, -45), Vector3.new(-88, 6, -110), Vector3.new(88, 6, -160), Vector3.new(-88, 6, -225), Vector3.new(88, 6, -270) }) do
	local c = Color3.fromRGB(22, 20, 28)
	makePart(arena, "HideBack_" .. i, Vector3.new(10, 10, 1.5), pos + Vector3.new(0, 0, -4.5), Enum.Material.WoodPlanks, c)
	makePart(arena, "HideLeft_" .. i, Vector3.new(1.5, 10, 10), pos + Vector3.new(-4.5, 0, 0), Enum.Material.WoodPlanks, c)
	makePart(arena, "HideRight_" .. i, Vector3.new(1.5, 10, 10), pos + Vector3.new(4.5, 0, 0), Enum.Material.WoodPlanks, c)
	makePart(arena, "HideTop_" .. i, Vector3.new(10, 1.5, 10), pos + Vector3.new(0, 4.5, 0), Enum.Material.WoodPlanks, c)
end

--// ---------- arena dressing: cover, broken sight lines, emergency light ----------
local coverMat = Enum.Material.Slate
local coverCol = Color3.fromRGB(24, 22, 30)

for i, pos in ipairs({
	Vector3.new(-46, 9, -34), Vector3.new(46, 9, -34),
	Vector3.new(-46, 9, -96), Vector3.new(46, 9, -96),
	Vector3.new(-46, 9, -158), Vector3.new(46, 9, -158),
	Vector3.new(-46, 9, -220), Vector3.new(46, 9, -220),
	Vector3.new(0, 9, -64), Vector3.new(0, 9, -128),
	Vector3.new(0, 9, -192), Vector3.new(0, 9, -256),
}) do
	makePart(arena, "HidePillar_" .. i, Vector3.new(5, 18, 5), pos, coverMat, coverCol)
end

for i, pos in ipairs({
	Vector3.new(-70, 1.7, -46), Vector3.new(-66, 1.7, -50), Vector3.new(-73, 1.7, -52),
	Vector3.new(70, 1.7, -84), Vector3.new(66, 1.7, -88), Vector3.new(74, 1.7, -90),
	Vector3.new(-70, 1.7, -170), Vector3.new(-66, 1.7, -174), Vector3.new(-74, 1.7, -176),
	Vector3.new(70, 1.7, -244), Vector3.new(66, 1.7, -248), Vector3.new(74, 1.7, -250),
	Vector3.new(-22, 1.7, -300), Vector3.new(24, 1.7, -302),
}) do
	makePart(arena, "HideCrate_" .. i, Vector3.new(3.4, 3.4, 3.4), pos, Enum.Material.WoodPlanks, Color3.fromRGB(36, 28, 22))
end

for i, z in ipairs({ -72, -152, -232 }) do
	makePart(arena, "HideWall_" .. i .. "A", Vector3.new(64, 24, 3), Vector3.new(-64, 12, z), coverMat, Color3.fromRGB(30, 28, 36))
	makePart(arena, "HideWall_" .. i .. "B", Vector3.new(64, 24, 3), Vector3.new(64, 12, z), coverMat, Color3.fromRGB(30, 28, 36))

	--// the house is split in three by those walls, and each split has one gap.
	--// A bar of iron sits in the gap and a player can slam it shut: it stops
	--// what is chasing you, and it stops whoever is behind you just the same.
	makePart(arena, "HideGateStubA_" .. i, Vector3.new(23, 24, 3), Vector3.new(-20.5, 12, z), coverMat, Color3.fromRGB(30, 28, 36))
	makePart(arena, "HideGateStubB_" .. i, Vector3.new(23, 24, 3), Vector3.new(20.5, 12, z), coverMat, Color3.fromRGB(30, 28, 36))
	makePart(arena, "HideGatePostL_" .. i, Vector3.new(2.5, 25, 5), Vector3.new(-9.6, 12.5, z), Enum.Material.Metal, Color3.fromRGB(46, 46, 52))
	makePart(arena, "HideGatePostR_" .. i, Vector3.new(2.5, 25, 5), Vector3.new(9.6, 12.5, z), Enum.Material.Metal, Color3.fromRGB(46, 46, 52))
	makePart(arena, "HideGateLintel_" .. i, Vector3.new(21, 2.5, 5), Vector3.new(0, 24.4, z), Enum.Material.Metal, Color3.fromRGB(46, 46, 52))
	local gate = makePart(arena, "Gate_" .. i, Vector3.new(17.6, 22, 0.9), Vector3.new(0, 11.2, z), Enum.Material.Metal, Color3.fromRGB(40, 40, 46))
	gate.CanCollide = true
	--// EchoManager reads this: scaling the house moves every part, and a door
	--// that remembers where it started still lands in the gap after a TINY round
	gate:SetAttribute("HomeY", 11.2)
	--// a red bulb over every door, so the gap is findable in the dark
	local bulb = makePart(arena, "HideGateLamp_" .. i, Vector3.new(1.6, 0.6, 0.6), Vector3.new(0, 24.4, z - 2.8), Enum.Material.Neon, Color3.fromRGB(255, 70, 50))
	bulb.Transparency = 0.1
end

for i, z in ipairs({ -30, -80, -130, -180, -230, -280 }) do
	local strip = makePart(arena, "Emergency_" .. i, Vector3.new(22, 0.3, 1.1), Vector3.new(0, 24.6, z), Enum.Material.Neon, Color3.fromRGB(120, 22, 18))
	strip.Transparency = 0.25
	local el = Instance.new("PointLight")
	--// pools of red on the ceiling every 50 studs: enough to read a corridor,
	--// not enough to read a face
	el.Color, el.Range, el.Brightness, el.Shadows = Color3.fromRGB(255, 74, 54), 46, 1.1, false
	el.Parent = strip
end

arena.WorldPivot = CFrame.new(0, 0, -160)

--// ===================================================================
--//  THE WATCHER  (blind PvE hunter that follows sound)
--// ===================================================================
local watcher = Instance.new("Model")
watcher.Name = "TheWatcher"

--// 11 studs of thin black wood with the house hanging off it. Core parts keep
--// their names - EchoManager animates Torso / Head / Arms / Legs and pins
--// anything named Decor_* to the torso every single frame.
local SLATE = Color3.fromRGB(5, 5, 8)
local BONE = Color3.fromRGB(26, 24, 30)
local COAT = Color3.fromRGB(9, 9, 12)

local wTorso = makePart(watcher, "Torso", Vector3.new(4.5, 8, 2.4), Vector3.new(0, 6, 0), Enum.Material.Slate, SLATE)
local wHead = makePart(watcher, "Head", Vector3.new(3, 3, 3), Vector3.new(0, 11.5, 0), Enum.Material.Slate, SLATE)
local eyeL = makePart(watcher, "EyeLeft", Vector3.new(0.8, 0.5, 0.2), Vector3.new(-0.75, 11.8, 1.6), Enum.Material.Neon, Color3.fromRGB(255, 40, 40))
local eyeR = makePart(watcher, "EyeRight", Vector3.new(0.8, 0.5, 0.2), Vector3.new(0.75, 11.8, 1.6), Enum.Material.Neon, Color3.fromRGB(255, 40, 40))
local armL = makePart(watcher, "ArmLeft", Vector3.new(1.4, 7, 1.4), Vector3.new(-3, 5.1, 0), Enum.Material.Slate, SLATE)
local armR = makePart(watcher, "ArmRight", Vector3.new(1.4, 7, 1.4), Vector3.new(3, 5.1, 0), Enum.Material.Slate, SLATE)

--// hands and horns move with the arm / head they belong to (EchoManager poses them)
makePart(watcher, "HandLeft", Vector3.new(1.6, 2.4, 1.5), Vector3.new(-3, 0.4, 0), Enum.Material.Slate, SLATE)
makePart(watcher, "HandRight", Vector3.new(1.6, 2.4, 1.5), Vector3.new(3, 0.4, 0), Enum.Material.Slate, SLATE)
for _, sx in ipairs({ -1, 1 }) do
	local horn = makePart(watcher, (sx < 0) and "HornLeft" or "HornRight", Vector3.new(0.55, 2.8, 0.55), Vector3.new(sx * 1.15, 13.2, 0.3), Enum.Material.Slate, BONE)
	horn.CFrame = CFrame.new(sx * 1.15, 13.2, 0.3) * CFrame.Angles(0, 0, sx * -0.42)
end

--// the shell: collar, shoulder plates, ribs, spine and a coat that hangs off it
makePart(watcher, "Decor_Collar", Vector3.new(6.3, 1.2, 3.1), Vector3.new(0, 9.7, 0), Enum.Material.Slate, BONE)
makePart(watcher, "Decor_ShoulderL", Vector3.new(2.0, 1.8, 2.0), Vector3.new(-3.0, 9.3, 0), Enum.Material.Slate, BONE)
makePart(watcher, "Decor_ShoulderR", Vector3.new(2.0, 1.8, 2.0), Vector3.new(3.0, 9.3, 0), Enum.Material.Slate, BONE)
local RIBS = { 5.2, 4.4, 3.5, 2.5 }
for i, rw in ipairs(RIBS) do
	local rib = makePart(watcher, "Decor_Rib" .. i, Vector3.new(rw, 0.36, 0.42), Vector3.new(0, 8.2 - (i - 1) * 1.15, -1.5), Enum.Material.Slate, BONE)
	rib.Transparency = 0.12
end
makePart(watcher, "Decor_Spine", Vector3.new(0.55, 6.4, 0.5), Vector3.new(0, 5.6, 1.35), Enum.Material.Slate, BONE)
local cape = makePart(watcher, "Decor_Cape", Vector3.new(5.4, 3.0, 0.28), Vector3.new(0, 4.0, 1.55), Enum.Material.Fabric, COAT)
cape.Transparency = 0.05
for i = 1, 3 do
	local flap = makePart(watcher, "Decor_Coat" .. i, Vector3.new(1.55, 3.2 + (i % 2) * 0.5, 0.22), Vector3.new((i - 2) * 1.75, 1.6, 1.55), Enum.Material.Fabric, COAT)
	flap.Transparency = 0.05
end

for _, p in ipairs(watcher:GetChildren()) do
	if p:IsA("BasePart") then
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	end
end
watcher.PrimaryPart = wTorso
local wLight = Instance.new("PointLight")
wLight.Color, wLight.Range, wLight.Brightness, wLight.Shadows = Color3.fromRGB(255, 40, 40), 16, 0.9, false
wLight.Parent = wTorso
local wEyeLight = Instance.new("PointLight")
wEyeLight.Color, wEyeLight.Range, wEyeLight.Brightness = Color3.fromRGB(255, 60, 45), 9, 0.55
wEyeLight.Parent = wHead
watcher.Parent = Workspace


--// ===================================================================
--//  ATMOSPHERE  (motion and light the rooms need - no gameplay change)
--// ===================================================================
--// dead bulbs left on down the corridors. the only warm light in the house,
--// and the only thing that tells you how deep in you are.
local bulbs = {}
for i, z in ipairs({ -40, -88, -136, -184, -232, -280 }) do
	local x = (i % 2 == 0) and 30 or -30
	local cord = makePart(arena, "BulbCord_" .. i, Vector3.new(0.12, 3.4, 0.12), Vector3.new(x, 24.3, z), Enum.Material.SmoothPlastic, Color3.fromRGB(28, 28, 34))
	cord.CanCollide, cord.CanQuery = false, false
	local bulb = makePart(arena, "Bulb_" .. i, Vector3.new(1.5, 1.5, 1.5), Vector3.new(x, 22.45, z), Enum.Material.Neon, Color3.fromRGB(255, 214, 158))
	bulb.Shape = Enum.PartType.Ball
	bulb.Transparency = 0.12
	bulb.CanQuery, bulb.CastShadow = false, false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 176, 120), 22, 0.34, false
	light.Parent = bulb
	bulbs[#bulbs + 1] = { part = bulb, light = light, seed = i * 1.7 }
end

--// scattered floor junk: sells the scale of the room from down at eye level
for i = 1, 26 do
	local x = math.random(-92, 92)
	local z = math.random(-336, 12)
	local bit = makePart(arena, "Debris_" .. i, Vector3.new(math.random(6, 15) / 10, 0.08, math.random(6, 17) / 10), Vector3.new(x, 1.06, z), Enum.Material.WoodPlanks, Color3.fromRGB(48, 37, 28))
	bit.CanCollide, bit.CanQuery, bit.CanTouch = false, false, false
	bit.Transparency = 0.1
	bit.CFrame = CFrame.new(x, 1.06, z) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
end

--// a dashed line from the spawn to the gate: nobody should have to be told where to go
for i = 1, 10 do
	local dash = makePart(lobby, "RouteDash_" .. i, Vector3.new(2.4, 0.1, 3.2), Vector3.new(0, 61.08, 28 - (i - 1) * 7.5), Enum.Material.Neon, Color3.fromRGB(0, 200, 255))
	dash.Transparency = 0.5
	dash.CanCollide, dash.CanQuery = false, false
end

--// ===== NO LOBBY ANIMATION =====
--// Every light in the building is now a fixed value. This used to run a 14 Hz
--// loop over every corridor bulb, every ceiling panel, the gate and the shop
--// holograms, for no gameplay reason at all - and the lobby was the one place
--// it made the game feel cheap. Nothing in here moves any more.
for _, b in ipairs(bulbs) do
	b.light.Brightness = 0.34
	b.part.Transparency = 0.12
end
gateGlow.Transparency = 0.3
for _, h in ipairs(holoCubes) do
	h.part.CFrame = CFrame.new(h.base)
end

print("[EchoWorld] lobby, arena and watcher built.")
