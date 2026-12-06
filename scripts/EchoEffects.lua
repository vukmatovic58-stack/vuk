--// ===================================================================
--//  ECHO SCULPTOR 4.0   |   StarterPlayer/StarterPlayerScripts/EchoEffects
--//  Every 3D visual and sound: sonar rings, clap waves, footprints,
--//  the heartbeat, knockback, ghost tricks. UI lives in EchoClient.
--// ===================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local RoundStateEvent = ReplicatedStorage:WaitForChild("RoundStateEvent")
local EchoRevealEvent = ReplicatedStorage:WaitForChild("EchoRevealEvent")
local KnockbackEvent = ReplicatedStorage:WaitForChild("KnockbackEvent")
local HeartbeatEvent = ReplicatedStorage:WaitForChild("HeartbeatEvent")
local GhostEvent = ReplicatedStorage:WaitForChild("GhostEvent")
local NoiseEvent = ReplicatedStorage:WaitForChild("NoiseEvent")
local ClapWaveEvent = ReplicatedStorage:WaitForChild("ClapWaveEvent")
local FinaleEvent = ReplicatedStorage:WaitForChild("FinaleEvent")
local PopupEvent = ReplicatedStorage:WaitForChild("PopupEvent")

local SOUNDS = {
	ping = "rbxasset://sounds/electronicpingshort.wav",
	heart = "rbxassetid://1839824380",
	creak = "rbxassetid://9114052162",
}

local phase = "INTERMISSION"
local baseFov = camera.FieldOfView

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		inst[k] = v
	end
	if parent then inst.Parent = parent end
	return inst
end

local function tween(inst, time, props, style)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local gui = new("ScreenGui", {
	Name = "EchoFX",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 5,
}, player:WaitForChild("PlayerGui"))

local vignette = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 40, 40),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
}, gui)

local flash = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 40,
}, gui)

RoundStateEvent.OnClientEvent:Connect(function(p)
	phase = p
end)

--// ===================================================================
--//  3D effect helpers
--// ===================================================================
local fxFolder = new("Folder", { Name = "EchoFX", Parent = Workspace })

local function ringAt(pos, radius, duration, color, alpha)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored, ring.CanCollide, ring.CanTouch, ring.CanQuery = true, false, false, false
	ring.Material, ring.Color = Enum.Material.Neon, color
	ring.Transparency = alpha or 0.25
	ring.CastShadow = false
	ring.Parent = fxFolder
	tween(ring, duration, {
		Size = Vector3.new(0.4, radius * 2, radius * 2),
		Transparency = 1,
	}, Enum.EasingStyle.Quad)
	Debris:AddItem(ring, duration + 0.3)
	return ring
end

local function pingSound(pos, volume, pitch)
	local part = Instance.new("Part")
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.Position = pos
	part.Anchored, part.CanCollide, part.CanTouch, part.Transparency = true, false, false, 1
	part.Parent = fxFolder
	local snd = Instance.new("Sound")
	snd.SoundId = SOUNDS.ping
	snd.Volume = volume or 1
	snd.PlaybackSpeed = pitch or 1
	snd.RollOffMaxDistance = 220
	snd.Parent = part
	snd:Play()
	Debris:AddItem(part, 3)
end

local SHAKE_BIND = "EchoShake"
local function shakeCamera(power, duration)
	local t = 0
	--// must run AFTER the camera updates, otherwise the shake never shows up
	RunService:BindToRenderStep(SHAKE_BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
		t = t + dt
		if t >= duration then
			pcall(function()
				RunService:UnbindFromRenderStep(SHAKE_BIND)
			end)
			return
		end
		local k = 1 - (t / duration)
		local off = Vector3.new((math.random() - 0.5) * power * k, (math.random() - 0.5) * power * k, 0)
		camera.CFrame = camera.CFrame * CFrame.new(off)
	end)
end

local function flashScreen(color, strength)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1
	tween(flash, 0.09, { BackgroundTransparency = 1 - (strength or 0.6) })
	task.delay(0.12, function()
		tween(flash, 0.45, { BackgroundTransparency = 1 })
	end)
end

--// ===================================================================
--//  the CLAP: a red shockwave that lights the whole house
--// ===================================================================
local CLAP_RED = Color3.fromRGB(255, 48, 36)
local CLAP_DEEP = Color3.fromRGB(180, 14, 18)
local CLAP_HOT = Color3.fromRGB(255, 186, 160)
local CLAP_STEP = 0.028

