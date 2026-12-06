--// ---------- shop panel (E opens it, click a card to buy) ----------
local SHOP_ORANGE = Color3.fromRGB(255, 122, 0)
local SHOP_PANEL = Color3.fromRGB(38, 40, 46)
local SHOP_CARD = Color3.fromRGB(48, 51, 58)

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
	Size = UDim2.fromOffset(640, 612),
	BackgroundColor3 = SHOP_PANEL,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 28,
}, gui)
corner(shop, 8)
stroke(shop, Color3.fromRGB(0, 0, 0), 0.35)

--// the world blurs out while you shop
local shopBlur = Lighting:FindFirstChild("EchoShopBlur")
if not shopBlur then
	shopBlur = Instance.new("BlurEffect")
	shopBlur.Name = "EchoShopBlur"
	shopBlur.Size = 0
	shopBlur.Parent = Lighting
end

--// orange title bar
local shopHead = new("Frame", {
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 0, 76),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shop)
corner(shopHead, 8)
new("Frame", {
	Position = UDim2.new(0, 0, 1, -10),
	Size = UDim2.new(1, 0, 0, 10),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shopHead)

new("TextLabel", {
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 40,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "SHOP",
	ZIndex = 30,
}, shopHead)

local shopCoins = new("TextLabel", {
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.fromOffset(190, 76),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "◆ 50",
	ZIndex = 30,
}, shopHead)

local shopClose = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 13),
	Size = UDim2.fromOffset(50, 50),
	BackgroundColor3 = Color3.fromRGB(58, 61, 69),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 26,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	ZIndex = 31,
}, shopHead)
corner(shopClose, 4)

new("TextLabel", {
	Position = UDim2.fromOffset(20, 84),
	Size = UDim2.new(1, -40, 0, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(165, 170, 182),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Click BUY on a card · upgrades last all session · press E to close",
	ZIndex = 29,
}, shop)

local shopRows = {}
for i, item in ipairs(SHOP_LIST) do
	local col = (i - 1) % 2
	local row = math.floor((i - 1) / 2)
	local card = new("Frame", {
		Position = UDim2.fromOffset(22 + col * 306, 108 + row * 168),
		Size = UDim2.fromOffset(290, 156),
		BackgroundColor3 = SHOP_CARD,
		BorderSizePixel = 0,
		ZIndex = 29,
	}, shop)
	corner(card, 4)
	stroke(card, Color3.fromRGB(0, 0, 0), 0.5)

	local banner = new("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = SHOP_ORANGE,
		BorderSizePixel = 0,
		ZIndex = 30,
	}, card)
	corner(banner, 4)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = item.name,
		ZIndex = 31,
	}, banner)

	new("TextLabel", {
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(1, -84, 0, 34),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(190, 196, 208),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = item.desc,
		ZIndex = 30,
	}, card)

	local badge = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 52),
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = item.color,
		BorderSizePixel = 0,
		ZIndex = 30,
	}, card)
	corner(badge, 23)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(20, 22, 26),
		Text = item.tag,
		ZIndex = 31,
	}, badge)

	local buy = new("TextButton", {
		Position = UDim2.fromOffset(12, 104),
		Size = UDim2.new(1, -24, 0, 42),
		BackgroundColor3 = SHOP_ORANGE,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = item.price .. " ◆",
		ZIndex = 30,
	}, card)
	corner(buy, 4)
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
	end)
end

local function refreshShop()
	shopCoins.Text = "◆ " .. tostring(math.floor(state.coins or 0))
	for _, item in ipairs(SHOP_LIST) do
		local btn = shopRows[item.key]
		if btn then
			if state.upgrades[item.key] then
				btn.Text = "OWNED"
				btn.TextColor3 = Color3.fromRGB(18, 46, 26)
				btn.BackgroundColor3 = Color3.fromRGB(70, 220, 130)
			elseif (state.coins or 0) >= item.price then
				btn.Text = "BUY  ·  " .. item.price .. " ◆"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
				btn.BackgroundColor3 = SHOP_ORANGE
			else
				btn.Text = "BUY  ·  " .. item.price .. " ◆"
				btn.TextColor3 = Color3.fromRGB(180, 186, 198)
				btn.BackgroundColor3 = Color3.fromRGB(70, 73, 82)
			end
		end
	end
end

--// always-visible shop pill, top right
local shopButton = new("TextButton", {
	Name = "ShopButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -26, 0, 24),
	Size = UDim2.fromOffset(126, 34),
	BackgroundColor3 = SHOP_ORANGE,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "SHOP  ·  E",
	ZIndex = 20,
}, gui)
corner(shopButton, 6)
