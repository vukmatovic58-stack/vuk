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
local GrabEvent = ReplicatedStorage:WaitForChild("GrabEvent", 20)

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

EchoRevealEvent.OnClientEvent:Connect(function(pos, radius, duration, color, hidden)
	local col = color or Color3.fromRGB(0, 200, 255)

	--// THE HIDDEN PING. The server only ever sends this to the player who
	--// fired it, and with `hidden` set it draws NOTHING in the world: no ring,
	--// no glow, no floor wash, no lens kick and no sound anyone can place.
	--// The only thing that happens is the bodies inside the radius lighting up
	--// - and only on this client, for a few seconds, for this player.
	if hidden then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player and plr.Character then
				local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
				if hrp and (hrp.Position - pos).Magnitude <= radius then
					revealPlayer(plr.Character, duration)
				end
			end
		end
		--// the beacon answers the ping too: one pad, one outline, only yours.
		--// this is what makes the ping worth carrying into a dark house.
		local roundFolder = Workspace:FindFirstChild("RoundItems")
		local pad = roundFolder and roundFolder:FindFirstChild("FinishBeacon")
		if pad and (pad.Position - pos).Magnitude <= radius then
			local old = pad:FindFirstChild("EchoReveal")
			if old then old:Destroy() end
			local hl = Instance.new("Highlight")
			hl.Name = "EchoReveal"
			hl.FillColor = Color3.fromRGB(140, 220, 255)
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.FillTransparency = 0.35
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = pad
			Debris:AddItem(hl, duration)
		end
		--// the caster still needs to know the key registered: one quiet tick
		--// that nobody else in the house can hear
		pingSound(pos, 0.16, 1.85)
		return
	end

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
	--// footprints and sprints: a sound you can almost see. no fake pings.
	if kind ~= "DECOY" then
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
		--// sound only. a white ring on the floor reads as a sonar ping, and
		--// sonar is invisible now, so the knock must not draw one either.
		pingSound(pos, 1.1, 0.85)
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

--// clap loudness in one place.  1.0 = as authored, 0.5 = half.
--// every layer of the clap (whoosh, aftershock, contact snap) is multiplied by this.
local CLAP_MIX = 0.5

local SFX = {
	sonar = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.90, pitch = 0.85, dist = 260 },
	clap = { id = "rbxasset://sounds/swoosh.wav", vol = 0.70, pitch = 1.25, dist = 220 },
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
	boom = { id = "rbxasset://sounds/impact_water.mp3", vol = 0.80, pitch = 0.45, dist = 0 },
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
		playSfx("clap", points[1], 0.9 * CLAP_MIX)
		playSfx("boom", points[1], 0.55 * CLAP_MIX)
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
		--// the finale keeps its punch even with the clap turned down
		playSfx("boom", nil, 1.6)
	end
end)

--// the director changes act: the house answers with one sound, never two.
--// a sting on every change would turn the pacing into a metronome.
local DirectorEvent = ReplicatedStorage:FindFirstChild("DirectorEvent")
if DirectorEvent then
	DirectorEvent.OnClientEvent:Connect(function(act, _title, relief)
		act = tonumber(act) or 1
		if relief then return end
		if act >= 2 then
			playSfx("creak2", nil, 0.55)
			playSfx("growl", nil, act >= 3 and 0.42 or 0.26)
		end
	end)
end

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

--// ===================================================================
--//  BODY ANIMATION  —  procedural pose layer
--//
--//  Every hit game animates the same handful of beats: a 3-4 frame
--//  anticipation, a fast snap to the contact pose, a short hold on the
--//  impact frame (hitstop), then an overshoot that settles back to
--//  neutral a beat later.  That is what "weight" is.  Doors, Evade, Flee
--//  the Facility and Murder Mystery all read that way, and none of it
--//  needs an uploaded clip.
--//
--//  So: no asset ids.  Poses are written in body space - pitch (+ = the
--//  limb swings forward), yaw (+ = turn left), roll (+ = toward the
--//  character's right) - and each rig's joints are mapped onto those axes
--//  once, at spawn, from the joint's own C0.  That keeps it correct on R15,
--//  on R6, on odd avatars and on the newer AnimationConstraint rigs, where
--//  a hardcoded "RightShoulder takes X" would be wrong half the time.
--// ===================================================================
local DEG = math.pi / 180
local AXIS = { Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1) }
local JOINT_CLASSES = { Motor6D = true, AnimationConstraint = true }

local R15_JOINTS = {
	root = "Root", waist = "Waist", neck = "Neck",
	shR = "RightShoulder", elbR = "RightElbow", wrR = "RightWrist",
	shL = "LeftShoulder", elbL = "LeftElbow", wrL = "LeftWrist",
	hipR = "RightHip", kneeR = "RightKnee", ankR = "RightAnkle",
	hipL = "LeftHip", kneeL = "LeftKnee", ankL = "LeftAnkle",
}
local R6_JOINTS = {
	root = "RootJoint", neck = "Neck",
	shR = "Right Shoulder", shL = "Left Shoulder",
	hipR = "Right Hip", hipL = "Left Hip",
}

