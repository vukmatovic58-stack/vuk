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
	if escaped then
		PopupEvent:FireClient(plr, "YOU BROKE FREE!")
		if root and push then shove(root, push, 82, 34) end
		watcherStage = "wander"
		watcherTarget = randomArenaPoint(5)
		stageUntil = os.clock() + math.random(10, 16)
		watcherPos = watcherPos - (push or Vector3.new(0, 0, -1)) * 12
		watcherSound(0.3, 1.4, 160)
	else
		PopupEvent:FireAllClients(plr.Name .. " COULDN'T BREAK FREE!")
		watcherSound(0.25, 1.9, 220)
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
		watcherStage = "wander"
		watcherTarget = randomArenaPoint(5)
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
