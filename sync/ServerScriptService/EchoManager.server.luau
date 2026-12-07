--// ===================================================================
--//  ECHO SCULPTOR 4.0   |   ServerScriptService/EchoManager
--//  Dark arena hide & seek with sonar, claps, beacons and ghosts.
--// ===================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local function createRemote(name)
	local e = ReplicatedStorage:FindFirstChild(name)
	if e and e:IsA("RemoteEvent") then return e end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = ReplicatedStorage
	return r
end

local RoundStateEvent = createRemote("RoundStateEvent")
local EchoEvent = createRemote("EchoEvent")
local EchoRevealEvent = createRemote("EchoRevealEvent")
local KnockbackEvent = createRemote("KnockbackEvent")
local ShopEvent = createRemote("ShopEvent")
local PopupEvent = createRemote("PopupEvent")
local TutorialEvent = createRemote("TutorialEvent")
local HeartbeatEvent = createRemote("HeartbeatEvent")
local GhostEvent = createRemote("GhostEvent")
local NoiseEvent = createRemote("NoiseEvent")
local ClapWaveEvent = createRemote("ClapWaveEvent")
local ModifierEvent = createRemote("ModifierEvent")
local FinaleEvent = createRemote("FinaleEvent")
local HudEvent = createRemote("HudEvent")
local GrabEvent = createRemote("GrabEvent")
local DirectorEvent = createRemote("DirectorEvent")
local RankEvent = createRemote("RankEvent")

--// ---------- tuning ----------
local ROUND_TIME = 180
local SUDDEN_DEATH_TIME = 20
local BEACON_HOLD = 25
local CLAP_COOLDOWN = 3.0
local GRAB_TIME = 25
local COIN_PICKUP_VALUE = 5
local KILL_REWARD = 25
local WIN_REWARD = 50

local UPGRADES = {
	LongSight = { price = 200, name = "LONG SIGHT", desc = "The clap reveal lasts 2s longer" },
	DoubleJump = { price = 300, name = "DOUBLE JUMP", desc = "Jump again in mid-air" },
	DoorSense = { price = 400, name = "DOOR SENSE", desc = "Doors stay shut 16s instead of 9s" },
	SilentSoles = { price = 160, name = "SILENT SOLES", desc = "No prints, half noise" },
	SwiftFeet = { price = 300, name = "SWIFT FEET", desc = "+15% walk speed" },
	RichVein = { price = 180, name = "RICH VEIN", desc = "Coins are worth double" },
	SteadyNerves = { price = 320, name = "STEADY NERVES", desc = "Doors you slam never alert the thing" },
	IronSkin = { price = 350, name = "IRON SKIN", desc = "130 max health" },
}
local UPGRADE_ORDER = { "LongSight", "DoubleJump", "DoorSense", "SilentSoles", "SwiftFeet", "RichVein", "SteadyNerves", "IronSkin" }

local MODIFIERS = {
	{ id = "NONE", name = "NORMAL NIGHT", desc = "Standard rules." },
	{ id = "FOG", name = "FOG BANK", desc = "Visibility crushed. Listen." },
	{ id = "THIN_FLOOR", name = "THIN FLOOR", desc = "Every step is twice as loud." },
	{ id = "SPEED", name = "FRENZY", desc = "Fast legs, short round." },
	{ id = "BLACKOUT", name = "BLACKOUT", desc = "Absolutely no light." },
	{ id = "TINY", name = "TIGHT ARENA", desc = "The house folds inward." },
	{ id = "MIRROR", name = "NAMELESS", desc = "No name tags. Trust nobody." },
}

--// ---------- state ----------
local activePlayers = {}
local ghosts = {}
local ownedUpgrades = {}
local inTutorial = {}
local lastPulse, lastClap = {}, {}
local clapsUsed = {}
local sonarUses = {}
local noiseLevel, crouchState, lastNoisePing = {}, {}, {}
local grabActive, grabOwner = {}, nil
local ghostCooldown = {}
local lastDamager = {}
local roundActive, roundWinner = false, nil
local beaconHolder, holdEndTime, stealDebounce = nil, 0, 0
local currentModifier = MODIFIERS[1]
local arenaScale = 1
local roundLength = ROUND_TIME
local roundStartCount = 0
local speedMul = 1
local suddenDeath = false
local beacon = nil

--// ===================================================================
--//  ECHO 5.0  |  the director, the sanctuary, the rank
--//  Horror goes stale because nothing changes: once the rules are known the
--//  fear is gone.  So a round has three acts on a rising slope, every peak is
--//  followed by a real valley, and one room is a promise the thing cannot
--//  break.  Everything here lives in tables so the top level stays under the
--//  200 local limit Lua gives a chunk.
--// ===================================================================
local DIR = {
	title = { "THE HOUSE IS QUIET", "IT IS AWAKE", "RUN" },
	fraction = { 0.40, 0.78 },
	speed = { 1.0, 1.14, 1.30 },
	hear = { 1.0, 1.10, 1.24 },
	fog = { 82, 72, 60 },
	reliefTime = 7,
	act = 0,
	relief = false,
	reliefUntil = 0,
	sanctuary = nil,
	radius = 16,
	color = Color3.fromRGB(120, 255, 190),
}

--// the climb.  XP is the only number that survives a session, so it is the
--// only thing left to chase once you have already won a night.
local RANK = {
	store = nil,
	data = {},
	ranks = {
		{ xp = 0, name = "SCULPTOR" },
		{ xp = 350, name = "LISTENER" },
		{ xp = 900, name = "HUNTER" },
		{ xp = 1800, name = "ECHO" },
		{ xp = 3200, name = "WHISPER" },
		{ xp = 5200, name = "THE KEEPER" },
	},
}

local SANCT = {}
local GATE = { list = {}, smashAt = {} }

--// ---------- world pieces built by EchoWorld ----------
local lobby = Workspace:WaitForChild("Lobby", 30)
local arena = Workspace:WaitForChild("HouseMap", 30)
local watcher = Workspace:WaitForChild("TheWatcher", 30)
if not (lobby and arena and watcher) then
	warn("EchoWorld did not build the map - make sure EchoWorld is in ServerScriptService")
	return
end

local function makePart(parent, name, size, pos, mat, col)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position = name, size, pos
	p.Anchored, p.Material, p.Color = true, mat, col
	p.Parent = parent
	return p
end

local function arenaBounds()
	local hx = 100 * arenaScale
	local hz = 180 * arenaScale
	return hx, -160 - hz, -160 + hz
end

--// parts of the house you cannot put a pad inside (they are solid shells)
local blockerCache = nil
local function arenaBlockers()
	if blockerCache then return blockerCache end
	blockerCache = {}
	for _, part in ipairs(arena:GetChildren()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 4) == "Hide" then
			table.insert(blockerCache, part)
		end
	end
	return blockerCache
end

local function pointIsClear(x, z, margin)
	local m = margin or 7
	for _, part in ipairs(arenaBlockers()) do
		local p = part.Position
		if math.abs(p.X - x) < part.Size.X * 0.5 + m and math.abs(p.Z - z) < part.Size.Z * 0.5 + m then
			return false
		end
	end
	return true
end

local function randomArenaPoint(y, margin)
	local m = margin or 7
	local hx, z1, z2 = arenaBounds()
	local x, z = 0, -160
	for _ = 1, 40 do
		x = math.random(math.floor(-hx) + 12, math.floor(hx) - 12)
		z = math.random(math.floor(z1) + 12, math.floor(z2) - 12)
		if pointIsClear(x, z, m) then break end
	end
	return Vector3.new(x, y, z)
end

--// pads need breathing room; a thing that big can squeeze right up to cover.
--// without this the watcher only ever patrols the middle third of the house.
local function roamPoint()
	--// the sanctuary is the one place it never walks to: the promise has to
	--// hold every single time or the room is just decoration
	local p = randomArenaPoint(5, 2.5)
	if DIR.sanctuary then
		for _ = 1, 8 do
			local d = Vector3.new(p.X - DIR.sanctuary.X, 0, p.Z - DIR.sanctuary.Z).Magnitude
			if d >= DIR.radius + 14 then break end
			p = randomArenaPoint(5, 2.5)
		end
	end
	return p
end

local function spawnPointsForRound()
	local hx, _, z2 = arenaBounds()
	local pts = {}
	for i = 1, 6 do
		local x = -hx + 20 + (i - 1) * ((2 * hx - 40) / 5)
		table.insert(pts, Vector3.new(x, 3, z2 - 12))
	end
	return pts
end

--// the shop is a UI panel now (opened with E) - no pedestals, no floating price tags


local roundFolder = Instance.new("Folder")
roundFolder.Name, roundFolder.Parent = "RoundItems", Workspace
local pickupFolder = Instance.new("Folder")
pickupFolder.Name, pickupFolder.Parent = "Pickups", Workspace
local RunService = game:GetService("RunService")

--// ===================================================================
--//  THE SANCTUARY  -  one lit room the thing cannot enter
--//  A valley is where the next peak gets its height from.  It is also the
--//  only landmark in a pitch black house, which stops a player being lost as
--//  well as hunted.
--// ===================================================================
function SANCT.contains(pos)
	if not DIR.sanctuary or not pos then return false end
	local dx, dz = pos.X - DIR.sanctuary.X, pos.Z - DIR.sanctuary.Z
	return (dx * dx + dz * dz) <= (DIR.radius * DIR.radius)
end

