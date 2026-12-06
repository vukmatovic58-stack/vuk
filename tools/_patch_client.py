import io, sys, os

p = "scripts/EchoClient.lua"
s = io.open(p, encoding="utf-8").read()
orig = s

def rep(old, new, cnt=1):
    global s
    assert s.count(old) == cnt, (s.count(old), old[:80])
    s = s.replace(old, new)

# 1) shop block
start = s.index("--// ---------- shop panel ----------")
endmark = "corner(shopClose, 6)\n"
end = s.index(endmark) + len(endmark)
newshop = io.open("tools/_shop_new.lua", encoding="utf-8").read()
s = s[:start] + newshop + s[end:]

# 2) setShop + click handlers
old_set = '''local function setShop(open)
	state.shopOpen = open
	shop.Visible = open
	if open then
		applyUiMode(true)
	elseif not state.tutorialOpen and not state.spectating then
		applyUiMode(false)
	end
end
shopClose.MouseButton1Click:Connect(function()
	uiSound(0.85)
	setShop(false)
end)
'''
new_set = '''local function setShop(open)
	if (state.shopOpen and true or false) == open then return end
	state.shopOpen = open
	if open then
		refreshShop()
		shopBack.Visible = true
		shop.Visible = true
		shop.Size = UDim2.fromOffset(604, 544)
		shop.BackgroundTransparency = 1
		tween(shop, 0.18, {
			Size = UDim2.fromOffset(640, 574),
			BackgroundTransparency = 0.02,
		}, Enum.EasingStyle.Back)
		tween(shopBack, 0.18, { BackgroundTransparency = 0.45 })
		tween(shopBlur, 0.2, { Size = 14 })
		uiSound(1.05)
		applyUiMode(true)
	else
		tween(shopBack, 0.12, { BackgroundTransparency = 1 })
		tween(shopBlur, 0.15, { Size = 0 })
		shop.Visible = false
		shopBack.Visible = false
		uiSound(0.8)
		if not state.tutorialOpen and not state.spectating then
			applyUiMode(false)
		end
	end
	shopButton.Visible = not open
end
shopClose.MouseButton1Click:Connect(function()
	setShop(false)
end)
shopButton.MouseButton1Click:Connect(function()
	if state.tutorialOpen then return end
	uiSound(1.05)
	setShop(true)
end)
shopBack.MouseButton1Click:Connect(function()
	setShop(false)
end)
'''
rep(old_set, new_set)

# 3) hint text
rep('messageLabel.Text = "Press B for the shop · buy upgrades before the lights go out"',
    'messageLabel.Text = "Press E for the shop · spend coins on upgrades before the lights go out"')

# 4) input: E = shop, B = clap
rep('''	elseif key == Enum.KeyCode.E then
		doClap()
	elseif key == Enum.KeyCode.R then
		doDecoy()
	elseif key == Enum.KeyCode.C then
		toggleCrouch()
	elseif key == Enum.KeyCode.B then
		if not state.tutorialOpen and state.phase ~= "ACTIVE" then
			setShop(not state.shopOpen)
		elseif state.shopOpen then
			setShop(false)
		end
''', '''	elseif key == Enum.KeyCode.E then
		if not state.tutorialOpen then
			setShop(not state.shopOpen)
		end
	elseif key == Enum.KeyCode.B then
		doClap()
	elseif key == Enum.KeyCode.R then
		doDecoy()
	elseif key == Enum.KeyCode.C then
		toggleCrouch()
	elseif key == Enum.KeyCode.Escape and state.shopOpen then
		setShop(false)
''')

# 5) tutorial copy
rep('''		"E  ·  CLAP — a shockwave that BOUNCES off walls. 30 damage, huge knockback.",
		"",''',
    '''		"B  ·  CLAP — a red shockwave that BOUNCES off walls and lights the whole house. 30 damage, huge knockback.",
		"",
		"E  ·  SHOP — spend coins on upgrades. It opens any time, even mid-round.",
		"",''')

# 6) ability slots
rep('makeSlot("E", "CLAP", 2)', 'makeSlot("B", "CLAP", 2)')
rep('paint("E", state.eReady, CLAP_COOLDOWN)', 'paint("B", state.eReady, CLAP_COOLDOWN)')

# 7) live coin refresh in shop
rep('''		state.coins = coins.Value
		coinLabel.Text = "◆ " .. tostring(coins.Value) .. " COINS"
	end''', '''		state.coins = coins.Value
		coinLabel.Text = "◆ " .. tostring(coins.Value) .. " COINS"
		if state.shopOpen then refreshShop() end
	end''')

assert s != orig
io.open(p, "w", encoding="utf-8").write(s)
print("patched", len(orig), "->", len(s))
