import io

p = "scripts/EchoEffects.lua"
s = io.open(p, encoding="utf-8").read()
orig = s

def rep(old, new, cnt=1):
    global s
    assert s.count(old) == cnt, (s.count(old), old[:90])
    s = s.replace(old, new)

anchor = '''local function flashScreen(color, strength)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1
	tween(flash, 0.09, { BackgroundTransparency = 1 - (strength or 0.6) })
	task.delay(0.12, function()
		tween(flash, 0.45, { BackgroundTransparency = 1 })
	end)
end
'''

helpers = anchor + '''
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

local lightBase = nil
local function lightingBase()
	if not lightBase then
		lightBase = {
			brightness = Lighting.Brightness,
			ambient = Lighting.Ambient,
			outdoor = Lighting.OutdoorAmbient,
		}
	end
	return lightBase
end

--// the room itself goes red-hot for a beat, then settles back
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
	ball.Transparency = 0.25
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
'''

rep(anchor, helpers)

old_clap = '''ClapWaveEvent.OnClientEvent:Connect(function(points, color)
	if type(points) ~= "table" or #points == 0 then return end
	local startPos = points[1]
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if myRoot and (myRoot.Position - startPos).Magnitude < 45 then
		local fov = baseFov
		tween(camera, 0.09, { FieldOfView = baseFov + 14 })
		task.delay(0.12, function()
			tween(camera, 0.35, { FieldOfView = fov })
		end)
		shakeCamera(1.6, 0.3)
	end
	for i, pt in ipairs(points) do
		task.delay((i - 1) * 0.035, function()
			ringAt(pt, 9, 0.55, color or Color3.fromRGB(140, 230, 255), 0.2)
			ringAt(pt, 5, 0.45, Color3.new(1, 1, 1), 0.4)
			if i % 6 == 0 then
				pingSound(pt, 0.5, 1.3)
			end
		end)
	end
end)
'''

new_clap = '''ClapWaveEvent.OnClientEvent:Connect(function(points, color)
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
			ringAt(pt, 2.6, 0.3, Color3.new(1, 1, 1), 0.5)
			ember(pt, 0.55 + (i % 30) * 0.01, CLAP_RED)
			shown = shown + 1
			if shown % 5 == 0 then
				pingSound(pt, 0.45, 1.35)
			end
		end)
	end
end)
'''
if s.count(old_clap) != 1:
    # fall back to a regex-ish slice
    start = s.index("ClapWaveEvent.OnClientEvent:Connect(function(points, color)")
    endm = "end)\n"
    depth_start = start
    # find the closing of this connect by matching the known tail
    tail = "\tend\nend)\n"
    e = s.index(tail, start) + len(tail)
    s = s[:start] + new_clap + s[e:]
else:
    s = s.replace(old_clap, new_clap)

rep('''ClapWaveEvent.OnClientEvent:Connect(function(points)
	if type(points) == "table" and points[1] then
		playSfx("clap", points[1])
	end
end)''', '''ClapWaveEvent.OnClientEvent:Connect(function(points)
	if type(points) == "table" and points[1] then
		playSfx("clap", points[1], 1.1)
		playSfx("boom", points[1], 0.75)
	end
end)''')

assert s != orig
io.open(p, "w", encoding="utf-8").write(s)
print("patched", len(orig), "->", len(s))
