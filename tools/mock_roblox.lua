--[[
	Mock Roblox environment - just enough API surface to execute the IRONHOLD
	server script outside Studio and observe what it actually does.

	Not a Roblox emulator. It exists to catch nil indexing, bad arithmetic,
	broken state machines and failed validations by running the real code.
]]

local function makeSignal()
	local s = { _handlers = {} }
	function s:Connect(fn)
		table.insert(self._handlers, fn)
		return { Disconnect = function() end }
	end
	function s:Fire(...)
		for i = 1, #self._handlers do
			self._handlers[i](...)
		end
	end
	return s
end
_G.makeSignal = makeSignal

----------------------------------------------------------------
-- Vector3
----------------------------------------------------------------
local Vec3 = {}
function Vec3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vec3)
end
Vec3.__index = function(t, k)
	if k == "Magnitude" then
		return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
	end
	if k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m == 0 then
			return Vec3.new(0, 0, 0)
		end
		return Vec3.new(t.X / m, t.Y / m, t.Z / m)
	end
	return nil
end
function Vec3.__add(a, b) return Vec3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vec3.__sub(a, b) return Vec3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vec3.__mul(a, b)
	if type(b) == "number" then return Vec3.new(a.X * b, a.Y * b, a.Z * b) end
	return Vec3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function Vec3.__unm(a) return Vec3.new(-a.X, -a.Y, -a.Z) end
_G.Vector3 = Vec3

----------------------------------------------------------------
-- CFrame
----------------------------------------------------------------
local CFrame = {}
function CFrame.new(a, b, c)
	local pos
	if type(a) == "number" then
		pos = Vec3.new(a, b or 0, c or 0)
	elseif a and a.X then
		pos = a
	else
		pos = Vec3.new(0, 0, 0)
	end
	return setmetatable({ _pos = pos }, CFrame)
end
CFrame.__index = function(t, k)
	if k == "Position" then
		return t._pos
	end
	return nil
end
function CFrame.__add(a, b)
	if getmetatable(b) == Vec3 then
		return CFrame.new(a._pos + b)
	end
	return a
end
_G.CFrame = CFrame

----------------------------------------------------------------
-- Instance
----------------------------------------------------------------
local InstanceMeta = {}
InstanceMeta.__index = function(t, k)
	if k == "Position" then
		local cf = rawget(t, "CFrame")
		if cf then
			return cf.Position
		end
		return Vec3.new(0, 0, 0)
	end
	return nil
end
InstanceMeta.__newindex = function(t, k, v)
	rawset(t, k, v)
	if k == "Parent" and v then
		local kids = rawget(v, "_children")
		if kids then
			table.insert(kids, t)
		end
	end
end

_G._buttons = {}

local function newInstance(class)
	local inst = {
		_class = class,
		_attrs = {},
		_children = {},
		Name = class,
		Parent = nil,
		Size = Vec3.new(1, 1, 1),
		AbsoluteCanvasSize = { X = 0, Y = 0 },
		CanvasPosition = { X = 0, Y = 0 },
	}
	function inst:SetAttribute(k, v) self._attrs[k] = v end
	function inst:GetAttribute(k) return self._attrs[k] end
	function inst:Destroy()
		self._destroyed = true
		rawset(self, "Parent", nil)
	end
	function inst:FindFirstChild(name)
		for _, c in ipairs(self._children) do
			if c.Name == name and not c._destroyed then
				return c
			end
		end
		return nil
	end
	function inst:WaitForChild(name)
		return self:FindFirstChild(name)
	end
	inst.Activated = makeSignal()
	inst.Click = makeSignal()
	if class == "TextButton" then
		table.insert(_G._buttons, inst)
	end
	function inst:GetChildren()
		local out = {}
		for _, c in ipairs(self._children) do
			if not c._destroyed then
				table.insert(out, c)
			end
		end
		return out
	end
	setmetatable(inst, InstanceMeta)
	return inst
end
_G.newInstance = newInstance
_G.Instance = { new = newInstance }

----------------------------------------------------------------
-- Enums and datatypes used as opaque values
----------------------------------------------------------------
local function enumTable()
	return setmetatable({}, { __index = function(t, k)
		local child = enumTable()
		rawset(t, k, child)
		return child
	end })
