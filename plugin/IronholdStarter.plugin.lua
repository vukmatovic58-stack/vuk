--[[
	IRONHOLD Starter - one-file installer.

	Paste this into a Script in ServerStorage, then Plugins -> Save as Local Plugin.
	Click "Install IRONHOLD" and press Play.

	This is the compact build: plots, placement, upgrades, production, waves, enemies,
	turrets and player shooting, with server-side validation and rate limiting.
	Persistence, prestige, trading and monetization are in the full build (src/).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local SERVER = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CELL, CELLS = 4, 24
local DAY, SIEGE, SETTLE = 60, 45, 10
local MAXLEVEL = 50
local CORE_HP = 1000
local HIT_DAMAGE = 12

local DEFS = {
	Core = { Cost = 0, Fx = 3, Fy = 3, Hp = 1000, Color = Color3.fromRGB(110, 130, 200) },
	Miner = { Cost = 50, Fx = 2, Fy = 2, Hp = 120, Ore = 2, Color = Color3.fromRGB(72, 160, 96) },
	Refinery = { Cost = 180, Fx = 3, Fy = 2, Hp = 220, OreIn = 4, IngotsOut = 1, Color = Color3.fromRGB(120, 180, 200) },
	Forge = { Cost = 420, Fx = 3, Fy = 3, Hp = 300, IngotsIn = 1, CoinsOut = 12, Color = Color3.fromRGB(220, 170, 80) },
	Wall = { Cost = 90, Fx = 1, Fy = 1, Hp = 600, Color = Color3.fromRGB(150, 150, 160) },
	Turret = { Cost = 240, Fx = 1, Fy = 1, Hp = 260, Dmg = 8, Range = 45, Rate = 1.2, Color = Color3.fromRGB(196, 84, 72) },
}

local root = ReplicatedStorage:WaitForChild("Ironhold", 10)
if not root then
	warn("[IRONHOLD] ReplicatedStorage/Ironhold missing - run the installer plugin.")
	return
end
local remotes = root:WaitForChild("Remotes", 10)
local placeRemote = remotes:WaitForChild("PlaceBuilding", 10)
local upgradeRemote = remotes:WaitForChild("UpgradeBuilding", 10)
local hitRemote = remotes:WaitForChild("RegisterHit", 10)
local sync = remotes:WaitForChild("StateSync", 10)

local S = {}
local uidN = 0
local lastPlace = {}

local function costOf(def, level)
	if level <= 1 then
		return def.Cost
	end
	return math.floor(def.Cost * (1.15 ^ (level - 1)))
end

local function cellToWorld(origin, cx, cy, fx, fy)
	local ox = (cx + (fx - 1) * 0.5) - (CELLS + 1) * 0.5
	local oz = (cy + (fy - 1) * 0.5) - (CELLS + 1) * 0.5
	return origin + Vector3.new(ox * CELL, 0, oz * CELL)
end

local function makeLabel(text)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(150, 34)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamMedium
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(245, 245, 245)
	t.TextStrokeTransparency = 0.35
	t.Text = text
	t.Parent = bb
	return bb, t
end

local function addBuilding(s, defId, level, cx, cy)
	local def = DEFS[defId]
	uidN = uidN + 1
	local uid = "b" .. tostring(uidN)
	local size = Vector3.new(def.Fx * CELL - 0.4, 4, def.Fy * CELL - 0.4)
	local part = Instance.new("Part")
	part.Name = defId
	part.Size = size
	part.CFrame = cellToWorld(s.Origin, cx, cy, def.Fx, def.Fy) + Vector3.new(0, 2, 0)
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = def.Color
	part:SetAttribute("Bid", uid)
	part.Parent = s.Plot
	local bb, label = makeLabel(defId .. " Lv" .. level)
	bb.Parent = part
	for x = cx, cx + def.Fx - 1 do
		for y = cy, cy + def.Fy - 1 do
			s.Occ[x .. "," .. y] = uid
		end
	end
	s.B[uid] = { Id = defId, Level = level, X = cx, Y = cy, Hp = def.Hp * level, Part = part, Label = label, Cd = 0 }
	return uid
end

local function setup(plr)
	local slot = #Players:GetPlayers()
	local size = CELLS * CELL
	local originPos = Vector3.new((slot + 1) * (size + 48), 0, 0)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. plr.Name
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(size, 0.5, size)
	base.CFrame = CFrame.new(originPos - Vector3.new(0, 0.25, 0))
	base.Anchored = true
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(56, 60, 70)
	base.Parent = plot
	plot.Parent = workspace

	local s = {
		Coins = 150, Ore = 0, Ingots = 0,
		Origin = CFrame.new(originPos), Plot = plot, Occ = {}, B = {},
		Wave = 0, Phase = "Day", Time = DAY, CoreHp = CORE_HP, Enemies = {},
	}
	S[plr.UserId] = s
	addBuilding(s, "Core", 1, 11, 11)
	print("[IRONHOLD] " .. plr.Name .. " joined with 150 coins.")
end

local function teardown(plr)
	local s = S[plr.UserId]
	if s and s.Plot then
		s.Plot:Destroy()
	end
	S[plr.UserId] = nil
	lastPlace[plr.UserId] = nil
end

Players.PlayerAdded:Connect(setup)
Players.PlayerRemoving:Connect(teardown)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(setup, p)
end

placeRemote.OnServerEvent:Connect(function(plr, defId, cx, cy)
	local s = S[plr.UserId]
	if not s then
		return
	end
	local def = DEFS[defId]
	if not def then
		return
	end
	if type(cx) ~= "number" or type(cy) ~= "number" or cx ~= cx or cy ~= cy then
		return
	end
	local now = os.clock()
	if lastPlace[plr.UserId] and now - lastPlace[plr.UserId] < 0.15 then
		return
	end
	lastPlace[plr.UserId] = now

	cx, cy = math.floor(cx), math.floor(cy)
	if cx < 1 or cy < 1 or cx + def.Fx - 1 > CELLS or cy + def.Fy - 1 > CELLS then
		return
	end
	for x = cx, cx + def.Fx - 1 do
		for y = cy, cy + def.Fy - 1 do
			if s.Occ[x .. "," .. y] then
				return
			end
		end
	end
	local c = costOf(def, 1)
	if s.Coins < c then
		return
	end
	s.Coins = s.Coins - c
	addBuilding(s, defId, 1, cx, cy)
end)

upgradeRemote.OnServerEvent:Connect(function(plr, uid)
	local s = S[plr.UserId]
	if not s or type(uid) ~= "string" or #uid > 24 then
		return
	end
	local b = s.B[uid]
	if not b or b.Id == "Core" or b.Level >= MAXLEVEL then
		return
	end
	local def = DEFS[b.Id]
	if not def then
		return
	end
	local c = costOf(def, b.Level + 1)
	if s.Coins < c then
		return
	end
	s.Coins = s.Coins - c
	b.Level = b.Level + 1
	b.Hp = def.Hp * b.Level
	if b.Label then
		b.Label.Text = b.Id .. " Lv" .. b.Level
	end
end)

local hitTimes = {}
hitRemote.OnServerEvent:Connect(function(plr, uid, pos)
	local s = S[plr.UserId]
	if not s or type(uid) ~= "string" or #uid > 24 or typeof(pos) ~= "Vector3" then
		return
	end
	if pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
		return
	end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - pos).Magnitude > 300 then
		return
	end
	local key = plr.UserId .. ":" .. uid
	local now = os.clock()
	local times = hitTimes[key]
	if not times then
		times = {}
		hitTimes[key] = times
	end
	local kept = {}
	for _, t in ipairs(times) do
		if t > now - 1 then
			kept[#kept + 1] = t
		end
	end
	if #kept >= 12 then
		hitTimes[key] = kept
		return
	end
	kept[#kept + 1] = now
	hitTimes[key] = kept

	local e = s.Enemies[uid]
	if not e or not e.Part then
		return
	end
	e.Hp = e.Hp - HIT_DAMAGE
	if e.Hp <= 0 then
		s.Coins = s.Coins + math.floor(10 * e.Reward)
		e.Part:Destroy()
		s.Enemies[uid] = nil
	end
end)

local function spawnWave(s)
	local count = math.min(4 + s.Wave, 40)
	local hpBase = 30 * (1.11 ^ (s.Wave - 1))
	local half = CELLS * CELL * 0.5 - 6
	for _ = 1, count do
		local boss = s.Wave % 5 == 0
		local mult, speed, dmg, reward, size, col
		if boss then
			mult, speed, dmg, reward, size = 40, 8, 60, 50, 6
			col = Color3.fromRGB(226, 196, 84)
		elseif s.Wave < 3 or math.random() < 0.6 then
			mult, speed, dmg, reward, size = 1, 14, 6, 1, 3
			col = Color3.fromRGB(214, 122, 92)
		else
			mult, speed, dmg, reward, size = 3.2, 9, 18, 2.5, 4
			col = Color3.fromRGB(168, 74, 74)
		end
		uidN = uidN + 1
		local uid = "e" .. tostring(uidN)
		local a = math.random() * math.pi * 2
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(size, size, size)
		part.CFrame = CFrame.new(s.Origin.Position + Vector3.new(math.cos(a) * half, size * 0.5, math.sin(a) * half))
		part.Anchored = true
		part.CanCollide = false
		part.Material = Enum.Material.Neon
		part.Color = col
		part:SetAttribute("Eid", uid)
		part.Parent = s.Plot
		s.Enemies[uid] = { Hp = hpBase * mult, Speed = speed, Dmg = dmg, Reward = reward, Atk = 0, Part = part }
	end
end

local function countEnemies(s)
	local n = 0
	for _ in pairs(s.Enemies) do
		n = n + 1
	end
	return n
end

local function clearEnemies(s)
	for uid, e in pairs(s.Enemies) do
		if e.Part then
			e.Part:Destroy()
		end
		s.Enemies[uid] = nil
	end
end

local elapsed, tickAcc = 0, 0

RunService.Heartbeat:Connect(function(dt)
	tickAcc = tickAcc + dt
	if tickAcc < 1 then
		return
	end
	local step = tickAcc
	tickAcc = 0

	for _, plr in ipairs(Players:GetPlayers()) do
		local s = S[plr.UserId]
		if s then
			local oreRate, refineIn, refineOut, forgeIn, forgeOut = 0, 0, 0, 0, 0
			for _, b in pairs(s.B) do
				local def = DEFS[b.Id]
				if def then
					local m = 1 + 0.25 * (b.Level - 1)
					if def.Ore then
						oreRate = oreRate + def.Ore * m
					elseif def.OreIn then
						refineIn = refineIn + def.OreIn * m
						refineOut = refineOut + def.OreIn * m * (def.IngotsOut / def.OreIn)
					elseif def.CoinsOut then
						forgeIn = forgeIn + def.IngotsIn * m
						forgeOut = forgeOut + def.IngotsIn * m * (def.CoinsOut / def.IngotsIn)
					end
				end
			end
			if oreRate > 0 then
				s.Ore = s.Ore + oreRate * step
			end
			if refineIn > 0 then
				local use = math.min(refineIn * step, s.Ore)
				if use > 0 then
					s.Ore = s.Ore - use
					s.Ingots = s.Ingots + refineOut * step * (use / (refineIn * step))
				end
			end
			if forgeIn > 0 then
				local use = math.min(forgeIn * step, s.Ingots)
				if use > 0 then
					s.Ingots = s.Ingots - use
					s.Coins = s.Coins + forgeOut * step * (use / (forgeIn * step))
				end
			end

			for uid, b in pairs(s.B) do
				local def = DEFS[b.Id]
				if def and def.Dmg and b.Part then
					b.Cd = b.Cd - step
					if b.Cd <= 0 then
						local best, bestD = nil, def.Range
						for eid, e in pairs(s.Enemies) do
							if e.Part then
								local d = (e.Part.Position - b.Part.Position).Magnitude
								if d <= bestD then
									bestD = d
									best = eid
								end
							end
						end
						if best then
							local e = s.Enemies[best]
							e.Hp = e.Hp - def.Dmg * (1 + 0.25 * (b.Level - 1))
							if e.Hp <= 0 then
								s.Coins = s.Coins + math.floor(10 * e.Reward)
								if e.Part then
									e.Part:Destroy()
								end
								s.Enemies[best] = nil
							end
							b.Cd = 1 / def.Rate
						end
					end
				end
			end

			local corePos = s.Origin.Position
			for _, e in pairs(s.Enemies) do
				if e.Part then
					local flat = Vector3.new(corePos.X - e.Part.Position.X, 0, corePos.Z - e.Part.Position.Z)
					local dist = flat.Magnitude
					if dist <= 6 then
						e.Atk = e.Atk + step
						if e.Atk >= 1 then
							e.Atk = 0
							s.CoreHp = s.CoreHp - e.Dmg
						end
					else
						e.Part.CFrame = e.Part.CFrame + flat.Unit * math.min(e.Speed * step, dist)
					end
				end
			end

			s.Time = s.Time - step
			if s.Phase == "Day" then
				if s.Time <= 0 then
					s.Wave = s.Wave + 1
					s.Phase = "Siege"
					s.Time = SIEGE
					s.CoreHp = CORE_HP
					spawnWave(s)
					print(("[IRONHOLD] %s: wave %d!"):format(plr.Name, s.Wave))
				end
			elseif s.Phase == "Siege" then
				if s.CoreHp <= 0 then
					s.CoreHp = 0
					s.Coins = math.floor(s.Coins * 0.75)
					clearEnemies(s)
					s.Phase = "Settle"
					s.Time = SETTLE
					print("[IRONHOLD] " .. plr.Name .. " lost the Core.")
				elseif countEnemies(s) == 0 or s.Time <= 0 then
					s.Coins = s.Coins + math.floor(25 * (1.10 ^ (s.Wave - 1)))
					clearEnemies(s)
					s.Phase = "Settle"
					s.Time = SETTLE
				end
			elseif s.Phase == "Settle" then
				if s.Time <= 0 then
					s.Phase = "Day"
					s.Time = DAY
					s.CoreHp = CORE_HP
				end
			end
		end
	end

	elapsed = elapsed + step
	if elapsed < 0.5 then
		return
	end
	elapsed = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		local s = S[plr.UserId]
		if s then
			sync:FireClient(plr, {
				Coins = math.floor(s.Coins),
				Ore = math.floor(s.Ore),
				Ingots = math.floor(s.Ingots),
				Wave = s.Wave,
				Phase = s.Phase,
				Time = math.max(0, math.floor(s.Time)),
				CoreHp = math.max(0, math.floor(s.CoreHp)),
				CoreMax = CORE_HP,
				Origin = s.Origin,
			})
		end
	end
end)

game:BindToClose(function()
	task.wait(1)
end)

print("[IRONHOLD] Server online.")
]==]

local CLIENT = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CELL, CELLS = 4, 24
local plr = Players.LocalPlayer

local root = ReplicatedStorage:WaitForChild("Ironhold", 10)
if not root then
	return
end
local remotes = root:WaitForChild("Remotes", 10)
local placeRemote = remotes:WaitForChild("PlaceBuilding", 10)
local upgradeRemote = remotes:WaitForChild("UpgradeBuilding", 10)
local hitRemote = remotes:WaitForChild("RegisterHit", 10)
local sync = remotes:WaitForChild("StateSync", 10)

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
local ghost
local coinsLabel, waveLabel, coreFill, buttons = nil, nil, nil, {}

local gui = Instance.new("ScreenGui")
gui.Name = "IronholdUi"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = plr:WaitForChild("PlayerGui", 10)

local top = Instance.new("TextLabel")
top.BackgroundTransparency = 1
top.Position = UDim2.fromOffset(16, 12)
top.Size = UDim2.fromOffset(300, 24)
top.Font = Enum.Font.GothamBold
top.TextSize = 19
top.TextXAlignment = Enum.TextXAlignment.Left
top.TextColor3 = Color3.fromRGB(255, 208, 92)
top.Text = "Coins 0"
top.Parent = gui
coinsLabel = top

local banner = Instance.new("TextLabel")
banner.BackgroundTransparency = 1
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.fromScale(0.5, 0)
banner.Size = UDim2.fromOffset(320, 24)
banner.Font = Enum.Font.GothamBold
banner.TextSize = 17
banner.TextColor3 = Color3.fromRGB(245, 245, 245)
banner.Text = "DAY 1:00"
banner.Parent = gui
waveLabel = banner

local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0)
barBack.Position = UDim2.new(0.5, 0, 0, 30)
barBack.Size = UDim2.fromOffset(260, 12)
barBack.BackgroundColor3 = Color3.fromRGB(52, 24, 24)
barBack.BorderSizePixel = 0
barBack.Parent = gui