local clapCC = Lighting:FindFirstChild("EchoClapCC")
if not clapCC then
	clapCC = Instance.new("ColorCorrectionEffect")
	clapCC.Name = "EchoClapCC"
	clapCC.TintColor = Color3.fromRGB(255, 255, 255)
	clapCC.Contrast = 0
	clapCC.Brightness = 0
	clapCC.Parent = Lighting
end

--// captured fresh every clap: the manager changes Lighting every round,
--// so a cached copy would slam the arena back to the wrong brightness.
local function lightingBase()
	return {
		brightness = Lighting.Brightness,
		ambient = Lighting.Ambient,
		outdoor = Lighting.OutdoorAmbient,
	}
end

local function arenaFlood(power)
	local base = lightingBase()
	local p = power or 1
	Lighting.Brightness = base.brightness
	Lighting.Ambient = base.ambient
	Lighting.OutdoorAmbient = base.outdoor
	tween(Lighting, 0.08, {
		Brightness = base.brightness + 3.4 * p,
		Ambient = Color3.fromRGB(126, 34, 32),
		OutdoorAmbient = Color3.fromRGB(120, 32, 30),
	})
	clapCC.TintColor = Color3.fromRGB(255, 168, 158)
	clapCC.Contrast = 0.22 * p
	clapCC.Brightness = 0.07 * p
	tween(clapCC, 0.18, { Contrast = 0, Brightness = 0 })
	task.delay(0.22, function()
		tween(Lighting, 1.0, {
			Brightness = base.brightness,
			Ambient = base.ambient,
			OutdoorAmbient = base.outdoor,
		})
		tween(clapCC, 1.1, { TintColor = Color3.fromRGB(255, 255, 255) })
	end)
end

--// an expanding shell of red light
local function blastSphere(pos, radius, duration, color)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(2, 2, 2)
	ball.CFrame = CFrame.new(pos)
	ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery = true, false, false, false
	ball.Material, ball.Color = Enum.Material.Neon, color
	ball.Transparency = 0.42
	ball.CastShadow = false
	ball.Parent = fxFolder
	tween(ball, duration, {
		Size = Vector3.new(radius * 2, radius * 2, radius * 2),
		Transparency = 1,
	}, Enum.EasingStyle.Quint)
	Debris:AddItem(ball, duration + 0.2)
	return ball
end

--// a glowing ember left behind on the path
local function ember(pos, life, color)
	local e = Instance.new("Part")
	e.Shape = Enum.PartType.Ball
	e.Size = Vector3.new(2.2, 2.2, 2.2)
	e.CFrame = CFrame.new(pos)
	e.Anchored, e.CanCollide, e.CanTouch, e.CanQuery = true, false, false, false
	e.Material, e.Color = Enum.Material.Neon, color
	e.Transparency = 0.2
	e.CastShadow = false
	e.Parent = fxFolder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 36
	light.Brightness = 3.2
	light.Shadows = false
	light.Parent = e
	tween(light, life, { Brightness = 0, Range = 10 })
	tween(e, life, { Transparency = 1, Size = Vector3.new(6, 6, 6) }, Enum.EasingStyle.Quad)
	Debris:AddItem(e, life + 0.2)
end

--// the light actually travels: a hot bulb flies down the bounce path
local function travelBeam(points, step)
	local bulb = Instance.new("Part")
	bulb.Shape = Enum.PartType.Ball
	bulb.Size = Vector3.new(1.8, 1.8, 1.8)
	bulb.CFrame = CFrame.new(points[1])
	bulb.Anchored, bulb.CanCollide, bulb.CanTouch, bulb.CanQuery = true, false, false, false
	bulb.Material, bulb.Color = Enum.Material.Neon, CLAP_RED
	bulb.Transparency = 0.05
	bulb.CastShadow = false
	bulb.Parent = fxFolder
	local light = Instance.new("PointLight")
	light.Color = CLAP_RED
	light.Range = 64
	light.Brightness = 5.5
	light.Shadows = false
	light.Parent = bulb
	for i = 2, #points do
		task.delay((i - 1) * step, function()
			if bulb.Parent then
				bulb.CFrame = CFrame.new(points[i])
			end
		end)
	end
	local travel = #points * step
	task.delay(travel, function()
		if bulb.Parent then
			tween(light, 0.6, { Brightness = 0, Range = 12 })
			tween(bulb, 0.55, { Transparency = 1 })
		end
	end)
	Debris:AddItem(bulb, travel + 0.9)
	return bulb