local function jointOf(model, name)
	local inst = model:FindFirstChild(name, true)
	if inst and JOINT_CLASSES[inst.ClassName] then
		return inst
	end
	return nil
end

-- which of the joint's own axes points along the body axis we asked for
local function bestAxis(jf, target)
	local bestAbs, bestIndex, bestSign = -1, 1, 1
	for i = 1, 3 do
		local v = AXIS[i]
		local d
		if i == 1 then
			d = jf.XVector:Dot(target)
		elseif i == 2 then
			d = jf.YVector:Dot(target)
		else
			d = jf.ZVector:Dot(target)
		end
		local ad = math.abs(d)
		if ad > bestAbs then
			bestAbs, bestIndex, bestSign = ad, i, (d >= 0 and 1 or -1)
		end
	end
	return AXIS[bestIndex] * bestSign
end

local function buildRig(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local rootPart = char:FindFirstChild("HumanoidRootPart")
	if not hum or not rootPart then return nil end

	local set = char:FindFirstChild("UpperTorso") and R15_JOINTS or R6_JOINTS
	local bodyCF = rootPart.CFrame
	local rig = { model = char, joints = {}, alias = {}, r6 = (set == R6_JOINTS) }

	for key, jointName in pairs(set) do
		local joint = jointOf(char, jointName)
		if joint then
			local axp, axy, axr = AXIS[1], AXIS[2], AXIS[3]
			--// Motor6D carries the rest pose in C0, so the joint's real frame
			--// can be measured instead of guessed.  Constraints expose no C0;
			--// theirs already line up with the body.
			if joint.ClassName == "Motor6D" and joint.Part0 and joint.C0 then
				local jf = joint.Part0.CFrame * joint.C0
				axp = bestAxis(jf, bodyCF.XVector)
				axy = bestAxis(jf, bodyCF.YVector)
				axr = bestAxis(jf, bodyCF.ZVector)
			end
			--// pitch means "the top of this segment moves forward", which is
			--// the opposite raw rotation for a spine joint than for an arm
			local flip = (key == "waist" or key == "neck" or key == "root")
			rig.joints[key] = { j = joint, axp = axp, axy = axy, axr = axr, flipP = flip }
		end
	end

	--// R6 has no waist: fold the torso pitch into the root joint instead
	if rig.r6 then
		rig.alias.waist = "root"
		rig.alias.elbR = "shR"
		rig.alias.elbL = "shL"
		rig.alias.kneeR = "hipR"
		rig.alias.kneeL = "hipL"
		rig.alias.ankR = "hipR"
		rig.alias.ankL = "hipL"
	end

	if not rig.joints.root and not rig.joints.waist and not rig.joints.shR then
		return nil
	end
	return rig
end

--// ---------- poses ----------
-- a pose entry: p = pitch deg (+forward), y = yaw deg (+left), r = roll deg (+right)
--               dx / dy / dz = offset in studs (right / up / back)
local function pose(t)
	local out = {}
	for k, e in pairs(t) do
		out[k] = { p = e.p or 0, y = e.y or 0, r = e.r or 0, dx = e.dx or 0, dy = e.dy or 0, dz = e.dz or 0 }
	end
	return out
end

local function merge(dst, src, w)
	if not src or w == 0 then return dst end
	for k, e in pairs(src) do
		local d = dst[k]
		if not d then
			d = { p = 0, y = 0, r = 0, dx = 0, dy = 0, dz = 0 }
			dst[k] = d
		end
		d.p = d.p + (e.p or 0) * w
		d.y = d.y + (e.y or 0) * w
		d.r = d.r + (e.r or 0) * w
		d.dx = d.dx + (e.dx or 0) * w
		d.dy = d.dy + (e.dy or 0) * w
		d.dz = d.dz + (e.dz or 0) * w
	end
	return dst
end

local function blendPose(a, b, t)
	local out = {}
	for k, e in pairs(a) do
		local f = b[k]
		out[k] = {
			p = (e.p or 0) + (((f and f.p or 0) - (e.p or 0)) * t),
			y = (e.y or 0) + (((f and f.y or 0) - (e.y or 0)) * t),
			r = (e.r or 0) + (((f and f.r or 0) - (e.r or 0)) * t),
			dx = (e.dx or 0) + (((f and f.dx or 0) - (e.dx or 0)) * t),
			dy = (e.dy or 0) + (((f and f.dy or 0) - (e.dy or 0)) * t),
			dz = (e.dz or 0) + (((f and f.dz or 0) - (e.dz or 0)) * t),
		}
	end
	for k, f in pairs(b) do
		if not out[k] then
			out[k] = {
				p = (f.p or 0) * t, y = (f.y or 0) * t, r = (f.r or 0) * t,
				dx = (f.dx or 0) * t, dy = (f.dy or 0) * t, dz = (f.dz or 0) * t,
			}
		end
	end
	return out
end

local function easeLinear(t) return t end
local function easeInQuad(t) return t * t end
local function easeOutQuad(t) return 1 - (1 - t) * (1 - t) end
local function easeInCubic(t) return t * t * t end
local function easeOutCubic(t) return 1 - (1 - t) ^ 3 end
local function easeInOutQuad(t)
	if t < 0.5 then return 2 * t * t end
	return 1 - ((-2 * t + 2) ^ 2) / 2
end
local function easeOutBack(t)
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local EASE = {
	linear = easeLinear, inQuad = easeInQuad, outQuad = easeOutQuad,
	inCubic = easeInCubic, outCubic = easeOutCubic,
	inOutQuad = easeInOutQuad, backOut = easeOutBack,
}

local function sampleClip(clip, t)
	--// hitstop: the pose freezes on the contact frame for `hold` seconds.
	--// Two frames of dead stop is the cheapest way to make a hit land.
	if clip.hit and t > clip.hit then
		t = clip.hit + math.max(0, t - clip.hit - (clip.hold or 0))
	end
	local keys = clip.poses
	if t <= keys[1].t then return keys[1].pose end
	for i = 2, #keys do
		if t < keys[i].t then
			local a, b = keys[i - 1], keys[i]
			local span = math.max(0.0001, b.t - a.t)
			local k = (t - a.t) / span
			return blendPose(a.pose, b.pose, (EASE[b.ease or "inOutQuad"] or easeInOutQuad)(k))
		end
	end
	return keys[#keys].pose
end

--// ---------- the clip library ----------
local NEUTRAL = {}

-- the clap: both hands sweep out, then whip together in front of the chest
--// the clap is the one move the whole game reads, so it gets real animation
--// timing instead of a single arm swing: a 70 ms anticipation that moves away
--// from the hit, a 32 ms snap into contact, a held impact frame, then a spring
--// back through an overshoot.  hands lead, wrists drag behind them.
local CLAP_WIND = pose{
	shR = { p = -26, r = -28, y = -10 }, shL = { p = -26, r = 28, y = 10 },
	elbR = { p = 36, y = -8 }, elbL = { p = 36, y = 8 },
	wrR = { p = -16, y = 12 }, wrL = { p = -16, y = -12 },
	waist = { p = -9, y = -5 }, neck = { p = -7, y = 3 },
	hipR = { p = -5 }, hipL = { p = -5 },
	kneeR = { p = 7 }, kneeL = { p = 7 },
	root = { dy = 0.06, dz = 0.05 },
}
local CLAP_HIT = pose{
	shR = { p = 68, r = -32, y = 16 }, shL = { p = 68, r = 32, y = -16 },
	elbR = { p = 56 }, elbL = { p = 56 },
	wrR = { p = 24, y = -10 }, wrL = { p = 24, y = 10 },
	waist = { p = 17, y = 4 }, neck = { p = 15, y = -3 },
	hipR = { p = 13 }, hipL = { p = 13 },
	kneeR = { p = -19 }, kneeL = { p = -19 },
	ankR = { p = 9 }, ankL = { p = 9 },
	root = { dy = -0.27, dz = -0.06 },
}
--// follow through: the arms bounce back past the hit and the chest rebounds,
--// which is what makes the stop read as mass instead of a frozen pose
local CLAP_RECOIL = pose{
	shR = { p = 38, r = -21, y = -4 }, shL = { p = 38, r = 21, y = 4 },
	elbR = { p = 30 }, elbL = { p = 30 },
	wrR = { p = -8 }, wrL = { p = -8 },
	waist = { p = 3 }, neck = { p = 5 },
	hipR = { p = 2 }, hipL = { p = 2 },
	root = { dy = -0.09, dz = 0.02 },
}
local CLAP_SETTLE = pose{
	shR = { p = 32, r = -15 }, shL = { p = 32, r = 15 },
	elbR = { p = 18 }, elbL = { p = 18 },
	waist = { p = 2 }, neck = { p = 2 },
	root = { dy = -0.05 },
}

-- the sonar: gather to the chest, then shove both palms out
local SONAR_CHARGE = pose{
	shR = { p = 20, r = 8 }, shL = { p = 20, r = -8 },
	elbR = { p = 62 }, elbL = { p = 62 },
	waist = { p = 6 }, neck = { p = -4 },
	root = { dy = -0.10 },
}
local SONAR_PUSH = pose{
	shR = { p = 84, r = -4 }, shL = { p = 84, r = 4 },
	elbR = { p = 6 }, elbL = { p = 6 },
	wrR = { p = 10 }, wrL = { p = 10 },
	waist = { p = -5 }, neck = { p = 7 },
	root = { dz = -0.08, dy = 0.04 },
}

-- caught by the watcher: both arms up, shoulders rolling
local STRUGGLE = pose{
	shR = { p = 96, r = 26 }, shL = { p = 96, r = -26 },
	elbR = { p = 40 }, elbL = { p = 40 },
	waist = { p = -6 }, neck = { p = -12 },
	root = { dy = 0.05 },
}

-- survived the round: two fist pumps, arms overhead
local WIN_UP = pose{
	shR = { p = 10, r = 148 }, shL = { p = 10, r = -148 },
	elbR = { p = 10 }, elbL = { p = 10 },
	waist = { p = -6 }, neck = { p = -12 },
	root = { dy = 0.10 },
}
local WIN_DOWN = pose{
	shR = { p = 30, r = 92 }, shL = { p = 30, r = -92 },
	elbR = { p = 55 }, elbL = { p = 55 },
	waist = { p = 8 }, neck = { p = 4 },
	root = { dy = -0.10 },
}

-- took a hit
local HURT = pose{
	shR = { p = -34, r = -30 }, shL = { p = -34, r = 30 },
	elbR = { p = 30 }, elbL = { p = 30 },
	waist = { p = -18 }, neck = { p = -14 },
	root = { dz = 0.10 },
}

-- crouch: a real one - hips down, knees bent, chest over the knees
--// defeat: the body gives out and sags instead of snapping back to a T-pose
local LOST = pose{
	waist = { p = 24 }, neck = { p = 22 },
	shR = { p = -16, r = -12 }, shL = { p = -16, r = 12 },
	elbR = { p = 30 }, elbL = { p = 30 },
	hipR = { p = 14 }, hipL = { p = 14 },
	kneeR = { p = -22 }, kneeL = { p = -22 },
	root = { dy = -0.62, dz = 0.05 },
}

local CROUCH = pose{
	waist = { p = 20 }, neck = { p = -16 },
	hipR = { p = 44 }, hipL = { p = 44 },
	kneeR = { p = -92 }, kneeL = { p = -92 },
	ankR = { p = 44 }, ankL = { p = 44 },
	shR = { p = 16, r = -10 }, shL = { p = 16, r = 10 },
	elbR = { p = 46 }, elbL = { p = 46 },
	root = { dy = -1.20 },
}
--// R6 has no knees: tilt the torso and sink a little, never sink far enough
--// to pull the feet through the floor.
local CROUCH_R6 = pose{
	waist = { p = 22 }, neck = { p = -14 },
	hipR = { p = 8 }, hipL = { p = 8 },
	shR = { p = 18, r = -12 }, shL = { p = 18, r = 12 },
	root = { dy = -0.45 },
}

local CLIPS = {
	clap = {
		--// keys are in pose time; anything after `hit` is shifted by `hold`, so
		--// the real beats are: 70 ms wind-up, 150 ms contact, 70 ms frozen
		--// impact, 70 ms recoil overshoot, then 250 ms of settle.  0.54 s total.
		dur = 0.54, hit = 0.150, hold = 0.070,
		poses = {
			{ t = 0.000, pose = NEUTRAL },
			{ t = 0.070, pose = CLAP_WIND, ease = "outQuad" },
			{ t = 0.150, pose = CLAP_HIT, ease = "inQuad" },
			{ t = 0.220, pose = CLAP_HIT },
			{ t = 0.290, pose = CLAP_RECOIL, ease = "backOut" },
			{ t = 0.370, pose = CLAP_SETTLE, ease = "outQuad" },
			{ t = 0.470, pose = NEUTRAL, ease = "inOutQuad" },
		},
	},
	pulse = {
		dur = 0.60, hit = 0.215, hold = 0.035,
		poses = {
			{ t = 0.00, pose = NEUTRAL },
			{ t = 0.105, pose = SONAR_CHARGE, ease = "outQuad" },
			{ t = 0.215, pose = SONAR_PUSH, ease = "inCubic" },
			{ t = 0.310, pose = SONAR_PUSH },
			{ t = 0.440, pose = SONAR_CHARGE, ease = "outCubic" },
			{ t = 0.600, pose = NEUTRAL, ease = "inOutQuad" },
		},
	},
	struggle = {
		dur = 0.55, hit = 0.10, hold = 0.02,
		poses = {
			{ t = 0.00, pose = NEUTRAL },
			{ t = 0.100, pose = STRUGGLE, ease = "outQuad" },
			{ t = 0.300, pose = STRUGGLE },
			{ t = 0.550, pose = NEUTRAL, ease = "inOutQuad" },
		},
	},
	win = {
		dur = 1.15, hit = 0.16, hold = 0.03,
		poses = {
			{ t = 0.00, pose = NEUTRAL },
			{ t = 0.150, pose = WIN_UP, ease = "backOut" },
			{ t = 0.330, pose = WIN_DOWN, ease = "inQuad" },
			{ t = 0.480, pose = WIN_UP, ease = "backOut" },
			{ t = 0.640, pose = WIN_DOWN, ease = "inQuad" },
			{ t = 0.860, pose = WIN_DOWN },
			{ t = 1.150, pose = NEUTRAL, ease = "inOutQuad" },
		},
	},
	hurt = {
		dur = 0.34, hit = 0.05, hold = 0.02,
		poses = {
			{ t = 0.00, pose = NEUTRAL },
			{ t = 0.050, pose = HURT, ease = "inCubic" },
			{ t = 0.160, pose = HURT },
			{ t = 0.340, pose = NEUTRAL, ease = "outQuad" },
		},
	},
	lost = {
		dur = 1.60, hit = 0.08, hold = 0.02,
		poses = {
			{ t = 0.000, pose = NEUTRAL },
			{ t = 0.120, pose = HURT, ease = "inCubic" },
			{ t = 0.420, pose = LOST, ease = "outQuad" },
			{ t = 1.250, pose = LOST },
			{ t = 1.600, pose = NEUTRAL, ease = "inOutQuad" },
		},
	},
}

--// ---------- per character state ----------
local anims = {}

--// a character with no joints is remembered for a second, not re-scanned
--// fourteen times a frame
local noRig = {}

--// the stock "Animate" localscript plays Roblox's default walk/idle on top of
--// every joint we write, so the two fight each frame - that fight is what reads
--// as stiff and robotic.  a real body has one owner of the pose: ours.
local function ownThePose(char)
	local anim = char:FindFirstChild("Animate")
	if anim and anim:IsA("BaseScript") and not anim.Disabled then
		anim.Disabled = true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			pcall(function() track:Stop(0.25) end)
		end
	end
end

--// ===== THE LOBBY DOES NOT ANIMATE =====
--// In the house the game owns the body. In the lobby and during the tutorial it
--// owns nothing: the joints are handed straight back to Roblox's own Animate
--// script, so you get the normal idle, walk and jump instead of a posed statue
--// standing next to the campfire.
local function releaseThePose(st)
	local rig = st.rig
	if rig and rig.joints then
		for _, jr in pairs(rig.joints) do
			jr.j.Transform = CFrame.new()
		end
	end
	st.written = nil
	st.smooth = nil
	st.clip = nil
	st.dead = false
	st.crouch, st.crouchWant, st.grabbed = 0, false, false
	local char = rig and rig.model
	local anim = char and char:FindFirstChild("Animate")
	if anim and anim:IsA("BaseScript") then
		anim.Disabled = false
	end
end

local function stateFor(char)
	local st = anims[char]
	if st and st.rig.model == char then return st end
	local miss = noRig[char]
	if miss and (os.clock() - miss) < 1 then return nil end
	local rig = buildRig(char)
	if not rig then
		noRig[char] = os.clock()
		return nil
	end
	noRig[char] = nil
	ownThePose(char)
	st = { rig = rig, crouch = 0, crouchWant = false, clip = nil, clipAt = 0, grabbed = false, phase = 0, gait = 0, run = 0, air = 0, yawRate = 0, lastYaw = nil }
	anims[char] = st
	return st
end

local function localTransform(jr, e)
	local pitch = (e.p or 0) * (jr.flipP and -1 or 1) * DEG
	local q = CFrame.fromAxisAngle(jr.axp, pitch)
		* CFrame.fromAxisAngle(jr.axy, (e.y or 0) * DEG)
		* CFrame.fromAxisAngle(jr.axr, (e.r or 0) * DEG)
	local dx, dy, dz = e.dx or 0, e.dy or 0, e.dz or 0
	if dx ~= 0 or dy ~= 0 or dz ~= 0 then
		q = CFrame.new(jr.axp * dx + jr.axy * dy + jr.axr * dz) * q
	end
	return q
end

--// real joints do not teleport between poses.  every channel is eased toward its
--// target with an exponential decay, which is what removes the "snap" when one
--// animation state hands over to another.
local function smoothPose(st, combined, dt)
	local steps = math.clamp(dt or 0.016, 0.001, 0.1)
	local kr = 1 - math.exp(-26 * steps)
	local kt = 1 - math.exp(-18 * steps)
	local smooth = st.smooth
	if not smooth then
		smooth = {}
		st.smooth = smooth
	end
	for key, slot in pairs(combined) do
		local cur = smooth[key]
		if not cur then
			cur = { p = slot.p, y = slot.y, r = slot.r, dx = slot.dx, dy = slot.dy, dz = slot.dz }
			smooth[key] = cur
		end
		cur.p = cur.p + (slot.p - cur.p) * kr
		cur.y = cur.y + (slot.y - cur.y) * kr
		cur.r = cur.r + (slot.r - cur.r) * kr
		cur.dx = cur.dx + (slot.dx - cur.dx) * kt
		cur.dy = cur.dy + (slot.dy - cur.dy) * kt
		cur.dz = cur.dz + (slot.dz - cur.dz) * kt
	end
	for key, cur in pairs(smooth) do
		if not combined[key] then
			cur.p = cur.p - cur.p * kr
			cur.y = cur.y - cur.y * kr
			cur.r = cur.r - cur.r * kr
			cur.dx = cur.dx - cur.dx * kt
			cur.dy = cur.dy - cur.dy * kt
			cur.dz = cur.dz - cur.dz * kt
		end
	end
	return smooth
end

local function applyPose(st, final, dt)
	local rig = st.rig
	local combined = {}
	for key, e in pairs(final) do
		local realKey = key
		local jr = rig.joints[realKey]
		if not jr and rig.alias[key] then
			realKey = rig.alias[key]
			jr = rig.joints[realKey]
		end
		if jr then
			local slot = combined[realKey]
			if not slot then
				slot = { p = 0, y = 0, r = 0, dx = 0, dy = 0, dz = 0 }
				combined[realKey] = slot
			end
			slot.p = slot.p + (e.p or 0)
			slot.y = slot.y + (e.y or 0)
			slot.r = slot.r + (e.r or 0)
			slot.dx = slot.dx + (e.dx or 0)
			slot.dy = slot.dy + (e.dy or 0)
			slot.dz = slot.dz + (e.dz or 0)
		end
	end

	local smooth = smoothPose(st, combined, dt)
	local touched = {}
	for key, e in pairs(smooth) do
		local jr = rig.joints[key]
		if jr and (math.abs(e.p) + math.abs(e.y) + math.abs(e.r) + math.abs(e.dx) + math.abs(e.dy) + math.abs(e.dz)) > 0.004 then
			jr.j.Transform = localTransform(jr, e)
			touched[key] = true
		end
	end

	--// hand the joints we were holding back to the default animator
	if st.written then
		for key in pairs(st.written) do
			if not touched[key] then
				local jr = rig.joints[key]
				if jr then jr.j.Transform = CFrame.new() end
			end
		end
	end
	st.written = touched
end

local watcherModel = nil

local function currentWatcher()
	if watcherModel and watcherModel.Parent then return watcherModel end
	watcherModel = Workspace:FindFirstChild("TheWatcher")
	return watcherModel
end

local function updateChar(char, now, dt)
	local st = stateFor(char)
	if not st then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		--// the stock animator is switched off, so resetting the joints would
		--// leave a corpse standing in a T-pose.  collapse once and hold it.
		if not st.dead then
			st.dead = true
			st.clip = nil
			applyPose(st, LOST, dt)
		end
		return
	end

	--// crouch eases in and out; snapping it looks like a bug, not a stance
	local want = st.crouchWant and 1 or 0
	st.crouch = st.crouch + (want - st.crouch) * math.min(1, dt * 12)
	if st.crouch < 0.01 then st.crouch = 0 end

	local final = {}

	local rootPart = char:FindFirstChild("HumanoidRootPart")
	local vel = rootPart and rootPart.AssemblyLinearVelocity
	local speed, vy = 0, 0
	if vel then
		speed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
		vy = vel.Y
	end

	if st.crouch > 0 then
		merge(final, st.rig.r6 and CROUCH_R6 or CROUCH, st.crouch)
		if speed > 1.5 then
			st.phase = st.phase + dt * (3.4 + speed * 0.42)
			local s = math.sin(st.phase)
			merge(final, {
				hipR = { p = s * 20 }, hipL = { p = -s * 20 },
				kneeR = { p = -math.abs(s) * 16 }, kneeL = { p = -math.abs(s) * 16 },
				root = { dy = math.abs(s) * 0.10 },
			}, st.crouch)
		end
	end

	--// ---------- locomotion ----------
	--// the layer under everything else: idle breathing, a real walk/run cycle,
	--// an air pose and a landing squash.  Hit games animate every frame you are
	--// moving, not just the frames where you press a key.
	--// how fast the body is turning: leaning into a corner is the cheapest way
	--// to make a run read as weight instead of a model sliding around
	local look = rootPart and rootPart.CFrame.LookVector
	if look then
		local yaw = math.atan2(-look.X, -look.Z)
		local d = 0
		if st.lastYaw then
			d = (yaw - st.lastYaw + math.pi) % (math.pi * 2) - math.pi
		end
		st.lastYaw = yaw
		local r = d / math.max(dt, 0.001)
		st.yawRate = (st.yawRate or 0) + (r - (st.yawRate or 0)) * math.min(1, dt * 8)
	end

	local grounded = math.abs(vy) < 6
	st.air = st.air or 0
	if not grounded then
		st.air = math.min(1, st.air + dt * 6)
	elseif st.air > 0.02 then
		--// touchdown: the harder the fall, the deeper the squash
		if st.air > 0.22 then
			st.landAt = now
			st.landPow = math.clamp(st.air, 0, 1)
		end
		st.air = math.max(0, st.air - dt * 9)
	end
	local runWant = math.clamp((speed - 1.5) / 10, 0, 1)
	st.run = (st.run or 0) + (runWant - (st.run or 0)) * math.min(1, dt * 9)
	local moveW = math.min(1, st.run * 1.15) * (1 - st.crouch) * (st.grabbed and 0 or 1)
	local clipBusy = st.clip and 0.8 or 0

	if st.air > 0.02 then
		--// knees up, arms out for balance: reads as airborne from any camera
		local tuck = st.air
		merge(final, {
			hipR = { p = 30 * tuck }, hipL = { p = 14 * tuck },
			kneeR = { p = -54 * tuck }, kneeL = { p = -28 * tuck },
			ankR = { p = 16 * tuck }, ankL = { p = 8 * tuck },
			shR = { p = -18 * tuck, r = -26 * tuck }, shL = { p = -18 * tuck, r = 26 * tuck },
			elbR = { p = 38 * tuck }, elbL = { p = 38 * tuck },
			waist = { p = -7 * tuck }, neck = { p = 5 * tuck },
			root = { dy = -0.12 * tuck },
		}, 1)
	end

	if moveW > 0.02 then
		local rate = 2.5 + speed * 0.55
		st.gait = (st.gait or 0) + dt * rate
		local s = math.sin(st.gait)
		local c = math.cos(st.gait)
		local legAmp = 24 + st.run * 26
		local armAmp = (14 + st.run * 26) * (1 - clipBusy)
		local bob = math.abs(c) * (0.04 + st.run * 0.14)
		--// arms and knees trail the hips by a few degrees of phase: perfectly
		--// synchronised limbs read as a machine, a little lag reads as muscle
		local lag = math.sin(st.gait - 0.55)
		local pelvis = s * (5 + st.run * 6)
		local lean = math.clamp((st.yawRate or 0) * 0.05 * (0.4 + st.run), -14, 14)
		local cycle = {
			hipR = { p = -s * legAmp }, hipL = { p = s * legAmp },
			shR = { p = lag * armAmp, r = -6 - st.run * 3 },
			shL = { p = -lag * armAmp, r = 6 + st.run * 3 },
			elbR = { p = 16 + st.run * 18 - math.max(0, lag) * 10 },
			elbL = { p = 16 + st.run * 18 - math.max(0, -lag) * 10 },
			--// hips rotate with the stride, the chest counter-rotates against
			--// them, and the head stays level through both
			root = { dy = bob, dz = -st.run * 0.12, dx = s * (0.05 + st.run * 0.06), y = pelvis },
			waist = { p = -2 - st.run * 10, y = -pelvis + lean * 0.6, r = -lean * 0.35 },
			neck = { p = 3 + st.run * 10, y = pelvis * 0.35 - lean * 0.5 },
		}
		if not st.rig.r6 then
			--// knees only bend on the leg that is travelling backwards
			cycle.kneeR = { p = -math.max(0, -c) * (16 + st.run * 34) }
			cycle.kneeL = { p = -math.max(0, c) * (16 + st.run * 34) }
			--// heel strike rolls through the ankle instead of a stiff flat foot
			cycle.ankR = { p = math.max(0, -c) * 12 - math.max(0, c) * 6 }
			cycle.ankL = { p = math.max(0, c) * 12 - math.max(0, -c) * 6 }
			cycle.wrR = { p = -lag * 8 }
			cycle.wrL = { p = lag * 8 }
		end
		merge(final, cycle, moveW)
	end

	local idleW = math.clamp(1 - st.run * 1.6, 0, 1) * (1 - st.air) * (1 - st.crouch) * (1 - clipBusy)
	if idleW > 0.02 then
		--// breathing plus a slow weight shift: six players standing still never
		--// look like statues, so you can never quite tell who is about to move
		local breath = math.sin(now * 1.7)
		local sway = math.sin(now * 0.55)
		merge(final, {
			waist = { p = -1.5 + breath * 1.7, r = sway * 1.5 },
			neck = { p = 1.2 - breath * 1.6, y = sway * 2.8 },
			shR = { p = 3 + breath * 2.4, r = -6 - breath * 1.6 },
			shL = { p = 3 + breath * 2.4, r = 6 + breath * 1.6 },
			elbR = { p = 12 + breath * 3 }, elbL = { p = 12 + breath * 3 },
			root = { dy = breath * 0.04 },
		}, idleW * 0.9)
	end

	if st.landAt and now - st.landAt < 0.30 then
		--// arrive, overshoot, settle: a single sine bump, no bounce-back
		local k = (now - st.landAt) / 0.30
		local squash = math.sin(math.clamp(k, 0, 1) * math.pi) * (st.landPow or 1)
		merge(final, {
			hipR = { p = 34 * squash }, hipL = { p = 34 * squash },
			kneeR = { p = -62 * squash }, kneeL = { p = -62 * squash },
			ankR = { p = 28 * squash }, ankL = { p = 28 * squash },
			waist = { p = 16 * squash }, neck = { p = -12 * squash },
			shR = { p = -16 * squash, r = -18 * squash }, shL = { p = -16 * squash, r = 18 * squash },
			elbR = { p = 42 * squash }, elbL = { p = 42 * squash },
			root = { dy = -0.50 * squash },
		}, 1)
	end

	if st.clip then
		local t = now - st.clipAt
		if t >= st.clip.dur then
			st.clip = nil
		else
			merge(final, sampleClip(st.clip, t), 1)
		end
	end

	--// you cannot help but look at the thing that hunts you: the neck eases
	--// toward it inside 46 studs and lets go the moment it is out of sight
	if char == player.Character and not st.clip then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local wm = currentWatcher()
		local wt = wm and wm:FindFirstChild("Torso")
		local wantYaw, wantPitch = 0, 0
		if hrp and wt then
			local d = wt.Position - hrp.Position
			local dist = d.Magnitude
			if dist > 0.1 and dist < 46 then
				local rel = hrp.CFrame:VectorToObjectSpace(d)
				local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
				wantYaw = math.clamp(-math.deg(math.atan2(rel.X, -rel.Z)), -60, 60)
				wantPitch = math.clamp(math.deg(math.atan2(rel.Y, math.max(flat, 0.1))), -24, 24)
			end
		end
		st.headYaw = (st.headYaw or 0) + (wantYaw - (st.headYaw or 0)) * math.min(1, dt * 7)
		st.headPitch = (st.headPitch or 0) + (wantPitch - (st.headPitch or 0)) * math.min(1, dt * 7)
		if math.abs(st.headYaw) > 0.6 or math.abs(st.headPitch) > 0.6 then
			merge(final, { neck = { y = st.headYaw, p = -st.headPitch } }, 1)
		end
	end

	if st.grabbed then
		local shake = math.sin(now * 26) * 3.5
		merge(final, STRUGGLE, 0.85)
		merge(final, { shR = { p = shake }, shL = { p = -shake }, waist = { r = shake * 0.7 } }, 1)
	end

	applyPose(st, final, dt)
end

--// states are keyed by character, and a character is thrown away on every
--// respawn: without this the table grew by one rig per death for the session
local nextSweep = 0

local function updateAll(now, dt)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local st = anims[char]
			local hum = char:FindFirstChildOfClass("Humanoid")
			local alive = hum and hum.Health > 0
			--// a corpse keeps the pose we gave it; so does a playing clip
			local keep = plr:GetAttribute("InRound") or (st and (st.clip or st.dead)) or not alive
			if keep then
				if st and st.released then
					st.released = false
					ownThePose(char)
				end
				updateChar(char, now, dt)
			elseif st and not st.released then
				st.released = true
				releaseThePose(st)
			end
		end
	end
	--// drop rigs for characters that no longer exist
	if now >= nextSweep then
		nextSweep = now + 10
		for model in pairs(anims) do
			if model.Parent == nil then anims[model] = nil end
		end
		for model in pairs(noRig) do
			if model.Parent == nil then noRig[model] = nil end
		end
	end
end

--// ---------- triggers ----------
local function playClip(char, name, force)
	if not char then return false end
	local clip = CLIPS[name]
	if not clip then return false end
	local st = stateFor(char)
	if not st then return false end
	if not force and st.clip == clip and (os.clock() - st.clipAt) < clip.dur * 0.6 then
		return false
	end
	st.clip = clip
	st.clipAt = os.clock()
	return true
end

--// the server tells us where an ability fired, not who fired it: the body
--// standing on that spot is the one that did it.
local function charNear(pos, maxDist)
	if typeof(pos) ~= "Vector3" then return nil end
	local best, bestDist = nil, maxDist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local d = (hrp.Position - pos).Magnitude
			if d < bestDist then
				best, bestDist = char, d
			end
		end
	end
	return best
end

local function impactTick(dt)
	updateAll(os.clock(), math.min(dt or 0.016, 0.1))
end

RunService.Stepped:Connect(function(_, dt)
	impactTick(dt)
end)

--// ---------- action hooks ----------
local ActionEvent = player:WaitForChild("PlayerGui"):WaitForChild("EchoActionEvent", 30)
if ActionEvent then
	ActionEvent.Event:Connect(function(kind, value)
		local char = player.Character
		if not char then return end
		if kind == "Clap" then
			if playClip(char, "clap") then
				--// the contact frame, exactly: a whisper of shake + a FOV kick
				task.delay(0.145, function()
					if camera then
						shakeCamera(1.3, 0.13)
					end
					playSfx("hit", nil, 0.5 * CLAP_MIX)
				end)
			end
		elseif kind == "Pulse" then
			playClip(char, "pulse")
		elseif kind == "Crouch" then
			local st = stateFor(char)
			if st then st.crouchWant = value and true or false end
		elseif kind == "Grabbed" then
			local st = stateFor(char)
			if st then st.grabbed = value and true or false end
		elseif kind == "Struggle" then
			playClip(char, "struggle", true)
		elseif kind == "Win" then
			playClip(char, "win", true)
		elseif kind == "Lost" then
			--// EchoClient has always sent "Lost" and nothing ever answered it
			playClip(char, "lost", true)
		end
	end)
end

--// everyone else's body: the same clips, started from the replicated event
ClapWaveEvent.OnClientEvent:Connect(function(points)
	if type(points) ~= "table" or not points[1] then return end
	local who = charNear(points[1], 6)
	if who then playClip(who, "clap") end
end)

EchoRevealEvent.OnClientEvent:Connect(function(pos)
	local who = charNear(pos, 6)
	if who then playClip(who, "pulse") end
end)

KnockbackEvent.OnClientEvent:Connect(function()
	local char = player.Character
	if char then playClip(char, "hurt", true) end
end)

if GrabEvent then
	GrabEvent.OnClientEvent:Connect(function(kind)
		local char = player.Character
		local st = char and stateFor(char)
		if not st then return end
		if kind == "Start" then
			st.grabbed = true
		else
			st.grabbed = false
		end
	end)
end

print("[EchoEffects] loaded")
