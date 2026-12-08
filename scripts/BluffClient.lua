--// ===================================================================
--//  BLUFF  |  StarterPlayer/StarterPlayerScripts/BluffClient
--//  Phone-first interface for a game show: a lobby board to pick a table,
--//  a liar pad, two cards, and a live feed of the other player's tells.
--//  Nothing you must touch sits in the bottom third of the screen, and
--//  every panel scales itself down to fit a phone.
--// ===================================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera
local stage = Workspace:FindFirstChild("BluffStage")
local ActionRemote = nil
local StateRemote = nil

local function getStage()
	if not stage then
		stage = Workspace:FindFirstChild("BluffStage")
	end
	return stage
end

local function fire(kind, value)
	if ActionRemote then
		ActionRemote:FireServer(kind, value)
	end
end

local INK = Color3.fromRGB(16, 20, 44)
local INK2 = Color3.fromRGB(26, 32, 66)
local PAPER = Color3.fromRGB(244, 240, 228)
local GOLD = Color3.fromRGB(255, 200, 60)
local MINT = Color3.fromRGB(110, 240, 190)
local RED = Color3.fromRGB(230, 70, 76)
local CYAN = Color3.fromRGB(96, 226, 255)
local DIM = Color3.fromRGB(150, 156, 180)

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
	s.Volume = vol or 0.3
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2)
end

--// ---------- state ----------
local st = {
	phase = "lobby",
	seat = 1,
	tableIndex = 0,
	theme = "",
	role = "READ",
	value = 0,
	truth = 0,
	total = 0,
	deadline = 0,
	target = 5,
	scores = { 0, 0 },
	names = { "", "" },
	rows = {},
	tells = {},
	me = string.upper(player.Name),
}

--// ---------- responsive panels ----------
local fits = {}

local function fit(inst, w, h)
	inst.Size = UDim2.fromOffset(w, h)
	local sc = new("UIScale", {}, inst)
	table.insert(fits, { inst = inst, w = w, h = h, sc = sc })
	return sc
end

local lastVp = Vector2.new(0, 0)

local function viewport()
	local vp = camera and camera.ViewportSize
	if vp and vp.X and vp.X > 0 then return vp end
	return Vector2.new(1280, 720)
end

local function refit()
	local vp = viewport()
	for _, f in ipairs(fits) do
		local s = math.min(1, (vp.X * 0.94) / f.w, (vp.Y * 0.86) / f.h)
		f.sc.Scale = math.max(0.4, s)
	end
end

--// ---------- shell ----------
local gui = new("ScreenGui", {
	Name = "BluffHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, playerGui)

local topBar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 56),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Visible = false,
}, gui)

local wordmark = new("TextLabel", {
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.fromOffset(110, 56),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "BLUFF",
}, topBar)

local themeChip = new("TextLabel", {
	Position = UDim2.fromOffset(126, 14),
	Size = UDim2.fromOffset(160, 28),
	BackgroundColor3 = INK2,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CYAN,
	Text = "",
}, topBar)
corner(themeChip, 14)

local linkLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -100, 0.5, 0),
	Size = UDim2.fromOffset(160, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "CONNECTING...",
}, topBar)

local leaveBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(76, 40),
	BackgroundColor3 = Color3.fromRGB(56, 40, 52),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = DIM,
	Text = "LEAVE",
}, topBar)
corner(leaveBtn, 10)

--// score pips: five dots a side, readable at a glance
local scoreBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 62),
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)

local pipLabels = {}
local pipDots = { {}, {} }
for side = 1, 2 do
	local isLeft = side == 1
	pipLabels[side] = new("TextLabel", {
		AnchorPoint = Vector2.new(isLeft and 1 or 0, 0.5),
		Position = UDim2.new(isLeft and 0.5 or 0.5, isLeft and -8 or 8, 0.5, 0),
		Size = UDim2.fromOffset(130, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = PAPER,
		TextXAlignment = isLeft and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		Text = "",
	}, scoreBar)
	for i = 1, 5 do
		pipDots[side][i] = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (isLeft and -1 or 1) * (18 + (i - 1) * 22), 0.5, 0),
			Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = INK2,
			BorderSizePixel = 0,
		}, scoreBar)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, pipDots[side][i])
	end
end

--// ---------- lobby board ----------
local lobbyPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.46),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Visible = true,
}, gui)
fit(lobbyPanel, 560, 460)
corner(lobbyPanel, 18)
stroke(lobbyPanel, GOLD, 0.4)

local lobbyTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 18),
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 34,
	TextColor3 = GOLD,
	Text = "PICK A TABLE",
}, lobbyPanel)

local lobbySub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 60),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = DIM,
	Text = "Walk up and press E, or tap SIT. Two chairs, one liar.",
}, lobbyPanel)

local rowFrames = {}
local rowName = {}
local rowStatus = {}
local rowWho = {}
local rowBtns = {}

for i = 1, 3 do
	local row = new("Frame", {
		Position = UDim2.fromOffset(20, 96 + (i - 1) * 88),
		Size = UDim2.new(1, -40, 0, 76),
		BackgroundColor3 = INK2,
		BorderSizePixel = 0,
	}, lobbyPanel)
	corner(row, 12)
	stroke(row, CYAN, 0.72, 1.5)
	rowFrames[i] = row

	rowName[i] = new("TextLabel", {
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.fromOffset(230, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		TextColor3 = PAPER,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "TABLE " .. i,
	}, row)

	rowStatus[i] = new("TextLabel", {
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(230, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = MINT,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "OPEN",
	}, row)

	rowWho[i] = new("TextLabel", {
		Position = UDim2.fromOffset(258, 36),
		Size = UDim2.new(1, -380, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = DIM,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, row)

	rowBtns[i] = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(104, 52),
		BackgroundColor3 = GOLD,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextColor3 = INK,
		Text = "SIT",
	}, row)
	corner(rowBtns[i], 10)
end

local lobbyFoot = new("TextLabel", {
	Position = UDim2.new(0, 16, 1, -58),
	Size = UDim2.new(1, -32, 0, 44),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = DIM,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Liar writes a number. Reader picks which card is real. First to 5 wins - the loser leaves their chair.",
}, lobbyPanel)

for i = 1, 3 do
	rowBtns[i].Activated:Connect(function()
		blip(1.1, 0.4)
		fire("Sit", i)
	end)
end

--// ---------- seated, waiting ----------
local waitPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.46),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
fit(waitPanel, 520, 340)
corner(waitPanel, 18)
stroke(waitPanel, CYAN, 0.4)

local waitTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 34),
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 28,
	TextColor3 = PAPER,
	Text = "YOU ARE SEATED",
}, waitPanel)

local waitTheme = new("TextLabel", {
	Position = UDim2.fromOffset(0, 78),
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = CYAN,
	Text = "",
}, waitPanel)

local waitInfo = new("TextLabel", {
	Position = UDim2.fromOffset(0, 116),
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = DIM,
	TextWrapped = true,
	Text = "Waiting for a challenger...",
}, waitPanel)

local houseBtn = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 176),
	Size = UDim2.fromOffset(300, 62),
	BackgroundColor3 = GOLD,
	Font = Enum.Font.GothamBlack,
	TextSize = 19,
	TextColor3 = INK,
	Text = "PLAY THE HOUSE",
}, waitPanel)
corner(houseBtn, 14)

local waitLeave = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 250),
	Size = UDim2.fromOffset(300, 48),
	BackgroundColor3 = INK2,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = DIM,
	Text = "GET UP",
}, waitPanel)
corner(waitLeave, 12)

houseBtn.Activated:Connect(function()
	blip(1.2, 0.45)
	fire("House")
end)

waitLeave.Activated:Connect(function()
	blip(0.8, 0.35)
	setPhase("lobby")
	fire("Leave")
end)

leaveBtn.Activated:Connect(function()
	blip(0.8, 0.35)
	setPhase("lobby")
	fire("Leave")
end)

--// ---------- the question, top third ----------
local questionCard = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 110),
	Size = UDim2.fromOffset(700, 78),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
fit(questionCard, 700, 78)
corner(questionCard, 14)
stroke(questionCard, GOLD, 0.4)

local questionText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = PAPER,
	TextWrapped = true,
	TextScaled = true,
	Text = "",
}, questionCard)
new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, questionCard)

local roundTag = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 84),
	Size = UDim2.fromOffset(200, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = DIM,
	Text = "",
}, gui)

--// ---------- liar pad ----------
local liarPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.58),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
fit(liarPanel, 660, 360)

local truthChip = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(430, 44),
	BackgroundColor3 = Color3.fromRGB(16, 54, 42),
	BorderSizePixel = 0,
}, liarPanel)
corner(truthChip, 12)
stroke(truthChip, MINT, 0.3)
local truthText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = MINT,
	Text = "THE TRUTH IS 0",
}, truthChip)

