--// ===================================================================
--//  BLUFF  |  ServerScriptService/BluffManager
--//  Two seats, one question, one liar.  The server owns the truth, the
--//  lie, the order of the two cards and the score - so a client can lie
--//  about everything except the answer.
--//
--//  A round is: the LIAR is shown the true answer and writes a fake one.
--//  The READER is shown both numbers, shuffled, and picks one.  Reader
--//  right = reader scores.  Reader wrong = liar scores.  First to five.
--// ===================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local function createRemote(name)
	local old = ReplicatedStorage:FindFirstChild(name)
	if old then old:Destroy() end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = ReplicatedStorage
	return r
end

local ActionRemote = createRemote("BluffAction")
local StateRemote = createRemote("BluffState")

--// ---------- rules ----------
local LIE_TIME = 20
local PICK_TIME = 12
local REVEAL_TIME = 7
local INTRO_TIME = 4
local POINTS_TO_WIN = 5
local MAX_ROUNDS = 9

local stage = Workspace:WaitForChild("BluffStage", 30)

--// ---------- the questions ----------
--// Answers are read off the stage at boot, so "how many candles" can never
--// disagree with the candles.  The mixes are deliberate: some answers are
--// odd, some are big, so "round number = lie" is a real tell but a bad rule.
local QUESTIONS = {}

local function buildQuestions()
	local function attr(name, fallback)
		local v = stage and stage:GetAttribute(name)
		if type(v) ~= "number" then return fallback end
		return v
	end
	local parts = 0
	if stage then
		for _, c in ipairs(stage:GetChildren()) do
			if c:IsA("BasePart") then parts = parts + 1 end
		end
	end
	QUESTIONS = {
		{ q = "How many candles are on the table?", a = attr("Candles", 9) },
		{ q = "How many lamps hang above the table?", a = attr("Bulbs", 6) },
		{ q = "How many chairs are at this table?", a = attr("Seats", 2) },
		{ q = "How many panels make up the walls?", a = attr("Panels", 12) },
		{ q = "How wide is the table, in studs?", a = attr("TableWidth", 16) },
		{ q = "How many studs is the ring of lamps across?", a = attr("BulbRingRadius", 11) * 2 },
		{ q = "How many parts is this whole room made of?", a = parts },
		{ q = "How many seconds do you get to write a lie?", a = LIE_TIME },
		{ q = "How many seconds do you get to pick a card?", a = PICK_TIME },
		{ q = "How many seconds does the reveal stay up?", a = REVEAL_TIME },
		{ q = "How many points win the duel?", a = POINTS_TO_WIN },
		{ q = "How many rounds can a duel last at most?", a = MAX_ROUNDS },
		{ q = "How many letters are in the sign above the table?", a = 5 },
		{ q = "How many seats are on the waiting bench?", a = 3 },
		{ q = "How many candles plus lamps are in the room?", a = attr("Candles", 9) + attr("Bulbs", 6) },
	}
end
buildQuestions()

