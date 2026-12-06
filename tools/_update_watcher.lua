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

local function shove(root, dir, power, lift)
	if not root or not root:IsA("BasePart") then return end
	local v = dir * power + Vector3.new(0, lift or 26, 0)
	root.AssemblyLinearVelocity = v
	task.delay(0.08, function()
		if root.Parent then root.AssemblyLinearVelocity = v end
	end)
end

--// getting caught never hurts you: it grabs, flings you away and loses you
local function watcherGrab(plr, root, now)
	watcherLastHit[plr] = now
	watcherStage = "grab"
	stageUntil = now + 1.6
	local push = root.Position - watcherPos
	push = Vector3.new(push.X, 0, push.Z)
	if push.Magnitude < 0.1 then push = Vector3.new(0, 0, -1) end
	push = push.Unit
	watcherSound(0.45, 1.8, 180)
	PopupEvent:FireClient(plr, "IT GRABBED YOU — GET AWAY!")
	shove(root, push, 62, 30)
	task.delay(0.35, function()
		watcherSound(0.3, 1.4, 160)
	end)
	task.delay(1.6, function()
		if watcherStage ~= "grab" then return end
		-- it hurls you away, sniffs empty air, and loses interest
		watcherStage = "wander"
		watcherTarget = randomArenaPoint(5)
		stageUntil = os.clock() + math.random(10, 16)
		watcherPos = watcherPos - push * 9
	end)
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
		watcherTarget = randomArenaPoint(5)
		stageUntil = now + 12
		watcherSound(0.35, 1.4, 170)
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
		watcherTarget = randomArenaPoint(5)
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

	local spd = STAGE_SPEED[stage] or 0
	local delta = watcherTarget - watcherPos
	delta = Vector3.new(delta.X, 0, delta.Z)
	local dist = delta.Magnitude
	local moved = 0
	if spd > 0 and dist > 1.0 then
		local step = math.min(spd * dt, dist)
		watcherPos = watcherPos + delta.Unit * step
		moved = step
		local turnRate = (stage == "hunt") and 10 or 4
		watcherYaw = turnTowards(watcherYaw, math.atan2(-delta.X, -delta.Z), dt * turnRate)
	elseif stage == "wander" and now > stageUntil then
		watcherTarget = randomArenaPoint(5)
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
	placeWatcher(watcherPos)

	--// it senses bodies, but it does not kill - it grabs and throws
	for plr in pairs(activePlayers) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 and stage ~= "grab" then
			local d2 = (root.Position - watcherPos).Magnitude
			if d2 <= 12 and watcherStage ~= "hunt" then
				watcherStage = "hunt"
				stageUntil = now + 4
			end
			if d2 <= 5.4 and (not watcherLastHit[plr] or now - watcherLastHit[plr] > 8) then
				watcherGrab(plr, root, now)
			end
		end
	end
end
