local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")

local function roundFolder()
	return WS:FindFirstChild("RoundItems")
end

local function plrAt(i) return _players[i or 1] end

local function humanoid(i)
	local plr = plrAt(i)
	return plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
end

local function root(i)
	local plr = plrAt(i)
	return plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
end

_roundItemCount = function()
	local f = roundFolder()
	return f and #f:GetChildren() or 0
end

_pickupCount = function()
	local f = WS:FindFirstChild("Pickups")
	return f and #f:GetChildren() or 0
end

_inRoundCount = function()
	local n = 0
	for _, p in ipairs(_players) do
		if p:GetAttribute("InRound") then n = n + 1 end
	end
	return n
end

_watcherParented = function()
	local w = WS:FindFirstChild("TheWatcher")
	return w ~= nil and w.Parent ~= nil
end

_watcherPos = function()
	local w = WS:FindFirstChild("TheWatcher")
	local torso = w and w:FindFirstChild("Torso")
	if not torso or not torso.CFrame then return nil end
	local p = torso.CFrame.Position
	return { p.X, p.Y, p.Z }
end

_touchBeacon = function(index)
	local f = roundFolder()
	if not f then return "noroundfolder" end
	local pad = f:FindFirstChild("FinishBeacon")
	if not pad then return "nobeacon" end
	local hrp = root(index or 1)
	if not hrp then return "noroot" end
	pad.__signals.Touched:Fire(hrp)
	return true
end

local function findCoin()
	local f = WS:FindFirstChild("Pickups")
	if not f then return nil end
	for _, c in ipairs(f:GetChildren()) do
		local probe = c:FindFirstChild("Touch")
		if probe then return c, probe end
	end
	return nil
end

_pickCoin = function(index)
	local coin, probe = findCoin()
	if not coin then return "nopickups" end
	local hrp = root(index or 1)
	if not hrp then return "noroot" end
	probe.__signals.Touched:Fire(hrp)
	return true
end

local function stat(i, name)
	local ls = plrAt(i):FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name)
	return v and v.Value
end

_coins = function(i) return stat(i or 1, "Coins") or 0 end
_wins = function(i) return stat(i or 1, "Wins") or 0 end

_health = function(i)
	local hum = humanoid(i)
	return hum and hum.Health or -1
end

_playerY = function(i)
	local hrp = root(i)
	return hrp and hrp.Position.Y or -1
end

_holderName = function()
	local last = nil
	for _, e in ipairs(_log()) do
		if e.name == "HeartbeatEvent" then last = e.arg1 end
	end
	return last
end

_grabStarts = function()
	local n = 0
	for _, e in ipairs(_log()) do
		if e.name == "GrabEvent" and e.arg1 == "Start" then n = n + 1 end
	end
	return n
end

_escapeGrab = function(index)
	local ev = RS:FindFirstChild("GrabEvent")
	if ev then ev.__signals.OnServerEvent:Fire(plrAt(index or 1), "Escape") end
end

_walkIntoWatcher = function(index)
	local pos = _watcherPos()
	local hrp = root(index or 1)
	if not pos or not hrp then return false end
	hrp.Position = Vector3.new(pos[1], 5, pos[3])
	return true
end

_kill = function(index)
	local hum = humanoid(index)
	if hum then hum:TakeDamage(200) end
end

_reviveAll = function()
	for i = 1, #_players do
		local hum = humanoid(i)
		if hum then hum.Health = 100 end
		plrAt(i):SetAttribute("InRound", true)
	end
end

_finaleKinds = function()
	local out = {}
	for _, e in ipairs(_log()) do
		if e.name == "FinaleEvent" then table.insert(out, tostring(e.arg1)) end
	end
	return table.concat(out, ",")
end

_popups = function()
	local out = {}
	for _, e in ipairs(_log()) do
		if e.name == "PopupEvent" then table.insert(out, tostring(e.arg1)) end
	end
	return table.concat(out, " | ")
end

_setVelocity = function(i, v)
	local hrp = root(i)
	if hrp then hrp.AssemblyLinearVelocity = Vector3.new(v, 0, 0) end
end

_lastPopup = function()
	local last = nil
	for _, e in ipairs(_log()) do
		if e.name == "PopupEvent" then last = tostring(e.arg1) end
	end
	return last
end

_closeTutorial = function()
	local ev = RS:FindFirstChild("TutorialEvent")
	if not ev then return false end
	for _, p in ipairs(_players) do
		ev.__signals.OnServerEvent:Fire(p, "Done")
	end
	return true
end

--// the mock has no respawn timer: a dead body stays dead for ever, so the
--// probe puts it back on its feet between rounds the way Roblox would
_healAll = function()
	for i = 1, #_players do
		local hum = humanoid(i)
		if hum and hum.Health <= 0 then hum.Health = 100 end
	end
end

--// ===================================================================
--//  ECHO 5.x  |  doors, the one clap, the director
--// ===================================================================
_gateCount = function()
	local arena = game:GetService("Workspace"):FindFirstChild("HouseMap")
	local n = 0
	if arena then
		for _, c in ipairs(arena:GetChildren()) do
			if string.sub(c.Name, 1, 5) == "Gate_" then n = n + 1 end
		end
	end
	return n
end

_gateShut = function(i)
	local arena = game:GetService("Workspace"):FindFirstChild("HouseMap")
	local g = arena and arena:FindFirstChild("Gate_" .. tostring(i))
	if not g then return nil end
	return g.CanCollide
end

_gateY = function(i)
	local arena = game:GetService("Workspace"):FindFirstChild("HouseMap")
	local g = arena and arena:FindFirstChild("Gate_" .. tostring(i))
	if not g then return nil end
	return g.Position.Y
end

_movePlayerNearGate = function(i, gateIndex)
	local z = ({ -72, -152, -232 })[gateIndex or 1]
	local root = root(i)
	if root and z then root.Position = Vector3.new(0, 5, z + 8) end
	return z ~= nil
end

_slamDoor = function(i)
	local ev = RS:FindFirstChild("EchoEvent")
	if not ev then return false end
	ev.__signals.OnServerEvent:Fire(_players[i], "Gate")
	return true
end

_clap = function(i)
	local ev = RS:FindFirstChild("EchoEvent")
	if not ev then return false end
	ev.__signals.OnServerEvent:Fire(_players[i], "Clap", Vector3.new(0, 0, -1))
	return true
end

_directorActs = function()
	local out = {}
	for _, e in ipairs(_log()) do
		if e.name == "DirectorEvent" then out[#out + 1] = tonumber(e.arg1) end
	end
	return out
end

_sanctuaryExists = function()
	local rf = game:GetService("Workspace"):FindFirstChild("RoundItems")
	if not rf then return false end
	return rf:FindFirstChild("SanctuaryFloor") ~= nil
end
