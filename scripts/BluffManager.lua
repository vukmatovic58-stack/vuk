--// ===================================================================
--//  BLUFF  |  ServerScriptService/BluffManager
--//  A studio with three tables.  Sit at one: when both chairs are taken
--//  the duel starts, and the empty chair can be filled by the house.
--//
--//  The server owns the truth, the lie, the shuffle and the score, so a
--//  client can lie about everything except the answer.  It also watches
--//  the liar's hands: every press is a tell, and the tells go live to the
--//  other chair.  Reading those tells is the actual skill of the game.
--// ===================================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local function createRemote(name)
	local old = RS:FindFirstChild(name)
	if old then old:Destroy() end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = RS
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
local WAIT_HUMAN = 25
local TABLE_COUNT = 3

local stage = Workspace:WaitForChild("BluffStage", 30)
local Bot = { house = true }
local stats = {}
local memory = {}

--// ---------- the questions ----------
local function attr(name, fallback)
	local v = stage and stage:GetAttribute(name)
	if type(v) ~= "number" then return fallback end
	return v
end

--// THE ROOM: every answer is countable by walking around the studio
local ROOM_Q = {
	{ q = "How many tables are in the studio?", a = attr("Tables", 3) },
	{ q = "How many chairs are at all the tables together?", a = attr("SeatsAtTables", 6) },
	{ q = "How many light panels are on the back wall?", a = attr("Panels", 16) },
	{ q = "How many bulbs run around the BLUFF sign?", a = attr("Bulbs", 24) },
	{ q = "How many letters are in the sign on the wall?", a = attr("SignLetters", 5) },
	{ q = "How many rows of audience benches are there?", a = attr("BenchRows", 3) },
	{ q = "How many audience seats are there in total?", a = attr("BenchSeats", 18) },
	{ q = "How many lamps hang above the tables?", a = attr("StageLights", 3) },
	{ q = "How many cans light the front of the stage?", a = attr("FloorLights", 8) },
	{ q = "How many pillars hold up the roof?", a = attr("Truss", 4) },
	{ q = "How many studs long is the red carpet?", a = attr("CarpetLength", 74) },
	{ q = "How many parts is the whole studio made of?", a = attr("PartsTotal", 200) },
	{ q = "How wide is one table, in studs?", a = attr("TableWidth", 20) },
}

--// THE RULES: the numbers printed on this game's own clock
local RULE_Q = {
	{ q = "How many seconds do you get to write a lie?", a = LIE_TIME },
	{ q = "How many seconds do you get to pick a card?", a = PICK_TIME },
	{ q = "How many seconds does the reveal stay up?", a = REVEAL_TIME },
	{ q = "How many points win a duel?", a = POINTS_TO_WIN },
	{ q = "How many rounds can one duel last at most?", a = MAX_ROUNDS },
	{ q = "How many tables can be played at the same time?", a = TABLE_COUNT },
}

local MIXED_Q = {}
for _, q in ipairs(ROOM_Q) do table.insert(MIXED_Q, q) end
for _, q in ipairs(RULE_Q) do table.insert(MIXED_Q, q) end

local byTheme = {
	["THE ROOM"] = ROOM_Q,
	["THE RULES"] = RULE_Q,
	["MIXED"] = MIXED_Q,
}

