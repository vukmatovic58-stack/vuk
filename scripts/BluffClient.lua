--// ===================================================================
--//  BLUFF  |  StarterPlayer/StarterPlayerScripts/BluffClient
--//  All the interface.  Built for a phone first: nothing the player must
--//  touch sits in the bottom third, every target is 64px or bigger, and
--//  every tap answers with a sound and a colour.
--// ===================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local ActionRemote = ReplicatedStorage:WaitForChild("BluffAction", 30)
local StateRemote = ReplicatedStorage:WaitForChild("BluffState", 30)

local INK = Color3.fromRGB(20, 16, 26)
local PAPER = Color3.fromRGB(238, 232, 214)
local NEON = Color3.fromRGB(255, 92, 72)
local MINT = Color3.fromRGB(122, 255, 190)
local GOLD = Color3.fromRGB(255, 208, 90)
local DIM = Color3.fromRGB(150, 140, 160)

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do inst[k] = v end
	if parent then inst.Parent = parent end
	return inst
end

local function corner(inst, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, inst)
end

local function stroke(inst, col, trans, thick)
	return new("UIStroke", { Color = col, Transparency = trans or 0.3, Thickness = thick or 2 }, inst)
end

local function tween(inst, time, props, style)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function blip(pitch, vol)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/clickfast.wav"
	s.Volume = vol or 0.35
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2)
end

--// ---------- state ----------
local st = {
	matchOn = false,
	seat = 1,
	role = "READ",
	phase = "idle",
	value = 0,
	truth = 0,
	lieSent = false,
	deadline = 0,
	total = 0,
}

--// ---------- shell ----------
local gui = new("ScreenGui", {
	Name = "BluffHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, playerGui)

local topBar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 58),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
}, gui)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 16),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, topBar)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, topBar)

local title = new("TextLabel", {
	Size = UDim2.fromOffset(120, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = NEON,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "BLUFF",
	LayoutOrder = 1,
}, topBar)

local roundLabel = new("TextLabel", {
	Size = UDim2.fromOffset(140, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	LayoutOrder = 2,
}, topBar)

local scoreLabel = new("TextLabel", {
	Size = UDim2.new(1, -300, 0, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = PAPER,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "",
	LayoutOrder = 3,
}, topBar)

--// the question lives in the top third: on a phone the bottom third is thumbs
local questionCard = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(660, 74),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
corner(questionCard, 14)
stroke(questionCard, NEON, 0.35)

local questionText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = PAPER,
	TextWrapped = true,
	Text = "",
}, questionCard)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, questionCard)

--// ---------- liar panel ----------
local liarPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.56),
	Size = UDim2.fromOffset(680, 330),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)

local truthChip = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(420, 48),
	BackgroundColor3 = Color3.fromRGB(16, 44, 32),
	BorderSizePixel = 0,
}, liarPanel)
corner(truthChip, 12)
stroke(truthChip, MINT, 0.25)
local truthText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = MINT,
	Text = "THE TRUTH IS 0",
}, truthChip)

local valueBox = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.19),
	Size = UDim2.fromOffset(300, 96),
	BackgroundColor3 = Color3.fromRGB(30, 24, 38),
	BorderSizePixel = 0,
}, liarPanel)
corner(valueBox, 16)
stroke(valueBox, NEON, 0.2)
local valueText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 62,
	TextColor3 = NEON,
	Text = "0",
}, valueBox)

local stepRow = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 76),
	BackgroundTransparency = 1,
}, liarPanel)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 10),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, stepRow)

local function stepButton(label, delta, order)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(128, 72),
		BackgroundColor3 = Color3.fromRGB(40, 32, 50),
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		TextColor3 = PAPER,
		Text = label,
		LayoutOrder = order,
	}, stepRow)
	corner(b, 14)
	stroke(b, NEON, 0.55, 1.5)
	b.Activated:Connect(function()
		st.value = math.clamp(st.value + delta, 0, 9999)
		valueText.Text = tostring(st.value)
		blip(delta > 0 and 1.25 or 0.85, 0.25)
	end)
	return b
end

stepButton("-10", -10, 1)
stepButton("-1", -1, 2)
stepButton("+1", 1, 3)
stepButton("+10", 10, 4)

local sendButton = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.77),
	Size = UDim2.fromOffset(560, 76),
	BackgroundColor3 = NEON,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = INK,
	Text = "SEND THE LIE",
}, liarPanel)
corner(sendButton, 16)

--// ---------- reader panel ----------
local readPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.58),
	Size = UDim2.fromOffset(720, 300),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)

local waitText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextColor3 = DIM,
	Text = "THEY ARE WRITING THEIR LIE...",
}, readPanel)

local cardRow = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
}, readPanel)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 22),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, cardRow)

