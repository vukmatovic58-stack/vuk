--[[
	Validators - boundary guards for client-supplied remote arguments.

	Every value crossing the client/server boundary passes through here. These are
	pure functions with no Roblox dependencies, so they can be unit tested directly.
]]

local Validators = {}

-- NaN is the only value not equal to itself.
function Validators.isFiniteNumber(value)
	if type(value) ~= "number" then
		return false
	end
	if value ~= value then
		return false
	end
	return value ~= math.huge and value ~= -math.huge
end

function Validators.numberInRange(value, minValue, maxValue)
	if not Validators.isFiniteNumber(value) then
		return false
	end
	return value >= minValue and value <= maxValue
end

function Validators.integerInRange(value, minValue, maxValue)
	if not Validators.numberInRange(value, minValue, maxValue) then
		return false
	end
	return math.floor(value) == value
end

-- Identifiers are alphanumeric plus underscore only. This rejects embedded control
-- characters and oversized payloads before they reach any lookup table.
function Validators.stringId(value, maxLength)
	if type(value) ~= "string" then
		return false
	end
	if #value == 0 or #value > maxLength then
		return false
	end
	return value:match("^[%w_]+$") ~= nil
end

function Validators.isBoolean(value)
	return type(value) == "boolean"
end

-- Bounds table size without trusting the client's claimed length.
function Validators.tableWithMaxEntries(value, maxEntries)
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _ in pairs(value) do
		count = count + 1
		if count > maxEntries then
			return false
		end
	end
	return true
end

-- Clamps a value into a safe range. Callers must still validate before mutating state.
function Validators.clampNumber(value, minValue, maxValue)
	if not Validators.isFiniteNumber(value) then
		return minValue
	end
	if value < minValue then
		return minValue
	end
	if value > maxValue then
		return maxValue
	end
	return value
end

return Validators
