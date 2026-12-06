import io

p = "scripts/EchoClient.lua"
s = io.open(p, encoding="utf-8").read()
orig = s

def rep(old, new, cnt=1):
    global s
    assert s.count(old) == cnt, (s.count(old), old[:90])
    s = s.replace(old, new)

# 1) replace the whole shop block
start = s.index("--// ---------- shop panel (E opens it, click a card to buy) ----------")
endmark = 'stroke(shopButton, Color3.fromRGB(255, 214, 80), 0.4)\n'
e = s.index(endmark) + len(endmark)
newshop = io.open("tools/_shop_new2.lua", encoding="utf-8").read()
s = s[:start] + newshop + s[e:]

# 2) panel open tween sizes (panel is now 640x612)
rep('''		shop.Size = UDim2.fromOffset(604, 544)
		shop.BackgroundTransparency = 1
		tween(shop, 0.18, {
			Size = UDim2.fromOffset(640, 574),
			BackgroundTransparency = 0.02,
		}, Enum.EasingStyle.Back)''', '''		shop.Size = UDim2.fromOffset(604, 578)
		tween(shop, 0.18, { Size = UDim2.fromOffset(640, 612) }, Enum.EasingStyle.Back)''')

# 3) tutorial: hide instead of destroy, allow re-opening, stop pausing the world
old_tut = '''local tutorialClosed = false
local function closeTutorial(notifyServer)
	if tutorialClosed then return end
	tutorialClosed = true
	state.tutorialOpen = false
	tween(tutorial, 0.4, { BackgroundTransparency = 1 })
	tween(tutPanel, 0.4, { BackgroundTransparency = 1 })
	task.delay(0.4, function()
		if tutorial and tutorial.Parent then
			tutorial.Visible = false
			tutorial:Destroy()
		end
	end)
	if notifyServer then TutorialEvent:FireServer("Done") end
	if not state.shopOpen and not state.spectating then
		applyUiMode(false)
	end
end
tutButton.MouseButton1Click:Connect(function()
	uiSound(1.1)
	closeTutorial(true)
end)'''
new_tut = '''local tutorialClosed = false

local function fadeTutorial(on)
	tutorial.Visible = true
	if on then
		tutorial.BackgroundTransparency = 0.35
		tutPanel.BackgroundTransparency = 0
	else
		tween(tutorial, 0.3, { BackgroundTransparency = 1 })
		tween(tutPanel, 0.3, { BackgroundTransparency = 1 })
	end
	for _, d in ipairs(tutPanel:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextTransparency = 0
			if not on then
				tween(d, 0.25, { TextTransparency = 1 })
			end
		end
	end
	if not on then
		task.delay(0.32, function()
			if not state.tutorialOpen and tutorial and tutorial.Parent then
				tutorial.Visible = false
			end
		end)
	end
end

local function closeTutorial(notifyServer)
	state.tutorialOpen = false
	fadeTutorial(false)
	if notifyServer and not tutorialClosed then
		tutorialClosed = true
		TutorialEvent:FireServer("Done")
	end
	if not state.shopOpen and not state.spectating then
		applyUiMode(false)
	end
end

local function openTutorial()
	state.tutorialOpen = true
	tutButton.Text = "BACK TO THE HOUSE"
	fadeTutorial(true)
	if not state.shopOpen and not state.spectating then
		applyUiMode(true)
	end
end

tutButton.MouseButton1Click:Connect(function()
	uiSound(1.1)
	closeTutorial(true)
end)

--// never lose the tutorial just because you tapped the screen
local helpButton = new("TextButton", {
	Name = "HelpButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -164, 0, 24),
	Size = UDim2.fromOffset(126, 34),
	BackgroundColor3 = Color3.fromRGB(52, 56, 66),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(225, 232, 245),
	Text = "HOW TO PLAY",
	ZIndex = 20,
}, gui)
corner(helpButton, 6)
stroke(helpButton, Color3.fromRGB(140, 210, 245), 0.55)
helpButton.MouseButton1Click:Connect(function()
	uiSound(1.05)
	if state.tutorialOpen then
		closeTutorial(false)
	else
		openTutorial()
	end
end)'''
rep(old_tut, new_tut)

# 4) E: closes the tutorial if it is open, otherwise opens the shop
rep('''	elseif key == Enum.KeyCode.E then
		if not state.tutorialOpen then
			setShop(not state.shopOpen)
		end''', '''	elseif key == Enum.KeyCode.E then
		if state.tutorialOpen then
			closeTutorial(true)
		else
			setShop(not state.shopOpen)
		end''')

assert s != orig
io.open(p, "w", encoding="utf-8").write(s)
print("client patched", len(orig), "->", len(s))

# ---------------- server: no more tutorial pause ----------------
p2 = "scripts/EchoManager.lua"
m = io.open(p2, encoding="utf-8").read()
o2 = m

old_pause = '''		local t = 10
		local pausedFor = 0
		while t > 0 do
			if anyInTutorial() and pausedFor < 20 then
				RoundStateEvent:FireAllClients("PAUSED", t, "PAUSED — TUTORIAL OPEN")
				task.wait(0.5)
				pausedFor = pausedFor + 0.5
			else
				--// nobody gets to freeze the server for longer than 20s
				if pausedFor >= 20 then
					for plr, busy in pairs(inTutorial) do
						if busy then
							inTutorial[plr] = false
							TutorialEvent:FireClient(plr, "Close")
							setSpeedFor(plr)
						end
					end
					pausedFor = 0
				end
				RoundStateEvent:FireAllClients("INTERMISSION", t, "")
				t = t - 1
				task.wait(1)
			end
		end'''
new_pause = '''		local t = 10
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
		end'''
assert m.count(old_pause) == 1
m = m.replace(old_pause, new_pause)

assert m != o2
io.open(p2, "w", encoding="utf-8").write(m)
print("server patched", len(o2), "->", len(m))
