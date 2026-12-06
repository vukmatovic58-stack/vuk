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

local counter = makePart(kiosk, "Counter", Vector3.new(26, 4.2, 9), Vector3.new(30, 63.1, -42.5), Enum.Material.WoodPlanks, Color3.fromRGB(58, 42, 30))
makePart(kiosk, "CounterTop", Vector3.new(28, 0.6, 11), Vector3.new(30, 65.5, -42.5), Enum.Material.SmoothPlastic, Color3.fromRGB(255, 122, 0))
makePart(kiosk, "CounterLip", Vector3.new(28, 0.25, 0.5), Vector3.new(30, 65.5, -37.2), Enum.Material.Neon, Color3.fromRGB(255, 170, 70))
makePart(kiosk, "Backboard", Vector3.new(28, 11, 0.8), Vector3.new(30, 72, -48.2), Enum.Material.SmoothPlastic, Color3.fromRGB(255, 122, 0))

local face = Instance.new("SurfaceGui")
face.Name = "KioskFace"
face.Face = Enum.NormalId.Back
face.CanvasSize = Vector2.new(560, 220)
face.LightInfluence = 0
face.Parent = kiosk.Backboard
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0.62, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Text = "SHOP"
title.Parent = face
local sub = Instance.new("TextLabel")
sub.Position = UDim2.fromScale(0, 0.64)
sub.Size = UDim2.new(1, 0, 0.3, 0)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.GothamBold
sub.TextScaled = true
sub.TextColor3 = Color3.fromRGB(80, 32, 0)
sub.Text = "PRESS  E"
sub.Parent = face

for _, x in ipairs({ 21, 39 }) do
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle, spot.Range, spot.Brightness = 80, 26, 2.2
	spot.Color = Color3.fromRGB(255, 196, 140)
	local holder = makePart(kiosk, "KioskLamp", Vector3.new(2, 0.6, 2), Vector3.new(x, 84, -44), Enum.Material.Neon, Color3.fromRGB(255, 214, 170))
	holder.Transparency = 0.1
	spot.Parent = holder
end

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