local valueBox = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.15),
	Size = UDim2.fromOffset(280, 92),
	BackgroundColor3 = INK2,
	BorderSizePixel = 0,
}, liarPanel)
corner(valueBox, 16)
stroke(valueBox, RED, 0.2)
local valueText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 58,
	TextColor3 = PAPER,
	Text = "0",
}, valueBox)

local stepRow = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.44),
	Size = UDim2.fromOffset(560, 74),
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
		Size = UDim2.fromOffset(128, 70),
		BackgroundColor3 = INK2,
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		TextColor3 = PAPER,
		Text = label,
		LayoutOrder = order,
	}, stepRow)
	corner(b, 14)
	stroke(b, CYAN, 0.6, 1.5)
	b.Activated:Connect(function()
		st.value = math.clamp(st.value + delta, 0, 9999)
		valueText.Text = tostring(st.value)
		blip(delta > 0 and 1.25 or 0.85, 0.22)
		--// every press is a tell, and the other chair sees it live
		fire("Press", st.value)
	end)
	return b
end

stepButton("-10", -10, 1)
stepButton("-1", -1, 2)
stepButton("+1", 1, 3)
stepButton("+10", 10, 4)

local sendButton = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.7),
	Size = UDim2.fromOffset(560, 72),
	BackgroundColor3 = RED,
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = PAPER,
	Text = "SEND THE LIE",
}, liarPanel)
corner(sendButton, 16)

local liarHint = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.92),
	Size = UDim2.fromOffset(560, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextColor3 = DIM,
	Text = "Close to the truth looks real. Exactly the truth is refused.",
}, liarPanel)

--// ---------- reader ----------
local readPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.56),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
fit(readPanel, 720, 380)

local watchBox = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(560, 176),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	Visible = false,
}, readPanel)
corner(watchBox, 14)
stroke(watchBox, CYAN, 0.45)

local watchTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 10),
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = CYAN,
	Text = "WATCH THEM WRITE IT",
}, watchBox)

local tellLabels = {}
for i = 1, 3 do
	tellLabels[i] = new("TextLabel", {
		Position = UDim2.fromOffset(14, 40 + (i - 1) * 34),
		Size = UDim2.new(1, -28, 0, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = (i == 1) and PAPER or DIM,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = (i == 1) and 0 or 0.25,
		Text = "",
	}, watchBox)
end

local patternChip = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.47),
	Size = UDim2.fromOffset(520, 34),
	BackgroundColor3 = Color3.fromRGB(52, 42, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = GOLD,
	Text = "",
	Visible = false,
}, readPanel)
corner(patternChip, 10)

local cardRow = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.06),
	Size = UDim2.fromOffset(660, 210),
	BackgroundTransparency = 1,
	Visible = false,
}, readPanel)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 18),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, cardRow)

local cards = {}
for i = 1, 2 do
	local c = new("TextButton", {
		Size = UDim2.fromOffset(310, 196),
		BackgroundColor3 = INK2,
		Font = Enum.Font.Code,
		TextSize = 66,
		TextColor3 = PAPER,
		Text = "0",
		LayoutOrder = i,
	}, cardRow)
	corner(c, 18)
	stroke(c, GOLD, 0.45, 2.5)
	cards[i] = c
	c.Activated:Connect(function()
		if st.phase ~= "choose" then return end
		st.phase = "locked"
		cardRow.Visible = false
		watchBox.Visible = true
		watchTitle.Text = "YOU PICKED " .. c.Text
		blip(1.4, 0.4)
		fire("Pick", i)
	end)
end

--// ---------- reveal ----------
local revealBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -26),
	Size = UDim2.fromOffset(700, 96),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
fit(revealBar, 700, 96)
corner(revealBar, 16)
stroke(revealBar, GOLD, 0.3)

local revealTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 30,
	TextColor3 = GOLD,
	Text = "",
}, revealBar)
local revealSub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.new(1, 0, 0, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 15,
	TextColor3 = DIM,
	TextWrapped = true,
	Text = "",
}, revealBar)

--// ---------- timer + toast ----------
local timerTrack = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 192),
	Size = UDim2.fromOffset(660, 7),
	BackgroundColor3 = INK2,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
