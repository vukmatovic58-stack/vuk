local RunService = game:GetService("RunService")

--// ===================================================================
--//  THE WATCHER  -  a blind sound hunter, built like DOORS' Figure
--//    WANDER      slow heavy patrol, growls before it turns
--//    INVESTIGATE walks to the last noise it heard, then searches it
--//    HUNT        charges loud noise, loses you if you go quiet
--//    GRAB        jumpscare + hurl.  It NEVER kills anybody.
--// ===================================================================
local watcherActive = false
local watcherPos = Vector3.new(0, 5, -160)
local watcherTarget = Vector3.new(0, 5, -320)
local watcherLastHit = {}

local STAGE_SPEED = { sleep = 0, wander = 4.6, investigate = 7.4, hunt = 11.0, grab = 0 }
local watcherStage = "sleep"
local stageUntil = 0
local nextSearch = 0
local watcherGrowlAt = 0
local watcherStepAt = 0
local watcherPhase, watcherBreath = 0, 0
local watcherYaw, watcherLean = 0, 0.08
local watcherRise = 1
local watcherSpeedNow = 0

--// ---------- rig: rebuilt here so the world script stays untouched ----------
local DARK = Color3.fromRGB(6, 6, 9)
local wTorso = watcher:FindFirstChild("Torso") or watcher.PrimaryPart
local wHead = watcher:FindFirstChild("Head")
local wEyeL = watcher:FindFirstChild("EyeLeft")
local wEyeR = watcher:FindFirstChild("EyeRight")
local wArmL = watcher:FindFirstChild("ArmLeft")
local wArmR = watcher:FindFirstChild("ArmRight")
local wLegL, wLegR, wMouth

local RIG = {
	hipY = 7.6, torsoY = 3.4, headY = 8.95,
	shoulderX = 2.95, shoulderY = 7.1, armLen = 9.2,
	hipX = 1.35, legLen = 7.6,
}

local function newRigPart(name, size)
	local p = watcher:FindFirstChild(name)
	if not p then
		p = Instance.new("Part")
		p.Name = name
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material = Enum.Material.Slate
		p.Color = DARK
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = watcher
	end
	p.Size = size
	return p
end

if wTorso and wHead and wArmL and wArmR then
	wTorso.Size = Vector3.new(5.4, 7.6, 2.6)
	wHead.Size = Vector3.new(3.4, 3.4, 3.2)
	wArmL.Size = Vector3.new(1.3, RIG.armLen, 1.3)
	wArmR.Size = Vector3.new(1.3, RIG.armLen, 1.3)
	wLegL = newRigPart("LegLeft", Vector3.new(1.7, RIG.legLen, 1.7))
	wLegR = newRigPart("LegRight", Vector3.new(1.7, RIG.legLen, 1.7))
	if wEyeL then wEyeL.Size = Vector3.new(0.8, 0.5, 0.26) end
	if wEyeR then wEyeR.Size = Vector3.new(0.8, 0.5, 0.26) end
	-- the glowing mouth: the last thing you see, right before the grab
	wMouth = watcher:FindFirstChild("Mouth")
	if not wMouth then
		wMouth = Instance.new("Part")
		wMouth.Name = "Mouth"
		wMouth.Anchored, wMouth.CanCollide, wMouth.CanTouch, wMouth.CanQuery = true, false, false, false
		wMouth.Material = Enum.Material.Neon
		wMouth.Color = Color3.fromRGB(255, 70, 50)
		wMouth.Parent = watcher
	end
	wMouth.Size = Vector3.new(1.5, 0.34, 0.22)
end

local function turnTowards(current, goal, alpha)
	local delta = math.atan2(math.sin(goal - current), math.cos(goal - current))
	return current + delta * math.clamp(alpha, 0, 1)
end

-- quantised sine = stop-motion puppet gait, the horror-animatronic look
local function steppedSine(phase, stops)
	local stepSize = (math.pi * 2) / stops
	local q = math.floor(phase / stepSize + 0.5) * stepSize
	return math.sin(q)
end

local function placeWatcher(pos)
	watcherPos = Vector3.new(pos.X, 5, pos.Z)
end