coreFill = Instance.new("Frame")
coreFill.Size = UDim2.fromScale(1, 1)
coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
coreFill.BorderSizePixel = 0
coreFill.Parent = barBack

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.fromScale(0.5, 1)
bar.Size = UDim2.fromOffset(560, 64)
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

for i, spec in ipairs(BUTTONS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(104, 48)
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
		end
	end)
	buttons[spec.Id] = b
end

local function findSpec(id)
	for _, spec in ipairs(BUTTONS) do
		if spec.Id == id then
			return spec
		end
	end
	return nil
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
		ghost.Name = "Ghost"
		ghost.Anchored = true
		ghost.CanCollide = false
		ghost.CanQuery = false
		ghost.CanTouch = false
		ghost.Material = Enum.Material.Neon
		ghost.Parent = workspace
	end
	local ox = (hoverX + (spec.Fx - 1) * 0.5) - (CELLS + 1) * 0.5
	local oz = (hoverY + (spec.Fy - 1) * 0.5) - (CELLS + 1) * 0.5
	ghost.Size = Vector3.new(spec.Fx * CELL - 0.4, 4, spec.Fy * CELL - 0.4)
	ghost.CFrame = state.Origin + Vector3.new(ox * CELL, 2, oz * CELL)
	local ok = state.Coins >= spec.Cost
	ghost.Color = ok and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(230, 80, 70)
	ghost.Transparency = 0.5
