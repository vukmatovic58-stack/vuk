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
makePart(lobby, "LobbyCeil", Vector3.new(100, 2, 100), Vector3.new(0, 90, 0), Enum.Material.SmoothPlastic, Color3.fromRGB(20, 22, 28))
makePart(lobby, "LobbyWallA", Vector3.new(100, 30, 2), Vector3.new(0, 75, 50), Enum.Material.SmoothPlastic, DARKWALL)
makePart(lobby, "LobbyWallB", Vector3.new(100, 30, 2), Vector3.new(0, 75, -50), Enum.Material.SmoothPlastic, DARKWALL)
makePart(lobby, "LobbyWallC", Vector3.new(2, 30, 100), Vector3.new(-50, 75, 0), Enum.Material.SmoothPlastic, DARKWALL)
makePart(lobby, "LobbyWallD", Vector3.new(2, 30, 100), Vector3.new(50, 75, 0), Enum.Material.SmoothPlastic, DARKWALL)
for _, p in ipairs({ Vector3.new(-42, 75, -42), Vector3.new(42, 75, -42), Vector3.new(-42, 75, 42), Vector3.new(42, 75, 42) }) do
	makePart(lobby, "Pillar", Vector3.new(4, 28, 4), p, Enum.Material.SmoothPlastic, Color3.fromRGB(54, 62, 78))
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
local stageRing = Instance.new("Part")
stageRing.Name = "StageRing"
stageRing.Shape = Enum.PartType.Cylinder
stageRing.Size = Vector3.new(0.34, 35, 35)
stageRing.CFrame = CFrame.new(0, 61.14, 20) * CFrame.Angles(0, 0, math.rad(90))
stageRing.Anchored, stageRing.CanCollide, stageRing.Material = true, false, Enum.Material.Neon
stageRing.Color = Color3.fromRGB(0, 190, 255)
stageRing.Transparency = 0.35
stageRing.Parent = lobby

for _, pos in ipairs({ Vector3.new(-30, 89.4, -30), Vector3.new(30, 89.4, -30), Vector3.new(-30, 89.4, 30), Vector3.new(30, 89.4, 30) }) do
	local panel = makePart(lobby, "CeilLight", Vector3.new(14, 0.4, 14), pos, Enum.Material.Neon, Color3.fromRGB(255, 246, 226))
	panel.Transparency = 0.55
	local cl = Instance.new("PointLight")
	cl.Color, cl.Range, cl.Brightness, cl.Parent = Color3.fromRGB(255, 240, 214), 62, 1.15, panel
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
makePart(gate, "GateLintel", Vector3.new(31, 3.4, 3.4), Vector3.new(0, 82, -46), Enum.Material.Slate, Color3.fromRGB(34, 38, 48))
local gateVoid = makePart(gate, "GateVoid", Vector3.new(21, 18, 1), Vector3.new(0, 71.5, -47.4), Enum.Material.SmoothPlastic, Color3.fromRGB(6, 6, 9))
gateVoid.CanCollide = true
makePart(gate, "GateRimL", Vector3.new(0.4, 18, 0.4), Vector3.new(-10.4, 71.5, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
makePart(gate, "GateRimR", Vector3.new(0.4, 18, 0.4), Vector3.new(10.4, 71.5, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
makePart(gate, "GateRimT", Vector3.new(21, 0.4, 0.4), Vector3.new(0, 80.4, -46.2), Enum.Material.Neon, Color3.fromRGB(255, 46, 40))
local gateGlow = makePart(gate, "GateGlow", Vector3.new(16, 0.5, 0.5), Vector3.new(0, 79.2, -44.6), Enum.Material.Neon, Color3.fromRGB(255, 60, 50))
gateGlow.Transparency = 0.35
local gateLight = Instance.new("PointLight")
gateLight.Color, gateLight.Range, gateLight.Brightness, gateLight.Parent = Color3.fromRGB(255, 60, 50), 34, 1.4, gateGlow

local gateSignPart = makePart(gate, "GateSign", Vector3.new(30, 6, 0.6), Vector3.new(0, 87, -46.6), Enum.Material.SmoothPlastic, Color3.fromRGB(14, 16, 20))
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
	local pad = makePart(padModel, "Pad" .. i, Vector3.new(6, 0.4, 6), Vector3.new(x, 61.2, -36), Enum.Material.Neon, Color3.fromRGB(0, 120, 170))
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
task.spawn(function()
	while true do
		local b = 1.7 + math.random() * 1.1
		if fireLight.Parent then
			fireLight.Brightness = b
			fireCore.Size = Vector3.new(2.4 + math.random() * 0.5, 1.2 + math.random() * 0.5, 2.4 + math.random() * 0.5)
		end
		task.wait(0.12)
	end
end)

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
