--[[
	BuildController - build bar, placement preview and building selection.

	The preview is cosmetic. The server re-validates every placement and simply
	ignores illegal ones, so a modified client can at worst desync its own preview.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local WAIT_TIMEOUT = 10
local RAY_DISTANCE = 400

local BuildController = {}

local player = Players.LocalPlayer

local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local Config = require(root:WaitForChild("Config"):WaitForChild("GameConfig", WAIT_TIMEOUT))
local Grid = require(root:WaitForChild("Shared"):WaitForChild("Grid", WAIT_TIMEOUT))

local remotes
local placeRemote
local upgradeRemote
local removeRemote

local state = {
	Currency = {},
	Buildings = {},
	PlotOrigin = CFrame.new(),
}

local occupiedCells = {}
local buttons = {}
local ghost
local selectionFrame
local selectionTitle
local upgradeButton
local sellButton
local selectedDefId = nil
local selectedUid = nil
local hoverCellX = nil
local hoverCellY = nil

local function costForLevel(def, level)
	if level <= 1 then
		return def.BaseCost
	end
	return math.floor(def.BaseCost * (def.CostGrowth ^ (level - 1)))
end

local function canAfford(cost)
	return (state.Currency.Coins or 0) >= cost
end

local function cellKey(cellX, cellY)
	return cellX .. "," .. cellY
end

local function rebuildOccupancy()
	occupiedCells = {}
	for _, record in ipairs(state.Buildings or {}) do
		local def = Config.Buildings[record.DefId]
		local footprintX = def and def.FootprintX or 1
		local footprintY = def and def.FootprintY or 1
		for offsetX = 0, footprintX - 1 do
			for offsetY = 0, footprintY - 1 do
				occupiedCells[cellKey(record.CellX + offsetX, record.CellY + offsetY)] = true
			end
		end
	end
end

local function isPlacementValid(defId, cellX, cellY)
	local def = Config.Buildings[defId]
	if not def then
		return false
	end
	if not Grid.isFootprintInRange(cellX, cellY, def.FootprintX or 1, def.FootprintY or 1) then
		return false
	end
	for offsetX = 0, (def.FootprintX or 1) - 1 do
		for offsetY = 0, (def.FootprintY or 1) - 1 do
			if occupiedCells[cellKey(cellX + offsetX, cellY + offsetY)] then
				return false
			end
		end
	end
	return canAfford(costForLevel(def, 1))
end

local function ensureGhost()
	if ghost then
		return ghost
	end
	ghost = Instance.new("Part")
	ghost.Name = "IronholdGhost"
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.Transparency = 0.5
	ghost.Material = Enum.Material.Neon
	ghost.Parent = workspace
	return ghost
end

local function updateGhost()
	if not selectedDefId or not hoverCellX then
		if ghost then
			ghost.Transparency = 1
		end
		return
	end

	local def = Config.Buildings[selectedDefId]
	if not def then
		return
	end

	local part = ensureGhost()
	local width = (def.FootprintX or 1) * Grid.CellSize - 0.4
	local depth = (def.FootprintY or 1) * Grid.CellSize - 0.4
	local valid = isPlacementValid(selectedDefId, hoverCellX, hoverCellY)

	part.Size = Vector3.new(width, 4, depth)
	part.CFrame = Grid.cellToWorld(state.PlotOrigin, hoverCellX, hoverCellY, def.FootprintX or 1, def.FootprintY or 1)
		+ Vector3.new(0, 2, 0)
	part.Color = valid and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(230, 80, 70)
	part.Transparency = 0.5
end

-- Built fresh each call so the array never contains a nil hole.
local function raycastFilter()
	local filter = {}
	if ghost then
		table.insert(filter, ghost)
	end
	if player.Character then
		table.insert(filter, player.Character)
	end
	return filter
end

local function screenToCell(screenPosition)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, nil
	end

	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = raycastFilter()

	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if not result then
		return nil, nil
	end
	return Grid.worldToCell(state.PlotOrigin, result.Position)
end

local function setSelectedDef(defId)
	selectedDefId = defId
	selectedUid = nil
	if selectionFrame then
		selectionFrame.Visible = false
	end
	updateGhost()
end

local function refreshSelection()
	if not selectionFrame then
		return
	end
	if not selectedUid then
		selectionFrame.Visible = false
		return
	end

	local record
	for _, entry in ipairs(state.Buildings or {}) do
		if entry.Uid == selectedUid then
			record = entry
			break
		end
	end
	if not record then
		selectedUid = nil
		selectionFrame.Visible = false
		return
	end

	local def = Config.Buildings[record.DefId]
	selectionFrame.Visible = true
	selectionTitle.Text = (def and def.DisplayName or record.DefId) .. " Lv " .. tostring(record.Level)

	if record.Uid == "core" then
		upgradeButton.Visible = false
		sellButton.Visible = false
		return
	end

	local cost = def and costForLevel(def, record.Level + 1) or 0
	upgradeButton.Visible = true
	upgradeButton.Text = "Upgrade  " .. tostring(cost)
	upgradeButton.AutoButtonColor = canAfford(cost)
	sellButton.Visible = true
	sellButton.Text = "Sell  +" .. tostring(math.floor(cost * 0.5))
end

local function refreshButtons()
	for defId, button in pairs(buttons) do
		local def = Config.Buildings[defId]
		if def then
			local affordable = canAfford(costForLevel(def, 1))
			button.AutoButtonColor = affordable
			button.TextColor3 = affordable and Color3.fromRGB(240, 240, 240) or Color3.fromRGB(130, 130, 130)
			if defId == selectedDefId then
				button.BackgroundColor3 = Color3.fromRGB(58, 96, 150)
			else
				button.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
			end
		end
	end
end

local function createUi()
	local playerGui = player:WaitForChild("PlayerGui", WAIT_TIMEOUT)
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "IronholdBuild"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local bar = Instance.new("Frame")
	bar.Name = "BuildBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromOffset(780, 76)
	bar.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	bar.Parent = gui

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 10)
	barCorner.Parent = bar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local order = 0
	for defId, def in pairs(Config.Buildings) do
		local placeable = defId ~= "Core" and (def.Category ~= "utility" or defId == "Generator")
		if placeable then
			order = order + 1
			local button = Instance.new("TextButton")
			button.Name = defId
			button.Size = UDim2.fromOffset(104, 58)
			button.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
			button.BorderSizePixel = 0
			button.Font = Enum.Font.GothamMedium
			button.TextSize = 14
			button.TextColor3 = Color3.fromRGB(240, 240, 240)
			button.Text = def.DisplayName .. "\n" .. tostring(def.BaseCost)
			button.LayoutOrder = order
			button.AutoButtonColor = false
			button.Parent = bar

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = button

			button.Activated:Connect(function()
				if selectedDefId == defId then
					setSelectedDef(nil)
				else
					setSelectedDef(defId)
				end
			end)

			buttons[defId] = button
		end
	end

	selectionFrame = Instance.new("Frame")
	selectionFrame.Name = "Selection"
	selectionFrame.AnchorPoint = Vector2.new(0.5, 1)
	selectionFrame.Position = UDim2.new(0.5, 0, 1, -86)
	selectionFrame.Size = UDim2.fromOffset(330, 108)
	selectionFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	selectionFrame.BackgroundTransparency = 0.2
	selectionFrame.BorderSizePixel = 0
	selectionFrame.Visible = false
	selectionFrame.Parent = gui

	local selCorner = Instance.new("UICorner")
	selCorner.CornerRadius = UDim.new(0, 10)
	selCorner.Parent = selectionFrame

	local selLayout = Instance.new("UIListLayout")
	selLayout.FillDirection = Enum.FillDirection.Vertical
	selLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	selLayout.Padding = UDim.new(0, 4)
	selLayout.SortOrder = Enum.SortOrder.LayoutOrder
	selLayout.Parent = selectionFrame

	local selPadding = Instance.new("UIPadding")
	selPadding.PaddingTop = UDim.new(0, 6)
	selPadding.Parent = selectionFrame

	selectionTitle = Instance.new("TextLabel")
	selectionTitle.BackgroundTransparency = 1
	selectionTitle.Size = UDim2.fromOffset(300, 24)
	selectionTitle.Font = Enum.Font.GothamBold
	selectionTitle.TextSize = 16
	selectionTitle.TextColor3 = Color3.fromRGB(240, 240, 240)
	selectionTitle.Text = ""
	selectionTitle.LayoutOrder = 1
	selectionTitle.Parent = selectionFrame

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(300, 40)
	row.LayoutOrder = 2
	row.Parent = selectionFrame

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.Parent = row

	upgradeButton = Instance.new("TextButton")
	upgradeButton.Size = UDim2.fromOffset(144, 36)
	upgradeButton.BackgroundColor3 = Color3.fromRGB(48, 108, 66)
	upgradeButton.BorderSizePixel = 0
	upgradeButton.Font = Enum.Font.GothamMedium
	upgradeButton.TextSize = 14
	upgradeButton.TextColor3 = Color3.fromRGB(240, 240, 240)
	upgradeButton.Text = "Upgrade"
	upgradeButton.Parent = row

	sellButton = Instance.new("TextButton")
	sellButton.Size = UDim2.fromOffset(144, 36)
	sellButton.BackgroundColor3 = Color3.fromRGB(120, 56, 52)
	sellButton.BorderSizePixel = 0
	sellButton.Font = Enum.Font.GothamMedium
	sellButton.TextSize = 14
	sellButton.TextColor3 = Color3.fromRGB(240, 240, 240)
	sellButton.Text = "Sell"
	sellButton.Parent = row

	upgradeButton.Activated:Connect(function()
		if selectedUid and upgradeRemote then
			upgradeRemote:FireServer(selectedUid)
		end
	end)

	sellButton.Activated:Connect(function()
		if selectedUid and removeRemote then
			removeRemote:FireServer(selectedUid)
			selectedUid = nil
		end
	end)

	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveScale"
	scale.Parent = bar

	local function updateScale()
		local activeCamera = workspace.CurrentCamera
		if not activeCamera then
			return
		end
		local width = activeCamera.ViewportSize.X
		if width > 0 then
			scale.Scale = math.clamp(width / 900, 0.55, 1)
		end
	end

	updateScale()
	local activeCamera = workspace.CurrentCamera
	if activeCamera then
		activeCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	gui.Parent = playerGui
end

local function onInputBegan(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		setSelectedDef(nil)
		return
	end

	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch

	if not isClick then
		return
	end

	local screenPosition = input.Position
	if selectedDefId and hoverCellX then
		if placeRemote and isPlacementValid(selectedDefId, hoverCellX, hoverCellY) then
			placeRemote:FireServer(selectedDefId, hoverCellX, hoverCellY)
		end
		return
	end

	-- No building selected: a click on an existing building selects it for upgrade.
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = raycastFilter()
	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if result and result.Instance then
		local uid = result.Instance:GetAttribute("IronholdUid")
		if uid then
			selectedUid = uid
			refreshSelection()
		end
	end
end

local function onInputChanged(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	if not selectedDefId then
		return
	end
	local cellX, cellY = screenToCell(input.Position)
	if cellX then
		hoverCellX, hoverCellY = cellX, cellY
		updateGhost()
	end
end

function BuildController.init(remoteFolder)
	remotes = remoteFolder
	placeRemote = remotes:WaitForChild("PlaceBuilding", WAIT_TIMEOUT)
	upgradeRemote = remotes:WaitForChild("UpgradeBuilding", WAIT_TIMEOUT)
	removeRemote = remotes:WaitForChild("RemoveBuilding", WAIT_TIMEOUT)

	createUi()

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
end

function BuildController.update(newState)
	state.Currency = newState.Currency or {}
	state.Buildings = newState.Buildings or {}
	if typeof(newState.PlotOrigin) == "CFrame" then
		state.PlotOrigin = newState.PlotOrigin
	end

	rebuildOccupancy()
	refreshButtons()
	refreshSelection()
	updateGhost()
end

return BuildController