end

--// ===================================================================
--//  sonar / clap / reveal
--// ===================================================================
local function revealPlayer(char, duration)
	local old = char:FindFirstChild("EchoReveal")
	if old then old:Destroy() end
	local hl = Instance.new("Highlight")
	hl.Name = "EchoReveal"
	hl.FillColor = Color3.fromRGB(0, 210, 255)
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 0.45
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = char
	Debris:AddItem(hl, duration)
end

--// a shockwave made of segments instead of one giant glowing plate:
--// reads as a moving ring, throws almost no bloom, never blinds you
local function pulseWall(pos, reach, duration, color, alpha)
	local segs = 26
	local dim = Color3.new(color.R * 0.55, color.G * 0.55, color.B * 0.55)
	local r0 = 4
	for i = 1, segs do
		local ang = (i / segs) * math.pi * 2
		local piece = Instance.new("Part")
		piece.Size = Vector3.new(2.4, 1.6, 1.1)
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = true, false, false, false
		piece.Material, piece.Color = Enum.Material.Neon, dim
		piece.Transparency = alpha or 0.45
		piece.CastShadow = false
		local cf0 = CFrame.new(pos + Vector3.new(math.cos(ang) * r0, 1.1, math.sin(ang) * r0)) * CFrame.Angles(0, -ang, 0)
		piece.CFrame = cf0
		piece.Parent = fxFolder
		local cf1 = CFrame.new(pos + Vector3.new(math.cos(ang) * reach, 1.1, math.sin(ang) * reach)) * CFrame.Angles(0, -ang, 0)
		tween(piece, duration, { CFrame = cf1, Transparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(piece, duration + 0.1)
	end
end

--// a quiet light that breathes out instead of a neon ball
local function softGlow(pos, range, brightness, life, color)
	local bulb = Instance.new("Part")
	bulb.Shape = Enum.PartType.Ball
	bulb.Size = Vector3.new(1, 1, 1)
	bulb.CFrame = CFrame.new(pos)
	bulb.Anchored, bulb.CanCollide, bulb.CanTouch, bulb.CanQuery = true, false, false, false
	bulb.Material, bulb.Color = Enum.Material.SmoothPlastic, color
	bulb.Transparency = 1
	bulb.Parent = fxFolder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = bulb
	tween(light, life, { Brightness = 0, Range = range * 0.5 })
	Debris:AddItem(bulb, life + 0.1)
end

EchoRevealEvent.OnClientEvent:Connect(function(pos, radius, duration, color)
	local col = color or Color3.fromRGB(0, 200, 255)
	local waveTime = math.min(duration * 0.7, 1.5)

	pulseWall(pos, radius, waveTime, col, 0.35)
	task.delay(0.14, function()
		pulseWall(pos, radius * 0.8, waveTime * 0.85, col, 0.6)
	end)

	--// a faint ground wash so the floor still answers the ping
	ringAt(pos, radius * 0.98, duration, col, 0.82)
	softGlow(pos + Vector3.new(0, 1.5, 0), radius * 0.6, 0.55, waveTime * 0.9, col)

	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if myRoot and (myRoot.Position - pos).Magnitude < 30 then
		local fov = baseFov
		tween(camera, 0.08, { FieldOfView = baseFov + 5 })
		task.delay(0.1, function()
			tween(camera, 0.35, { FieldOfView = fov })
		end)
	end

	pingSound(pos, 0.75, 0.9)
	task.delay(0.09, function()
		pingSound(pos, 0.35, 1.5)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - pos).Magnitude <= radius then
				revealPlayer(plr.Character, duration)
			end
		end
	end
end)

ClapWaveEvent.OnClientEvent:Connect(function(points, color)
	if type(points) ~= "table" or #points == 0 then return end
	local startPos = points[1]
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local close = myRoot and (myRoot.Position - startPos).Magnitude < 55

	--// the entire house lights up red the instant you clap
	arenaFlood(close and 1.25 or 0.85)
	blastSphere(startPos, 26, 0.65, CLAP_RED)
	blastSphere(startPos, 12, 0.4, CLAP_HOT)
	travelBeam(points, CLAP_STEP)

	if close then
		local fov = baseFov
		tween(camera, 0.06, { FieldOfView = baseFov + 18 })
		task.delay(0.1, function()
			tween(camera, 0.4, { FieldOfView = fov })
		end)
		shakeCamera(2.8, 0.42)
		flashScreen(CLAP_RED, 0.4)
	elseif myRoot then
		--// you can still SEE the wave roll across the house from far away
		flashScreen(CLAP_DEEP, 0.14)
	end

	local shown = 0
	for i, pt in ipairs(points) do
		task.delay((i - 1) * CLAP_STEP, function()
			ringAt(pt, 18, 0.7, CLAP_RED, 0.1)
			ringAt(pt, 12, 0.58, CLAP_DEEP, 0.3)
			ringAt(pt, 6, 0.38, CLAP_HOT, 0.35)
			ringAt(pt, 2.6, 0.3, Color3.new(1, 1, 1), 0.72)
			ember(pt, 0.55 + (i % 30) * 0.01, CLAP_RED)
			shown = shown + 1
			if shown % 5 == 0 then
				pingSound(pt, 0.45, 1.35)
			end
		end)
	end
end)

KnockbackEvent.OnClientEvent:Connect(function(force)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and typeof(force) == "Vector3" then
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + force
		shakeCamera(3, 0.45)
		flashScreen(Color3.fromRGB(255, 70, 70), 0.35)
		blastSphere(root.Position, 7, 0.3, Color3.fromRGB(255, 120, 90))
	end
end)

NoiseEvent.OnClientEvent:Connect(function(kind, pos)
	if typeof(pos) ~= "Vector3" then return end
	if kind == "DECOY" then
		ringAt(pos, 30, 1.2, Color3.fromRGB(60, 210, 255), 0.35)
	else
		ringAt(pos, 18, 1.0, Color3.fromRGB(255, 190, 80), 0.45)
		pingSound(pos, 0.7, 1.4)
	end
end)

--// ---------- heartbeat hunter ----------
local heartSound = new("Sound", {
	SoundId = SOUNDS.heart,
	Volume = 0,
	Looped = false,
	Parent = SoundService,
})
local nextBeat = 0
local beatIntensity = 0

local holderNow = nil
HeartbeatEvent.OnClientEvent:Connect(function(holderName)
	holderNow = holderName
	if not holderName then
		beatIntensity = 0
		heartSound.Volume = 0
	end
end)

RunService.RenderStepped:Connect(function(dt)
	-- heartbeat
	local holderName = holderNow
	local closeness = 0
	if holderName then
		local holder = Players:FindFirstChild(holderName)
		local myChar = player.Character
		local hRoot = holder and holder.Character and holder.Character:FindFirstChild("HumanoidRootPart")
		local mRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
		if hRoot and mRoot then
			local d = (hRoot.Position - mRoot.Position).Magnitude
			closeness = math.clamp(1 - d / 130, 0, 1)
		elseif holder and holder ~= player then
			closeness = 0.15
		end
	end
	beatIntensity = beatIntensity + ((closeness - beatIntensity) * math.min(1, dt * 5))
	if beatIntensity > 0.03 then
		local now = os.clock()
		if now >= nextBeat then
			local interval = 0.95 - 0.55 * beatIntensity
			nextBeat = now + interval
			heartSound.Volume = 0.15 + beatIntensity * 1.1
			heartSound.PlaybackSpeed = 0.85 + beatIntensity * 0.5
			heartSound:Play()
			vignette.BackgroundTransparency = 1 - (0.16 * beatIntensity)
			TweenService:Create(vignette, TweenInfo.new(interval * 0.8), { BackgroundTransparency = 1 }):Play()
		end
	end
end)

--// ===================================================================
--//  ghost effects
--// ===================================================================
local creakSound = new("Sound", {
	SoundId = SOUNDS.creak,
	Volume = 1.2,
	RollOffMaxDistance = 160,
	Parent = fxFolder,
})

GhostEvent.OnClientEvent:Connect(function(action, pos)
	if action == "Creak" and typeof(pos) == "Vector3" then
		local part = Instance.new("Part")
		part.Size = Vector3.new(0.2, 0.2, 0.2)
		part.Position = pos
		part.Anchored, part.CanCollide, part.Transparency = true, false, 1
		part.Parent = fxFolder
		local snd = creakSound:Clone()
		snd.Parent = part
		snd:Play()
		Debris:AddItem(part, 4)
	elseif action == "Flicker" then
		local original = Lighting.Brightness
		for i = 1, 3 do
			Lighting.Brightness = 2.5
			task.wait(0.08)
			Lighting.Brightness = original
			task.wait(0.12)
		end
		flashScreen(Color3.fromRGB(255, 255, 220), 0.12)
	elseif action == "Knock" and typeof(pos) == "Vector3" then
		pingSound(pos, 1.1, 0.85)
		ringAt(pos, 26, 1.4, Color3.fromRGB(255, 255, 255), 0.3)
	end
end)

--// ===================================================================
--//  footprints
--// ===================================================================
local lastFoot = {}
RunService.Heartbeat:Connect(function()
	if phase ~= "ACTIVE" then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root and hum.Health > 0 and not plr:GetAttribute("SilentSoles") then
			local vel = root.AssemblyLinearVelocity
			local speed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
			local now = os.clock()
			local last = lastFoot[plr] or 0
			if speed > 4 and now - last > 0.3 then
				lastFoot[plr] = now
				local foot = Instance.new("Part")
				foot.Size = Vector3.new(0.9, 0.08, 1.4)
				foot.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, math.atan(-vel.X, -vel.Z), 0)
				foot.Anchored, foot.CanCollide, foot.CanTouch, foot.CanQuery = true, false, false, false
				foot.Material, foot.Color = Enum.Material.Neon, Color3.fromRGB(90, 200, 255)
				foot.Transparency = 0.45
				foot.Parent = fxFolder
				TweenService:Create(foot, TweenInfo.new(4, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
				Debris:AddItem(foot, 4.2)
			end
		end
	end
end)

FinaleEvent.OnClientEvent:Connect(function(kind)
	if kind == "DETONATION" then
		flashScreen(Color3.fromRGB(200, 240, 255), 0.8)
	elseif kind == "ENDED" then
		flashScreen(Color3.fromRGB(255, 255, 255), 0.15)
	end
end)


--// ===================================================================
--//  sound design  (rbxasset:// files ship with every Roblox client,
--//  so nothing here can fail to load or need a permission prompt)
--// ===================================================================

--// if the uploader ever deletes these two ids, fall back to built-in files
task.delay(3, function()
	if not heartSound.Loaded then
		heartSound.SoundId = "rbxasset://sounds/impact_water.mp3"
		heartSound.Volume = 0.7
	end
	if not creakSound.Loaded then
		creakSound.SoundId = "rbxasset://sounds/switch.wav"
		creakSound.Volume = 0.9
	end
end)

local SFX = {
	sonar = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.90, pitch = 0.85, dist = 260 },
	decoy = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.70, pitch = 1.20, dist = 220 },
	clap = { id = "rbxasset://sounds/swoosh.wav", vol = 1.15, pitch = 1.25, dist = 220 },
	hit = { id = "rbxasset://sounds/snap.mp3", vol = 0.95, pitch = 1.00, dist = 170 },
	kill = { id = "rbxasset://sounds/uuhhh.mp3", vol = 1.00, pitch = 0.90, dist = 240 },
	coin = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.55, pitch = 1.70, dist = 0 },
	beacon = { id = "rbxasset://sounds/switch3.wav", vol = 1.00, pitch = 1.30, dist = 0 },
	steal = { id = "rbxasset://sounds/switch3.wav", vol = 1.00, pitch = 0.75, dist = 0 },
	drop = { id = "rbxasset://sounds/switch.wav", vol = 0.90, pitch = 0.70, dist = 0 },
	buy = { id = "rbxasset://sounds/switch.wav", vol = 0.90, pitch = 1.15, dist = 0 },
	deny = { id = "rbxasset://sounds/switch.wav", vol = 0.90, pitch = 0.50, dist = 0 },
	start = { id = "rbxasset://sounds/bass.wav", vol = 1.50, pitch = 0.75, dist = 0 },
	tick = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.55, pitch = 1.40, dist = 0 },
	win = { id = "rbxasset://sounds/bass.wav", vol = 1.30, pitch = 1.40, dist = 0 },
	lose = { id = "rbxasset://sounds/uuhhh.mp3", vol = 1.10, pitch = 0.60, dist = 0 },
	boom = { id = "rbxasset://sounds/impact_water.mp3", vol = 2.00, pitch = 0.45, dist = 0 },
	growl = { id = "rbxasset://sounds/uuhhh.mp3", vol = 1.20, pitch = 0.45, dist = 240 },
	creak2 = { id = "rbxassetid://9114052162", vol = 0.85, pitch = 0.95, dist = 170 },
}