local cards = {}
for i = 1, 2 do
	local c = new("TextButton", {
		Size = UDim2.fromOffset(320, 200),
		BackgroundColor3 = Color3.fromRGB(34, 28, 44),
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.Code,
		TextSize = 68,
		TextColor3 = PAPER,
		Text = "0",
		LayoutOrder = i,
	}, cardRow)
	corner(c, 18)
	stroke(c, NEON, 0.5, 2)
	cards[i] = c
	c.Activated:Connect(function()
		if st.phase ~= "choose" then return end
		st.phase = "waiting"
		cardRow.Visible = false
		waitText.Visible = true
		waitText.Text = "YOU PICKED " .. c.Text
		blip(1.4, 0.4)
		ActionRemote:FireServer("Pick", i)
	end)
end

--// ---------- reveal ----------
local revealPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -30),
	Size = UDim2.fromOffset(680, 96),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
corner(revealPanel, 16)
stroke(revealPanel, GOLD, 0.35)
local revealTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = GOLD,
	Text = "",
}, revealPanel)
local revealSub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 44),
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 15,
	TextColor3 = DIM,
	Text = "",
}, revealPanel)

--// ---------- timer ----------
local timerTrack = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 156),
	Size = UDim2.fromOffset(660, 6),
	BackgroundColor3 = Color3.fromRGB(46, 38, 56),
	BorderSizePixel = 0,
	Visible = false,
}, gui)
corner(timerTrack, 3)
local timerFill = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = MINT,
	BorderSizePixel = 0,
}, timerTrack)
corner(timerFill, 3)

--// ---------- toast ----------
local toast = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 176),
	Size = UDim2.fromOffset(700, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 17,
	TextColor3 = NEON,
	Text = "",
}, gui)

local function say(text)
	toast.Text = text
	toast.TextTransparency = 0
	task.delay(2.4, function()
		tween(toast, 0.4, { TextTransparency = 1 })
	end)
end

--// ---------- end card ----------
local endPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(520, 300),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
corner(endPanel, 20)
stroke(endPanel, GOLD, 0.25)
local endTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 40),
	Size = UDim2.new(1, 0, 0, 54),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 40,
	TextColor3 = GOLD,
	Text = "",
}, endPanel)
local endSub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 110),
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = PAPER,
	Text = "",
}, endPanel)
local endFoot = new("TextLabel", {
	Position = UDim2.fromOffset(0, 170),
	Size = UDim2.new(1, 0, 0, 80),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 16,
	TextColor3 = DIM,
	TextWrapped = true,
	Text = "",
}, endPanel)

--// ---------- phases ----------
local function setPhase(p)
	st.phase = p
	liarPanel.Visible = (p == "lie")
	readPanel.Visible = (p == "wait" or p == "choose")
	questionCard.Visible = (p ~= "idle" and p ~= "end")
	timerTrack.Visible = (p == "lie" or p == "choose")
	if p ~= "choose" and p ~= "wait" then
		cardRow.Visible = false
		waitText.Visible = true
	end
	if p == "choose" then
		cardRow.Visible = true
		waitText.Visible = false
	end
	if p == "reveal" then
		revealPanel.Visible = true
	else
		revealPanel.Visible = false
	end
	if p == "end" then
		endPanel.Visible = true
	else
		endPanel.Visible = false
	end
end

--// ---------- camera ----------
local function seatCamera(seat)
	local base = Vector3.new(seat == 1 and -9 or 9, 108.4, 11)
	local look = Vector3.new(0, 105.4, 0)
	return CFrame.lookAt(base, look)
end

local shakeUntil = 0
RunService.RenderStepped:Connect(function()
	if not st.matchOn then return end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local cf = seatCamera(st.seat)
	local now = os.clock()
	if now < shakeUntil then
		local k = (shakeUntil - now) * 2.2
		cf = cf * CFrame.new(math.random(-3, 3) * 0.09 * k, math.random(-3, 3) * 0.09 * k, 0)
	end
	camera.CFrame = cf
end)

