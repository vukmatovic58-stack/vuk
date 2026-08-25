--[[
	IRONHOLD - Roblox Studio plugin.

	A dockable panel in the style of Lemonade: open it from the Plugins tab, click
	Install, and the whole game is written into your place - folder structure,
	remotes, and the server and client scripts. You never paste game code by hand.

	INSTALL (once)
	  1. ServerStorage -> insert a Script -> rename it "Ironhold"
	  2. Paste this whole file into it
	  3. Select it in Explorer, then Plugins menu -> Save as Local Plugin -> Save
	  4. Delete that script from ServerStorage
	  5. An IRONHOLD button appears in the Plugins tab

	The panel is a DockWidgetPluginGui. Its children are parented directly to the
	widget, because a plugin widget already behaves like a ScreenGui - wrapping the
	UI in a ScreenGui would not render.

	SAFETY
	  - Every change is recorded through ChangeHistoryService, so Ctrl+Z undoes it.
	  - Only instances carrying the IronholdOwned attribute are overwritten or removed.
	  - Re-running Install is safe; existing folders and remotes are reused.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")

local ATTR = "IronholdOwned"
local VERSION = 1

local SERVER_STUB = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CELL, CELLS = 4, 24
local DAY, SIEGE, SETTLE = 60, 45, 10
local MAXLEVEL = 50
local CORE_HP = 1000
local HIT_DAMAGE = 12
local MAX_COINS = 1e15
local HIT_RANGE = 300
local MAX_HITS_PER_SECOND = 12
local ENEMY_REACH = 2.0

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
	warn("[IRONHOLD] ReplicatedStorage/Ironhold missing - click Install in the plugin panel.")
	return
end
local remotes = root:WaitForChild("Remotes", 10)
local placeRemote = remotes:WaitForChild("PlaceBuilding", 10)
local upgradeRemote = remotes:WaitForChild("UpgradeBuilding", 10)
local removeRemote = remotes:WaitForChild("RemoveBuilding", 10)
local hitRemote = remotes:WaitForChild("RegisterHit", 10)
local sync = remotes:WaitForChild("StateSync", 10)

if not (placeRemote and upgradeRemote and removeRemote and hitRemote and sync) then
	warn("[IRONHOLD] Remotes missing - server not started.")
	return
end

local S = {}
local uidN = 0
local slotN = 0
local lastPlace = {}
local hitTimes = {}

local function clampCoins(value)
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	if value < 0 then
		return 0
	end
	if value > MAX_COINS then
		return MAX_COINS
	end
	return value
end

local function costOf(def, level)
	if not def then
		return math.huge
	end
	if level <= 1 then
		return def.Cost
	end
	local cost = def.Cost * (1.15 ^ (level - 1))
	if cost ~= cost or cost == math.huge then
		return math.huge
	end
	return math.floor(cost)
end

local function cellToWorld(origin, cx, cy, fx, fy)
	local ox = (cx + (fx - 1) * 0.5) - (CELLS + 1) * 0.5
	local oz = (cy + (fy - 1) * 0.5) - (CELLS + 1) * 0.5
	return origin + Vector3.new(ox * CELL, 0, oz * CELL)
end

local function makeLabel(text)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(170, 34)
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

local function labelText(b)
	local def = DEFS[b.Id]
	if not def then
		return b.Id
	end
	local maxHp = def.Hp * b.Level
	return ("%s Lv%d %d/%d"):format(b.Id, b.Level, math.max(0, math.floor(b.Hp)), maxHp)
end

local function destroyBuilding(s, uid)
	local b = s.B[uid]
	if not b then
		return false
	end
	local def = DEFS[b.Id]
	if def then
		for x = b.X, b.X + def.Fx - 1 do
			for y = b.Y, b.Y + def.Fy - 1 do
				if s.Occ[x .. "," .. y] == uid then
					s.Occ[x .. "," .. y] = nil
				end
			end
		end
	end
	if b.Part then
		b.Part:Destroy()
	end
	s.B[uid] = nil
	return true
end

local function addBuilding(s, defId, level, cx, cy)
	local def = DEFS[defId]
	if not def then
		return nil
	end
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
	local bb, label = makeLabel(defId)
	bb.Parent = part

	local record = {
		Id = defId, Level = level, X = cx, Y = cy,
		Hp = def.Hp * level, Part = part, Label = label, Cd = 0,
	}
	label.Text = labelText(record)

	for x = cx, cx + def.Fx - 1 do
		for y = cy, cy + def.Fy - 1 do
			s.Occ[x .. "," .. y] = uid
		end
	end
	s.B[uid] = record
	return uid
end

local function setup(plr)
	if S[plr.UserId] then
		return
	end
	slotN = slotN + 1
	local size = CELLS * CELL
	local originPos = Vector3.new(slotN * (size + 48), 0, 0)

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
		Coins = 800, Ore = 0, Ingots = 0,
		Origin = CFrame.new(originPos), Plot = plot, Occ = {}, B = {}, Enemies = {},
		Wave = 0, Phase = "Day", Time = DAY, CoreHp = CORE_HP,
	}
	S[plr.UserId] = s
	s.CoreUid = addBuilding(s, "Core", 1, 11, 11)
	print("[IRONHOLD] " .. plr.Name .. " joined.")
end

local function teardown(plr)
	local s = S[plr.UserId]
	if s and s.Plot then
		s.Plot:Destroy()
	end
	S[plr.UserId] = nil
	lastPlace[plr.UserId] = nil
	local prefix = tostring(plr.UserId) .. ":"
	for key in pairs(hitTimes) do
		if string.sub(key, 1, #prefix) == prefix then
			hitTimes[key] = nil
		end
	end
end

Players.PlayerAdded:Connect(setup)
Players.PlayerRemoving:Connect(teardown)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(setup, p)
end

local function cellsFree(s, cx, cy, fx, fy)
	for x = cx, cx + fx - 1 do
		for y = cy, cy + fy - 1 do
			if s.Occ[x .. "," .. y] then
				return false
			end
		end
	end
	return true
end

placeRemote.OnServerEvent:Connect(function(plr, defId, cx, cy)
	local s = S[plr.UserId]
	if not s then
		return
	end
	local def = DEFS[defId]
	if not def or defId == "Core" then
		return
	end
	if type(cx) ~= "number" or type(cy) ~= "number" or cx ~= cx or cy ~= cy then
		return
	end
	local now = os.clock()
	local last = lastPlace[plr.UserId]
	if last and now - last < 0.15 then
		return
	end
	lastPlace[plr.UserId] = now

	cx, cy = math.floor(cx), math.floor(cy)
	if cx < 1 or cy < 1 or cx + def.Fx - 1 > CELLS or cy + def.Fy - 1 > CELLS then
		return
	end
	if not cellsFree(s, cx, cy, def.Fx, def.Fy) then
		return
	end
	local c = costOf(def, 1)
	if s.Coins < c then
		return
	end
	s.Coins = clampCoins(s.Coins - c)
	addBuilding(s, defId, 1, cx, cy)
end)

upgradeRemote.OnServerEvent:Connect(function(plr, uid)
	local s = S[plr.UserId]
	if not s or type(uid) ~= "string" or #uid > 24 then
		return
	end
	local b = s.B[uid]
	if not b or uid == s.CoreUid or b.Level >= MAXLEVEL then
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
	s.Coins = clampCoins(s.Coins - c)
	b.Level = b.Level + 1
	b.Hp = def.Hp * b.Level
	if b.Label then
		b.Label.Text = labelText(b)
	end
end)

removeRemote.OnServerEvent:Connect(function(plr, uid)
	local s = S[plr.UserId]
	if not s or type(uid) ~= "string" or #uid > 24 then
		return
	end
	if uid == s.CoreUid then
		return
	end
	local b = s.B[uid]
	if not b then
		return
	end
	local def = DEFS[b.Id]
	if def then
		s.Coins = clampCoins(s.Coins + math.floor(costOf(def, b.Level) * 0.5))
	end
	destroyBuilding(s, uid)
end)

hitRemote.OnServerEvent:Connect(function(plr, uid, pos)
	local s = S[plr.UserId]
	if not s or type(uid) ~= "string" or #uid > 24 then
		return
	end
	if typeof(pos) ~= "Vector3" or pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
		return
	end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - pos).Magnitude > HIT_RANGE then
		return
	end

	local key = tostring(plr.UserId) .. ":" .. uid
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
	if #kept >= MAX_HITS_PER_SECOND then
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
		s.Coins = clampCoins(s.Coins + math.floor(10 * e.Reward))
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

-- Returns the uid of a building overlapping this position, or nil.
local function buildingAt(s, pos)
	for uid, b in pairs(s.B) do
		if b.Part then
			local bp = b.Part.Position
			local sz = b.Part.Size
			if math.abs(pos.X - bp.X) <= sz.X * 0.5 + ENEMY_REACH
				and math.abs(pos.Z - bp.Z) <= sz.Z * 0.5 + ENEMY_REACH then
				return uid
			end
		end
	end
	return nil
end

local function produce(s, step)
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
		local demand = refineIn * step
		local use = math.min(demand, s.Ore)
		if use > 0 then
			s.Ore = s.Ore - use
			s.Ingots = s.Ingots + refineOut * step * (use / demand)
		end
	end
	if forgeIn > 0 then
		local demand = forgeIn * step
		local use = math.min(demand, s.Ingots)
		if use > 0 then
			s.Ingots = s.Ingots - use
			s.Coins = clampCoins(s.Coins + forgeOut * step * (use / demand))
		end
	end
end

local function turrets(s, step)
	for _, b in pairs(s.B) do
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
						s.Coins = clampCoins(s.Coins + math.floor(10 * e.Reward))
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
end

local function moveEnemies(s, step)
	local corePos = s.Origin.Position
	for _, e in pairs(s.Enemies) do
		if e.Part then
			local epos = e.Part.Position
			local blocked = buildingAt(s, epos)

			if blocked then
				e.Atk = e.Atk + step
				if e.Atk >= 1 then
					e.Atk = 0
					if blocked == s.CoreUid then
						s.CoreHp = s.CoreHp - e.Dmg
					else
						local b = s.B[blocked]
						if b then
							b.Hp = b.Hp - e.Dmg
							if b.Hp <= 0 then
								destroyBuilding(s, blocked)
							elseif b.Label then
								b.Label.Text = labelText(b)
							end
						end
					end
				end
			else
				local flat = Vector3.new(corePos.X - epos.X, 0, corePos.Z - epos.Z)
				local dist = flat.Magnitude
				if dist > 0.5 then
					e.Part.CFrame = e.Part.CFrame + flat.Unit * math.min(e.Speed * step, dist)
				end
			end
		end
	end
end

local function advancePhase(plr, s)
	s.Time = s.Time - 1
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
			s.Coins = clampCoins(s.Coins + math.floor(25 * (1.10 ^ (s.Wave - 1))))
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

local function snapshot(s)
	return {
		Coins = math.floor(s.Coins),
		Ore = math.floor(s.Ore),
		Ingots = math.floor(s.Ingots),
		Wave = s.Wave,
		Phase = s.Phase,
		Time = math.max(0, math.floor(s.Time)),
		CoreHp = math.max(0, math.floor(s.CoreHp)),
		CoreMax = CORE_HP,
		Origin = s.Origin,
	}
end

local tickAcc, syncAcc = 0, 0

RunService.Heartbeat:Connect(function(dt)
	if type(dt) ~= "number" or dt ~= dt or dt <= 0 then
		return
	end

	tickAcc = tickAcc + dt
	if tickAcc >= 1 then
		local step = tickAcc
		tickAcc = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			local s = S[plr.UserId]
			if s then
				produce(s, step)
				turrets(s, step)
				moveEnemies(s, step)
				advancePhase(plr, s)
			end
		end
	end

	syncAcc = syncAcc + dt
	if syncAcc >= 0.5 then
		syncAcc = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			local s = S[plr.UserId]
			if s then
				sync:FireClient(plr, snapshot(s))
			end
		end
	end
end)

game:BindToClose(function()
	task.wait(1)
end)

print("[IRONHOLD] Server online.")
]==]

