
--// ===================================================================
--//  THE GRAB  -  tap-the-circles escape QTE (Squid Game style)
--//  The watcher holds you for 20s. Tap 12 circles before the clock
--//  hits zero or the server kills you.
--// ===================================================================
local grabGui = new("ScreenGui", {
	Name = "EchoGrabUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 80,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local grabDim = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(22, 3, 5),
	BackgroundTransparency = 0.42,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 1,
}, grabGui)

local grabHead = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 48),
	Size = UDim2.fromOffset(700, 130),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 4,
}, grabGui)

local grabTitle = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 40,
	TextColor3 = Color3.fromRGB(255, 86, 66),
	Text = "IT'S GOT YOU",
	ZIndex = 4,
}, grabHead)
stroke(grabTitle, Color3.fromRGB(0, 0, 0), 0.5)

local grabSub = new("TextLabel", {
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(245, 205, 200),
	Text = "TAP THE CIRCLES TO BREAK FREE",
	ZIndex = 4,
}, grabHead)
stroke(grabSub, Color3.fromRGB(0, 0, 0), 0.5)

local grabTimer = new("TextLabel", {
	Position = UDim2.fromOffset(0, 76),
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 30,
	TextColor3 = Color3.fromRGB(255, 210, 205),
	Text = "20.0s",
	ZIndex = 4,
}, grabHead)
stroke(grabTimer, Color3.fromRGB(0, 0, 0), 0.5)

local circleLayer = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 3,
}, grabGui)

local barWrap = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -120),
	Size = UDim2.fromOffset(560, 30),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 4,
}, grabGui)

local barTrack = new("Frame", {
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(40, 12, 14),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ZIndex = 4,
}, barWrap)
corner(barTrack, 15)
stroke(barTrack, Color3.fromRGB(255, 70, 56), 0.35)

local barFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 70, 56),
	BorderSizePixel = 0,
	ZIndex = 5,
}, barTrack)
corner(barFill, 15)

local barText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "BREAK FREE  0 / 12",
	ZIndex = 6,
}, barTrack)
stroke(barText, Color3.fromRGB(0, 0, 0), 0.4)

local GRAB_NEED = 12
local grabTaps = 0
local grabRunning = false
local grabDeadline = 0

local function updateGrabBar()
	barFill.Size = UDim2.fromScale(math.clamp(grabTaps / GRAB_NEED, 0, 1), 1)
	barText.Text = "BREAK FREE  " .. grabTaps .. " / " .. GRAB_NEED
end

local spawnGrabCircle  -- forward declared, the tap handler respawns them

local function stopGrabUi()
	if not grabRunning then return end
	grabRunning = false
	for _, c in ipairs(circleLayer:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	grabDim.Visible = false
	grabHead.Visible = false
	barWrap.Visible = false
	circleLayer.Visible = false
end

spawnGrabCircle = function()
	if not grabRunning then return end
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.13 + math.random() * 0.74, 0.26 + math.random() * 0.42),
		Size = UDim2.fromOffset(94, 94),
		BackgroundColor3 = Color3.fromRGB(255, 46, 40),
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 25,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "TAP",
		ZIndex = 7,
	}, circleLayer)
	corner(b, 47)
	stroke(b, Color3.fromRGB(255, 255, 255), 0.3)
	local sc = new("UIScale", { Scale = 0 }, b)
	tween(sc, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
	local claimed = false
	b.Activated:Connect(function()
		if claimed or not grabRunning then return end
		claimed = true
		grabTaps = grabTaps + 1
		uiSound(1.6)
		updateGrabBar()
		tween(sc, 0.1, { Scale = 1.35 })
		b:Destroy()
		if grabTaps >= GRAB_NEED then
			if GrabEvent then GrabEvent:FireServer("Escape") end
			stopGrabUi()
		else
			spawnGrabCircle()
		end
	end)
	-- the circle only lives for a moment; missing it costs time, not progress
	task.delay(1.2, function()
		if claimed or not b.Parent then return end
		claimed = true
		tween(sc, 0.28, { Scale = 0 })
		task.delay(0.3, function()
			if b.Parent then b:Destroy() end
			if grabRunning then spawnGrabCircle() end
		end)
	end)
end

local function startGrabUi(duration)
	if grabRunning then return end
	grabRunning = true
	grabTaps = 0
	grabDeadline = os.clock() + (duration or 20)
	updateGrabBar()
	grabDim.Visible = true
	grabHead.Visible = true
	barWrap.Visible = true
	circleLayer.Visible = true
	grabTimer.Text = string.format("%.1fs", duration or 20)
	uiSound(0.55)
	spawnGrabCircle()
	task.delay(0.16, spawnGrabCircle)
end

if GrabEvent then
	GrabEvent.OnClientEvent:Connect(function(action, arg)
		if action == "Start" then
			startGrabUi(tonumber(arg) or 20)
		elseif action == "End" then
			stopGrabUi()
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(0.08)
		if grabRunning then
			local left = math.max(0, grabDeadline - os.clock())
			grabTimer.Text = string.format("%.1fs", left)
			grabTimer.TextColor3 = (left < 5) and Color3.fromRGB(255, 60, 50) or Color3.fromRGB(255, 210, 205)
			if left <= 0 then
				stopGrabUi()
			end
		end
	end
end)