corner(timerTrack, 4)
local timerFill = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = MINT,
	BorderSizePixel = 0,
}, timerTrack)
corner(timerFill, 4)

local toast = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 206),
	Size = UDim2.fromOffset(700, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = GOLD,
	Text = "",
}, gui)

local function say(text)
	toast.Text = text
	toast.TextTransparency = 0
	task.delay(2.6, function()
		tween(toast, 0.5, { TextTransparency = 1 })
	end)
end

--// ---------- end card ----------
local endPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
fit(endPanel, 520, 340)
corner(endPanel, 20)
stroke(endPanel, GOLD, 0.25)

local endTitle = new("TextLabel", {
	Position = UDim2.fromOffset(0, 34),
	Size = UDim2.new(1, 0, 0, 54),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 38,
	TextColor3 = GOLD,
	Text = "",
}, endPanel)
local endScore = new("TextLabel", {
	Position = UDim2.fromOffset(0, 96),
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 32,
	TextColor3 = PAPER,
	Text = "",
}, endPanel)
local endFoot = new("TextLabel", {
	Position = UDim2.fromOffset(20, 150),
	Size = UDim2.new(1, -40, 0, 120),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 15,
	TextColor3 = DIM,
	TextWrapped = true,
	Text = "",
}, endPanel)

--// ---------- phases ----------
local function setPhase(p)
	st.phase = p
	lobbyPanel.Visible = (p == "lobby")
	waitPanel.Visible = (p == "seat")
	topBar.Visible = true
	scoreBar.Visible = (p ~= "lobby" and p ~= "seat")
	questionCard.Visible = (p == "lie" or p == "wait" or p == "choose" or p == "reveal")
	roundTag.Visible = questionCard.Visible
	liarPanel.Visible = (p == "lie")
	readPanel.Visible = (p == "wait" or p == "choose" or p == "locked")
	timerTrack.Visible = (p == "lie" or p == "choose")
	revealBar.Visible = (p == "reveal")
	endPanel.Visible = (p == "end")
	if p ~= "choose" then
		cardRow.Visible = false
		watchBox.Visible = (p == "wait" or p == "locked")
	end
	if p == "wait" or p == "locked" then
		watchBox.Visible = true
	end
end

--// ---------- pips ----------
local function paintPips()
	for side = 1, 2 do
		pipLabels[side].Text = string.upper(st.names[side] or "")
		pipLabels[side].TextColor3 = (side == st.seat) and PAPER or DIM
		for i = 1, 5 do
			pipDots[side][i].BackgroundColor3 = (i <= st.scores[side]) and GOLD or INK2
		end
	end
end

--// ---------- camera ----------
local seatCam = nil
local shakeUntil = 0

local function refreshSeatCam()
	local st_model = getStage()
	local model = st_model and st_model:FindFirstChild("Table" .. tostring(st.tableIndex))
	local seat = model and model:FindFirstChild(st.seat == 1 and "SeatA" or "SeatB")
	if not seat then
		seatCam = nil
		return
	end
	local p = seat.Position
	seatCam = CFrame.lookAt(p + Vector3.new(0, 4.4, 0), Vector3.new(p.X, p.Y + 3.2, -2))
end

RunService.RenderStepped:Connect(function()
	local vp = viewport()
	if vp.X ~= lastVp.X or vp.Y ~= lastVp.Y then
		lastVp = vp
		refit()
	end

	local inMatch = (st.phase == "lie" or st.phase == "wait" or st.phase == "choose" or
		st.phase == "reveal" or st.phase == "locked")
	if inMatch then
		if not seatCam then refreshSeatCam() end
		if seatCam then
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			local cf = seatCam
			local now = os.clock()
			if now < shakeUntil then
				local k = (shakeUntil - now) * 3
				cf = cf * CFrame.new(math.random(-6, 6) * 0.08 * k, math.random(-6, 6) * 0.08 * k, 0)
			end
			camera.CFrame = cf
		end
	elseif camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
	end

	--// the timer bar
	if timerTrack.Visible and st.total > 0 then
		local left = math.max(0, st.deadline - os.clock())
		local frac = math.clamp(left / st.total, 0, 1)
		timerFill.Size = UDim2.fromScale(frac, 1)
		timerFill.BackgroundColor3 = (frac < 0.3) and RED or MINT
	end
end)

--// ---------- messages ----------
local function parseLine(text)
	local out = {}
	for part in string.gmatch(tostring(text or ""), "([^|]*)") do
		table.insert(out, part)
	end
	return out
