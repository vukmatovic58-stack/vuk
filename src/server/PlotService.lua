--[[
	PlotService - owns plot geometry and cell occupancy.

	Occupancy is a flat set keyed by "x,y", which makes placement checks O(footprint)
	rather than a scan of the plot.
]]

local PlotService = {}

local plots = {}
local slotCursor = 0

local function cellKey(cellX, cellY)
	return cellX .. "," .. cellY
end

function PlotService.setup(player, grid)
	slotCursor = slotCursor + 1

	local size = grid.plotSize()
	local spacing = size + 48
	local originPosition = Vector3.new(slotCursor * spacing, 0, 0)

	local model = Instance.new("Model")
	model.Name = "Plot_" .. player.Name

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(size, grid.PlotThickness, size)
	base.CFrame = CFrame.new(originPosition - Vector3.new(0, grid.PlotThickness * 0.5, 0))
	base.Anchored = true
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(56, 60, 70)
	base.Parent = model

	model.Parent = workspace

	local plot = {
		Origin = CFrame.new(originPosition),
		Model = model,
		Base = base,
		Occupied = {},
	}
	plots[player.UserId] = plot
	return plot
end

function PlotService.get(player)
	return plots[player.UserId]
end

function PlotService.teardown(player)
	local plot = plots[player.UserId]
	if plot then
		plot.Model:Destroy()
		plots[player.UserId] = nil
	end
end

function PlotService.areCellsFree(plot, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			if plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] then
				return false
			end
		end
	end
	return true
end

function PlotService.occupy(plot, uid, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] = uid
		end
	end
end

function PlotService.release(plot, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] = nil
		end
	end
end

-- How many of a given definition this player already has.
function PlotService.countDefinition(buildingRecords, defId)
	local count = 0
	for _, record in pairs(buildingRecords) do
		if record.DefId == defId then
			count = count + 1
		end
	end
	return count
end

return PlotService