function SANCT.build()
	--// far from the beacon, so hiding there always costs you time
	local spot = nil
	for _ = 1, 80 do
		local p = randomArenaPoint(1.35, 15)
		if not beacon or (p - beacon.Position).Magnitude > 90 then
			spot = p
			break
		end
	end
	spot = spot or randomArenaPoint(1.35, 15)
	DIR.sanctuary = spot
	local y = spot.Y

	local pad = Instance.new("Part")
	pad.Name = "SanctuaryFloor"
	pad.Shape = Enum.PartType.Cylinder
	pad.Size = Vector3.new(0.25, DIR.radius * 2, DIR.radius * 2)
	pad.CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, math.rad(90))
	pad.Anchored, pad.CanCollide = true, false
	pad.CanTouch, pad.CanQuery, pad.CastShadow = false, false, false
	pad.Material, pad.Color, pad.Transparency = Enum.Material.Neon, DIR.color, 0.86
	pad.Parent = roundFolder

	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		local post = makePart(roundFolder, "SanctuaryPost", Vector3.new(0.5, 5, 0.5),
			Vector3.new(spot.X + math.cos(a) * DIR.radius, y + 2.5, spot.Z + math.sin(a) * DIR.radius),
			Enum.Material.Neon, DIR.color)
		post.Transparency = 0.35
		post.CanCollide, post.CanTouch, post.CanQuery, post.CastShadow = false, false, false, false
	end

	local lamp = makePart(roundFolder, "SanctuaryLamp", Vector3.new(1, 1, 1), Vector3.new(spot.X, y + 9, spot.Z), Enum.Material.Neon, DIR.color)
	lamp.Transparency, lamp.CanCollide, lamp.CanTouch, lamp.CanQuery, lamp.CastShadow = true, false, false, false, false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = DIR.color, 52, 2.6
	light.Parent = lamp

	--// a column of light you can see through the fog from across the house
	local beam = makePart(roundFolder, "SanctuaryBeam", Vector3.new(0.8, 30, 0.8), Vector3.new(spot.X, y + 15, spot.Z), Enum.Material.Neon, DIR.color)
	beam.Transparency, beam.CanCollide, beam.CanTouch, beam.CanQuery, beam.CastShadow = true, false, false, false, false
end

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

--// it is not a wandering prop any more: on a scent it is faster than you are
local STAGE_SPEED = { sleep = 0, wander = 5.4, investigate = 9.6, hunt = 15.6, grab = 0 }
local watcherStage = "sleep"
local stageUntil = 0
local nextSearch = 0
local nextRepath = 0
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