--// ---------- animation ----------
local function poseWatcher(now, dt)
	if not watcher.Parent then return end
	if not (wTorso and wHead and wArmL and wArmR and wLegL and wLegR) then return end

	local stage = watcherStage
	local cadence, leanTarget, armOut, legAmp, armAmp, armFwd = 0, 0.10, 0.14, 0, 0.04, 0
	if stage == "wander" then
		cadence = math.clamp(watcherSpeedNow, 0, 9) * 0.95 + 0.5
		leanTarget, armOut, legAmp, armAmp, armFwd = 0.14, 0.17, 0.36, 0.24, 0.06
	elseif stage == "investigate" then
		cadence = math.clamp(watcherSpeedNow, 0, 12) * 1.0 + 0.4
		leanTarget, armOut, legAmp, armAmp, armFwd = 0.21, 0.12, 0.44, 0.32, 0.10
	elseif stage == "hunt" then
		cadence = math.clamp(watcherSpeedNow, 5, 16) * 1.15
		leanTarget, armOut, legAmp, armAmp, armFwd = 0.35, 0.05, 0.70, 0.58, 0.30
	elseif stage == "grab" then
		cadence = 0
		leanTarget, armOut, legAmp, armAmp, armFwd = 0.44, 0.02, 0.18, 0.85, 1.15
	else
		cadence = 0
		leanTarget, armOut, legAmp, armAmp, armFwd = 0.05, 0.22, 0, 0.02, 0
	end

	watcherPhase = watcherPhase + dt * cadence
	watcherBreath = watcherBreath + dt
	watcherLean = watcherLean + ((leanTarget + (1 - watcherRise) * 0.5) - watcherLean) * math.min(1, dt * 4)

	local s = steppedSine(watcherPhase, 8)
	local bob = math.abs(s) * (0.08 + legAmp * 0.30)
	local breathe = math.sin(watcherBreath * 1.5) * 0.06
	local hipY = RIG.hipY + bob + breathe - (1 - watcherRise) * 7.5

	local root = CFrame.new(Vector3.new(watcherPos.X, hipY, watcherPos.Z)) * CFrame.Angles(0, watcherYaw, 0)

	-- torso pivots at the hips, not the chest
	local roll = math.sin(watcherPhase) * 0.045
	local body = root * CFrame.Angles(watcherLean, 0, roll)
	wTorso.CFrame = body * CFrame.new(0, RIG.torsoY, 0)

	-- legs stride from the hip joints
	wLegL.CFrame = root * CFrame.new(-RIG.hipX, 0, 0) * CFrame.Angles(s * legAmp, 0, 0) * CFrame.new(0, -RIG.legLen * 0.5, 0)
	wLegR.CFrame = root * CFrame.new(RIG.hipX, 0, 0) * CFrame.Angles(-s * legAmp, 0, 0) * CFrame.new(0, -RIG.legLen * 0.5, 0)

	-- head: scans on patrol, snaps on a noise, twitches when hunting
	local headYaw = 0
	if stage == "sleep" then
		headYaw = math.sin(watcherBreath * 0.5) * 0.18
	elseif stage == "wander" then
		headYaw = math.sin(watcherBreath * 0.85) * 0.42
	elseif stage == "investigate" or stage == "hunt" or stage == "grab" then
		local d = watcherTarget - watcherPos
		local world = math.atan2(-d.X, -d.Z)
		headYaw = math.clamp(math.atan2(math.sin(world - watcherYaw), math.cos(world - watcherYaw)), -1.0, 1.0)
	end
	if stage == "hunt" or stage == "grab" then
		headYaw = headYaw + math.sin(now * 12.0) * 0.035
	end
	local headPitch = (stage == "hunt" or stage == "grab") and 0.18 or (0.02 + math.sin(watcherBreath * 0.9) * 0.04)
	local headCF = body * CFrame.new(0, RIG.headY, 0.18) * CFrame.Angles(headPitch, headYaw, math.sin(now * 2.1) * 0.03)
	wHead.CFrame = headCF

	if wEyeL then wEyeL.CFrame = headCF * CFrame.new(-0.72, 0.32, -1.58) end
	if wEyeR then wEyeR.CFrame = headCF * CFrame.new(0.72, 0.32, -1.58) end
	if wMouth then wMouth.CFrame = headCF * CFrame.new(0, -0.62, -1.60) * CFrame.Angles(0, 0, math.sin(now * 3) * 0.05) end

	-- arms: hang long, swing opposite the legs, hurl forward on the grab
	wArmL.CFrame = body * CFrame.new(-RIG.shoulderX, RIG.shoulderY, 0)
		* CFrame.Angles(-s * armAmp - armFwd, 0, -armOut) * CFrame.new(0, -RIG.armLen * 0.5, 0)
	wArmR.CFrame = body * CFrame.new(RIG.shoulderX, RIG.shoulderY, 0)
		* CFrame.Angles(s * armAmp - armFwd, 0, armOut) * CFrame.new(0, -RIG.armLen * 0.5, 0)
end

task.spawn(function()
	while true do
		local dt = RunService.Heartbeat:Wait()
		poseWatcher(os.clock(), math.min(dt, 0.1))
	end
end)

--// ---------- "the watcher is nearby" warning ----------
local ALERT_NEAR, ALERT_CLOSE = 60, 26
local alertGuis, alertLevels = {}, {}