end

local function raycast(screenPos)
	local cam = workspace.CurrentCamera
	if not cam then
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

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement or not selected then
		return
	end
	local hit = raycast(input.Position)
	if hit then
		local rel = hit.Position - state.Origin.Position
		hoverX = math.floor(rel.X / CELL + (CELLS + 2) * 0.5)
		hoverY = math.floor(rel.Z / CELL + (CELLS + 2) * 0.5)
		updateGhost()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local click = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	if not click then
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			selected = nil
			updateGhost()
		end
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
		upgradeRemote:FireServer(bid)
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
	local ratio = math.clamp((data.CoreHp or 0) / (data.CoreMax or 1), 0, 1)
	coreFill.Size = UDim2.fromScale(ratio, 1)
	coreFill.BackgroundColor3 = ratio > 0.6 and Color3.fromRGB(120, 214, 140)
		or (ratio > 0.3 and Color3.fromRGB(240, 196, 90) or Color3.fromRGB(226, 92, 80))
	for id, b in pairs(buttons) do
		local spec = findSpec(id)
		local afford = spec and state.Coins >= spec.Cost
		b.AutoButtonColor = false
		b.TextColor3 = afford and Color3.fromRGB(240, 240, 240) or Color3.fromRGB(120, 120, 120)
		b.BackgroundColor3 = id == selected and Color3.fromRGB(58, 96, 150) or Color3.fromRGB(34, 38, 48)
	end
	updateGhost()