local CLIENT_STUB = [==[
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
]==]

local CONTAINERS = {
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	StarterGui = StarterGui,
}

local FOLDER_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ReplicatedStorage/Ironhold/Config",
	"ReplicatedStorage/Ironhold/Shared",
	"ReplicatedStorage/Ironhold/Remotes",
	"ServerScriptService/Ironhold",
	"ServerScriptService/Ironhold/Services",
	"StarterGui/Ironhold",
	"StarterGui/Ironhold/UI",
}

local ROOT_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ServerScriptService/Ironhold",
	"StarterGui/Ironhold",
}

local REMOTES = { "PlaceBuilding", "UpgradeBuilding", "RemoveBuilding", "RegisterHit", "StateSync" }

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------

local function splitPath(path)
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = part
	end
	return parts
end

local function resolve(path)
	local parts = splitPath(path)
	local containerName = table.remove(parts, 1)
	local container = CONTAINERS[containerName]
	if not container then
		return nil
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			return nil
		end
		current = child
	end
	return current
end

local function resolveOrCreate(path)
	local parts = splitPath(path)
	local containerName = table.remove(parts, 1)
	local container = CONTAINERS[containerName]
	if not container then
		return nil, "unknown container " .. tostring(containerName)
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			child = Instance.new("Folder")
			child.Name = name
			child.Parent = current
		end
		current = child
	end
	return current, nil