local function buildAlert(plr)
	local pg = plr:FindFirstChild("PlayerGui")
	if not pg then return nil end
	local old = pg:FindFirstChild("EchoWatcherAlert")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "EchoWatcherAlert"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg

	local wrap = Instance.new("Frame")
	wrap.Name = "Wrap"
	wrap.AnchorPoint = Vector2.new(0.5, 1)
	wrap.Position = UDim2.new(0.5, 0, 1, -132)
	wrap.Size = UDim2.fromOffset(560, 86)
	wrap.BackgroundTransparency = 1
	wrap.Visible = false
	wrap.Parent = gui

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = Color3.fromRGB(26, 10, 12)
	plate.BackgroundTransparency = 0.10
	plate.BorderSizePixel = 0
	plate.Parent = wrap
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 10)
	pc.Parent = plate
	local ps = Instance.new("UIStroke")
	ps.Color, ps.Thickness, ps.Transparency = Color3.fromRGB(255, 70, 56), 1.6, 0.2
	ps.Parent = plate

	local edge = Instance.new("Frame")
	edge.Size = UDim2.new(0, 6, 1, 0)
	edge.BackgroundColor3 = Color3.fromRGB(255, 70, 56)
	edge.BorderSizePixel = 0
	edge.Parent = plate
	local ec = Instance.new("UICorner")
	ec.CornerRadius = UDim.new(0, 3)
	ec.Parent = edge

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.new(0, 22, 0, 11)
	title.Size = UDim2.new(1, -44, 0, 30)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 25
	title.TextColor3 = Color3.fromRGB(255, 86, 66)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "THE WATCHER IS NEARBY"
	title.Parent = plate

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Position = UDim2.new(0, 22, 0, 43)
	sub.Size = UDim2.new(1, -44, 0, 18)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = 12
	sub.TextColor3 = Color3.fromRGB(238, 186, 180)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Text = "DON'T MAKE NOISE  •  HOLD STILL OR CROUCH-WALK"
	sub.Parent = plate

	local meter = Instance.new("Frame")
	meter.Name = "Meter"
	meter.Position = UDim2.new(0, 22, 0, 70)
	meter.Size = UDim2.new(1, -44, 0, 4)
	meter.BackgroundColor3 = Color3.fromRGB(70, 22, 24)
	meter.BorderSizePixel = 0
	meter.Parent = plate
	local mc = Instance.new("UICorner")
	mc.CornerRadius = UDim.new(1, 0)
	mc.Parent = meter
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 70, 56)
	fill.BorderSizePixel = 0
	fill.Parent = meter
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill

	return gui
end

local function setWatcherAlert(plr, level, dist, now)
	local gui = alertGuis[plr]
	if not gui or not gui.Parent then
		gui = buildAlert(plr)
		alertGuis[plr] = gui
	end
	if not gui then return end
	local wrap = gui:FindFirstChild("Wrap")
	local plate = wrap and wrap:FindFirstChild("Plate")
	local title = plate and plate:FindFirstChild("Title")
	local sub = plate and plate:FindFirstChild("Sub")
	if not (wrap and plate and title and sub) then return end

	if level ~= (alertLevels[plr] or 0) then
		alertLevels[plr] = level
		if level <= 0 then
			wrap.Visible = false
		else
			wrap.Visible = true
			if level >= 2 then
				title.Text = "IT HEARD YOU"
				sub.Text = "STOP MOVING. RIGHT NOW."
			else
				title.Text = "THE WATCHER IS NEARBY"
				sub.Text = "DON'T MAKE NOISE  •  HOLD STILL OR CROUCH-WALK"
			end
		end
	end
	if level <= 0 then return end

	title.TextTransparency = 0.05 + (0.5 + 0.5 * math.sin(now * 6.5)) * 0.22
	local meter = plate:FindFirstChild("Meter")
	local fill = meter and meter:FindFirstChild("Fill")
	if fill then
		fill.Size = UDim2.fromScale(math.clamp(1 - dist / ALERT_NEAR, 0, 1), 1)
	end
end

local function refreshWatcherAlerts(now)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local level, dist = 0, ALERT_NEAR * 4
		if root then
			dist = (root.Position - watcherPos).Magnitude
			if watcherActive and watcher.Parent and dist <= ALERT_NEAR then
				level = (dist <= ALERT_CLOSE) and 2 or 1
			end
		end
		setWatcherAlert(plr, level, dist, now)
	end
end

task.spawn(function()
	while true do
		task.wait(0.1)
		refreshWatcherAlerts(os.clock())
	end
end)

local HEAR_RADIUS = 52

--// a noise either gets investigated, or - if it was loud and close - charged
local function hearNoise(pos, strength)
	if not watcherActive or watcherStage == "grab" or watcherStage == "sleep" then return end
	local here = Vector3.new(pos.X, 5, pos.Z)
	local dist = (here - watcherPos).Magnitude
	local reach = HEAR_RADIUS * (strength or 1)
	if dist > reach then return end
	watcherTarget = here
	local now = os.clock()
	if watcherStage == "wander" then
		watcherStage = "investigate"
		stageUntil = now + 7
	end
	if dist <= reach * 0.4 and now - watcherGrowlAt > 2.5 then
		watcherGrowlAt = now
		watcherStage = "hunt"
		stageUntil = now + 6
	end
end
