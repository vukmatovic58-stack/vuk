--// ---------- shop panel (E opens it, click a card to buy) ----------
local SHOP_LIST = {
	{ key = "LongerSonar", name = "LONGER SONAR", price = 100, desc = "Reveal lasts 4 seconds instead of 2", tag = "REV", color = Color3.fromRGB(0, 200, 255) },
	{ key = "DoubleJump", name = "DOUBLE JUMP", price = 150, desc = "Jump a second time in mid-air", tag = "JMP", color = Color3.fromRGB(60, 255, 140) },
	{ key = "RainbowWave", name = "RAINBOW WAVE", price = 200, desc = "Your sonar rings shift colour as they fly", tag = "RGB", color = Color3.fromRGB(255, 110, 200) },
	{ key = "DecoyEcho", name = "DECOY ECHO", price = 120, desc = "Drop one fake ping every round", tag = "FAKE", color = Color3.fromRGB(255, 200, 60) },
	{ key = "SilentSoles", name = "SILENT SOLES", price = 80, desc = "No footprints, half the noise", tag = "SNK", color = Color3.fromRGB(170, 150, 255) },
}

--// dark, clickable backdrop behind the shop
local shopBack = new("TextButton", {
	Name = "ShopBack",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 26,
}, gui)

local shop = new("Frame", {
	Name = "Shop",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(640, 574),
	BackgroundColor3 = Color3.fromRGB(10, 13, 20),
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 28,
}, gui)
corner(shop, 14)
stroke(shop, Color3.fromRGB(255, 214, 80), 0.35)

--// the world blurs out while you shop
local shopBlur = Lighting:FindFirstChild("EchoShopBlur")
if not shopBlur then
	shopBlur = Instance.new("BlurEffect")
	shopBlur.Name = "EchoShopBlur"
	shopBlur.Size = 0
	shopBlur.Parent = Lighting
end

local shopTitle = new("TextLabel", {
	Position = UDim2.fromOffset(26, 14),
	Size = UDim2.fromOffset(400, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 24,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "SCULPTOR SHOP",
	ZIndex = 29,
}, shop)

local shopCoins = new("TextLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -26, 0, 16),
	Size = UDim2.fromOffset(240, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 19,
	TextColor3 = Color3.fromRGB(255, 235, 150),
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "◆ 0 COINS",
	ZIndex = 29,
}, shop)

new("TextLabel", {
	Position = UDim2.fromOffset(26, 46),
	Size = UDim2.new(1, -52, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(150, 165, 185),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Click a card to buy · upgrades last all session · press E to close",
	ZIndex = 29,
}, shop)

local shopRows = {}
for i, item in ipairs(SHOP_LIST) do
	local row = new("Frame", {
		Position = UDim2.fromOffset(24, 76 + (i - 1) * 82),
		Size = UDim2.new(1, -48, 0, 74),
		BackgroundColor3 = Color3.fromRGB(19, 25, 36),
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ZIndex = 29,
	}, shop)
	corner(row, 10)
	stroke(row, item.color, 0.7)

	local icon = new("Frame", {
		Position = UDim2.fromOffset(12, 11),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = item.color,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		ZIndex = 30,
	}, row)
	corner(icon, 8)
	stroke(icon, item.color, 0.25)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = item.color,
		Text = item.tag,
		ZIndex = 31,
	}, icon)

	new("TextLabel", {
		Position = UDim2.fromOffset(78, 12),
		Size = UDim2.new(1, -230, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(235, 244, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = item.name,
		ZIndex = 30,
	}, row)
	new("TextLabel", {
		Position = UDim2.fromOffset(78, 36),
		Size = UDim2.new(1, -230, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(150, 165, 185),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = item.desc,
		ZIndex = 30,
	}, row)

	local buy = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(140, 46),
		BackgroundColor3 = Color3.fromRGB(0, 190, 255),
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = item.price .. " ◆",
		ZIndex = 30,
	}, row)
	corner(buy, 8)
	shopRows[item.key] = buy

	buy.MouseButton1Click:Connect(function()
		if state.upgrades[item.key] then
			uiSound(0.8)
			popup("ALREADY OWNED", Color3.fromRGB(160, 170, 185))
			return
		end
		if state.coins < item.price then
			uiSound(0.6)
			popup("NOT ENOUGH COINS · NEED " .. item.price, Color3.fromRGB(255, 120, 120))
			return
		end
		uiSound(1.25)
		ShopEvent:FireServer("Buy", item.key)
		shopRows[item.key].Text = "..."
	end)
end

local function refreshShop()
	shopCoins.Text = "◆ " .. tostring(math.floor(state.coins or 0)) .. " COINS"
	for _, item in ipairs(SHOP_LIST) do
		local btn = shopRows[item.key]
		if btn then
			if state.upgrades[item.key] then
				btn.Text = "OWNED"
				btn.TextColor3 = Color3.fromRGB(40, 60, 45)
				btn.BackgroundColor3 = Color3.fromRGB(70, 220, 130)
			elseif (state.coins or 0) >= item.price then
				btn.Text = item.price .. " ◆"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
				btn.BackgroundColor3 = Color3.fromRGB(0, 190, 255)
			else
				btn.Text = item.price .. " ◆"
				btn.TextColor3 = Color3.fromRGB(190, 200, 215)
				btn.BackgroundColor3 = Color3.fromRGB(46, 52, 66)
			end
		end
	end
end

local shopClose = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.fromOffset(260, 38),
	BackgroundColor3 = Color3.fromRGB(38, 44, 58),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(220, 230, 240),
	Text = "CLOSE  ·  E",
	ZIndex = 30,
}, shop)
corner(shopClose, 8)

--// always-visible shop pill, top right
local shopButton = new("TextButton", {
	Name = "ShopButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -26, 0, 24),
	Size = UDim2.fromOffset(126, 34),
	BackgroundColor3 = Color3.fromRGB(26, 20, 8),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	Text = "SHOP  ·  E",
	ZIndex = 20,
}, gui)
corner(shopButton, 8)
stroke(shopButton, Color3.fromRGB(255, 214, 80), 0.4)