local function playSfx(name, pos, scale)
	local data = SFX[name]
	if not data then return end
	local parent = SoundService
	local holder = nil
	if typeof(pos) == "Vector3" and (data.dist or 0) > 0 then
		holder = Instance.new("Part")
		holder.Name = "EchoSfx"
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		holder.Position = pos
		holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.Transparency = true, false, false, false, 1
		holder.Parent = fxFolder
		parent = holder
	end
	local snd = Instance.new("Sound")
	snd.Name = "EchoSfx"
	snd.SoundId = data.id
	snd.Volume = data.vol * (scale or 1)
	snd.PlaybackSpeed = data.pitch or 1
	snd.RollOffMaxDistance = data.dist or 0
	snd.Parent = parent
	snd:Play()
	Debris:AddItem(snd, 8)
	if holder then Debris:AddItem(holder, 8) end
end

--// round stings: the lights dropping, the last three seconds, the result
local lastPhase = "INTERMISSION"
RoundStateEvent.OnClientEvent:Connect(function(p, t, msg)
	if p == "ACTIVE" and lastPhase ~= "ACTIVE" then
		playSfx("start")
	elseif p == "INTERMISSION" then
		if lastPhase ~= "INTERMISSION" then
			playSfx("drop", nil, 0.6)
		end
		if type(t) == "number" and t <= 3 and t > 0 then
			playSfx("tick")
		end
	elseif p == "ENDED" and lastPhase ~= "ENDED" then
		local txt = tostring(msg or "")
		if string.find(txt, "ESCAPED", 1, true) or string.find(txt, "SURVIVED", 1, true) then
			playSfx("win")
		else
			playSfx("lose")
		end
	end
	lastPhase = p
end)