end

local function playerScriptsFolder()
	local existing = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "StarterPlayerScripts"
	folder.Parent = StarterPlayer
	return folder
end

local function setScript(parent, name, className, source)
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing:GetAttribute(ATTR) then
			existing.Source = source
			return existing, false
		end
		return nil, false
	end
	local script = Instance.new(className)
	script.Name = name
	script.Source = source
	script:SetAttribute(ATTR, VERSION)
	script.Parent = parent
	return script, true
end

----------------------------------------------------------------
-- Install / remove
----------------------------------------------------------------

local function install()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD install")

	local folders, remotes, created, problems = 0, 0, 0, {}

	-- Detect roots that already exist but are not ours BEFORE creating anything.
	-- Adopting one would let Remove later destroy content the user made themselves.
	local foreign = {}
	for _, path in ipairs(ROOT_PATHS) do
		local existing = resolve(path)
		if existing and not existing:GetAttribute(ATTR) then
			foreign[path] = true
		end
	end

	for _, path in ipairs(FOLDER_PATHS) do
		local folder, err = resolveOrCreate(path)
		if folder then
			folders = folders + 1
		else
			table.insert(problems, path .. ": " .. tostring(err))
		end
	end

	for _, path in ipairs(ROOT_PATHS) do
		if foreign[path] then
			table.insert(problems, path
				.. " already existed and is not plugin-owned; left unmanaged so Remove cannot delete it")
		else
			local root = resolve(path)
			if root then
				root:SetAttribute(ATTR, VERSION)
			end
		end
	end

	local remotesFolder = resolve("ReplicatedStorage/Ironhold/Remotes")
	if remotesFolder then
		for _, name in ipairs(REMOTES) do
			if not remotesFolder:FindFirstChild(name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = remotesFolder
				remotes = remotes + 1
			end
		end
	else
		table.insert(problems, "Remotes folder missing")
	end

	local serverFolder = resolve("ServerScriptService/Ironhold")
	if serverFolder then
		local _, wasCreated = setScript(serverFolder, "Server", "Script", SERVER_STUB)
		if wasCreated then
			created = created + 1
		end
	else
		table.insert(problems, "ServerScriptService/Ironhold missing")
	end

	local controllersParent = playerScriptsFolder()
	local controllers = controllersParent:FindFirstChild("Ironhold")
	if not controllers then
		controllers = Instance.new("Folder")
		controllers.Name = "Ironhold"
		controllers:SetAttribute(ATTR, VERSION)
		controllers.Parent = controllersParent
	end
	local _, clientCreated = setScript(controllers, "Client", "LocalScript", CLIENT_STUB)
	if clientCreated then
		created = created + 1
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	return {
		Folders = folders,
		Remotes = remotes,
		Scripts = created,
		Problems = problems,
	}
end

local function uninstall()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD remove")
	local removed = 0

	for _, path in ipairs(ROOT_PATHS) do
		local root = resolve(path)
		if root and root:GetAttribute(ATTR) then
			root:Destroy()
			removed = removed + 1
		end
	end

	local controllersParent = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local controllers = controllersParent and controllersParent:FindFirstChild("Ironhold")
	if controllers and controllers:GetAttribute(ATTR) then
		controllers:Destroy()
		removed = removed + 1
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	return removed
end

local function installedState()
	local hasRemotes = resolve("ReplicatedStorage/Ironhold/Remotes") ~= nil
	local hasServer = false
	local serverFolder = resolve("ServerScriptService/Ironhold")
	if serverFolder and serverFolder:FindFirstChild("Server") then
		hasServer = true
	end
	local controllersParent = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local controllers = controllersParent and controllersParent:FindFirstChild("Ironhold")
	local hasClient = controllers ~= nil and controllers:FindFirstChild("Client") ~= nil
	return hasRemotes and hasServer and hasClient
end

----------------------------------------------------------------
-- Panel
----------------------------------------------------------------

local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Right,
	true,
	false,
	320, 420,
	280, 320
)