end
_G.Enum = enumTable()
_G.UDim2 = {
	fromOffset = function() return {} end,
	fromScale = function() return {} end,
	new = function() return {} end,
}
_G.UDim = { new = function() return {} end }
_G.Color3 = { fromRGB = function() return {} end }
_G.Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
_G.RaycastParams = { new = function() return {} end }

if not math.clamp then
	function math.clamp(v, lo, hi)
		if v < lo then return lo end
		if v > hi then return hi end
		return v
	end
end

-- Controllable clock: the real os.clock barely advances during a fast test run,
-- which makes every rate limiter silently swallow the second request.
local fakeTime = 1000
os.clock = function() return fakeTime end
_G.advanceClock = function(dt) fakeTime = fakeTime + (dt or 1) end

_G.typeof = function(v)
	if getmetatable(v) == Vec3 then return "Vector3" end
	if getmetatable(v) == CFrame then return "CFrame" end
	return type(v)
end

_G.task = {
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	wait = function() return 0 end,
	delay = function(_t, fn, ...) fn(...) end,
}

----------------------------------------------------------------
-- Services
----------------------------------------------------------------
local services = {}
local function getService(name)
	if not services[name] then
		local svc = newInstance(name)
		svc.Name = name
		services[name] = svc
	end
	return services[name]
end

local game = {}
function game:GetService(name) return getService(name) end
function game:BindToClose(fn) self._bindToClose = fn end
_G.game = game

local workspace = newInstance("Workspace")
workspace.CurrentCamera = nil
_G.workspace = workspace

local RunService = getService("RunService")
RunService.Heartbeat = makeSignal()

local Players = getService("Players")
Players._players = {}
Players.PlayerAdded = makeSignal()
Players.PlayerRemoving = makeSignal()
function Players:GetPlayers() return self._players end

local function newRemote(name)
	local r = newInstance("RemoteEvent")
	r.Name = name
	r.OnServerEvent = makeSignal()
	r._sent = {}
	function r:FireClient(plr, data)
		table.insert(self._sent, { Player = plr, Data = data })
	end
	return r
end

local ReplicatedStorage = getService("ReplicatedStorage")
local ironhold = newInstance("Folder")
ironhold.Name = "Ironhold"
ironhold:SetAttribute("IronholdInstalled", 1)
ironhold.Parent = ReplicatedStorage

local remotesFolder = newInstance("Folder")
remotesFolder.Name = "Remotes"
remotesFolder.Parent = ironhold

local remoteNames = { "PlaceBuilding", "UpgradeBuilding", "RemoveBuilding", "RegisterHit", "StateSync" }
for _, n in ipairs(remoteNames) do
	local r = newRemote(n)
	r.Parent = remotesFolder
end

----------------------------------------------------------------
-- Test helpers
----------------------------------------------------------------
_G.remote = function(name)
	return remotesFolder:FindFirstChild(name)
end

_G.fire = function(name, ...)
	local r = remotesFolder:FindFirstChild(name)
	if not r then
		error("no remote " .. tostring(name))
	end
	r.OnServerEvent:Fire(...)
end