--// the shell EchoWorld builds onto it: everything named Decor_* is pinned to
--// the torso every frame, so the coat, ribs and collar ride the animation
--// instead of being left standing at the spawn point. Hands and horns belong
--// to the arm and the head they were built on and are posed with them.
local wHandL = watcher:FindFirstChild("HandLeft")
local wHandR = watcher:FindFirstChild("HandRight")
local wHornL = watcher:FindFirstChild("HornLeft")
local wHornR = watcher:FindFirstChild("HornRight")
local DECOR_ORIGIN = CFrame.new(0, 6, 0)
local wDecor = {}
for i, p in ipairs(watcher:GetChildren()) do
	if p:IsA("BasePart") and string.sub(p.Name, 1, 6) == "Decor_" then
		wDecor[#wDecor + 1] = { part = p, offset = DECOR_ORIGIN:ToObjectSpace(p.CFrame), seed = i * 0.9 }
	end
end

local function turnTowards(current, goal, alpha)
	local delta = math.atan(math.sin(goal - current), math.cos(goal - current))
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
local watcherLastStage, watcherStageAt = "sleep", 0

local function poseWatcher(now, dt)
	if not watcher.Parent then return end
	if not (wTorso and wHead and wArmL and wArmR and wLegL and wLegR) then return end

	local stage = watcherStage
	if stage ~= watcherLastStage then
		watcherLastStage, watcherStageAt = stage, now
	end
	local stageAge = now - watcherStageAt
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

	--// the grab gets an anticipation beat: a smoothstep lunge that throws its
	--// weight forward over 0.16s, then a held shudder instead of a frozen pose
	local lunge, dip = 0, 0
	if stage == "grab" then
		local k = math.clamp(stageAge / 0.16, 0, 1)
		local s2 = k * k * (3 - 2 * k)
		lunge = s2 * 1.25
		dip = (1 - s2) * 0.30
		root = root * CFrame.new(0, 0, -lunge) * CFrame.new(math.sin(now * 19) * 0.035, 0, 0)
	end

	-- torso pivots at the hips, not the chest
	local roll = math.sin(watcherPhase) * 0.045
	local body = root * CFrame.Angles(watcherLean, 0, roll)
	local torsoCF = body * CFrame.new(0, RIG.torsoY, 0)
	wTorso.CFrame = torsoCF
	for _, d in ipairs(wDecor) do
		if d.part.Parent then
			--// cloth lags the body, so the coat swings a beat behind the step
			local sway = math.sin(now * 1.7 + d.seed) * 0.035
			d.part.CFrame = torsoCF * d.offset * CFrame.Angles(sway, 0, sway * 0.5)
		end
	end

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
		local world = math.atan(-d.X, -d.Z)
		headYaw = math.clamp(math.atan(math.sin(world - watcherYaw), math.cos(world - watcherYaw)), -1.0, 1.0)
	end
	if stage == "hunt" or stage == "grab" then
		headYaw = headYaw + math.sin(now * 12.0) * 0.035
	end
	local headPitch = (stage == "hunt" or stage == "grab") and (0.18 + dip) or (0.02 + math.sin(watcherBreath * 0.9) * 0.04)
	local headCF = body * CFrame.new(0, RIG.headY, 0.18) * CFrame.Angles(headPitch, headYaw, math.sin(now * 2.1) * 0.03)
	wHead.CFrame = headCF

	if wHornL then wHornL.CFrame = headCF * CFrame.new(-1.15, 1.25, 0.3) * CFrame.Angles(0, 0, 0.42) end
	if wHornR then wHornR.CFrame = headCF * CFrame.new(1.15, 1.25, 0.3) * CFrame.Angles(0, 0, -0.42) end
	if wEyeL then wEyeL.CFrame = headCF * CFrame.new(-0.72, 0.32, -1.58) end
	if wEyeR then wEyeR.CFrame = headCF * CFrame.new(0.72, 0.32, -1.58) end
	if wMouth then wMouth.CFrame = headCF * CFrame.new(0, -0.62, -1.60) * CFrame.Angles(0, 0, math.sin(now * 3) * 0.05) end

	-- arms: hang long, swing opposite the legs, hurl forward on the grab
	local armLCF = body * CFrame.new(-RIG.shoulderX, RIG.shoulderY, 0)
		* CFrame.Angles(-s * armAmp - armFwd, 0, -armOut) * CFrame.new(0, -RIG.armLen * 0.5, 0)
	local armRCF = body * CFrame.new(RIG.shoulderX, RIG.shoulderY, 0)
		* CFrame.Angles(s * armAmp - armFwd, 0, armOut) * CFrame.new(0, -RIG.armLen * 0.5, 0)
	wArmL.CFrame = armLCF
	wArmR.CFrame = armRCF
	if wHandL then wHandL.CFrame = armLCF * CFrame.new(0, -RIG.armLen * 0.5 - 1.15, 0) end
	if wHandR then wHandR.CFrame = armRCF * CFrame.new(0, -RIG.armLen * 0.5 - 1.15, 0) end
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
	local reach = HEAR_RADIUS * (strength or 1) * (DIR.hear[DIR.act] or 1)
	if dist > reach then return end
	watcherTarget = here
	local now = os.clock()
	if watcherStage == "wander" then
		watcherStage = "investigate"
		stageUntil = now + 9
	end
	if dist <= reach * 0.55 and now - watcherGrowlAt > 2.0 then
		watcherGrowlAt = now
		watcherStage = "hunt"
		--// a long chase, not a two second jog: it keeps your scent for 8s
		stageUntil = now + 8
	end
end

--// ===================================================================
--//  helpers
--// ===================================================================
local function activeCount()
	local n = 0
	for _ in pairs(activePlayers) do n = n + 1 end
	return n
end

--// how many people could actually be put in the house right now
local function eligibleCount()
	local n = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if not inTutorial[plr] then n = n + 1 end
	end
	return n
end

local function safeTeleport(plr, cf)
	local char = plr.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return end
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(cf)
end

local function setSpeedFor(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if grabActive[plr] then
		hum.WalkSpeed = 0
		return
	end
	local base = 18
	if activePlayers[plr] then
		base = 18 * speedMul
		if crouchState[plr] then base = base * 0.45 end
	end
	if ownedUpgrades[plr] and ownedUpgrades[plr].SwiftFeet then base = base * 1.15 end
	hum.WalkSpeed = base
end

local function addCoins(plr, amount)
	local ls = plr:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins")
	if c and c:IsA("IntValue") then c.Value = c.Value + amount end
end

local function spendCoins(plr, amount)
	local ls = plr:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins")
	if c and c:IsA("IntValue") and c.Value >= amount then
		c.Value = c.Value - amount
		return true
	end
	return false
end

--// ---------- rank / XP ----------
--// so tomorrow's player is a little further along than today's.  Every call is
--// wrapped: with no data store (Studio solo, a mock, an outage) the game still
--// runs, it just forgets when the session ends.
pcall(function()
	local ds = game:GetService("DataStoreService")
	RANK.store = ds:GetDataStore("EchoProfiles_v1")
end)

function RANK.indexFor(xp)
	local idx = 1
	for i, r in ipairs(RANK.ranks) do
		if xp >= r.xp then idx = i end
	end
	return idx
end

function RANK.info(xp)
	local i = RANK.indexFor(xp)
	local cur = RANK.ranks[i]
	local nxt = RANK.ranks[i + 1]
	return i, cur.name, (nxt and nxt.name or ""), cur.xp, (nxt and nxt.xp or cur.xp)
end

function RANK.push(plr, gained, reason)
	local prof = RANK.data[plr]
	if not prof then return end
	local _, name, nextName, base, goal = RANK.info(prof.xp)
	local ls = plr:FindFirstChild("leaderstats")
	if ls then
		local xpV = ls:FindFirstChild("XP")
		if xpV then xpV.Value = prof.xp end
		local rV = ls:FindFirstChild("Rank")
		if rV then rV.Value = name end
	end
	plr:SetAttribute("XP", prof.xp)
	plr:SetAttribute("Rank", name)
	RankEvent:FireClient(plr, prof.xp, name, nextName, base, goal, gained or 0, reason or "")
end

function RANK.award(plr, amount, reason)
	local prof = RANK.data[plr]
	if not prof or not amount or amount <= 0 then return end
	local before = RANK.indexFor(prof.xp)
	prof.xp = prof.xp + amount
	local after = RANK.indexFor(prof.xp)
	RANK.push(plr, amount, reason)
	if after > before then
		local _, name = RANK.info(prof.xp)
		PopupEvent:FireClient(plr, "RANK UP · " .. name)
	end
end

function RANK.key(plr)
	local ok, id = pcall(function() return plr.UserId end)
	if ok and type(id) == "number" and id > 0 then
		return "p_" .. tostring(id)
	end
	return nil
end

function RANK.save(plr)
	local prof = RANK.data[plr]
	if not prof or not RANK.store then return end
	local key = RANK.key(plr)
	if not key then return end
	pcall(function()
		RANK.store:SetAsync(key, { xp = prof.xp })
	end)
end

function RANK.load(plr)
	if RANK.data[plr] then return RANK.data[plr] end
	local prof = { xp = 0 }
	RANK.data[plr] = prof
	if RANK.store then
		local key = RANK.key(plr)
		if key then
			local ok, data = pcall(function() return RANK.store:GetAsync(key) end)
			if ok and type(data) == "table" and type(data.xp) == "number" then
				prof.xp = math.max(0, math.floor(data.xp))
			end
		end
	end
	RANK.push(plr, 0, "LOAD")
	return prof
end

--// ---------- beacon holder visuals ----------
local function clearHolderVisuals()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local h = char:FindFirstChild("BeaconHighlight")
			if h then h:Destroy() end
			local b = char:FindFirstChild("BeaconTag")
			if b then b:Destroy() end
		end
	end
end

local function setBeaconHolder(plr)
	clearHolderVisuals()
	beaconHolder = plr
	holdEndTime = os.clock() + BEACON_HOLD
	HeartbeatEvent:FireAllClients(plr and plr.Name or nil)
	if not plr or not plr.Character then return end
	local hl = Instance.new("Highlight")
	hl.Name = "BeaconHighlight"
	hl.FillColor, hl.OutlineColor = Color3.fromRGB(60, 255, 140), Color3.new(1, 1, 1)
	hl.FillTransparency, hl.DepthMode = 0.35, Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = plr.Character
	local head = plr.Character:FindFirstChild("Head")
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Name, bb.Size, bb.StudsOffset = "BeaconTag", UDim2.fromOffset(180, 44), Vector3.new(0, 3, 0)
		bb.AlwaysOnTop, bb.Parent = true, plr.Character
		bb.Adornee = head
		local tl = Instance.new("TextLabel")
		tl.Size, tl.BackgroundTransparency, tl.Font = UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold
		tl.TextScaled, tl.TextColor3 = true, Color3.fromRGB(60, 255, 140)
		tl.Text = "BEACON HOLDER"
		tl.Parent = bb
	end
end

--// ---------- elimination ----------
local function eliminate(victim, attacker)
	if not activePlayers[victim] then return end
	activePlayers[victim] = nil
	victim:SetAttribute("InRound", false)
	--// killed while held: let go, or the watcher stands over a corpse for 20s
	if grabActive[victim] then
		grabActive[victim] = nil
		if grabOwner == victim then grabOwner = nil end
		if watcherStage == "grab" then
			watcherStage = "wander"
			watcherTarget = roamPoint()
			stageUntil = os.clock() + math.random(10, 16)
		end
		GrabEvent:FireClient(victim, "End", false)
	end
	if beaconHolder == victim then
		clearHolderVisuals()
		beaconHolder = nil
		HeartbeatEvent:FireAllClients(nil)
		PopupEvent:FireAllClients("BEACON DROPPED!")
	end
	if attacker and attacker ~= victim then
		addCoins(attacker, KILL_REWARD)
		PopupEvent:FireAllClients(attacker.Name .. " ELIMINATED " .. victim.Name .. "!")
	else
		PopupEvent:FireAllClients(victim.Name .. " WAS ELIMINATED!")
	end
end

local function damagePlayer(victim, attacker, amount)
	local char = victim.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if attacker and attacker ~= victim then lastDamager[victim] = attacker end
	hum:TakeDamage(amount)
	if hum.Health <= 0 then
		local src = lastDamager[victim]
		lastDamager[victim] = nil
		eliminate(victim, src)
		return true
	end
	return false
end

--// ===================================================================
--//  rounds
--// ===================================================================
local function applyLighting(dark)
	if not dark then
		--// lobby light: exactly the numbers EchoWorld boots the server on, so
		--// the lobby looks the same before a round and after one
		Lighting.Brightness = 0.32
		Lighting.Ambient = Color3.fromRGB(6, 7, 9)
		Lighting.OutdoorAmbient = Color3.fromRGB(5, 6, 8)
		Lighting.FogColor = Color3.fromRGB(6, 7, 9)
		Lighting.FogStart = 8
		Lighting.FogEnd = 70
		Lighting.ExposureCompensation = -0.2
		pcall(function()
			Lighting.EnvironmentDiffuseScale = 0.16
			Lighting.EnvironmentSpecularScale = 0.2
		end)
		return
	end
	local id = currentModifier.id
	--// THE HOUSE. Ambient is nearly zero: you see what a bulb or an emergency
	--// strip is touching, and the fog eats everything past ~45 studs. Somebody
	--// 30 studs away is a shape. Somebody 45 away is not there.
	--// VISIBLE BUT DARK. The old numbers were a black screen with a rumour of
	--// a room in it: nothing could be read, so nobody could plan, so the only
	--// feeling left was confusion. These numbers give you walls, pillars and
	--// the shape of a person at 40 studs - and still no detail, no colours and
	--// no faces. You can be hunted in a room you can actually see.
	Lighting.Brightness = 0.55
	Lighting.Ambient = Color3.fromRGB(28, 29, 36)
	Lighting.OutdoorAmbient = Color3.fromRGB(22, 23, 30)
	Lighting.FogColor = Color3.fromRGB(10, 11, 16)
	Lighting.FogStart = 16
	Lighting.FogEnd = 82
	Lighting.ExposureCompensation = -0.5
	pcall(function()
		Lighting.EnvironmentDiffuseScale = 0.28
		Lighting.EnvironmentSpecularScale = 0.3
	end)
	if id == "FOG" then
		Lighting.FogStart = 10
		Lighting.FogEnd = 52
		Lighting.ExposureCompensation = -0.65
	elseif id == "BLACKOUT" then
		Lighting.Brightness = 0.08
		Lighting.Ambient = Color3.fromRGB(6, 6, 8)
		Lighting.OutdoorAmbient = Color3.fromRGB(5, 5, 7)
		Lighting.FogStart = 6
		Lighting.FogEnd = 30
		Lighting.ExposureCompensation = -1.4
	end
end

local function clearRoundFolder()
	for _, c in ipairs(roundFolder:GetChildren()) do c:Destroy() end
	for _, c in ipairs(pickupFolder:GetChildren()) do c:Destroy() end
end

--// a touched part can belong to a tool, an accessory model or a seat before it
--// reaches the character, so climb the whole chain instead of grabbing the
--// first Model ancestor and hoping it is the body
local function playerFromHit(hit)
	local node = hit
	while node and node ~= Workspace do
		if node:IsA("Model") then
			local plr = Players:GetPlayerFromCharacter(node)
			if plr then return plr end
		end
		node = node.Parent
	end
	return nil
end

local function spawnBeacon()
	local cpCol = Color3.fromRGB(90, 120, 160)
	beacon = makePart(roundFolder, "FinishBeacon", Vector3.new(10, 0.5, 10), randomArenaPoint(1.3), Enum.Material.SmoothPlastic, cpCol)
	beacon.CanCollide = false
	--// one pad, and it only answers you from close: a faint rim of cold light
	--// on the floor that you have to walk onto to be sure of
	beacon.Transparency = 0.86
	local bl = Instance.new("PointLight")
	bl.Color, bl.Range, bl.Brightness, bl.Enabled, bl.Parent = cpCol, 13, 0.45, true, beacon
	local beam = makePart(roundFolder, "BeaconBeam", Vector3.new(0.6, 22, 0.6), beacon.Position + Vector3.new(0, 11, 0), Enum.Material.Neon, cpCol)
	beam.Transparency, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = 0.94, false, false, false, false
	beacon.Touched:Connect(function(hit)
		if not roundActive or roundWinner or beaconHolder or suddenDeath then return end
		local plr = playerFromHit(hit)
		if not plr or not activePlayers[plr] then return end
		setBeaconHolder(plr)
		PopupEvent:FireAllClients(plr.Name .. " HAS THE BEACON! " .. BEACON_HOLD .. "s TO STEAL!")
		hearNoise(beacon.Position)
	end)
end

--// ---------- coins ----------
--// lifted from how Pet Sim 99 reads at a glance: a fat gold disc with a bright
--// rim, a raised emblem, a quick spin and glitter pouring off it.
local COIN_GOLD = Color3.fromRGB(255, 198, 42)
local COIN_LIGHT = Color3.fromRGB(255, 242, 178)
local COIN_DEEP = Color3.fromRGB(178, 104, 8)
local coinSpinners = {}

local function coinPart(model, name, size, mat, col, transparency)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = size
	part.Material = mat
	part.Color = col
	part.Transparency = transparency or 0
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function makeCoinVisual(pos)
	local model = Instance.new("Model")
	model.Name = "CoinPickup"
	--// cylinder axis is X, so the flat faces already point sideways: spin about Y
	local disc = coinPart(model, "Disc", Vector3.new(0.36, 3.4, 3.4), Enum.Material.Neon, COIN_GOLD, 0.06)
	local rim = coinPart(model, "Rim", Vector3.new(0.2, 3.66, 3.66), Enum.Material.Neon, COIN_LIGHT, 0.32)
	local emblem = coinPart(model, "Emblem", Vector3.new(0.52, 1.94, 1.94), Enum.Material.Neon, COIN_LIGHT, 0.12)
	coinPart(model, "Core", Vector3.new(0.6, 0.92, 0.92), Enum.Material.Neon, COIN_DEEP, 0)
	local probe = Instance.new("Part")
	probe.Name = "Touch"
	probe.Size = Vector3.new(4.2, 4.2, 4.2)
	probe.Transparency = 1
	probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CastShadow = true, false, false, false
	probe.CanTouch = true
	probe.Parent = model
	local base = pos + Vector3.new(0, 2.6, 0)
	local pivot = CFrame.new(base)
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") then part.CFrame = pivot end
	end
	model.WorldPivot = pivot
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spark.Rate = 7
	spark.Lifetime = NumberRange.new(0.45, 1.0)
	spark.Speed = NumberRange.new(0.6, 2.0)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.Color = ColorSequence.new(COIN_LIGHT, COIN_GOLD)
	spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
	spark.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	spark.LightEmission = 1
	spark.LightInfluence = 0
	spark.Parent = disc
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = COIN_GOLD, 16, 1.7, false
	glow.Parent = disc
	model.Parent = pickupFolder
	coinSpinners[model] = { base = base, spin = math.random() * 6.28, rate = 2.1 + math.random() * 0.9, phase = math.random() * 6.28 }
	return model, probe
end

task.spawn(function()
	while true do
		RunService.Heartbeat:Wait()
		local now = os.clock()
		for model, spin in pairs(coinSpinners) do
			if model.Parent == nil then
				coinSpinners[model] = nil
			else
				local lift = math.sin(now * 2 + spin.phase) * 0.32
				model:PivotTo(CFrame.new(spin.base + Vector3.new(0, lift, 0)) * CFrame.Angles(0, spin.spin + now * spin.rate, 0))
			end
		end
	end
end)

local function spawnCoinShower()
	local hx, z1, z2 = arenaBounds()
	for i = 1, 6 do
		local pos = Vector3.new(math.random(math.floor(-hx) + 10, math.floor(hx) - 10), 1.6, math.random(math.floor(z1) + 10, math.floor(z2) - 10))
		if not pointIsClear(pos.X, pos.Z, 4) then pos = randomArenaPoint(1.6, 4) end
		local model, probe = makeCoinVisual(pos)
		local claimed = false
		probe.Touched:Connect(function(hit)
			if claimed or not model.Parent then return end
			local p = playerFromHit(hit)
			if not p or not activePlayers[p] then return end
			claimed = true
			local worth = COIN_PICKUP_VALUE
			if ownedUpgrades[p] and ownedUpgrades[p].RichVein then worth = COIN_PICKUP_VALUE * 2 end
			addCoins(p, worth)
			PopupEvent:FireClient(p, "+" .. worth .. " COINS")
			coinSpinners[model] = nil
			model:Destroy()
		end)
		game:GetService("Debris"):AddItem(model, 25)
	end
end

local function resetPlayerRoundState(plr)
	lastPulse[plr] = nil
	lastClap[plr] = nil
	noiseLevel[plr] = 0
	crouchState[plr] = false
	sonarUses[plr] = 0
	clapsUsed[plr] = nil
	lastNoisePing[plr] = nil
end

local function beginRound()
	clearRoundFolder()
	suddenDeath = false
	roundWinner = nil
	beaconHolder = nil
	HeartbeatEvent:FireAllClients(nil)
	DIR.act = 0
	DIR.relief = false
	DIR.reliefUntil = 0
	DIR.sanctuary = nil

	currentModifier = MODIFIERS[math.random(1, #MODIFIERS)]
	local id = currentModifier.id
	speedMul = 1
	roundLength = ROUND_TIME
	arenaScale = 1
	if id == "SPEED" then
		speedMul = 1.4
		roundLength = 90
	elseif id == "TINY" then
		arenaScale = 0.58
	end
	pcall(function() arena:ScaleTo(arenaScale) end)
	GATE.init()
	for _, g in ipairs(GATE.list) do
		g.part.Position = Vector3.new(g.part.Position.X, g.openY, g.part.Position.Z)
		g.part.CanCollide = false
		g.closed = false
		g.openAt = 0
	end
	table.clear(clapsUsed)

	ModifierEvent:FireAllClients(currentModifier.id, currentModifier.name, currentModifier.desc)

	spawnBeacon()
	SANCT.build()

	beaconHolder = nil
	stealDebounce = 0
	table.clear(activePlayers)
	local pts = spawnPointsForRound()
	local i = 1
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local pHum = char and char:FindFirstChildOfClass("Humanoid")
		--// a dead or still-respawning player cannot be teleported and cannot be
		--// hurt, but they used to be counted as "alive in the round" anyway, so
		--// "last one standing" never fired and they could not be pulled in
		if not inTutorial[plr] and char and pHum and pHum.Health > 0 then
			activePlayers[plr] = true
			plr:SetAttribute("InRound", true)
			resetPlayerRoundState(plr)
			local sp = pts[((i - 1) % #pts) + 1]
			safeTeleport(plr, CFrame.lookAt(sp, sp + Vector3.new(0, 0, -1)))
			setSpeedFor(plr)
			i = i + 1
		else
			plr:SetAttribute("InRound", false)
		end
	end

	-- wake the watcher far away
	roundStartCount = 0
	for _ in pairs(activePlayers) do roundStartCount = roundStartCount + 1 end
	watcherActive = false
	watcherLastHit = {}
	placeWatcher(Vector3.new(0, 5, -320))
	watcher.Parent = Workspace

	applyLighting(true)
	roundActive = true
	RoundStateEvent:FireAllClients("ACTIVE", roundLength, "", nil, false)
end

local function revealEveryone()
	for plr in pairs(activePlayers) do
		if plr.Character and not plr.Character:FindFirstChild("FinaleHighlight") then
			local h = Instance.new("Highlight")
			h.Name = "FinaleHighlight"
			h.FillColor = Color3.fromRGB(255, 60, 60)
			h.OutlineColor = Color3.fromRGB(255, 255, 255)
			h.FillTransparency = 0.25
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Parent = plr.Character
		end
	end
end

local function clearFinaleHighlights()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local h = char:FindFirstChild("FinaleHighlight")
			if h then h:Destroy() end
		end
	end
end

local function triggerDetonation()
	suddenDeath = true
	clearHolderVisuals()
	beaconHolder = nil
	HeartbeatEvent:FireAllClients(nil)
	revealEveryone()
	FinaleEvent:FireAllClients("DETONATION", SUDDEN_DEATH_TIME)
	PopupEvent:FireAllClients("THE BEACON DETONATES — EVERYONE IS EXPOSED!")
	if beacon then
		local boom = Instance.new("Part")
		boom.Shape = Enum.PartType.Ball
		boom.Size = Vector3.new(4, 4, 4)
		boom.Position = beacon.Position + Vector3.new(0, 2, 0)
		boom.Anchored, boom.CanCollide, boom.Material = true, false, Enum.Material.Neon
		boom.Color = Color3.fromRGB(120, 200, 255)
		boom.Parent = roundFolder
		game:GetService("TweenService"):Create(boom, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = Vector3.new(120, 120, 120), Transparency = 1 }):Play()
		game:GetService("Debris"):AddItem(boom, 1.5)
		beacon:Destroy()
		beacon = nil
	end
end

local function pickSuddenDeathWinner()
	local best, bestHp = nil, -1
	for plr in pairs(activePlayers) do
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		local hp = (hum and hum.Health > 0) and hum.Health or -1
		if hp > bestHp then
			best, bestHp = plr, hp
		end
	end
	return best
end

local function endRound(winner, reason)
	roundActive = false
	roundWinner = winner
	clearHolderVisuals()
	clearFinaleHighlights()
	clearRoundFolder()
	HeartbeatEvent:FireAllClients(nil)
	watcherActive = false
	watcherStage = "sleep"
	watcherSpeedNow = 0
	watcher.Parent = nil
	for held in pairs(grabActive) do
		local h = held.Character and held.Character:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 then
			h.WalkSpeed = 18
			h.JumpPower = 50
		end
		--// otherwise the red grab overlay hangs over the lobby for 20s
		GrabEvent:FireClient(held, "End", false)
	end
	table.clear(grabActive)
	grabOwner = nil
	applyLighting(false)
	pcall(function() arena:ScaleTo(1) end)
	arenaScale = 1

	for plr in pairs(activePlayers) do
		plr:SetAttribute("InRound", false)
		plr:SetAttribute("InSanctuary", false)
		plr:SetAttribute("NearDoor", false)
		--// the long game: even a lost night moved the rank forward
		if plr == winner then
			RANK.award(plr, 150, "WIN")
		else
			RANK.award(plr, 45, "SURVIVE")
		end
	end
	table.clear(activePlayers)
	--// the HUD stops ticking the moment you are out of the round, so a half
	--// filled noise bar used to freeze on screen until the next round began
	for _, plr in ipairs(Players:GetPlayers()) do
		noiseLevel[plr] = 0
		crouchState[plr] = false
		lastNoisePing[plr] = nil
		HudEvent:FireClient(plr, 0, false, nil)
	end

	if winner then
		addCoins(winner, WIN_REWARD)
		local ls = winner:FindFirstChild("leaderstats")
		local w = ls and ls:FindFirstChild("Wins")
		if w and w:IsA("IntValue") then w.Value = w.Value + 1 end
	end

	local txt = reason
	if winner and reason == "BEACON" then
		txt = winner.Name .. " ESCAPED WITH THE BEACON!"
	elseif winner and reason == "SUDDEN" then
		txt = winner.Name .. " SURVIVED THE DETONATION!"
	elseif winner and reason == "LAST" then
		txt = winner.Name .. " SURVIVED, LAST ONE STANDING!"
	elseif not winner then
		txt = "NOBODY MADE IT OUT."
	end
	FinaleEvent:FireAllClients("ENDED", 0)
	for t = 3, 1, -1 do
		RoundStateEvent:FireAllClients("ENDED", t, txt)
		task.wait(1)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		safeTeleport(plr, CFrame.lookAt(Vector3.new(0, 62.6, 20), Vector3.new(0, 62.6, -10)))
		setSpeedFor(plr)
	end
end

local function watcherSound(pitch, vol, range)
	local host = wTorso or watcher
	if not host then return end
	local snd = Instance.new("Sound")
	snd.SoundId = "rbxassetid://138087017"
	snd.Volume = vol or 1.0
	snd.PlaybackSpeed = pitch or 0.6
	snd.RollOffMaxDistance = range or 150
	snd.RollOffMinDistance = 8
	snd.Parent = host
	snd:Play()
	game:GetService("Debris"):AddItem(snd, 5)
end

--// ===================================================================
--//  THE DOORS
--//  Three iron shutters, one in each gap of the long walls.  Shutting one
--//  stops whatever is chasing you for a few seconds - and stops whoever is
--//  behind you just the same.  That is the whole idea of it.
--// ===================================================================

function GATE.init()
	table.clear(GATE.list)
	table.clear(GATE.smashAt)
	for _, part in ipairs(arena:GetChildren()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 5) == "Gate_" then
			--// TINY scales the whole model about a pivot at y=0, so the only
			--// stable number is the height at scale 1, carried in an attribute
			local home = part:GetAttribute("HomeY") or part.Position.Y
			local scale = arenaScale or 1
			local closedY = home * scale
			table.insert(GATE.list, {
				part = part,
				closedY = closedY,
				openY = closedY + 23 * scale,
				closed = false,
				openAt = 0,
			})
			part.CanCollide = false
		end
	end
end

function GATE.set(g, shut)
	if g.closed == shut then return end
	g.closed = shut
	local p = g.part
	--// the shutter is set, not tweened: a door that is solid but still drawn
	--// up in the ceiling is worse than no door at all.
	if shut then
		--// anyone standing in the gap gets stepped out of it, or the shutter
		--// closes around their waist and they are welded to the doorway
		for plr in pairs(activePlayers) do
			local char = plr.Character
			local r = char and char:FindFirstChild("HumanoidRootPart")
			if r then
				local dx, dz = r.Position.X - p.Position.X, r.Position.Z - p.Position.Z
				if math.abs(dx) < 10 and math.abs(dz) < 2.6 and math.abs(r.Position.Y - p.Position.Y) < 14 then
					r.Position = Vector3.new(r.Position.X, r.Position.Y, p.Position.Z + (dz >= 0 and 3.5 or -3.5))
				end
			end
		end
	end
	p.Position = Vector3.new(p.Position.X, shut and g.closedY or g.openY, p.Position.Z)
	p.CanCollide = shut
	if not shut then g.openAt = 0 end
end

function GATE.nearest(pos, range)
	local best, bestD = nil, range or 14
	for _, g in ipairs(GATE.list) do
		local p = g.part.Position
		local d = math.sqrt((p.X - pos.X) * (p.X - pos.X) + (p.Z - pos.Z) * (p.Z - pos.Z))
		if d < bestD then best, bestD = g, d end
	end
	return best
end

function GATE.tick(now)
	for _, g in ipairs(GATE.list) do
		if g.closed and g.openAt > 0 and now > g.openAt then
			GATE.set(g, false)
			PopupEvent:FireAllClients("A DOOR SLIDES OPEN")
		end
		--// it cannot open a door. It goes through them.
		if g.closed and watcherActive then
			local p = g.part.Position
			local dx, dz = p.X - watcherPos.X, p.Z - watcherPos.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 14 and (watcherStage == "hunt" or watcherStage == "investigate") then
				if GATE.smashAt[g] == nil then
					GATE.smashAt[g] = now
					PopupEvent:FireAllClients("IT IS TEARING AT THE DOOR")
					watcherSound(0.32, 1.6, 190)
				elseif now - GATE.smashAt[g] > 4 then
					GATE.smashAt[g] = nil
					GATE.set(g, false)
					PopupEvent:FireAllClients("IT SMASHED THE DOOR OPEN")
					watcherSound(0.26, 2.0, 220)
				end
			else
				GATE.smashAt[g] = nil
			end
		end
	end
end

local function shove(root, dir, power, lift)
	if not root or not root:IsA("BasePart") then return end
	local v = dir * power + Vector3.new(0, lift or 26, 0)
	root.AssemblyLinearVelocity = v
	task.delay(0.08, function()
		if root.Parent then root.AssemblyLinearVelocity = v end
	end)
end

--// getting caught opens the escape QTE: tap the circles for GRAB_TIME
--// seconds. Break out and it hurls you free - run out of time and it kills you.
local function finishGrab(plr, escaped, push)
	local g = grabActive[plr]
	if not g then return end
	grabActive[plr] = nil
	if grabOwner == plr then grabOwner = nil end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 then
		hum.WalkSpeed = 18
		hum.JumpPower = 50
		setSpeedFor(plr)
	end
	GrabEvent:FireClient(plr, "End", escaped and true or false)
	--// the valley: whatever just happened, the next few seconds are quiet
	DIR.reliefUntil = os.clock() + DIR.reliefTime
	if escaped then
		RANK.award(plr, 30, "GRAB")
		PopupEvent:FireClient(plr, "YOU BROKE FREE!")
		if root and push then shove(root, push, 82, 34) end
		watcherStage = "wander"
		watcherTarget = roamPoint()
		stageUntil = os.clock() + math.random(10, 16)
		--// the recoil used to move the watch point blind: it could land inside
		--// cover and the next path would snap the body straight through a wall
		local back = watcherPos - (push or Vector3.new(0, 0, -1)) * 12
		local bhx, bz1, bz2 = arenaBounds()
		back = Vector3.new(math.clamp(back.X, -bhx + 6, bhx - 6), 5, math.clamp(back.Z, bz1 + 6, bz2 - 6))
		if pointIsClear(back.X, back.Z, 2) then watcherPos = back end
		watcherSound(0.3, 1.4, 160)
	else
		PopupEvent:FireAllClients(plr.Name .. " COULDN'T BREAK FREE!")
		watcherSound(0.25, 1.9, 220)
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
		watcherStage = "wander"
		watcherTarget = roamPoint()
		stageUntil = os.clock() + math.random(12, 18)
	end
end

local function watcherGrab(plr, root, now)
	if grabOwner or grabActive[plr] then return end
	watcherLastHit[plr] = now
	watcherStage = "grab"
	stageUntil = now + GRAB_TIME
	grabOwner = plr
	local push = root.Position - watcherPos
	push = Vector3.new(push.X, 0, push.Z)
	if push.Magnitude < 0.1 then push = Vector3.new(0, 0, -1) end
	push = push.Unit
	grabActive[plr] = { deadline = now + GRAB_TIME, push = push }
	watcherYaw = math.atan(-push.X, -push.Z)
	watcherSound(0.45, 1.8, 180)
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	end
	PopupEvent:FireClient(plr, "IT'S GOT YOU — TAP THE CIRCLES!")
	GrabEvent:FireClient(plr, "Start", GRAB_TIME)
	--// server fail-safe: the timer kills you even if the client never answers
	task.delay(GRAB_TIME + 0.3, function()
		local g = grabActive[plr]
		if g and os.clock() >= g.deadline then
			finishGrab(plr, false, g.push)
		end
	end)
end

--// ---------- walls ----------
--// it is far too big to fit through a wall, and it cannot see through one.
--// both of those used to be false: it walked straight through cover and
--// grabbed people standing on the far side of it.
local hitParams = RaycastParams.new()
hitParams.FilterType = Enum.RaycastFilterType.Exclude
hitParams.IgnoreWater = true

local WALL_SLIDE = { 0.8, -0.8, 1.7, -1.7 }

local function castFromWatcher(dir, dist)
	hitParams.FilterDescendantsInstances = { watcher }
	return Workspace:Raycast(watcherPos + Vector3.new(0, 2, 0), dir * dist, hitParams)
end

local function watcherPathClear(dir, dist)
	local hit = castFromWatcher(dir, dist)
	if not hit then return true end
	local model = hit.Instance.Parent
	if model and model:FindFirstChildOfClass("Humanoid") then return true end
	return false
end

local function watcherSees(root)
	if not root then return true end
	local ignore = { watcher }
	if root.Parent then ignore[#ignore + 1] = root.Parent end
	hitParams.FilterDescendantsInstances = ignore
	local fromPos = watcherPos + Vector3.new(0, 6.5, 0)
	return Workspace:Raycast(fromPos, root.Position - fromPos, hitParams) == nil
end

--// ---------- watcher navigation ----------
--// a coarse grid + BFS so it walks around cover instead of grinding along it
local NAV_CELL = 8
local navBlocked, navW, navH, navScale = nil, 0, 0, nil
local navPath, navIndex = nil, 1

local function buildNav()
	local hx, z1, z2 = arenaBounds()
	navW = math.floor((hx * 2) / NAV_CELL) + 1
	navH = math.floor((z2 - z1) / NAV_CELL) + 1
	navScale = arenaScale
	navBlocked = {}
	for iy = 1, navH do
		for ix = 1, navW do
			local x = -hx + (ix - 1) * NAV_CELL
			local z = z1 + (iy - 1) * NAV_CELL
			if not pointIsClear(x, z, 3.2) then navBlocked[iy * 1000 + ix] = true end
		end
	end
	navPath, navIndex = nil, 1
end

local function cellOf(pos)
	local hx, z1 = arenaBounds()
	local ix = math.floor((pos.X + hx) / NAV_CELL) + 1
	local iy = math.floor((pos.Z - z1) / NAV_CELL) + 1
	return math.clamp(ix, 1, navW), math.clamp(iy, 1, navH)
end

local function findPath(fromPos, toPos)
	if not navBlocked or navScale ~= arenaScale then buildNav() end
	local sx, sy = cellOf(fromPos)
	local tx, ty = cellOf(toPos)
	local startKey = sy * 1000 + sx
	local goalKey = ty * 1000 + tx
	if navBlocked[goalKey] then
		--// target sat inside cover: take the nearest open cell to it
		local bestKey, bestD = nil, 1e9
		for oy = -3, 3 do
			for ox = -3, 3 do
				local nx, ny = tx + ox, ty + oy
				if nx >= 1 and nx <= navW and ny >= 1 and ny <= navH then
					local nk = ny * 1000 + nx
					if not navBlocked[nk] then
						local dd = ox * ox + oy * oy
						if dd < bestD then bestD, bestKey = dd, nk end
					end
				end
			end
		end
		if bestKey then goalKey = bestKey else return nil end
	end
	local prev = { [startKey] = startKey }
	local queue = { startKey }
	local head = 1
	local found = false
	while head <= #queue do
		local key = queue[head]
		head = head + 1
		if key == goalKey then
			found = true
			break
		end
		local cy = math.floor(key / 1000)
		local cx = key - cy * 1000
		local n1 = key + 1
		local n2 = key - 1
		local n3 = key + 1000
		local n4 = key - 1000
		if cx < navW and not navBlocked[n1] and not prev[n1] then prev[n1] = key queue[#queue + 1] = n1 end
		if cx > 1 and not navBlocked[n2] and not prev[n2] then prev[n2] = key queue[#queue + 1] = n2 end
		if cy < navH and not navBlocked[n3] and not prev[n3] then prev[n3] = key queue[#queue + 1] = n3 end
		if cy > 1 and not navBlocked[n4] and not prev[n4] then prev[n4] = key queue[#queue + 1] = n4 end
	end
	if not found then return nil end
	local path = {}
	local k = goalKey
	while true do
		local cy = math.floor(k / 1000)
		local cx = k - cy * 1000
		local hx, z1 = arenaBounds()
		table.insert(path, 1, Vector3.new(-hx + (cx - 1) * NAV_CELL, 5, z1 + (cy - 1) * NAV_CELL))
		if k == startKey then break end
		k = prev[k]
	end
	return path
end

local function updateWatcher(now, dt)
	if not watcherActive then
		if watcherStage ~= "sleep" then
			watcherStage = "sleep"
			watcherSpeedNow = 0
		end
		return
	end

	if watcherStage == "sleep" then
		watcherStage = "wander"
		watcherTarget = roamPoint()
		stageUntil = now + 12
		watcherSound(0.35, 1.4, 170)
	end
	--// a peak is only a peak if the seconds after it are quiet
	if DIR.reliefUntil > now and watcherStage ~= "grab" and watcherStage ~= "wander" then
		watcherStage = "wander"
		watcherTarget = roamPoint()
		stageUntil = now + DIR.reliefTime
	end
	--// a grab nobody is in (left, died, round reset) must never freeze it
	if watcherStage == "grab" and not grabOwner then
		watcherStage = "wander"
		watcherTarget = roamPoint()
		stageUntil = now + math.random(8, 14)
	end
	if watcherRise < 1 then
		watcherRise = math.min(1, watcherRise + dt * 0.85)
	end

	local stage = watcherStage

	--// stage clocks: hunting cools into investigating, then back to patrol
	if stage == "hunt" and now > stageUntil then
		watcherStage, stage = "investigate", "investigate"
		stageUntil = now + 5
	end
	if stage == "investigate" and now > stageUntil then
		watcherStage, stage = "wander", "wander"
		watcherTarget = roamPoint()
		stageUntil = now + math.random(10, 18)
		watcherSound(0.4, 0.9, 120)
	end

	--// the beacon holder's heartbeat is the loudest thing in the house
	if beaconHolder and beaconHolder.Character then
		local hr = beaconHolder.Character:FindFirstChild("HumanoidRootPart")
		if hr and stage ~= "wander" and math.random() < 0.5 then
			watcherTarget = Vector3.new(hr.Position.X, 5, hr.Position.Z)
			stageUntil = math.max(stageUntil, now + 4)
		end
	end

	local spd = (STAGE_SPEED[stage] or 0) * (DIR.speed[DIR.act] or 1)
	--// re-route about once a second, then follow the corners
	local goalPos = watcherTarget
	if spd > 0 and now > nextRepath then
		nextRepath = now + 1.1
		local path = findPath(watcherPos, watcherTarget)
		if path and #path > 1 then
			navPath, navIndex = path, 2
		else
			navPath, navIndex = nil, 1
		end
	end
	if navPath and navPath[navIndex] then
		local wp = navPath[navIndex]
		if (Vector3.new(watcherPos.X, 5, watcherPos.Z) - wp).Magnitude < 3.5 then
			navIndex = navIndex + 1
			wp = navPath[navIndex]
		end
		if wp then goalPos = wp end
	else
		navPath = nil
	end
	local delta = goalPos - watcherPos
	delta = Vector3.new(delta.X, 0, delta.Z)
	local dist = delta.Magnitude
	local moved = 0
	if spd > 0 and dist > 1.0 then
		local step = math.min(spd * dt, dist)
		local dir = delta.Unit
		if not watcherPathClear(dir, math.min(step + 1.4, 3.0)) then
			--// too wide for the gap: feel along the wall, or give up the scent
			local free = nil
			for _, ang in ipairs(WALL_SLIDE) do
				local d = CFrame.Angles(0, ang, 0) * dir
				if watcherPathClear(d, 2.4) then
					free = d
					break
				end
			end
			if free then
				dir = free
				step = step * 0.65
			else
				step = 0
				if now > nextRepath then
					nextRepath = now + 1.6
					watcherTarget = roamPoint()
					stageUntil = now + math.random(7, 12)
					if watcherStage == "hunt" then
						watcherStage = "investigate"
					end
				end
			end
		end
		if step > 0 then
			watcherPos = watcherPos + dir * step
			moved = step
			local turnRate = (stage == "hunt") and 10 or 4
			watcherYaw = turnTowards(watcherYaw, math.atan(-dir.X, -dir.Z), dt * turnRate)
		end
	elseif stage == "wander" and now > stageUntil then
		watcherTarget = roamPoint()
		stageUntil = now + math.random(10, 18)
	elseif stage == "investigate" and dist <= 1.4 and now > nextSearch then
		-- searching the noise: erratic little steps around the source
		nextSearch = now + 1.1
		watcherTarget = Vector3.new(watcherPos.X + math.random(-10, 10), 5, watcherPos.Z + math.random(-10, 10))
	end
	watcherSpeedNow = moved / math.max(dt, 0.001)

	--// heavy footsteps, louder the closer it gets
	if moved > 0.05 then
		local interval = (stage == "hunt") and 0.42 or 0.78
		if now > watcherStepAt then
			watcherStepAt = now + interval
			watcherSound((stage == "hunt") and 0.34 or 0.28, (stage == "hunt") and 1.1 or 0.8, 130)
		end
	end

	local hx, z1, z2 = arenaBounds()
	watcherPos = Vector3.new(math.clamp(watcherPos.X, -hx + 6, hx - 6), 5, math.clamp(watcherPos.Z, z1 + 6, z2 - 6))
	--// the sanctuary edge is a rule, not a mesh: it gets pushed back out
	if DIR.sanctuary then
		local dx, dz = watcherPos.X - DIR.sanctuary.X, watcherPos.Z - DIR.sanctuary.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < DIR.radius + 4 then
			if d < 0.01 then dx, dz, d = 0, 1, 1 end
			local push = (DIR.radius + 4) / d
			watcherPos = Vector3.new(DIR.sanctuary.X + dx * push, 5, DIR.sanctuary.Z + dz * push)
			if watcherStage == "hunt" then
				watcherStage = "investigate"
			end
		end
	end
	placeWatcher(watcherPos)

	--// it senses bodies, but it does not kill - it grabs and throws
	for plr in pairs(activePlayers) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 and watcherStage ~= "grab"
			and DIR.reliefUntil <= now and not SANCT.contains(root.Position) then
			local d2 = (root.Position - watcherPos).Magnitude
			--// it has eyes now. Crouching is the only thing that keeps you out
			--// of its line of sight at range; standing tall in a corridor is a
			--// sentence.
			local sense = crouchState[plr] and 6.5 or 20.0
			--// a wall between the two of you is a wall between the two of you
			if (d2 <= sense or d2 <= 5.0) and watcherSees(root) then
				if d2 <= sense and watcherStage ~= "hunt" then
					watcherStage = "hunt"
					stageUntil = now + 4
				end
				if d2 <= 5.0 and (not watcherLastHit[plr] or now - watcherLastHit[plr] > 8) then
					watcherGrab(plr, root, now)
				end
			end
		end
	end
end

--// ===================================================================
--//  players
--// ===================================================================
local function setupPlayer(player)
	if ownedUpgrades[player] then return end
	local ls = Instance.new("Folder")
	ls.Name, ls.Parent = "leaderstats", player
	local coins = Instance.new("IntValue")
	coins.Name, coins.Value, coins.Parent = "Coins", 50, ls
	local wins = Instance.new("IntValue")
	wins.Name, wins.Value, wins.Parent = "Wins", 0, ls
	--// XP and rank ride in leaderstats so the player list shows the climb
	local xpV = Instance.new("IntValue")
	xpV.Name, xpV.Value, xpV.Parent = "XP", 0, ls
	local rankV = Instance.new("StringValue")
	rankV.Name, rankV.Value, rankV.Parent = "Rank", RANK.ranks[1].name, ls
	player:SetAttribute("InSanctuary", false)
	task.spawn(function()
		RANK.load(player)
	end)

	ownedUpgrades[player] = { LongSight = false, DoubleJump = false, DoorSense = false, SilentSoles = false, SwiftFeet = false, RichVein = false, SteadyNerves = false, IronSkin = false }
	inTutorial[player] = true
	--// failsafe: never let a stuck tutorial pause the whole server
	task.delay(60, function()
		if inTutorial[player] then
			inTutorial[player] = false
			TutorialEvent:FireClient(player, "Close")
			setSpeedFor(player)
		end
	end)
	player:SetAttribute("InRound", false)
	player:SetAttribute("SilentSoles", false)
	ShopEvent:FireClient(player, ownedUpgrades[player])
	TutorialEvent:FireClient(player, "Open")

	local function prepareCharacter(char)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 6)
		if not hum then return end
		--// no name tags, ever: the whole game is guesswork about who is where
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.NameDisplayDistance = 0
		hum.HealthDisplayDistance = 0
		local iron = ownedUpgrades[player] and ownedUpgrades[player].IronSkin
		local maxHp = iron and 130 or 100
		hum.MaxHealth = maxHp
		--// a fresh body spawns with the 100 it was built with even after the cap
		--// is raised, so IRON SKIN owners were respawning at 100/130
		if hum.Health < maxHp then hum.Health = maxHp end
		if hum.Health > maxHp then hum.Health = maxHp end
		setSpeedFor(player)
		hum.Died:Connect(function()
			local src = lastDamager[player]
			lastDamager[player] = nil
			eliminate(player, src)
		end)
	end
	--// the first character can exist before this script ever runs
	if player.Character then prepareCharacter(player.Character) end
	player.CharacterAdded:Connect(prepareCharacter)
end

Players.PlayerAdded:Connect(setupPlayer)
for _, existing in ipairs(Players:GetPlayers()) do
	setupPlayer(existing)
end

Players.PlayerRemoving:Connect(function(player)
	RANK.save(player)
	RANK.data[player] = nil
	activePlayers[player] = nil
	ownedUpgrades[player] = nil
	lastPulse[player] = nil
	lastClap[player] = nil
	lastNoisePing[player] = nil
	inTutorial[player] = nil
	noiseLevel[player] = nil
	crouchState[player] = nil
	ghosts[player] = nil
	ghostCooldown[player] = nil
	lastDamager[player] = nil
	sonarUses[player] = nil
	clapsUsed[player] = nil
	alertGuis[player] = nil
	alertLevels[player] = nil
	grabActive[player] = nil
	if grabOwner == player then
		grabOwner = nil
		--// otherwise the watcher stands over an empty spot until the round ends
		if watcherStage == "grab" then
			watcherStage = "wander"
			watcherTarget = roamPoint()
			stageUntil = os.clock() + math.random(8, 14)
		end
	end
	if beaconHolder == player then
		clearHolderVisuals()
		beaconHolder = nil
		HeartbeatEvent:FireAllClients(nil)
	end
end)

--// ===================================================================
--//  remotes from clients
--// ===================================================================
GrabEvent.OnServerEvent:Connect(function(player, action)
	if action ~= "Escape" then return end
	local g = grabActive[player]
	if not g then return end
	if os.clock() > g.deadline then return end
	finishGrab(player, true, g.push)
end)

TutorialEvent.OnServerEvent:Connect(function(player, action)
	if action ~= "Done" then return end
	inTutorial[player] = false
	setSpeedFor(player)
	player:SetAttribute("InRound", false)
end)

ShopEvent.OnServerEvent:Connect(function(player, action, key)
	if typeof(action) ~= "string" then return end
	local upg = ownedUpgrades[player]
	if not upg then return end
	if action == "Sync" then
		ShopEvent:FireClient(player, upg)
		return
	end
	if action == "Buy" and typeof(key) == "string" and UPGRADES[key] and upg[key] then
		--// clicking a card you already own used to do nothing at all, silently
		PopupEvent:FireClient(player, "ALREADY OWNED")
		return
	end
	if action == "Buy" and typeof(key) == "string" and UPGRADES[key] and not upg[key] then
		if spendCoins(player, UPGRADES[key].price) then
			upg[key] = true
			if key == "SilentSoles" then
				player:SetAttribute("SilentSoles", true)
			elseif key == "IronSkin" then
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.MaxHealth = 130
					--// a ghost shopping for upgrades must not pump 30hp into its old body
					if hum.Health > 0 then hum.Health = math.min(130, hum.Health + 30) end
				end
			elseif key == "SwiftFeet" then
				setSpeedFor(player)
			end
			ShopEvent:FireClient(player, upg)
			PopupEvent:FireClient(player, "PURCHASED " .. UPGRADES[key].name .. "!")
		else
			PopupEvent:FireClient(player, "NOT ENOUGH COINS!")
		end
	end
end)

GhostEvent.OnServerEvent:Connect(function(player, action)
	if not roundActive or typeof(action) ~= "string" then return end
	if activePlayers[player] then return end
	local now = os.clock()
	if ghostCooldown[player] and now - ghostCooldown[player] < 3.0 then return end
	local cost = 0
	if action == "Creak" then cost = 10
	elseif action == "Flicker" then cost = 15
	elseif action == "Knock" then cost = 25
	elseif action == "Whisper" then cost = 20
	else return end
	if not spendCoins(player, cost) then
		PopupEvent:FireClient(player, "NOT ENOUGH COINS!")
		return
	end
	ghostCooldown[player] = now
	if action == "Creak" then
		GhostEvent:FireAllClients("Creak", randomArenaPoint(3))
	elseif action == "Flicker" then
		GhostEvent:FireAllClients("Flicker")
	elseif action == "Knock" then
		local pos = randomArenaPoint(3)
		GhostEvent:FireAllClients("Knock", pos)
		hearNoise(pos)
	elseif action == "Whisper" then
		local pool = {}
		for p in pairs(activePlayers) do table.insert(pool, p) end
		if #pool == 0 then
			addCoins(player, cost)
			PopupEvent:FireClient(player, "NOBODY TO WHISPER TO - COINS BACK")
			return
		end
		local target = pool[math.random(1, #pool)]
		PopupEvent:FireClient(target, "SOMETHING WHISPERS YOUR NAME...")
		noiseLevel[target] = math.min(100, (noiseLevel[target] or 0) + 25)
	end
	PopupEvent:FireClient(player, "GHOST TRICK USED (-" .. cost .. " COINS)")
end)

EchoEvent.OnServerEvent:Connect(function(player, action, arg)
	if typeof(action) ~= "string" then return end
	if not roundActive or not activePlayers[player] then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local now = os.clock()
	local upg = ownedUpgrades[player] or {}

	if action == "Crouch" then
		crouchState[player] = arg and true or false
		setSpeedFor(player)
		return
	end

	if action == "Pulse" then
		--// SONAR IS GONE. The house is read by ear, by the one clap and by
		--// whatever light you can find. Nothing to fire back.
		return
	end

	if action == "Gate" then
		--// slam the nearest door. It blocks the corridor for a few seconds:
		--// that can save you from the thing, and it can seal the person
		--// behind you in with it.
		local char2 = player.Character
		local r2 = char2 and char2:FindFirstChild("HumanoidRootPart")
		if not r2 then return end
		local g = GATE.nearest(r2.Position, 16)
		if not g then
			PopupEvent:FireClient(player, "NO DOOR IN REACH")
			return
		end
		local shutting = not g.closed
		GATE.set(g, shutting)
		if shutting then
			g.openAt = now + ((upg.DoorSense and 16) or 9)
			PopupEvent:FireAllClients(player.Name .. " SLAMMED A DOOR")
			--// leaning on iron is loud. Anyone who buys STEADY NERVES does it
			--// without telling the house where they are.
			if not upg.SteadyNerves then
				hearNoise(r2.Position, 1.4)
			end
		else
			PopupEvent:FireAllClients(player.Name .. " OPENED A DOOR")
		end
		return
	end

	if action == "Clap" then
		--// ONE CLAP A NIGHT. It is the whole point: you spend it when the dark
		--// has beaten you, and it costs you your position to use it.
		if (clapsUsed[player] or 0) >= 1 then
			PopupEvent:FireClient(player, "YOUR CLAP IS SPENT")
			return
		end
		clapsUsed[player] = 1
		lastClap[player] = now
		local sndPart = Instance.new("Part")
		sndPart.Size, sndPart.Position = Vector3.new(1, 1, 1), root.Position
		sndPart.Anchored, sndPart.CanCollide, sndPart.Transparency = true, false, 1
		sndPart.Parent = Workspace
		local snd = Instance.new("Sound")
		--// the clap is a tell, not a jumpscare: a quarter of the original volume, short reach
		snd.SoundId, snd.Volume, snd.RollOffMaxDistance = "rbxassetid://138087017", 0.4, 110
		snd.Parent = sndPart
		snd:Play()
		game:GetService("Debris"):AddItem(sndPart, 2.5)

		local dir = root.CFrame.LookVector
		if typeof(arg) == "Vector3" and arg.Magnitude > 0.01 then dir = arg.Unit end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { arena }
		params.IgnoreWater = true

		local pts = { root.Position }
		local pos = root.Position
		local d = dir
		local travelled = 0
		local bounces = 0
		while travelled < 56 and bounces < 4 do
			local stepLen = 4
			local res = Workspace:Raycast(pos, d * stepLen, params)
			if res then
				local refl = d - 2 * d:Dot(res.Normal) * res.Normal
				if refl.Magnitude < 0.05 then refl = Vector3.new(0, 0, 1) end
				pos = res.Position + res.Normal * 0.8
				d = refl.Unit
				bounces = bounces + 1
				table.insert(pts, pos)
				travelled = travelled + 1
				hearNoise(pos)
			else
				pos = pos + d * stepLen
				travelled = travelled + stepLen
				table.insert(pts, pos)
			end
		end

		ClapWaveEvent:FireAllClients(pts, Color3.fromRGB(255, 60, 50))
		--// the payoff: for a few seconds you can SEE the house and everything
		--// in it. The price: it heard that from the other end of the map.
		local revealDur = (upg.LongSight and 6.0) or 4.0
		EchoRevealEvent:FireClient(player, root.Position, 110, revealDur, Color3.fromRGB(255, 90, 70), false)
		hearNoise(root.Position, 2.6)

		local hitSet = {}
		for _, wavePos in ipairs(pts) do
			for target in pairs(activePlayers) do
				if target ~= player and not hitSet[target] and target.Character then
					local tRoot = target.Character:FindFirstChild("HumanoidRootPart")
					if tRoot and tRoot:IsA("BasePart") and (tRoot.Position - wavePos).Magnitude <= 8 then
						hitSet[target] = true
						local push = (tRoot.Position - root.Position)
						push = Vector3.new(push.X, 0, push.Z)
						if push.Magnitude < 0.1 then push = Vector3.new(0, 0, -1) end
						KnockbackEvent:FireClient(target, push.Unit * 70 + Vector3.new(0, 24, 0))
						if damagePlayer(target, player, 30) then
							PopupEvent:FireClient(player, "CLAPPED " .. target.Name .. "!")
						else
							PopupEvent:FireClient(player, "HIT " .. target.Name .. " (-30 HP)")
						end
					end
				end
			end
		end
		return
	end

end)

--// ===================================================================
--//  main loop
--// ===================================================================
task.spawn(function()
	-- wait until at least one player exists
	if #Players:GetPlayers() == 0 then Players.PlayerAdded:Wait() task.wait(0.5) end

	while true do
		--// with an empty server this loop used to open and close a round every
		--// second forever: events spammed, coins showered, CPU burned, and the
		--// round counter climbed while nobody was there to play it
		while #Players:GetPlayers() == 0 do
			Players.PlayerAdded:Wait()
			task.wait(0.5)
		end

		--// -------- intermission / lobby --------
		roundActive = false
		roundWinner = nil
		beaconHolder = nil
		suddenDeath = false
		table.clear(activePlayers)
		for _, plr in ipairs(Players:GetPlayers()) do
			plr:SetAttribute("InRound", false)
		end
		clearHolderVisuals()
		clearFinaleHighlights()
		clearRoundFolder()
		HeartbeatEvent:FireAllClients(nil)
		applyLighting(false)
		pcall(function() arena:ScaleTo(1) end)
		arenaScale = 1
		watcherActive = false
		watcherStage = "sleep"
		watcherSpeedNow = 0
		watcher.Parent = nil
		speedMul = 1
		roundLength = ROUND_TIME
		ModifierEvent:FireAllClients("NONE", "NEXT ROUND", "Modifier rolls when the round starts.")

		local t = 15
		while t > 0 do
			--// the lobby never freezes for someone reading the tutorial
			RoundStateEvent:FireAllClients("INTERMISSION", t, "")
			t = t - 1
			task.wait(1)
		end

		--// anyone still reading gets swept into the round
		for plr, busy in pairs(inTutorial) do
			if busy then
				inTutorial[plr] = false
				TutorialEvent:FireClient(plr, "Close")
				setSpeedFor(plr)
			end
		end

		--// everybody still reading the tutorial: hold the lobby instead of
		--// opening and instantly closing empty rounds ("nobody made it out")
		local waited = 0
		while eligibleCount() == 0 and #Players:GetPlayers() > 0 and waited < 60 do
			RoundStateEvent:FireAllClients("INTERMISSION", 0, "")
			task.wait(0.5)
			waited = waited + 0.5
		end

		beginRound()

		--// -------- round --------
		local startT = os.clock()
		local endT = startT + roundLength
		local nextCoins = startT + 12
		local nextNoiseTick = 0
		local watcherAwakeAt = startT + 30

		while roundActive do
			local now = os.clock()

			--// -------- the director: three acts on one rising slope --------
			local frac = math.clamp((now - startT) / math.max(roundLength, 1), 0, 1)
			local act = 1
			if suddenDeath or frac >= DIR.fraction[2] then
				act = 3
			elseif frac >= DIR.fraction[1] then
				act = 2
			end
			local reliefNow = DIR.reliefUntil > now
			if act ~= DIR.act then
				local prev = DIR.act
				DIR.act, DIR.relief = act, reliefNow
				DirectorEvent:FireAllClients(act, DIR.title[act], reliefNow)
				if currentModifier.id ~= "FOG" and currentModifier.id ~= "BLACKOUT" then
					Lighting.FogEnd = DIR.fog[act]
				end
				if prev ~= 0 and act > 1 then
					PopupEvent:FireAllClients("ACT " .. (act == 2 and "II" or "III") .. " · " .. DIR.title[act])
				end
			elseif reliefNow ~= DIR.relief then
				DIR.relief = reliefNow
				DirectorEvent:FireAllClients(act, DIR.title[act], reliefNow)
			end

			-- end conditions
			if not roundWinner then
				if beaconHolder then
					local rem = math.ceil(holdEndTime - now)
					local bHum = beaconHolder.Character and beaconHolder.Character:FindFirstChildOfClass("Humanoid")
					--// dying on the same tick the hold completes used to hand the win
					--// to a corpse - drop the beacon instead
					if rem <= 0 and (not bHum or bHum.Health <= 0) then
						clearHolderVisuals()
						beaconHolder = nil
						HeartbeatEvent:FireAllClients(nil)
						PopupEvent:FireAllClients("BEACON DROPPED!")
					elseif rem <= 0 then
						roundWinner = beaconHolder
						endRound(roundWinner, "BEACON")
						break
					end
				end
				if now > endT then
					if not suddenDeath then
						if activeCount() >= 2 then
							triggerDetonation()
							endT = now + SUDDEN_DEATH_TIME
						else
							local w = pickSuddenDeathWinner()
							if w then
								endRound(w, "SUDDEN")
							else
								endRound(nil, "TIME")
							end
							break
						end
					else
						local w = pickSuddenDeathWinner()
						endRound(w, "SUDDEN")
						break
					end
				end
				local alive = activeCount()
				if alive == 0 then
					--// the house took everybody: close it out, no winner
					endRound(nil, "TIME")
					break
				end
				if roundStartCount >= 2 and alive == 1 and not suddenDeath and now - startT > 3 then
					--// one left breathing: they win the round right now, no waiting the clock out
					local last = nil
					for plr in pairs(activePlayers) do last = plr end
					endRound(last, "LAST")
					break
				end
			end

			-- heartbeat ping + countdown
			local roundRem = math.max(0, math.ceil(endT - now))
			local beaconRem = nil
			local msg = ""
			if beaconHolder then
				beaconRem = math.max(0, math.ceil(holdEndTime - now))
				msg = beaconHolder.Name .. " HAS BEACON • " .. beaconRem .. "s"
			elseif suddenDeath then
				msg = "SUDDEN DEATH — NO ONE IS HIDDEN"
			end
			--// arg2 is ALWAYS the round clock; the beacon timer rides in arg4
			RoundStateEvent:FireAllClients("ACTIVE", roundRem, msg, beaconRem, suddenDeath)

			-- watcher wake + movement
			if not watcherActive and now > watcherAwakeAt then
				watcherActive = true
				watcherTarget = roamPoint()
				placeWatcher(Vector3.new(0, 5, -318))
				watcherRise = 0
				watcherYaw = 0
				stageUntil = now + 16
				PopupEvent:FireAllClients("SOMETHING WOKE UP IN THE HOUSE...")
			end
			updateWatcher(now, 0.1)
			GATE.tick(now)

			-- noise system
			if now > nextNoiseTick then
				nextNoiseTick = now + 0.2
				for plr in pairs(activePlayers) do
					local char = plr.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if root and hum and hum.Health > 0 then
						local inSan = SANCT.contains(root.Position)
						if (plr:GetAttribute("InSanctuary") and true or false) ~= inSan then
							plr:SetAttribute("InSanctuary", inSan)
							PopupEvent:FireClient(plr, inSan and "SANCTUARY · IT CANNOT REACH YOU HERE" or "YOU LEFT THE SANCTUARY")
						end
						local vel = root.AssemblyLinearVelocity
						local speed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
						local silent = ownedUpgrades[plr] and ownedUpgrades[plr].SilentSoles
						local gain = 0
						if speed > 15 then
							gain = 12
						elseif speed > 7 then
							gain = 1.35   --// walking is quiet now: ~15s of walking before you ping
						else
							gain = -9
						end
						if silent then gain = gain * 0.5 end
						if currentModifier.id == "THIN_FLOOR" then gain = gain * 2 end
						if crouchState[plr] then gain = gain - 3 end
						local lvl = math.clamp((noiseLevel[plr] or 0) + gain, 0, 100)
						noiseLevel[plr] = lvl
						if lvl >= 100 and (not lastNoisePing[plr] or now - lastNoisePing[plr] > 2.5) then
							lastNoisePing[plr] = now
							noiseLevel[plr] = 60
							NoiseEvent:FireAllClients("SPRINT", root.Position)
							PopupEvent:FireClient(plr, "TOO LOUD! YOU JUST PINGED YOURSELF")
							hearNoise(root.Position)
						end
						local nearDoor = GATE.nearest(root.Position, 16) ~= nil
						if (plr:GetAttribute("NearDoor") and true or false) ~= nearDoor then
							plr:SetAttribute("NearDoor", nearDoor)
						end
						local pingLeft = nil
						HudEvent:FireClient(plr, math.floor(lvl), crouchState[plr] and true or false, pingLeft)
					end
				end
			end

			-- steal the beacon
			if beaconHolder then
				if not beaconHolder.Character or (beaconHolder.Character:FindFirstChildOfClass("Humanoid") and beaconHolder.Character:FindFirstChildOfClass("Humanoid").Health <= 0) then
					clearHolderVisuals()
					beaconHolder = nil
					HeartbeatEvent:FireAllClients(nil)
				elseif now - stealDebounce > 1.0 then
					local hRoot = beaconHolder.Character:FindFirstChild("HumanoidRootPart")
					if hRoot then
						for other in pairs(activePlayers) do
							if other ~= beaconHolder and other.Character then
								local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
								if oRoot and (oRoot.Position - hRoot.Position).Magnitude <= 5 then
									stealDebounce = now
									setBeaconHolder(other)
									PopupEvent:FireAllClients(other.Name .. " STOLE THE BEACON!")
									break
								end
							end
						end
					end
				end
			end

			-- coin showers
			if now > nextCoins then
				nextCoins = now + 20
				spawnCoinShower()
			end

			task.wait(0.1)
		end
	end
end)


--// ===================================================================
--//  LOBBY COIN CRATE
--//  hit-game lobbies always have something to do while you wait. This is a
--//  crate that drops into the plaza every 45 seconds and pays the first player
--//  to reach it 20 coins - no queue, no menu, no waiting for the round.
--// ===================================================================
task.spawn(function()
	local lobbyFolder = Workspace:WaitForChild("Lobby", 30)
	if not lobbyFolder then return end
	local CRATE_SPOTS = {
		Vector3.new(-16, 62.4, 6),
		Vector3.new(14, 62.4, 12),
		Vector3.new(-14, 62.4, -12),
		Vector3.new(22, 62.4, -18),
	}
	while true do
		task.wait(31)
		if #Players:GetPlayers() > 0 then
			local spot = CRATE_SPOTS[math.random(1, #CRATE_SPOTS)]
			local crate = Instance.new("Part")
			crate.Name = "CoinCrate"
			crate.Size = Vector3.new(3.2, 3.2, 3.2)
			crate.Position = spot
			crate.Anchored, crate.CanCollide = true, false
			crate.Material, crate.Color = Enum.Material.WoodPlanks, Color3.fromRGB(96, 66, 36)
			crate.Parent = lobbyFolder
			local trim = Instance.new("Part")
			trim.Name = "CoinCrateTrim"
			trim.Size = Vector3.new(3.4, 0.3, 3.4)
			trim.CFrame = crate.CFrame
			trim.Anchored, trim.CanCollide = true, false
			trim.Material, trim.Color = Enum.Material.Neon, Color3.fromRGB(255, 214, 80)
			trim.Transparency = 0.15
			trim.Parent = lobbyFolder
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 214, 80), 22, 1.8
			glow.Parent = crate
			local tag = Instance.new("BillboardGui")
			tag.Adornee = crate
			tag.Size = UDim2.fromOffset(260, 70)
			tag.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
			tag.MaxDistance = 120
			tag.AlwaysOnTop = false
			tag.Parent = crate
			local tagText = Instance.new("TextLabel")
			tagText.Size = UDim2.fromScale(1, 1)
			tagText.BackgroundTransparency = 1
			tagText.Font = Enum.Font.GothamBlack
			tagText.TextScaled = true
			tagText.TextColor3 = Color3.fromRGB(255, 226, 140)
			tagText.TextStrokeTransparency = 0.35
			tagText.Text = "FREE COINS"
			tagText.Parent = tag

			local claimed = false
			crate.Touched:Connect(function(hit)
				if claimed then return end
				local plr = playerFromHit(hit)
				if not plr then return end
				claimed = true
				addCoins(plr, 20)
				PopupEvent:FireClient(plr, "+20 COINS FROM THE CRATE")
				crate:Destroy()
				trim:Destroy()
			end)
			task.wait(16)
			if crate.Parent then
				crate:Destroy()
				trim:Destroy()
			end
		end
	end
end)

--// ===================================================================
--//  the beacon only lights up when somebody is standing near it
--// ===================================================================
task.spawn(function()
	while true do
		task.wait(0.15)
		local pads = {}
		for _, c in ipairs(roundFolder:GetChildren()) do
			if c:IsA("BasePart") and c.Name == "FinishBeacon" then
				table.insert(pads, c)
			end
		end
		if #pads > 0 then
			for _, pad in ipairs(pads) do
				local nearest = 9999
				for plr in pairs(activePlayers) do
					local char = plr.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root then
						local d = (root.Position - pad.Position).Magnitude
						if d < nearest then nearest = d end
					end
				end
				local near = nearest < 20
				pad.Material = near and Enum.Material.Neon or Enum.Material.SmoothPlastic
				pad.Transparency = near and 0.2 or 0.95
				local light = pad:FindFirstChildOfClass("PointLight")
				if light then light.Enabled = near end
			end
		end
	end
end)