local widget = nil
do
	local ok, result = pcall(function()
		return plugin:CreateDockWidgetPluginGui("IronholdPanel", widgetInfo)
	end)
	if ok then
		widget = result
	end
end

local statusLabel
local logLabel
local logScroll

local function logLine(text)
	print("[IRONHOLD] " .. text)
	if logLabel then
		if logLabel.Text == "" then
			logLabel.Text = text
		else
			logLabel.Text = logLabel.Text .. "\n" .. text
		end
	end
	-- The label grows on the next frame, so defer the scroll or the newest line
	-- stays below the fold and it looks like the install never finished.
	if logScroll then
		task.defer(function()
			logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
		end)
	end
end

local function refreshStatus()
	if not statusLabel then
		return
	end
	if installedState() then
		statusLabel.Text = "Installed - press Play"
		statusLabel.TextColor3 = Color3.fromRGB(126, 211, 140)
	else
		statusLabel.Text = "Not installed in this place"
		statusLabel.TextColor3 = Color3.fromRGB(230, 176, 96)
	end
end

local function runInstall()
	logLine("Installing...")
	local ok, result = pcall(install)
	if not ok then
		logLine("Failed: " .. tostring(result))
		refreshStatus()
		return
	end
	logLine(("Done: %d folders, %d remotes, %d scripts."):format(
		result.Folders, result.Remotes, result.Scripts))
	for _, problem in ipairs(result.Problems) do
		logLine("Warning: " .. problem)
	end
	refreshStatus()
