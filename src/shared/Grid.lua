--[[
	Grid - shared cell math for plots.

	The server uses this for authoritative placement validation. The client uses it for
	the placement preview only; every placement is re-validated server-side.

	Verified mapping (24 cells, 4 studs each, plot spans -48..+48 studs):
	    cell centre offset = ((cell + (footprint - 1) * 0.5) - (cells + 1) * 0.5) * size
	    cell from world    = floor(relative / size + (cells + 2) * 0.5)
]]

local Grid = {}

Grid.CellSize = 4
Grid.PlotCells = 24
Grid.PlotThickness = 0.5

function Grid.isCellInRange(cell)
	return type(cell) == "number"
		and cell == cell
		and math.floor(cell) == cell
		and cell >= 1
		and cell <= Grid.PlotCells
end

-- Offset of a footprint's centre from the plot origin, in studs.
function Grid.footprintOffset(cellX, cellY, footprintX, footprintY)
	local centreX = (cellX + (footprintX - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	local centreY = (cellY + (footprintY - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	return Vector3.new(centreX * Grid.CellSize, 0, centreY * Grid.CellSize)
end

function Grid.cellToWorld(origin, cellX, cellY, footprintX, footprintY)
	return origin + Grid.footprintOffset(cellX, cellY, footprintX or 1, footprintY or 1)
end

-- Returns the 1-based cell containing this world position. May return values outside
-- 1..PlotCells; callers must range-check the result.
function Grid.worldToCell(origin, worldPosition)
	local relative = worldPosition - origin.Position
	local centre = (Grid.PlotCells + 2) * 0.5
	return math.floor(relative.X / Grid.CellSize + centre), math.floor(relative.Z / Grid.CellSize + centre)
end

-- True only if every cell the footprint covers is inside the plot.
function Grid.isFootprintInRange(cellX, cellY, footprintX, footprintY)
	if not Grid.isCellInRange(cellX) or not Grid.isCellInRange(cellY) then
		return false
	end
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			if not Grid.isCellInRange(cellX + offsetX) or not Grid.isCellInRange(cellY + offsetY) then
				return false
			end
		end
	end
	return true
end

function Grid.plotSize()
	return Grid.PlotCells * Grid.CellSize
end

return Grid
