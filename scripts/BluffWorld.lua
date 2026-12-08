--// ===================================================================
--//  BLUFF  |  ServerScriptService/BluffWorld
--//  Builds the studio: a bright game-show set with three tables you can
--//  sit at, a lit board, a marquee sign and an audience bank.  Parts
--//  only, no uploaded assets, so the whole game ships as text.
--//
--//  Every number a question asks about is written onto the stage as an
--//  attribute at the bottom of this file, and the manager reads it from
--//  there - so an answer can never drift away from the thing it counts.
--// ===================================================================
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local old = Workspace:FindFirstChild("BluffStage")
if old then old:Destroy() end

local stage = Instance.new("Model")
stage.Name = "BluffStage"
stage.Parent = Workspace

local function part(name, size, pos, colour, parent, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or stage
	return p
end

local function text(part_, value, colour, size, bg, align)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Parent = part_
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = bg and 0.15 or 1
	label.BackgroundColor3 = bg or Color3.fromRGB(0, 0, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = not size
	label.TextSize = size or 48
	label.TextColor3 = colour
	label.TextWrapped = true
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.Text = value
	label.Parent = gui
	return gui
end

--// ---------- palette: bright studio, not a dungeon ----------
local BLUE = Color3.fromRGB(34, 62, 190)
local DEEP = Color3.fromRGB(18, 24, 74)
local GOLD = Color3.fromRGB(255, 200, 60)
local CREAM = Color3.fromRGB(244, 240, 228)
local RED = Color3.fromRGB(214, 52, 60)
local CYAN = Color3.fromRGB(96, 226, 255)
local SILVER = Color3.fromRGB(120, 128, 148)

local FLOOR_Y = 100
local TABLE_COUNT = 3
local THEMES = { "THE ROOM", "THE RULES", "MIXED" }

--// ---------- the floor ----------
part("Floor", Vector3.new(160, 2, 130), Vector3.new(0, FLOOR_Y - 1, 0), DEEP)
part("Carpet", Vector3.new(26, 0.2, 74), Vector3.new(0, FLOOR_Y + 0.1, 6), RED)
part("FrontLip", Vector3.new(160, 1.2, 2), Vector3.new(0, FLOOR_Y - 0.4, 65), GOLD)

--// ---------- the back wall: 8 x 2 light panels ----------
local PANEL_COLS, PANEL_ROWS = 8, 2
part("Wall", Vector3.new(160, 40, 2), Vector3.new(0, FLOOR_Y + 20, -44), DEEP)
for row = 1, PANEL_ROWS do
	for col = 1, PANEL_COLS do
		local x = -56 + (col - 1) * 16
		local y = FLOOR_Y + 9 + (row - 1) * 13
		local colour = ((col + row) % 2 == 0) and GOLD or CYAN
		local p = part("Panel", Vector3.new(13, 10, 0.8), Vector3.new(x, y, -43), colour)
		p.Material = Enum.Material.Neon
		p.Transparency = 0.15
	end
end

--// ---------- the marquee sign ----------
local sign = part("Sign", Vector3.new(62, 14, 1.4), Vector3.new(0, FLOOR_Y + 36, -42), CREAM)
text(sign, "BLUFF", RED, 96)

local BULBS = 24
for i = 1, BULBS do
	local side = (i % 2 == 0) and 1 or -1
	local k = math.floor((i - 1) / 2)
	local x = -28 + k * (56 / 11)
	local y = FLOOR_Y + 36 + side * 8.6
	local b = part("Bulb", Vector3.new(1.6, 1.6, 1.6), Vector3.new(x, y, -41), GOLD)
	b.Material = Enum.Material.Neon
	b.Shape = Enum.PartType.Ball
end

--// ---------- the board: lit like a lead actor ----------
local board = part("Board", Vector3.new(74, 30, 1), Vector3.new(0, FLOOR_Y + 62, -43), Color3.fromRGB(8, 10, 26))
board.Material = Enum.Material.SmoothPlastic
text(board, "THE LIE DUEL", GOLD, 74)
local boardSub = Instance.new("TextLabel")
boardSub.Size = UDim2.fromScale(1, 0.3)
boardSub.Position = UDim2.fromScale(0, 0.66)
boardSub.BackgroundTransparency = 1
boardSub.Font = Enum.Font.GothamBold
boardSub.TextSize = 30
boardSub.TextColor3 = CREAM
boardSub.Text = "SIT DOWN  ·  ONE OF YOU IS LYING"
boardSub.Parent = board:FindFirstChild("Face")

local boardRanks = Instance.new("TextLabel")
boardRanks.Name = "Ranks"
boardRanks.Size = UDim2.fromScale(1, 0.34)
boardRanks.Position = UDim2.fromScale(0, 0.36)
boardRanks.BackgroundTransparency = 1
boardRanks.Font = Enum.Font.Code
boardRanks.TextSize = 24
boardRanks.TextColor3 = CYAN
boardRanks.Text = "TOP PLAYERS\n—"
boardRanks.Parent = board:FindFirstChild("Face")

--// ---------- four pillars holding the rig ----------
local TRUSS = 0
for _, x in ipairs({ -66, 66 }) do
	for _, z in ipairs({ -38, 18 }) do
		part("Truss", Vector3.new(2.2, 46, 2.2), Vector3.new(x, FLOOR_Y + 23, z), SILVER)
		TRUSS = TRUSS + 1
	end
end

--// ---------- eight floor cans along the front edge ----------
local FLOOR_LIGHTS = 0
for i = 1, 8 do
	local x = -56 + (i - 1) * 16
	local can = part("Can", Vector3.new(2.6, 2.6, 2.6), Vector3.new(x, FLOOR_Y + 1.6, 58), SILVER)
	local light = Instance.new("PointLight")
	light.Color = (i % 2 == 0) and CYAN or GOLD
	light.Range = 26
	light.Brightness = 1.6
	light.Parent = can
	FLOOR_LIGHTS = FLOOR_LIGHTS + 1
end

--// ---------- three tables ----------
--// A duel happens across one table: seat A on one side, seat B opposite.
local tableWidth = 20
local seatsAtTables = 0
local tableX = { -44, 0, 44 }

for i = 1, TABLE_COUNT do
	local x = tableX[i]
	local model = Instance.new("Model")
	model.Name = "Table" .. i
	model:SetAttribute("Theme", THEMES[i])
	model.Parent = stage

	local top = part("Top", Vector3.new(tableWidth, 1, 11), Vector3.new(x, FLOOR_Y + 4.4, -2), CREAM, model)
	top.Material = Enum.Material.SmoothPlastic
	part("Rim", Vector3.new(tableWidth + 1.4, 0.5, 12.4), Vector3.new(x, FLOOR_Y + 3.85, -2), GOLD, model)
	part("Leg", Vector3.new(4, 4, 4), Vector3.new(x, FLOOR_Y + 2, -2), DEEP, model)

	local placard = part("Placard", Vector3.new(15, 5, 0.6), Vector3.new(x, FLOOR_Y + 11, -2), DEEP, model)
	text(placard, THEMES[i], GOLD, 44)

	--// the two seats, opposite each other across the table
	local seatA = part("SeatA", Vector3.new(3.4, 1, 3.4), Vector3.new(x, FLOOR_Y + 1, -10), BLUE, model)
	local seatB = part("SeatB", Vector3.new(3.4, 1, 3.4), Vector3.new(x, FLOOR_Y + 1, 6), RED, model)
	seatsAtTables = seatsAtTables + 2

	--// a lamp over each table, and a floor ring so the table reads as a pitch
	for _, seat in ipairs({ seatA, seatB }) do
		local ring = part("Ring", Vector3.new(7, 0.2, 7), seat.Position + Vector3.new(0, 0.15, 0), GOLD, model)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.4

		--// walk up and press E (or tap the button on a phone) to take the chair
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Sit"
		prompt.ActionText = "SIT"
		prompt.ObjectText = THEMES[i]
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt.Parent = seat
	end

	--// the tag over the table, so you can read the whole lobby from the door
	local tag = Instance.new("BillboardGui")
	tag.Name = "Status"
	tag.Size = UDim2.fromOffset(300, 64)
	tag.StudsOffset = Vector3.new(0, 7, 0)
	tag.AlwaysOnTop = true
	tag.Adornee = top
	tag.Parent = top
	local tagLabel = Instance.new("TextLabel")
	tagLabel.Name = "Label"
	tagLabel.Size = UDim2.fromScale(1, 1)
	tagLabel.BackgroundTransparency = 0.25
	tagLabel.BackgroundColor3 = DEEP
	tagLabel.Font = Enum.Font.GothamBlack
	tagLabel.TextSize = 26
	tagLabel.TextColor3 = GOLD
	tagLabel.Text = THEMES[i] .. "  ·  OPEN"
	tagLabel.Parent = tag

	local lamp = part("Lamp", Vector3.new(3, 1.4, 3), Vector3.new(x, FLOOR_Y + 20, -2), CREAM, model)
	lamp.Material = Enum.Material.Neon
	local glow = Instance.new("PointLight")
	glow.Range = 34
	glow.Brightness = 2.2
	glow.Color = Color3.fromRGB(255, 246, 226)
	glow.Parent = lamp
end

local STAGE_LIGHTS = TABLE_COUNT

--// ---------- the audience bank, three tiers ----------
local BENCH_ROWS, BENCH_SEATS = 3, 6
for row = 1, BENCH_ROWS do
	local y = FLOOR_Y + row * 2.6
	local z = 22 + (row - 1) * 7
	part("Bench", Vector3.new(66, 1, 4), Vector3.new(0, y, z), Color3.fromRGB(46, 40, 70))
	part("BenchBack", Vector3.new(66, 3, 0.8), Vector3.new(0, y + 1.6, z + 2), Color3.fromRGB(30, 26, 48))
end

--// ---------- where new players land ----------
local spawn = Instance.new("SpawnLocation")
spawn.Name = "StudioDoor"
spawn.Size = Vector3.new(16, 1, 8)
spawn.Position = Vector3.new(0, FLOOR_Y + 0.6, 52)
spawn.Anchored = true
spawn.Neutral = true
spawn.Color = GOLD
spawn.Material = Enum.Material.Neon
spawn.Parent = stage

local doorSign = part("DoorSign", Vector3.new(30, 7, 0.6), Vector3.new(0, FLOOR_Y + 12, 56), DEEP)
text(doorSign, "SIT AT A TABLE", GOLD, 40)

--// ---------- light: a television studio, so a bright one ----------
Lighting.Ambient = Color3.fromRGB(96, 96, 112)
Lighting.OutdoorAmbient = Color3.fromRGB(112, 116, 136)
Lighting.Brightness = 3
Lighting.ClockTime = 14
Lighting.GlobalShadows = true
Lighting.FogEnd = 100000
if Lighting:FindFirstChild("BluffAtmosphere") then
	Lighting.BluffAtmosphere:Destroy()
end

--// ---------- the facts the questions ask about ----------
--// counted after the build so nothing here can be a stale hand-written number
local parts = 0
local function count(node)
	for _, c in ipairs(node:GetChildren()) do
		if c:IsA("BasePart") then parts = parts + 1 end
		count(c)
	end
end
count(stage)

stage:SetAttribute("Tables", TABLE_COUNT)
stage:SetAttribute("SeatsAtTables", seatsAtTables)
stage:SetAttribute("Panels", PANEL_COLS * PANEL_ROWS)
stage:SetAttribute("Bulbs", BULBS)
stage:SetAttribute("StageLights", STAGE_LIGHTS)
stage:SetAttribute("FloorLights", FLOOR_LIGHTS)
stage:SetAttribute("BenchRows", BENCH_ROWS)
stage:SetAttribute("BenchSeats", BENCH_ROWS * BENCH_SEATS)
stage:SetAttribute("SignLetters", 5)
stage:SetAttribute("Truss", TRUSS)
stage:SetAttribute("TableWidth", tableWidth)
stage:SetAttribute("CarpetLength", 74)
stage:SetAttribute("PartsTotal", parts)

print("[BluffWorld] studio up: " .. TABLE_COUNT .. " tables, " .. seatsAtTables .. " seats, " .. parts .. " parts")