end

local function applyLobby(a, b, c)
	st.rows = { a, b, c }
	for i = 1, 3 do
		local bits = parseLine(st.rows[i])
		local theme = bits[1] or "TABLE " .. i
		local status = bits[2] or "OPEN"
		local who = bits[3] or ""
		rowName[i].Text = theme
		rowStatus[i].Text = status
		rowStatus[i].TextColor3 = (status == "IN PLAY" and GOLD) or (status == "OPEN" and MINT) or DIM
		rowWho[i].Text = who
		local open = (status == "OPEN" or status == "1 CHAIR OPEN")
		rowBtns[i].Visible = open
	end
end

local function onState(kind, a, b, c, d, e, f, g, h, i)
	if kind == "Lobby" then
		applyLobby(a, b, c)
		if st.phase ~= "seat" then
			setPhase("lobby")
		end
	elseif kind == "Sit" then
		st.seat = tonumber(a) or 1
		st.tableIndex = tonumber(b) or 0
		st.theme = tostring(c or "")
		waitTheme.Text = "TABLE " .. tostring(st.tableIndex) .. " - " .. st.theme
		waitInfo.Text = "Waiting for a challenger. The house will take the chair if nobody comes."
		setPhase("seat")
		blip(0.95, 0.4)
	elseif kind == "Match" then
		st.seat = tonumber(a) or 1
		st.tableIndex = tonumber(b) or 0
		st.theme = tostring(c or "")
		st.names = { tostring(d or ""), tostring(e or "") }
		st.target = tonumber(f) or 5
		st.scores = { 0, 0 }
		themeChip.Text = st.theme
		paintPips()
		refreshSeatCam()
		say("THE TABLE IS SET")
		setPhase("wait")
		watchTitle.Text = "THE DUEL STARTS"
		blip(0.85, 0.5)
	elseif kind == "Round" then
		local roundNo, text, role, truth, dur = a, b, c, d, e
		st.role = role
		st.truth = tonumber(truth) or 0
		st.total = tonumber(dur) or 0
		st.deadline = os.clock() + st.total
		st.tells = {}
		for i = 1, 3 do tellLabels[i].Text = "" end
		patternChip.Visible = false
		questionText.Text = string.upper(tostring(text or ""))
		roundTag.Text = "ROUND " .. tostring(roundNo) .. "   ·   " .. (role == "LIE" and (st.me .. " LIES") or (st.me .. " READS"))
		if role == "LIE" then
			truthText.Text = "THE TRUTH IS " .. tostring(st.truth)
			st.value = math.clamp(st.truth + math.random(-9, 9) + 6, 0, 9999)
			if st.value == st.truth then st.value = st.truth + 5 end
			valueText.Text = tostring(st.value)
			setPhase("lie")
			blip(0.9, 0.4)
		else
			watchTitle.Text = "WATCH THEM WRITE IT"
			tellLabels[1].Text = "They are looking at the true answer..."
			setPhase("wait")
			blip(1.15, 0.3)
		end
	elseif kind == "Wait" then
		if st.phase ~= "choose" and st.phase ~= "locked" then
			setPhase("wait")
			watchTitle.Text = "WATCH THEM WRITE IT"
		end
	elseif kind == "Tell" then
		local text = string.upper(tostring(a or ""))
		table.insert(st.tells, 1, text)
		while #st.tells > 3 do table.remove(st.tells) end
		for i = 1, 3 do
			tellLabels[i].Text = st.tells[i] or ""
			tellLabels[i].TextTransparency = (i == 1) and 0 or 0.35
			tellLabels[i].TextColor3 = (i == 1) and PAPER or DIM
		end
		blip(1.35, 0.18)
	elseif kind == "Pattern" then
		patternChip.Text = string.upper(tostring(a or ""))
		patternChip.Visible = true
		blip(1.25, 0.2)
	elseif kind == "Choose" then
		st.total = tonumber(c) or 0
		st.deadline = os.clock() + st.total
		cards[1].Text = tostring(a)
		cards[2].Text = tostring(b)
		cards[1].BackgroundColor3 = INK2
		cards[2].BackgroundColor3 = INK2
		watchBox.Visible = false
		cardRow.Visible = true
		setPhase("choose")
		blip(1.0, 0.4)
	elseif kind == "Reveal" then
		local truthIndex, n1, n2, liarName, readerName, right = a, b, c, d, e, f
		local lieValue = (truthIndex == 1) and n2 or n1
		local trueValue = (truthIndex == 1) and n1 or n2
		cardRow.Position = UDim2.fromScale(0.5, 0.3)
		cards[1].BackgroundColor3 = (truthIndex == 1) and Color3.fromRGB(18, 76, 54) or Color3.fromRGB(74, 22, 30)
		cards[2].BackgroundColor3 = (truthIndex == 2) and Color3.fromRGB(18, 76, 54) or Color3.fromRGB(74, 22, 30)
		setPhase("reveal")
		cardRow.Visible = true
		if right then
			revealTitle.Text = "TRUTH. YOU READ THEM."
			revealTitle.TextColor3 = MINT
			blip(1.6, 0.5)
		else
			revealTitle.Text = "THEY GOT YOU."
			revealTitle.TextColor3 = RED
			blip(0.55, 0.5)
		end
		local whoLied = string.upper(tostring(liarName or "?"))
		local line = whoLied .. " LIED " .. tostring(lieValue) .. "   ·   THE TRUTH WAS " .. tostring(trueValue)
		if st.role == "LIE" then
			line = line .. "\nYOUR TELLS: " .. string.upper(tostring(i or ""))
		end
		revealSub.Text = line
		shakeUntil = os.clock() + 0.35
	elseif kind == "Score" then
		st.scores = { tonumber(a) or 0, tonumber(b) or 0 }
		st.names = { tostring(c or ""), tostring(d or "") }
		st.target = tonumber(e) or 5
		paintPips()
	elseif kind == "Launch" then
		local loserSeat = tonumber(a) or 0
		shakeUntil = os.clock() + (loserSeat == st.seat and 0.9 or 0.5)
	elseif kind == "Toast" then
		say(string.upper(tostring(a or "")))
	elseif kind == "End" then
		local winner, s1, s2, rate, wins, losses, pattern = a, b, c, d, e, f, g
		setPhase("end")
		cardRow.Visible = false
		local mine = string.upper(player.Name)
		if string.upper(tostring(winner)) == mine then
			endTitle.Text = "YOU WIN"
			endTitle.TextColor3 = MINT
		else
			endTitle.Text = string.upper(tostring(winner or "NOBODY")) .. " WINS"
			endTitle.TextColor3 = RED
		end
		endScore.Text = tostring(s1) .. "  -  " .. tostring(s2)
		endFoot.Text = "Cards read: " .. tostring(rate) .. "%\nRecord: " .. tostring(wins or 0) ..
			" wins, " .. tostring(losses or 0) .. " losses\n" .. string.upper(tostring(pattern or "")) ..
			"\n\nBack to the lobby..."
		blip(1.3, 0.5)
	end