local function pickQuestion(t)
	local pool = byTheme[t.theme] or MIXED_Q
	local q = pool[math.random(1, #pool)]
	--// the same question twice in a row at the same table is a bad night
	if q.q == t.lastQ and #pool > 1 then
		q = pool[(math.random(1, #pool - 1)) % #pool + 1]
	end
	t.lastQ = q.q
	return q.q, q.a
end

--// ---------- tables ----------
local tables = {}
for i = 1, TABLE_COUNT do
	local model = stage and stage:FindFirstChild("Table" .. i)
	tables[i] = {
		i = i,
		theme = (model and model:GetAttribute("Theme")) or "MIXED",
		seats = { nil, nil },
		seatedAt = { 0, 0 },
		scores = { 0, 0 },
		running = false,
		round = 0,
		pending = nil,
		tells = {},
		pressLog = {},
		lastTell = 0,
		houseWanted = false,
		lastQ = nil,
	}
end

local function nameOf(t, seat)
	local who = t.seats[seat]
	if not who then return "EMPTY" end
	if who == Bot then return "THE HOUSE" end
	return who.Name
end

local function isBot(who)
	return who == Bot
end

local function send(t, seat, ...)
	local p = t.seats[seat]
	if p and p ~= Bot and p.Parent then
		StateRemote:FireClient(p, ...)
	end
end

local function sendBoth(t, ...)
	for s = 1, 2 do send(t, s, ...) end
end

local function say(t, text)
	sendBoth(t, "Toast", text)
end

local function seatedHumans(t)
	local n = 0
	for s = 1, 2 do
		local p = t.seats[s]
		if p and p ~= Bot and p.Parent then n = n + 1 end
	end
	return n
end

local function locate(plr)
	for _, t in ipairs(tables) do
		for s = 1, 2 do
			if t.seats[s] == plr then return t, s end
		end
	end
	return nil, nil
end

--// ---------- the lobby board ----------
local GOLD = Color3.fromRGB(255, 200, 60)
local CYAN = Color3.fromRGB(96, 226, 255)

local function statusOf(t)
	local humans = seatedHumans(t)
	local hasBot = false
	for s = 1, 2 do
		if t.seats[s] == Bot then hasBot = true end
	end
	if t.running then return "IN PLAY" end
	if humans == 2 then return "FULL" end
	if humans == 1 then return hasBot and "VS HOUSE" or "1 CHAIR OPEN" end
	return "OPEN"
end

local function updateTags()
	for _, t in ipairs(tables) do
		local model = stage and stage:FindFirstChild("Table" .. t.i)
		local top = model and model:FindFirstChild("Top")
		local tag = top and top:FindFirstChild("Status")
		local label = tag and tag:FindFirstChild("Label")
		if label then
			label.Text = t.theme .. "  ·  " .. statusOf(t)
			label.TextColor3 = (statusOf(t) == "OPEN") and GOLD or CYAN
		end
	end
end

local function updateRanks()
	local board = stage and stage:FindFirstChild("Board")
	local face = board and board:FindFirstChild("Face")
	local ranks = face and face:FindFirstChild("Ranks")
	if not ranks then return end
	local list = {}
	for plr, rec in pairs(stats) do
		if rec.wins > 0 or rec.reads > 0 then
			table.insert(list, { name = plr.Name, wins = rec.wins, reads = rec.reads, hits = rec.hits })
		end
	end
	table.sort(list, function(a, b)
		if a.wins == b.wins then return a.hits > b.hits end
		return a.wins > b.wins
	end)
	local out = "TOP PLAYERS\n"
	if #list == 0 then
		out = out .. "— nobody yet —"
	else
		for i = 1, math.min(3, #list) do
			out = out .. i .. ". " .. list[i].name .. "   " .. list[i].wins .. "W\n"
		end
	end
	if ranks.Text ~= out then ranks.Text = out end
end

local function tableLine(t)
	local status = statusOf(t)
	local who = ""
	if t.running or seatedHumans(t) > 0 then
		who = nameOf(t, 1) .. " vs " .. nameOf(t, 2)
	end
	return t.theme .. "|" .. status .. "|" .. who
end

local function lobbyLine(i)
	local t = tables[i]
	if not t then return "" end
	return tableLine(t)
end

local function broadcastLobby()
	updateTags()
	updateRanks()
	local a, b, c = lobbyLine(1), lobbyLine(2), lobbyLine(3)
	for _, p in ipairs(Players:GetPlayers()) do
		StateRemote:FireClient(p, "Lobby", a, b, c)
	end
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

local function memFor(plr)
	local m = memory[plr]
	if not m then
		m = { lies = {} }
		memory[plr] = m
	end
	return m
end

local function seatPart(t, s)
	local model = stage and stage:FindFirstChild("Table" .. t.i)
	if not model then return nil end
	return model:FindFirstChild(s == 1 and "SeatA" or "SeatB")
end

local function seatCf(t, s)
	local p = seatPart(t, s)
	local pos = p and p.Position or Vector3.new(0, 101, s == 1 and -10 or 6)
	return CFrame.lookAt(pos + Vector3.new(0, 4, 0), Vector3.new(pos.X, pos.Y + 3.5, -2))
end

local LOBBY_CF = CFrame.lookAt(Vector3.new(0, 101, 50), Vector3.new(0, 101, 0))

local function placeBody(plr, cf)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (char and hum and root) then return end
	root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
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

local function toLobby(plr)
	freeBody(plr)
	placeBody(plr, LOBBY_CF)
end

local function launch(t, plr)
	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.new(math.random(-26, 26), 96, math.random(-26, 26))
	task.delay(2.6, function()
		for s = 1, 2 do
			if t.seats[s] == plr and t.running then
				placeBody(plr, seatCf(t, s))
				return
			end
		end
	end)
end

--// ---------- input ----------
local function await(t, kind, seconds, who, truth)
	t.pending = { kind = kind, who = who, truth = truth, value = nil }
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		local p = t.pending
		if not p or p.who ~= who then
			t.pending = nil
			return nil
		end
		if p.value ~= nil then
			local v = p.value
			t.pending = nil
			return v
		end
		task.wait(0.1)
	end
	t.pending = nil
	return nil
end

--// the tells: what the liar's own hands did while they were deciding.
--// These are real events, not flavour text, and they stream to the other
--// chair live - so the reader can watch a mind change in real time.
local function tellText(t, n)
	local log = t.pressLog
	local count = #log
	if count == 1 then
		return "FIRST THOUGHT: " .. tostring(n)
	elseif count == 3 then
		return "CHANGED IT 3 TIMES"
	elseif count == 6 then
		local drift = n - log[1]
		if drift > 0 then
			return "KEPT PUSHING IT UP"
		elseif drift < 0 then
			return "KEPT PULLING IT DOWN"
		end
		return "BOUNCED AROUND AND BACK"
	end
	return nil
end

local function streamTell(t, liarSeat, text)
	local reader = t.seats[3 - liarSeat]
	if not text or not reader or reader == Bot then return end
	if os.clock() - t.lastTell < 1.2 then return end
	t.lastTell = os.clock()
	table.insert(t.tells, text)
	StateRemote:FireClient(reader, "Tell", text)
end

local function patternOf(who)
	if not who or who == Bot then return "THE HOUSE LIES WIDE" end
	local m = memFor(who)
	if #m.lies < 2 then return nil end
	local sum, counted = 0, 0
	for _, pair in ipairs(m.lies) do
		if pair.truth > 0 then
			sum = sum + (pair.lie / pair.truth)
			counted = counted + 1
		end
	end
	if counted == 0 then return nil end
	local ratio = sum / counted
	local dir = "CLOSE TO THE TRUTH"
	if ratio < 0.72 then
		dir = "LOW"
	elseif ratio < 0.92 then
		dir = "A BIT LOW"
	elseif ratio > 1.38 then
		dir = "HIGH"
	elseif ratio > 1.08 then
		dir = "A BIT HIGH"
	end
	return "THEY HAVE LIED " .. dir .. " " .. tostring(#m.lies) .. " TIMES"
end

local function recordLie(who, truth, lie)
	local m = memFor(who)
	table.insert(m.lies, { truth = truth, lie = lie })
	while #m.lies > 6 do table.remove(m.lies, 1) end
end

local function readRate(plr)
	local s = statsFor(plr)
	if s.reads == 0 then return 0 end
	return math.floor((s.hits / s.reads) * 100 + 0.5)
end

--// ---------- seating actions ----------
local function sitAt(plr, index, wantSeat)
	local t = tables[tonumber(index) or 0]
	if not t then return end
	if locate(plr) then return end
	if t.running then
		StateRemote:FireClient(plr, "Toast", "THAT TABLE IS IN PLAY")
		return
	end
	local s = nil
	if wantSeat and not t.seats[wantSeat] then s = wantSeat end
	if not s then
		if not t.seats[1] then
			s = 1
		elseif not t.seats[2] then
			s = 2
		end
	end
	if not s then
		StateRemote:FireClient(plr, "Toast", "BOTH CHAIRS ARE TAKEN")
		return
	end
	t.seats[s] = plr
	t.seatedAt[s] = os.clock()
	placeBody(plr, seatCf(t, s))
	StateRemote:FireClient(plr, "Sit", s, t.i, t.theme, nameOf(t, 1), nameOf(t, 2))
	broadcastLobby()
end

--// every chair in the studio is a real place you can walk up to
for i = 1, TABLE_COUNT do
	local model = stage and stage:FindFirstChild("Table" .. i)
	if model then
		for s = 1, 2 do
			local seat = model:FindFirstChild(s == 1 and "SeatA" or "SeatB")
			local prompt = seat and seat:FindFirstChild("Sit")
			local sig = prompt and prompt.Triggered
			if sig and sig.Connect then
				sig:Connect(function(plr)
					sitAt(plr, i, s)
				end)
			end
		end
	end
end

local function leaveTable(plr, silent)
	local t, s = locate(plr)
	if not t then return end
	if t.pending and t.pending.who == plr then
		t.pending = nil
	end
	t.seats[s] = nil
	t.seatedAt[s] = 0
	if t.running then
		--// mid-duel: the house takes the chair rather than ending the night
		t.seats[s] = Bot
		say(t, "A CHAIR WENT COLD. THE HOUSE SITS DOWN.")
	end
	if not silent then
		toLobby(plr)
		StateRemote:FireClient(plr, "Lobby", lobbyLine(1), lobbyLine(2), lobbyLine(3))
	end
	broadcastLobby()
end

ActionRemote.OnServerEvent:Connect(function(plr, kind, value)
	if kind == "Sit" then
		sitAt(plr, value)
		return
	elseif kind == "Leave" then
		leaveTable(plr)
		return
	elseif kind == "House" then
		local t, s = locate(plr)
		if not t or t.running then return end
		local other = 3 - s
		if not t.seats[other] then
			t.seats[other] = Bot
			StateRemote:FireClient(plr, "Toast", "THE HOUSE SITS DOWN")
			broadcastLobby()
		end
		return
	end

	local t, s = locate(plr)
	if not t or not t.pending or t.pending.who ~= plr then return end
	local pending = t.pending

	if kind == "Press" and pending.kind == "Lie" then
		local n = tonumber(value)
		if not n then return end
		n = math.floor(n)
		if n < 0 or n > 9999 then return end
		table.insert(t.pressLog, n)
		streamTell(t, s, tellText(t, n))
	elseif kind == "Lie" and pending.kind == "Lie" then
		local n = math.floor(tonumber(value) or -1)
		if n < 0 or n > 9999 then return end
		if n == pending.truth then
			--// a lie equal to the truth is a free point: refuse it here too
			StateRemote:FireClient(plr, "Toast", "THAT IS THE TRUTH. LIE.")
			return
		end
		pending.value = n
	elseif kind == "Pick" and pending.kind == "Pick" then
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

local function botPicksRight()
	return math.random() < 0.52
end

--// ---------- one round ----------
local function scoreOut(t)
	sendBoth(t, "Score", t.scores[1], t.scores[2], nameOf(t, 1), nameOf(t, 2), POINTS_TO_WIN, t.round)
end

local function runRound(t, liarSeat)
	local readerSeat = 3 - liarSeat
	local question, truth = pickQuestion(t)
	t.pressLog = {}
	t.tells = {}
	t.lastTell = 0

	send(t, liarSeat, "Round", t.round, question, "LIE", truth, LIE_TIME)
	send(t, readerSeat, "Round", t.round, question, "READ", 0, LIE_TIME)
	scoreOut(t)

	local lie
	if isBot(t.seats[liarSeat]) then
		send(t, readerSeat, "Wait", 4 + math.random() * 5)
		task.wait(2 + math.random() * 3)
		lie = botLie(truth)
	else
		local started = os.clock()
		local raw = await(t, "Lie", LIE_TIME, t.seats[liarSeat], truth)
		lie = raw
		if lie == nil then
			lie = botLie(truth)
			send(t, liarSeat, "Toast", "TIME. THE HOUSE WROTE ONE FOR YOU.")
		end
		local took = os.clock() - started
		if t.running and #t.pressLog > 0 then
			local tail = "LOCKED IT IN AFTER " .. tostring(math.floor(math.max(1, took))) .. "S"
			if took < 4 then
				tail = "WROTE IT IN " .. tostring(math.floor(math.max(1, took))) .. "S - NO HESITATION"
			end
			local readerNow = t.seats[readerSeat]
			if readerNow and readerNow ~= Bot then
				StateRemote:FireClient(readerNow, "Tell", tail)
			end
		end
	end

	--// two cards, shuffled here.  The reader never learns which is which.
	local truthFirst = math.random() < 0.5
	local first = truthFirst and truth or lie
	local second = truthFirst and lie or truth
	local truthIndex = truthFirst and 1 or 2

	send(t, readerSeat, "Choose", first, second, PICK_TIME)
	local pattern = patternOf(t.seats[liarSeat])
	if pattern then
		send(t, readerSeat, "Pattern", pattern)
	end

	local pick
	if isBot(t.seats[readerSeat]) then
		task.wait(1.5 + math.random() * 3)
		pick = botPicksRight() and truthIndex or (3 - truthIndex)
	else
		pick = await(t, "Pick", PICK_TIME, t.seats[readerSeat])
		if pick == nil then
			pick = math.random(1, 2)
			send(t, readerSeat, "Toast", "TIME. THE HOUSE PICKED FOR YOU.")
		end
	end

	local right = pick == truthIndex
	if right then
		t.scores[readerSeat] = t.scores[readerSeat] + 1
	else
		t.scores[liarSeat] = t.scores[liarSeat] + 1
	end

	--// the lie itself, for the memory that makes the next round readable
	if not isBot(t.seats[liarSeat]) then recordLie(t.seats[liarSeat], truth, lie) end

	local reader = t.seats[readerSeat]
	if reader and reader ~= Bot then
		local s = statsFor(reader)
		s.reads = s.reads + 1
		if right then s.hits = s.hits + 1 end
	end

	local leaked = #t.tells > 0 and table.concat(t.tells, "  ·  ") or "NO TELLS LEAKED"
	sendBoth(t, "Reveal", truthIndex, first, second, nameOf(t, liarSeat), nameOf(t, readerSeat),
		right, t.scores[1], t.scores[2], leaked)
	scoreOut(t)

	local loserSeat = right and liarSeat or readerSeat
	local loser = t.seats[loserSeat]
	if loser and loser ~= Bot then launch(t, loser) end
	sendBoth(t, "Launch", loserSeat)

	task.wait(REVEAL_TIME)
end

local function spotlight(plr)
	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local centre = root.Position
	local bits = {}
	for i = 1, 16 do
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.9, 0.9, 0.9)
		p.Anchored = true
		p.CanCollide = false
		p.Material = Enum.Material.Neon
		p.Color = (i % 2 == 0) and GOLD or CYAN
		p.Transparency = 0.1
		local ang = i * (math.pi * 2 / 16)
		p.Position = centre + Vector3.new(math.cos(ang) * 4, 3, math.sin(ang) * 4)
		p.Parent = Workspace
		table.insert(bits, p)
	end
	task.spawn(function()
		for _ = 1, 34 do
			for _, p in ipairs(bits) do
				if p.Parent then
					p.Position = p.Position + Vector3.new(0, 0.8, 0)
					p.Transparency = math.min(1, p.Transparency + 0.028)
				end
			end
			task.wait(0.06)
		end
		for _, p in ipairs(bits) do p:Destroy() end
	end)
end

--// ---------- one duel ----------
local function runMatch(t)
	t.running = true
	t.round = 0
	t.scores = { 0, 0 }

	for s = 1, 2 do
		local p = t.seats[s]
		if p and p ~= Bot then placeBody(p, seatCf(t, s)) end
	end
	for s = 1, 2 do
		local p = t.seats[s]
		if p and p ~= Bot then
			StateRemote:FireClient(p, "Match", s, t.i, t.theme, nameOf(t, 1), nameOf(t, 2), POINTS_TO_WIN)
		end
	end
	scoreOut(t)
	broadcastLobby()
	task.wait(INTRO_TIME)

	while t.running and t.scores[1] < POINTS_TO_WIN and t.scores[2] < POINTS_TO_WIN and t.round < MAX_ROUNDS do
		t.round = t.round + 1
		for s = 1, 2 do
			local p = t.seats[s]
			if p and p ~= Bot and not p.Parent then
				t.seats[s] = Bot
				say(t, "A CHAIR WENT COLD. THE HOUSE SITS DOWN.")
			end
		end
		runRound(t, (t.round % 2 == 1) and 1 or 2)
	end

	local winner = nil
	if t.scores[1] > t.scores[2] then
		winner = 1
	elseif t.scores[2] > t.scores[1] then
		winner = 2
	end
	local winnerName = winner and nameOf(t, winner) or "NOBODY"

	for s = 1, 2 do
		local p = t.seats[s]
		if p and p ~= Bot then
			local rec = statsFor(p)
			if winner == s then
				rec.wins = rec.wins + 1
			else
				rec.losses = rec.losses + 1
			end
			StateRemote:FireClient(p, "End", winnerName, t.scores[1], t.scores[2], readRate(p),
				rec.wins, rec.losses, patternOf(p) or "NO PATTERN YET")
			if winner == s then spotlight(p) end
			freeBody(p)
		end
	end
	task.wait(7)

	for s = 1, 2 do
		local p = t.seats[s]
		if p and p ~= Bot then
			toLobby(p)
			StateRemote:FireClient(p, "Lobby", lobbyLine(1), lobbyLine(2), lobbyLine(3))
		end
	end
	t.seats[1], t.seats[2] = nil, nil
	t.seatedAt[1], t.seatedAt[2] = 0, 0
	t.pending = nil
	t.houseWanted = false
	t.running = false
	broadcastLobby()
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
	task.spawn(function()
		plr.CharacterAdded:Wait()
		task.wait(0.3)
		if not locate(plr) then toLobby(plr) end
		StateRemote:FireClient(plr, "Lobby", lobbyLine(1), lobbyLine(2), lobbyLine(3))
	end)
	plr.CharacterAdded:Connect(function()
		task.wait(0.3)
		if not locate(plr) then toLobby(plr) end
	end)
end)

Players.PlayerRemoving:Connect(function(plr)
	saveStats(plr)
	leaveTable(plr, true)
	stats[plr] = nil
	memory[plr] = nil
end)

--// ---------- the supervisor ----------
--// One loop owns the tables: it drops players who left, lets the house take
--// a lonely chair, and starts a duel the moment both chairs are full.
task.spawn(function()
	while true do
		task.wait(0.5)
		for _, t in ipairs(tables) do
			if not t.running then
				for s = 1, 2 do
					local p = t.seats[s]
					if p and p ~= Bot and not p.Parent then
						t.seats[s] = nil
						t.seatedAt[s] = 0
					end
				end

				local lonely = (t.seats[1] and not t.seats[2]) or (t.seats[2] and not t.seats[1])
				if lonely then
					local since = math.max(t.seatedAt[1] or 0, t.seatedAt[2] or 0)
					if t.houseWanted or (since > 0 and os.clock() - since > WAIT_HUMAN) then
						t.houseWanted = false
						if not t.seats[1] then
							t.seats[1] = Bot
							t.seatedAt[1] = os.clock()
						else
							t.seats[2] = Bot
							t.seatedAt[2] = os.clock()
						end
						say(t, "THE HOUSE SITS DOWN")
						broadcastLobby()
					end
				end

				if t.seats[1] and t.seats[2] then
					t.running = true
					task.spawn(runMatch, t)
				end
			end
		end
	end
end)

task.spawn(function()
	task.wait(1)
	broadcastLobby()
end)

print("[Bluff] manager up: " .. TABLE_COUNT .. " tables, first to " .. POINTS_TO_WIN ..
	", " .. (#ROOM_Q + #RULE_Q) .. " questions")
