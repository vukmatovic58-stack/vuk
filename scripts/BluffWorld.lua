--// ===================================================================
--//  BLUFF  |  ServerScriptService/BluffWorld
--//  Builds the table, the room and the two seats.  Parts only: nothing
--//  here needs an uploaded asset, so the whole game ships as text.
--//  The counts that the questions ask about are written onto the stage as
--//  attributes, so an answer can never drift from the thing it describes.
--// ===================================================================
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local old = Workspace:FindFirstChild("BluffStage")
if old then old:Destroy() end

local stage = Instance.new("Model")
stage.Name = "BluffStage"
stage.Parent = Workspace

local function part(name, size, pos, colour, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = stage
	return p
end

local INK = Color3.fromRGB(24, 20, 30)
local WOOD = Color3.fromRGB(58, 40, 30)
local BRASS = Color3.fromRGB(196, 150, 70)
local NEON = Color3.fromRGB(255, 92, 72)
local CREAM = Color3.fromRGB(238, 232, 214)

--// ---------- the room ----------
local floor = part("Floor", Vector3.new(70, 1, 70), Vector3.new(0, 100, 0), Color3.fromRGB(30, 26, 34), Enum.Material.Slate)
floor.CanCollide = true

for i = 1, 12 do
	local a = (i / 12) * math.pi * 2
	local panel = part("Panel_" .. i, Vector3.new(9, 22, 1),
		Vector3.new(math.cos(a) * 33, 111, math.sin(a) * 33), INK, Enum.Material.SmoothPlastic)
	panel.CFrame = CFrame.lookAt(panel.Position, Vector3.new(0, panel.Position.Y, 0))
end

--// ---------- the table ----------
local tableTop = part("TableTop", Vector3.new(16, 0.8, 16), Vector3.new(0, 104.4, 0), WOOD, Enum.Material.Wood)
tableTop.Shape = Enum.PartType.Cylinder
tableTop.CFrame = CFrame.new(0, 104.4, 0) * CFrame.Angles(0, 0, math.rad(90))

local pedestal = part("Pedestal", Vector3.new(3, 4.4, 3), Vector3.new(0, 102, 0), WOOD, Enum.Material.Wood)
pedestal.CanCollide = false

--// nine candles.  This number is a question answer: it is written to the
--// stage attribute below and the manager reads it from there.
local CANDLES = 9
for i = 1, CANDLES do
	local a = (i / CANDLES) * math.pi * 2
	local candle = part("Candle_" .. i, Vector3.new(0.5, 1.6, 0.5),
		Vector3.new(math.cos(a) * 5.6, 105.6, math.sin(a) * 5.6), CREAM, Enum.Material.SmoothPlastic)
	candle.CanCollide = false
	local flame = Instance.new("PointLight")
	flame.Color, flame.Range, flame.Brightness = Color3.fromRGB(255, 190, 120), 9, 0.9
	flame.Parent = candle
end

--// ---------- the two seats ----------
local function seatPart(name, x)
	local s = part(name, Vector3.new(5, 0.6, 5), Vector3.new(x, 102.4, 0), BRASS, Enum.Material.Metal)
	s.CanCollide = false
	local back = part(name .. "Back", Vector3.new(5, 5, 0.6), Vector3.new(x, 105, 2.6), BRASS, Enum.Material.Metal)
	back.CanCollide = false
	return s
end
local seatA = seatPart("SeatA", -9)
local seatB = seatPart("SeatB", 9)

--// ---------- the sign ----------
local sign = part("Sign", Vector3.new(26, 7, 0.6), Vector3.new(0, 118.5, -13), INK, Enum.Material.SmoothPlastic)
sign.CanCollide = false
local signGui = Instance.new("SurfaceGui")
signGui.Face = Enum.NormalId.Front
signGui.Parent = sign
local signText = Instance.new("TextLabel")
signText.Size = UDim2.fromScale(1, 1)
signText.BackgroundTransparency = 1
signText.Font = Enum.Font.GothamBlack
signText.TextScaled = true
signText.TextColor3 = NEON
signText.Text = "BLUFF"
signText.Parent = signGui

--// ---------- the bench for whoever is waiting ----------
for i = 1, 3 do
	part("Bench_" .. i, Vector3.new(5, 0.6, 5), Vector3.new(-14 + i * 7, 102.4, 12), Color3.fromRGB(60, 52, 68), Enum.Material.Slate)
end

--// ---------- bulbs ----------
local BULBS = 6
for i = 1, BULBS do
	local a = (i / BULBS) * math.pi * 2
	local bulb = part("Bulb_" .. i, Vector3.new(0.8, 0.8, 0.8),
		Vector3.new(math.cos(a) * 11, 114, math.sin(a) * 11), NEON, Enum.Material.Neon)
	bulb.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 120, 90), 26, 1.4
	light.Parent = bulb
end

--// ---------- the facts the questions ask about ----------
--// every one of these is true of the thing above it, in the same file
stage:SetAttribute("Candles", CANDLES)
stage:SetAttribute("Bulbs", BULBS)
stage:SetAttribute("Seats", 2)
stage:SetAttribute("Panels", 12)
stage:SetAttribute("BulbRingRadius", 11)
stage:SetAttribute("TableWidth", 16)

--// ---------- light ----------
Lighting.Ambient = Color3.fromRGB(36, 30, 38)
Lighting.OutdoorAmbient = Color3.fromRGB(30, 26, 34)
Lighting.Brightness = 0.6
Lighting.FogColor = Color3.fromRGB(18, 14, 20)
Lighting.FogStart = 30
Lighting.FogEnd = 140
Lighting.ClockTime = 0
Lighting.EnvironmentDiffuseScale = 0.3
Lighting.EnvironmentSpecularScale = 0.3

print("[Bluff] table built: " .. tostring(CANDLES) .. " candles, 2 seats")