--// everything else the server announces already travels through popups
local POPUP_SFX = {
	{ "NOT ENOUGH COINS", "deny" },
	{ "ALREADY OWNED", "deny" },
	{ "WRONG BEACON", "deny" },
	{ "GHOST TRICK", "growl" },
	{ "COINS", "coin" },
	{ "ELIMINATED", "kill" },
	{ "PURCHASED", "buy" },
	{ "STOLE THE BEACON", "steal" },
	{ "HAS THE BEACON", "beacon" },
	{ "BEACON DROPPED", "drop" },
	{ "GRABBED YOU", "growl" },
	{ "WOKE UP", "growl" },
	{ "TOO LOUD", "tick" },
	{ "DECOY", "decoy" },
	{ "NOBODY MADE IT OUT", "lose" },
}
PopupEvent.OnClientEvent:Connect(function(text)
	local txt = tostring(text or "")
	for _, pair in ipairs(POPUP_SFX) do
		if string.find(txt, pair[1], 1, true) then
			playSfx(pair[2], nil, 0.9)
			return
		end
	end
end)

--// a shockwave that whooshes and a body that takes the hit
ClapWaveEvent.OnClientEvent:Connect(function(points)
	if type(points) == "table" and points[1] then
		playSfx("clap", points[1], 1.1)
		playSfx("boom", points[1], 0.75)
	end
end)
KnockbackEvent.OnClientEvent:Connect(function()
	playSfx("hit", nil, 1.1)
end)

--// beacon pickup chime (the heartbeat takes over after that)
local lastHolderName = nil
HeartbeatEvent.OnClientEvent:Connect(function(holderName)
	if holderName and holderName ~= lastHolderName then
		playSfx("beacon")
	end
	lastHolderName = holderName
end)

FinaleEvent.OnClientEvent:Connect(function(kind)
	if kind == "DETONATION" then
		playSfx("boom")
	end
end)

--// the house itself: random creaks that are NOT a player
task.spawn(function()
	while true do
		task.wait(math.random(16, 30))
		if phase == "ACTIVE" then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root then
				local ang = math.random() * math.pi * 2
				local dist = math.random(30, 70)
				local pos = root.Position + Vector3.new(math.cos(ang) * dist, 3, math.sin(ang) * dist)
				playSfx("creak2", pos, 0.8)
			end
		end
	end
end)

print("[EchoEffects] loaded")