end

--// ---------- the link ----------
--// The interface is built before this runs, so the screen is never empty
--// while we look for the server, and a missing manager says so out loud.
task.spawn(function()
	for _ = 1, 120 do
		local stateRem = RS:FindFirstChild("BluffState")
		local actionRem = RS:FindFirstChild("BluffAction")
		if stateRem and actionRem then
			StateRemote = stateRem
			ActionRemote = actionRem
			StateRemote.OnClientEvent:Connect(onState)
			linkLabel.Text = "LIVE"
			linkLabel.TextColor3 = MINT
			task.delay(2.5, function() linkLabel.Visible = false end)
			print("[Bluff] client linked to server")
			return
		end
		task.wait(0.5)
	end
	linkLabel.Text = "NO SERVER - CHECK SCRIPTS"
	linkLabel.TextColor3 = RED
	warn("[Bluff] no BluffState remote: BluffManager is missing or failed")
end)

--// ---------- controls ----------
local function submitLie()
	if st.phase ~= "lie" then return end
	local n = math.floor(st.value)
	if n == st.truth then
		say("THAT IS THE TRUTH. LIE.")
		blip(0.5, 0.5)
		return
	end
	st.phase = "locked"
	liarPanel.Visible = false
	watchBox.Visible = true
	watchTitle.Text = "LIE SENT - NOW WATCH THEM GUESS"
	tellLabels[1].Text = "Waiting for their pick..."
	say("LIE SENT: " .. tostring(n))
	blip(1.35, 0.45)
	fire("Lie", n)
end

sendButton.Activated:Connect(submitLie)

setPhase("lobby")
refreshSeatCam()
print("[Bluff] client ready")
