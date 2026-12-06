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
	Size = UDim2.fromOffset(780, 600),
	BackgroundColor3 = SHOP_PANEL,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 28,
}, gui)
corner(shop, 10)
stroke(shop, Color3.fromRGB(0, 0, 0), 0.4)

local shopBlur = Lighting:FindFirstChild("EchoShopBlur")
if not shopBlur then
	shopBlur = Instance.new("BlurEffect")
	shopBlur.Name = "EchoShopBlur"
	shopBlur.Size = 0
	shopBlur.Parent = Lighting
end

--// ---------- header: name left, balance right, close far right ----------
local shopHead = new("Frame", {
	Size = UDim2.new(1, 0, 0, 88),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shop)
corner(shopHead, 10)
new("Frame", {
	Position = UDim2.new(0, 0, 1, -14),
	Size = UDim2.new(1, 0, 0, 14),
	BackgroundColor3 = SHOP_ORANGE,
	BorderSizePixel = 0,
	ZIndex = 29,
}, shopHead)
new("TextLabel", {
	Position = UDim2.fromOffset(24, 12),
	Size = UDim2.fromOffset(300, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 32,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "SHOP",
	ZIndex = 30,
}, shopHead)
new("TextLabel", {
	Position = UDim2.fromOffset(24, 52),
	Size = UDim2.fromOffset(360, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(94, 42, 0),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "UPGRADES LAST ALL SESSION",
	ZIndex = 30,
}, shopHead)

local coinPill = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -84, 0, 24),
	Size = UDim2.fromOffset(160, 40),
	BackgroundColor3 = Color3.fromRGB(38, 40, 46),
	BorderSizePixel = 0,
	ZIndex = 30,
}, shopHead)
corner(coinPill, 20)
local shopCoins = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(255, 214, 80),
	Text = "◆ 50",
	ZIndex = 31,
}, coinPill)

local shopClose = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 22),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = Color3.fromRGB(38, 40, 46),
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	ZIndex = 30,
}, shopHead)
corner(shopClose, 6)
shopClose.MouseEnter:Connect(function()
	tween(shopClose, 0.12, { BackgroundColor3 = Color3.fromRGB(58, 61, 69) })
end)
shopClose.MouseLeave:Connect(function()
	tween(shopClose, 0.12, { BackgroundColor3 = Color3.fromRGB(38, 40, 46) })
end)

--// ---------- scrollable item grid ----------
local body = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 96),
	Size = UDim2.new(1, 0, 1, -96),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = Color3.fromRGB(92, 96, 106),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 28,
}, shop)
new("UIPadding", {
	PaddingLeft = UDim.new(0, 20),
	PaddingRight = UDim.new(0, 20),
	PaddingTop = UDim.new(0, 12),
	PaddingBottom = UDim.new(0, 16),
}, body)
new("UIGridLayout", {
	CellSize = UDim2.fromOffset(345, 170),
	CellPadding = UDim2.fromOffset(14, 14),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, body)

local shopRows = {}

local function popCard(card, amount, backTime)
	local sc = card:FindFirstChildOfClass("UIScale")
	if not sc then return end
	tween(sc, 0.07, { Scale = amount })
	task.delay(0.08, function()
		if sc.Parent then
			tween(sc, backTime or 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
end

for i, item in ipairs(SHOP_LIST) do
	local card = new("Frame", {
		Size = UDim2.fromOffset(345, 170),
		BackgroundColor3 = SHOP_CARD,
		BorderSizePixel = 0,
		LayoutOrder = i,
		ZIndex = 29,
	}, body)
	corner(card, 8)
	local cstroke = stroke(card, Color3.fromRGB(0, 0, 0), 0.55)
	new("UIScale", { Scale = 1 }, card)

	local icon = new("Frame", {
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(84, 84),
		BackgroundColor3 = item.color,
		BorderSizePixel = 0,
		ZIndex = 30,
	}, card)
	corner(icon, 10)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(20, 22, 26),
		Text = item.tag,
		ZIndex = 31,
	}, icon)

	new("TextLabel", {
		Position = UDim2.fromOffset(110, 12),
		Size = UDim2.fromOffset(220, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(240, 244, 250),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = item.name,
		ZIndex = 30,
	}, card)

	new("TextLabel", {
		Position = UDim2.fromOffset(110, 34),
		Size = UDim2.fromOffset(220, 42),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(178, 184, 196),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = item.desc,
		ZIndex = 30,
	}, card)

	local priceLbl = new("TextLabel", {
		Position = UDim2.fromOffset(110, 80),
		Size = UDim2.fromOffset(220, 28),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(255, 214, 80),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "◆ " .. tostring(item.price),
		ZIndex = 30,
	}, card)

	local buy = new("TextButton", {
		Position = UDim2.fromOffset(14, 120),
		Size = UDim2.fromOffset(317, 42),
		BackgroundColor3 = SHOP_ORANGE,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "BUY",
		ZIndex = 31,
	}, card)
	corner(buy, 6)

	card.MouseEnter:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1.02 }) end
		tween(cstroke, 0.12, { Transparency = 0.15 })
	end)
	card.MouseLeave:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1 }) end
		tween(cstroke, 0.12, { Transparency = 0.55 })
	end)
	buy.MouseButton1Down:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.06, { Scale = 0.98 }) end
	end)
	buy.MouseButton1Up:Connect(function()
		local sc = card:FindFirstChildOfClass("UIScale")
		if sc then tween(sc, 0.12, { Scale = 1.02 }) end
	end)

	buy.MouseButton1Click:Connect(function()
		if state.upgrades[item.key] then
			uiSound(0.75)
			popup("ALREADY OWNED", Color3.fromRGB(160, 170, 185))
			return
		end
		local short = item.price - math.floor(state.coins or 0)
		if short > 0 then
			uiSound(0.55)
			popup("NEED ◆ " .. tostring(short) .. " MORE", Color3.fromRGB(255, 120, 120))
			popCard(card, 0.97, 0.16)
			return
		end
		uiSound(1.25)
		popCard(card, 1.05, 0.24)
		ShopEvent:FireServer("Buy", item.key)
	end)

	shopRows[item.key] = { card = card, buy = buy, price = priceLbl }
end

local function refreshShop()
	shopCoins.Text = "◆ " .. tostring(math.floor(state.coins or 0))
	for _, item in ipairs(SHOP_LIST) do
		local row = shopRows[item.key]
		if row then
			if state.upgrades[item.key] then
				row.buy.Text = "OWNED"
				row.buy.BackgroundColor3 = Color3.fromRGB(46, 66, 54)
				row.buy.TextColor3 = Color3.fromRGB(122, 232, 162)
				row.price.TextColor3 = Color3.fromRGB(108, 148, 124)
				row.card.BackgroundColor3 = Color3.fromRGB(38, 46, 44)
			elseif (state.coins or 0) >= item.price then
				row.buy.Text = "BUY"
				row.buy.BackgroundColor3 = SHOP_ORANGE
				row.buy.TextColor3 = Color3.fromRGB(255, 255, 255)
				row.price.TextColor3 = Color3.fromRGB(255, 214, 80)
				row.card.BackgroundColor3 = SHOP_CARD
			else
				row.buy.Text = "NEED ◆ " .. tostring(item.price - math.floor(state.coins or 0))
				row.buy.BackgroundColor3 = Color3.fromRGB(58, 61, 70)
				row.buy.TextColor3 = Color3.fromRGB(150, 156, 170)
				row.price.TextColor3 = Color3.fromRGB(140, 146, 160)
				row.card.BackgroundColor3 = SHOP_CARD
			end
		end
	end
end