end

local function runUninstall()
	logLine("Removing...")
	local ok, result = pcall(uninstall)
	if ok then
		logLine("Removed " .. tostring(result) .. " folder(s).")
	else
		logLine("Failed: " .. tostring(result))
	end
	refreshStatus()
end

local function buildPanel()
	if not widget then
		warn("[IRONHOLD] Could not create the panel; use the toolbar Install button.")
		return
	end
	widget.Name = "IronholdPanel"
	widget.Title = "IRONHOLD"

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Root"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	rootFrame.BorderSizePixel = 0
	rootFrame.Parent = widget

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = rootFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = rootFrame

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 245, 245)
	title.Text = "IRONHOLD"
	title.LayoutOrder = 1
	title.Parent = rootFrame

	statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextSize = 14
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = ""
	statusLabel.LayoutOrder = 2
	statusLabel.Parent = rootFrame

	local function makeButton(order, text, color)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, 0, 0, 38)
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextSize = 15
		button.TextColor3 = Color3.fromRGB(250, 250, 250)
		button.Text = text
		button.AutoButtonColor = true
		button.LayoutOrder = order
		button.Parent = rootFrame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = button
		return button
	end

	local installButton = makeButton(3, "Install IRONHOLD", Color3.fromRGB(56, 128, 84))
	local removeButton = makeButton(4, "Remove IRONHOLD", Color3.fromRGB(140, 62, 58))

	logScroll = Instance.new("ScrollingFrame")
	logScroll.BackgroundTransparency = 1
	logScroll.Size = UDim2.new(1, 0, 1, -170)
	logScroll.BorderSizePixel = 0
	logScroll.ScrollBarThickness = 4
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	logScroll.LayoutOrder = 5
	logScroll.Parent = rootFrame

	logLabel = Instance.new("TextLabel")
	logLabel.BackgroundTransparency = 1
	logLabel.Size = UDim2.new(1, 0, 0, 0)
	logLabel.AutomaticSize = Enum.AutomaticSize.Y
	logLabel.Font = Enum.Font.Code
	logLabel.TextSize = 12
	logLabel.TextXAlignment = Enum.TextXAlignment.Left
	logLabel.TextYAlignment = Enum.TextYAlignment.Top
	logLabel.TextWrapped = true
	logLabel.TextColor3 = Color3.fromRGB(168, 176, 190)
	logLabel.Text = "Ready."
	logLabel.Parent = logScroll

	installButton.Activated:Connect(runInstall)
	removeButton.Activated:Connect(runUninstall)

	refreshStatus()
end

buildPanel()

----------------------------------------------------------------
-- Toolbar
----------------------------------------------------------------

local toolbar = plugin:CreateToolbar("IRONHOLD")

local panelButton = toolbar:CreateButton("IRONHOLD", "Open or close the IRONHOLD panel", "")
local quickInstall = toolbar:CreateButton("Install", "Install IRONHOLD into this place", "")

panelButton.ClickableWhenViewportHidden = true
quickInstall.ClickableWhenViewportHidden = true

panelButton.Click:Connect(function()
	if widget then
		widget.Enabled = not widget.Enabled
	else
		warn("[IRONHOLD] Panel unavailable; use the Install button.")
	end
end)

quickInstall.Click:Connect(runInstall)

print("[IRONHOLD] Plugin loaded.")