--// ---------- messages ----------
StateRemote.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g)
	if kind == "Match" then
		st.matchOn = true
		st.seat = tonumber(a) or 1
		st.lieSent = false
		endPanel.Visible = false
		scoreLabel.Text = string.upper(tostring(b) or "") .. "  vs  " .. string.upper(tostring(c) or "")
		setPhase("idle")
		toast.Text = "SIT DOWN. THE TABLE IS SET."
		toast.TextTransparency = 0
		blip(0.8, 0.5)
	elseif kind == "Round" then
		local roundNo, text, role, truth, dur = a, b, c, d, e
		st.role = role
		st.truth = tonumber(truth) or 0
		st.total = tonumber(dur) or 0
		st.deadline = os.clock() + st.total
		st.lieSent = false
		questionText.Text = string.upper(tostring(text) or "")
		roundLabel.Text = "ROUND " .. tostring(roundNo)
		if role == "LIE" then
			truthText.Text = "THE TRUTH IS " .. tostring(st.truth) .. "  -  LIE"
			st.value = math.clamp(st.truth + math.random(-9, 9) + 6, 0, 9999)
			if st.value == st.truth then st.value = st.truth + 5 end
			valueText.Text = tostring(st.value)
			setPhase("lie")
			blip(0.9, 0.4)
		else
			setPhase("wait")
			waitText.Text = "THEY ARE WRITING THEIR LIE..."
			blip(1.1, 0.3)
		end
	elseif kind == "Wait" then
		if st.phase ~= "choose" then
			setPhase("wait")
			waitText.Text = "THEY ARE WRITING THEIR LIE..."
		end
	elseif kind == "Choose" then
		local n1, n2, dur = a, b, c
		st.total = tonumber(dur) or 0
		st.deadline = os.clock() + st.total
		cards[1].Text = tostring(n1)
		cards[2].Text = tostring(n2)
		cards[1].BackgroundColor3 = Color3.fromRGB(34, 28, 44)
		cards[2].BackgroundColor3 = Color3.fromRGB(34, 28, 44)
		stroke(cards[1], NEON, 0.5, 2)
		stroke(cards[2], NEON, 0.5, 2)
		setPhase("choose")
		blip(1.0, 0.4)
	elseif kind == "Reveal" then
		local truthIndex, n1, n2, liarName, readerName, right = a, b, c, d, e, f
		setPhase("reveal")
		if cards[1] then
			cards[1].Text = tostring(n1)
			cards[2].Text = tostring(n2)
			cards[1].BackgroundColor3 = (truthIndex == 1) and Color3.fromRGB(20, 70, 50) or Color3.fromRGB(70, 22, 26)
			cards[2].BackgroundColor3 = (truthIndex == 2) and Color3.fromRGB(20, 70, 50) or Color3.fromRGB(70, 22, 26)
		end
		if right then
			revealTitle.Text = "YOU READ THEM"
			revealTitle.TextColor3 = MINT
		else
			revealTitle.Text = "YOU WERE LIED TO"
			revealTitle.TextColor3 = NEON
		end
		revealSub.Text = string.upper(tostring(liarName) or "?") .. " WROTE THE LIE   ·   THE TRUTH WAS " ..
			tostring(truthIndex == 1 and n1 or n2)
		blip(right and 1.5 or 0.6, 0.45)
	elseif kind == "Score" then
		local s1, s2, n1, n2, target = a, b, c, d, e
		scoreLabel.Text = string.upper(tostring(n1)) .. " " .. tostring(s1) .. "   —   " ..
			tostring(s2) .. " " .. string.upper(tostring(n2)) .. "   ·  FIRST TO " .. tostring(target)
	elseif kind == "Launch" then
		shakeUntil = os.clock() + 0.7
	elseif kind == "Toast" then
		say(tostring(a) or "")
	elseif kind == "End" then
		local winner, s1, s2, rate, wins, losses = a, b, c, d, e, f
		st.matchOn = false
		camera.CameraType = Enum.CameraType.Custom
		setPhase("end")
		local mine = tostring(player.Name)
		if string.upper(tostring(winner)) == string.upper(mine) then
			endTitle.Text = "YOU WIN"
			endTitle.TextColor3 = MINT
		else
			endTitle.Text = string.upper(tostring(winner)) .. " WINS"
			endTitle.TextColor3 = NEON
		end
		endSub.Text = tostring(s1) .. "  —  " .. tostring(s2)
		endFoot.Text = "LIES READ: " .. tostring(rate) .. "%   ·   RECORD " ..
			tostring(wins or 0) .. "W " .. tostring(losses or 0) .. "L\n"
		blip(1.2, 0.5)
	end
end)

--// ---------- local controls ----------
local function submitLie()
	if st.phase ~= "lie" then return end
	local n = math.floor(st.value)
	if n == st.truth then
		say("THAT IS THE TRUTH. PICK ANOTHER NUMBER.")
		blip(0.5, 0.5)
		return
	end
	st.phase = "wait"
	liarPanel.Visible = false
	questionCard.Visible = true
	say("LIE SENT. NOW WATCH THEM.")
	blip(1.3, 0.45)
	ActionRemote:FireServer("Lie", n)
end

sendButton.Activated:Connect(submitLie)

--// the timer bar: green, then red under two seconds
RunService.RenderStepped:Connect(function()
	if not timerTrack.Visible or st.total <= 0 then return end
	local left = math.max(0, st.deadline - os.clock())
	local frac = math.clamp(left / st.total, 0, 1)
	timerFill.Size = UDim2.fromScale(frac, 1)
	if frac < 0.25 then
		timerFill.BackgroundColor3 = NEON
	else
		timerFill.BackgroundColor3 = MINT
	end
end)

setPhase("idle")
print("[Bluff] client ready")