end)

print("[IRONHOLD] Client online.")
]==]

local function getFolder(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function install()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD install")

	local root = getFolder(ReplicatedStorage, "Ironhold")
	root:SetAttribute("IronholdInstalled", 1)

	local remotes = getFolder(root, "Remotes")
	for _, name in ipairs({ "PlaceBuilding", "UpgradeBuilding", "RegisterHit", "StateSync" }) do
		if not remotes:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = remotes
		end
	end

	local serverFolder = getFolder(ServerScriptService, "Ironhold")
	local serverScript = serverFolder:FindFirstChild("Server")
	if not serverScript then
		serverScript = Instance.new("Script")
		serverScript.Name = "Server"
		serverScript.Parent = serverFolder
	end
	serverScript.Source = SERVER
	serverScript:SetAttribute("IronholdOwned", true)

	local playerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	if not playerScripts then
		playerScripts = Instance.new("Folder")
		playerScripts.Name = "StarterPlayerScripts"
		playerScripts.Parent = StarterPlayer
	end
	local clientFolder = getFolder(playerScripts, "Ironhold")
	local clientScript = clientFolder:FindFirstChild("Client")
	if not clientScript then
		clientScript = Instance.new("LocalScript")
		clientScript.Name = "Client"
		clientScript.Parent = clientFolder
	end
	clientScript.Source = CLIENT
	clientScript:SetAttribute("IronholdOwned", true)

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print("[IRONHOLD] Installed. Press Play.")
end

local function uninstall()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD uninstall")
	for _, container in ipairs({ ReplicatedStorage, ServerScriptService }) do
		local folder = container:FindFirstChild("Ironhold")
		if folder and folder:GetAttribute("IronholdInstalled") then
			folder:Destroy()
		end
	end
	local playerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local clientFolder = playerScripts and playerScripts:FindFirstChild("Ironhold")
	if clientFolder then
		clientFolder:Destroy()
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print("[IRONHOLD] Removed.")
end

local toolbar = plugin:CreateToolbar("IRONHOLD")
local installButton = toolbar:CreateButton("Install IRONHOLD", "Build the game into this place", "")
local removeButton = toolbar:CreateButton("Remove IRONHOLD", "Remove what this plugin created", "")
installButton.ClickableWhenViewportHidden = true
removeButton.ClickableWhenViewportHidden = true

installButton.Click:Connect(function()
	local ok, err = pcall(install)
	if not ok then
		warn("[IRONHOLD] Install failed: " .. tostring(err))
	end
end)

removeButton.Click:Connect(function()
	local ok, err = pcall(uninstall)
	if not ok then
		warn("[IRONHOLD] Remove failed: " .. tostring(err))
	end
end)

print("[IRONHOLD] Starter plugin loaded.")