_G.lastSync = function()
	local r = remotesFolder:FindFirstChild("StateSync")
	if not r or #r._sent == 0 then
		return nil
	end
	return r._sent[#r._sent].Data
end

_G.heartbeat = function(dt)
	RunService.Heartbeat:Fire(dt or 0.1)
end

_G.addPlayer = function(name, userId)
	local p = newInstance("Player")
	p.Name = name
	p.UserId = userId
	local char = newInstance("Model")
	char.Name = "Character"
	local hrp = newInstance("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.CFrame = CFrame.new(Vec3.new(0, 3, 0))
	hrp.Parent = char
	p.Character = char
	table.insert(Players._players, p)
	Players.PlayerAdded:Fire(p)
	return p
end

_G.removePlayer = function(p)
	for i, existing in ipairs(Players._players) do
		if existing == p then
			table.remove(Players._players, i)
			break
		end
	end
	Players.PlayerRemoving:Fire(p)
end

-- Counts live descendants carrying a given attribute, ignoring destroyed parts.
_G.countWithAttribute = function(attrName)
	local count = 0
	local function walk(node)
		for _, c in ipairs(node._children or {}) do
			if not c._destroyed then
				if c._attrs and c._attrs[attrName] then
					count = count + 1
				end
				walk(c)
			end
		end
	end
	walk(workspace)
	return count
end

_G.findByAttribute = function(attrName, attrValue)
	local found
	local function walk(node)
		for _, c in ipairs(node._children or {}) do
			if not c._destroyed then
				if c._attrs and c._attrs[attrName] == attrValue then
					found = c
				end
				walk(c)
			end
		end
	end
	walk(workspace)
	return found
end

_G.setPlayerPosition = function(p, x, y, z)
	local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.CFrame = CFrame.new(Vec3.new(x, y, z))
	end
end

print("[mock] ready")


----------------------------------------------------------------
-- Plugin APIs
----------------------------------------------------------------
local ChangeHistoryService = getService("ChangeHistoryService")
ChangeHistoryService._recordings = 0
ChangeHistoryService._finished = 0
function ChangeHistoryService:TryBeginRecording(name)
	self._recordings = self._recordings + 1
	return "rec" .. tostring(self._recordings)
end
function ChangeHistoryService:FinishRecording(id, op)
	self._finished = self._finished + 1
end

local StarterPlayer = getService("StarterPlayer")
local sps = newInstance("Folder")
sps.Name = "StarterPlayerScripts"
sps.Parent = StarterPlayer

getService("StarterGui")

_G.widgets = {}
_G.toolbars = {}

local pluginStub = {}
function pluginStub:CreateDockWidgetPluginGui(id, info)
	local w = newInstance("DockWidgetPluginGui")
	w.Name = id
	w.Enabled = info and info.InitialEnabled or false
	w._guiId = id
	table.insert(_G.widgets, w)
	return w
end
function pluginStub:CreateToolbar(name)
	local bar = { _name = name, _buttons = {} }
	function bar:CreateButton(text, tooltip, icon)
		local b = newInstance("PluginToolbarButton")
		b.Text = text
		b.ClickableWhenViewportHidden = false
		table.insert(self._buttons, b)
		return b
	end
	table.insert(_G.toolbars, bar)
	return bar
end
_G.plugin = pluginStub

_G.DockWidgetPluginGuiInfo = {
	new = function(state, enabled, override, fx, fy, mw, mh)
		return {
			InitialDockState = state, InitialEnabled = enabled,
			InitialEnabledShouldOverrideRestore = override,
			FloatingXSize = fx, FloatingYSize = fy, MinWidth = mw, MinHeight = mh,
		}
	end,
}

_G.clickButton = function(text)
	for _, b in ipairs(_G._buttons) do
		if b.Text == text and not b._destroyed then
			b.Activated:Fire()
			return true
		end
	end
	return false
end

_G.clickToolbar = function(text)
	for _, bar in ipairs(_G.toolbars) do
		for _, b in ipairs(bar._buttons) do
			if b.Text == text then
				b.Click:Fire()
				return true
			end
		end
	end
	return false
end

_G.countDescendants = function(node)
	local n = 0
	local function walk(x)
		for _, c in ipairs(x._children or {}) do
			if not c._destroyed then
				n = n + 1
				walk(c)
			end
		end
	end
	walk(node)
	return n
end

_G.findDeep = function(root, name)
	local result
	local function walk(x)
		for _, c in ipairs(x._children or {}) do
			if not c._destroyed then
				if c.Name == name then result = c end
				walk(c)
			end
		end
	end
	walk(root)
	return result
end

print("[mock] plugin APIs ready")


-- Clears the Ironhold folder the server tests rely on, so plugin tests start from a
-- place with nothing installed.
_G.resetPlace = function()
	local rs = getService("ReplicatedStorage")
	local existing = rs:FindFirstChild("Ironhold")
	if existing then
		existing:Destroy()
	end
	local sss = getService("ServerScriptService")
	local serverFolder = sss:FindFirstChild("Ironhold")
	if serverFolder then
		serverFolder:Destroy()
	end
	local sp = getService("StarterPlayer")
	local sps = sp:FindFirstChild("StarterPlayerScripts")
	local controllers = sps and sps:FindFirstChild("Ironhold")
	if controllers then
		controllers:Destroy()
	end
end
