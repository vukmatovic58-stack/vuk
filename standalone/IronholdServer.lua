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