local function pickQuestion()
	local q = QUESTIONS[math.random(1, #QUESTIONS)]
	--// two questions in a row about the same thing is a bad night
	return q.q, q.a
end

--// ---------- seats ----------
local Bot = { bot = true }
local seats = { nil, nil }
local scores = { 0, 0 }
local roundNo = 0
local pending = nil
local matchOn = false
local launched = {}

local stats = {}

local function nameOf(seat)
	local who = seats[seat]
	if not who then return "EMPTY" end
	if who == Bot then return "THE HOUSE" end
	return who.Name
end

local function isBot(seat)
	return seats[seat] == Bot
end

local function humans()
	local out = {}
	for i = 1, 2 do
		local p = seats[i]
		if p and p ~= Bot and p.Parent then table.insert(out, { seat = i, player = p }) end
	end
	return out
end

local function send(seat, ...)
	local p = seats[seat]
	if p and p ~= Bot and p.Parent then
		StateRemote:FireClient(p, ...)
	end
end

local function sendBoth(...)
	for i = 1, 2 do send(i, ...) end
end

local function say(text)
	sendBoth("Toast", text)
end

--// ---------- bodies ----------
local function statsFor(plr)
	local s = stats[plr]
	if not s then
		s = { wins = 0, losses = 0, reads = 0, hits = 0 }
		stats[plr] = s
	end
	return s
end

local function seatCFrame(index)
	local part = stage and stage:FindFirstChild(index == 1 and "SeatA" or "SeatB")
	local pos = part and part.Position or Vector3.new(index == 1 and -9 or 9, 102.4, 0)
	local look = Vector3.new(-pos.X, pos.Y, 0)
	return CFrame.lookAt(pos + Vector3.new(0, 4, 0), look)
end

local function benchCFrame(index)
	return CFrame.lookAt(Vector3.new(-14 + index * 7, 106, 16), Vector3.new(0, 106, 0))
end

local function placeBody(plr, cf)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (char and hum and root) then return end
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(cf)
	hum.WalkSpeed = 0
	hum.JumpPower = 0
end

local function freeBody(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 16
		hum.JumpPower = 50
	end
end

local function launch(plr)
	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	launched[plr] = true
	root.AssemblyLinearVelocity = Vector3.new(math.random(-30, 30), 95, math.random(-30, 30))
	task.delay(2.6, function()
		launched[plr] = nil
		if matchOn and (seats[1] == plr or seats[2] == plr) then
			placeBody(plr, seatCFrame(seats[1] == plr and 1 or 2))
		end
	end)
end

--// ---------- input ----------
local function await(kind, seconds, who)
	pending = { kind = kind, value = nil, who = who }
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if pending and pending.value ~= nil then
			local v = pending.value
			pending = nil
			return v
		end
		task.wait(0.1)
	end
	pending = nil
	return nil
end

ActionRemote.OnServerEvent:Connect(function(player, kind, value)
	if not pending or pending.who ~= player then return end
	if kind ~= pending.kind then return end
	if kind == "Lie" then
		local n = tonumber(value)
		if not n then return end
		n = math.floor(n)
		if n < 0 or n > 9999 then return end
		if n == pending.truth then
			--// a lie that equals the truth is not a lie, it is a free point
			StateRemote:FireClient(player, "Toast", "THAT IS THE TRUTH. LIE.")
			return
		end
		pending.value = n
	elseif kind == "Pick" then
		if value == 1 or value == 2 then pending.value = value end
	end
end)

--// ---------- the bot ----------
local function botLie(truth)
	for _ = 1, 40 do
		local scale = 0.45 + math.random() * 1.15
		local n = math.floor(truth * scale + math.random(-6, 6))
		if n < 0 then n = 0 end
		if n ~= truth and n ~= truth + 1 then return n end
	end
	return truth + 3
end

local function botPick()
	--// a coin flip with a thumb on the scale: the house reads people a
	--// little better than chance so that "beat it" means something
	return math.random() < 0.52 and "correct" or "wrong"
end

--// ---------- one round ----------
local function runRound(liarSeat)
	local readerSeat = (liarSeat == 1) and 2 or 1
	local text, truth = pickQuestion()

	send(liarSeat, "Round", roundNo, text, "LIE", truth)
	send(readerSeat, "Round", roundNo, text, "READ", 0)
	sendBoth("Score", scores[1], scores[2], nameOf(1), nameOf(2), POINTS_TO_WIN)

	local lie = nil
	if isBot(liarSeat) then
		send(readerSeat, "Wait")
		task.wait(math.min(LIE_TIME, 3 + math.random() * 4))
		lie = botLie(truth)
	else
		local raw = await("Lie", LIE_TIME, seats[liarSeat])
		lie = raw
		if lie == nil then
			lie = botLie(truth)
			send(liarSeat, "Toast", "TIME. THE HOUSE WROTE ONE FOR YOU.")
		end
		send(readerSeat, "Wait")
	end

	--// the two cards, shuffled on the server.  The reader never learns
	--// which one came from the liar until the reveal.
	local truthFirst = math.random() < 0.5
	local first = truthFirst and truth or lie
	local second = truthFirst and lie or truth
	local truthIndex = truthFirst and 1 or 2
	send(readerSeat, "Choose", first, second, PICK_TIME)

	local pick = nil
	if isBot(readerSeat) then
		task.wait(1.5 + math.random() * 3)
		local right = botPick() == "correct"
		pick = right and truthIndex or (truthIndex == 1 and 2 or 1)
	else
		pick = await("Pick", PICK_TIME, seats[readerSeat])
		if pick == nil then
			pick = math.random(1, 2)
			send(readerSeat, "Toast", "TIME. THE HOUSE PICKED FOR YOU.")
		end
	end

	local right = pick == truthIndex
	if right then
		scores[readerSeat] = scores[readerSeat] + 1
	else
		scores[liarSeat] = scores[liarSeat] + 1
	end

	local reader = seats[readerSeat]
	if reader and reader ~= Bot then
		local s = statsFor(reader)
		s.reads = s.reads + 1
		if right then s.hits = s.hits + 1 end
	end

	sendBoth("Reveal", truthIndex, first, second, nameOf(liarSeat), nameOf(readerSeat),
		right, scores[1], scores[2])

	--// the loser gets thrown out of their chair.  That is the whole punchline
	--// and it is also the thing a phone camera catches.
	local loserSeat = right and liarSeat or readerSeat
	local loser = seats[loserSeat]
	if loser and loser ~= Bot then launch(loser) end
	sendBoth("Launch", loserSeat)

	task.wait(REVEAL_TIME)
end

--// ---------- one duel ----------
local function readRate(plr)
	local s = statsFor(plr)
	if s.reads == 0 then return 0 end
	return math.floor((s.hits / s.reads) * 100 + 0.5)
end

local function runMatch()
	matchOn = true
	roundNo = 0
	scores[1], scores[2] = 0, 0

	for i = 1, 2 do
		local p = seats[i]
		if p and p ~= Bot then
			placeBody(p, seatCFrame(i))
		end
	end

	for i = 1, 2 do
		local p = seats[i]
		if p and p ~= Bot then
			StateRemote:FireClient(p, "Match", i, nameOf(1), nameOf(2), POINTS_TO_WIN)
		end
	end
	sendBoth("Score", 0, 0, nameOf(1), nameOf(2), POINTS_TO_WIN)
	task.wait(INTRO_TIME)

	while matchOn and scores[1] < POINTS_TO_WIN and scores[2] < POINTS_TO_WIN and roundNo < MAX_ROUNDS do
		roundNo = roundNo + 1
		--// roles alternate, so nobody spends the whole duel as the liar
		runRound((roundNo % 2 == 1) and 1 or 2)
		--// a seat can empty mid-duel: hand it to the house, not to nobody
		for i = 1, 2 do
			local p = seats[i]
			if p and p ~= Bot and not p.Parent then
				seats[i] = Bot
				say("A CHAIR WENT COLD. THE HOUSE SITS DOWN.")
			end
		end
	end

	local winner = nil
	if scores[1] > scores[2] then winner = 1 elseif scores[2] > scores[1] then winner = 2 end
	local wName = winner and nameOf(winner) or "NOBODY"

	for i = 1, 2 do
		local p = seats[i]
		if p and p ~= Bot then
			local s = statsFor(p)
			if winner == i then s.wins = s.wins + 1 else s.losses = s.losses + 1 end
			freeBody(p)
			placeBody(p, benchCFrame(i))
			StateRemote:FireClient(p, "End", wName, scores[1], scores[2], readRate(p), s.wins, s.losses)
		end
	end
	task.wait(6)

	matchOn = false
	seats[1], seats[2] = nil, nil
	pending = nil
end

--// ---------- seating ----------
local function fillSeats()
	local list = Players:GetPlayers()
	for i = 1, 2 do
		if not seats[i] or (seats[i] ~= Bot and not seats[i].Parent) then
			seats[i] = nil
		end
	end
	local used = {}
	for i = 1, 2 do
		if seats[i] and seats[i] ~= Bot then used[seats[i]] = true end
	end
	for i = 1, 2 do
		if not seats[i] then
			for _, p in ipairs(list) do
				if not used[p] then
					seats[i] = p
					used[p] = true
					break
				end
			end
			if not seats[i] then seats[i] = Bot end
		end
	end
end

--// ---------- persistence ----------
local store = nil
pcall(function()
	store = game:GetService("DataStoreService"):GetDataStore("BluffProfiles_v1")
end)

local function keyOf(plr)
	local ok, id = pcall(function() return plr.UserId end)
	if ok and type(id) == "number" and id > 0 then return "b_" .. tostring(id) end
	return nil
end

local function loadStats(plr)
	local s = statsFor(plr)
	if not store then return end
	local key = keyOf(plr)
	if not key then return end
	local ok, data = pcall(function() return store:GetAsync(key) end)
	if ok and type(data) == "table" then
		s.wins = math.max(0, math.floor(tonumber(data.wins) or 0))
		s.losses = math.max(0, math.floor(tonumber(data.losses) or 0))
		s.reads = math.max(0, math.floor(tonumber(data.reads) or 0))
		s.hits = math.max(0, math.floor(tonumber(data.hits) or 0))
	end
end

local function saveStats(plr)
	local s = stats[plr]
	if not s or not store then return end
	local key = keyOf(plr)
	if not key then return end
	pcall(function()
		store:SetAsync(key, { wins = s.wins, losses = s.losses, reads = s.reads, hits = s.hits })
	end)
end

Players.PlayerAdded:Connect(function(plr)
	statsFor(plr)
	task.spawn(function() loadStats(plr) end)
	plr.CharacterAdded:Connect(function()
		task.wait(0.2)
		if not matchOn then
			placeBody(plr, benchCFrame(1))
			freeBody(plr)
		end
	end)
end)
Players.PlayerRemoving:Connect(function(plr)
	saveStats(plr)
	if seats[1] == plr then seats[1] = nil end
	if seats[2] == plr then seats[2] = nil end
	if pending and pending.who == plr then pending = nil end
end)

--// ---------- the loop ----------
task.spawn(function()
	while true do
		if #Players:GetPlayers() == 0 then
			Players.PlayerAdded:Wait()
			task.wait(0.5)
		end
		fillSeats()
		if not (seats[1] or seats[2]) then
			task.wait(1)
		else
			runMatch()
		end
		task.wait(1)
	end
end)

print("[Bluff] manager up: first to " .. POINTS_TO_WIN .. ", " .. #QUESTIONS .. " questions")
