--// ===================================================================
--//  tiny Roblox API mock so the game scripts can be smoke-run in stock Lua
--//  (loads under lupa / lua5.4+).  Not a simulator - it only checks that the
--//  construct paths execute and that nothing indexes / calls a nil.
--// ===================================================================

local M = {}

-- ---------- scheduler ----------
local threads = {}
local pending = {}
M.steps = 0

local function pack(...) return { n = select('#', ...), ... } end

function task_wait(t)
	if coroutine.isyieldable() then
		coroutine.yield(t or 0)
	end
	return t or 0
end

local function spawnThread(f, ...)
	local args = pack(...)
	local co = coroutine.create(f)
	local function resume()
		local ok, err = coroutine.resume(co, table.unpack(args, 1, args.n))
		if not ok then
			M.errors = M.errors or {}
			table.insert(M.errors, debug.traceback(co, err))
			return false
		end
		return coroutine.status(co) ~= "dead"
	end
	if resume() then
		table.insert(threads, { co = co, resume = resume, woken = 0 })
	end
end

local function spawn(f, ...)
	spawnThread(f, ...)
end

local vclock = 0
M.schedulerStep = function(dt)
	M.steps = M.steps + 1
	vclock = vclock + (dt or 0.1)
	for _, sig in ipairs({ "RenderStepped", "Heartbeat", "Stepped" }) do
		local s = M.services.RunService.__signals[sig]
		if s then s:Fire(dt or 0.1) end
	end
	for i = #threads, 1, -1 do
		local th = threads[i]
		th.woken = th.woken + 1
		if th.woken > 200000 then
			table.remove(threads, i)
		else
			local alive = th.resume()
			if not alive then table.remove(threads, i) end
		end
	end
	local run = pending
	pending = {}
	for _, item in ipairs(run) do
		local fn = type(item) == "table" and item.fn or item
		local due = type(item) == "table" and (item.due or 0) or 0
		if due > vclock then
			table.insert(pending, item)
		else
			local ok, err = pcall(fn)
			if not ok then
				M.errors = M.errors or {}
				table.insert(M.errors, tostring(err))
			end
		end
	end
end

-- ---------- datatypes ----------
local V3 = {}
V3.__index = V3
local function vec(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
function V3.__add(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function V3.__sub(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function V3.__mul(a, b)
	if type(a) == "number" then return vec(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function V3.__div(a, b)
	if type(b) == "number" then return vec(a.X / b, a.Y / b, a.Z / b) end
	return vec(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
function V3.__unm(a) return vec(-a.X, -a.Y, -a.Z) end
function V3.__eq(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
function V3.__tostring(a) return string.format("(%.2f, %.2f, %.2f)", a.X, a.Y, a.Z) end
V3.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	if k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m == 0 then return vec(0, 0, 0) end
		return vec(t.X / m, t.Y / m, t.Z / m)
	end
	if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
	if k == "Cross" then return function(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end end
	if k == "Lerp" then return function(a, b, t) return vec(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end end
	return nil
end

local UD = {}
UD.__index = UD
local UD2 = {}
UD2.__index = UD2

local CF = {}
local cframe

--// real 3x3 rotation math: procedural animation is only testable if the
--// mock composes rotations the way the engine does.
local function matI() return { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } } end
local function matMul(a, b)
	local out = { {}, {}, {} }
	for i = 1, 3 do
		for j = 1, 3 do
			out[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
		end
	end
	return out
end
local function matT(a)
	return { { a[1][1], a[2][1], a[3][1] }, { a[1][2], a[2][2], a[3][2] }, { a[1][3], a[2][3], a[3][3] } }
end
local function matV(m, x, y, z)
	return {
		m[1][1] * x + m[1][2] * y + m[1][3] * z,
		m[2][1] * x + m[2][2] * y + m[2][3] * z,
		m[3][1] * x + m[3][2] * y + m[3][3] * z,
	}
end
local function matCol(m, j) return vec(m[1][j], m[2][j], m[3][j]) end
local function matRX(a)
	local c, s = math.cos(a), math.sin(a)
	return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }
end
local function matRY(a)
	local c, s = math.cos(a), math.sin(a)
	return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }
end
local function matRZ(a)
	local c, s = math.cos(a), math.sin(a)
	return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }
end

CF.__index = function(t, k)
	if k == "Position" or k == "p" then return t.__pos end
	if k == "LookVector" then
		local z = matCol(t.__m, 3)
		return vec(-z.X, -z.Y, -z.Z)
	end
	if k == "X" then return t.__pos.X end
	if k == "Y" then return t.__pos.Y end
	if k == "Z" then return t.__pos.Z end
	if k == "XVector" or k == "RightVector" then return matCol(t.__m, 1) end
	if k == "YVector" or k == "UpVector" then return matCol(t.__m, 2) end
	if k == "ZVector" then return matCol(t.__m, 3) end
	if k == "Rotation" then return cframe(vec(0, 0, 0), t.__m) end
	if k == "Inverse" then
		return function(a)
			local mt = matT(a.__m)
			local v = matV(mt, -a.__pos.X, -a.__pos.Y, -a.__pos.Z)
			return cframe(vec(v[1], v[2], v[3]), mt)
		end
	end
	if k == "Lerp" then
		return function(a, b, alpha)
			local p = vec(a.__pos.X + (b.__pos.X - a.__pos.X) * alpha,
				a.__pos.Y + (b.__pos.Y - a.__pos.Y) * alpha,
				a.__pos.Z + (b.__pos.Z - a.__pos.Z) * alpha)
			return cframe(p, a.__m)
		end
	end
	if k == "ToObjectSpace" then
		return function(a, b) return (a:Inverse() * b) end
	end
	if k == "VectorToObjectSpace" then
		return function(a, v)
			local x = matV(matT(a.__m), v.X, v.Y, v.Z)
			return vec(x[1], x[2], x[3])
		end
	end
	return nil
end

CF.__mul = function(a, b)
	if getmetatable(b) == CF then
		local p = matV(a.__m, b.__pos.X, b.__pos.Y, b.__pos.Z)
		return cframe(vec(a.__pos.X + p[1], a.__pos.Y + p[2], a.__pos.Z + p[3]), matMul(a.__m, b.__m))
	end
	if getmetatable(b) == V3 then
		local p = matV(a.__m, b.X, b.Y, b.Z)
		return vec(a.__pos.X + p[1], a.__pos.Y + p[2], a.__pos.Z + p[3])
	end
	return a
end

CF.__sub = function(a, b)
	if getmetatable(b) == V3 then return cframe(vec(0, 0, 0), a.__m) end
	return a
end

CF.__add = function(a, b)
	if getmetatable(b) == V3 then
		return cframe(vec(a.__pos.X + b.X, a.__pos.Y + b.Y, a.__pos.Z + b.Z), a.__m)
	end
	return a
end

function cframe(pos, m)
	return setmetatable({ __pos = pos or vec(0, 0, 0), __m = m or matI() }, CF)
end

local C3 = {}
C3.__index = C3
local function color(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3)
end
C3.__tostring = function(c) return string.format("rgb(%.2f,%.2f,%.2f)", c.R, c.G, c.B) end

-- ---------- Enum ----------
local enumCache = {}
local Enum = setmetatable({}, {
	__index = function(t, k)
		if enumCache[k] then return enumCache[k] end
		local group = setmetatable({}, {
			__index = function(_, item)
				return { EnumType = k, Name = item, Value = 0 }
			end,
			__tostring = function() return "Enum." .. k end,
		})
		enumCache[k] = group
		return group
	end,
})

-- ---------- signals ----------
local Signal = {}
Signal.__index = Signal
function Signal.new(name)
	return setmetatable({ name = name, handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local conn = { fn = fn, connected = true }
	table.insert(self.handlers, conn)
	return {
		Disconnect = function() conn.connected = false end,
		disconnect = function() conn.connected = false end,
	}
end
function Signal:Wait()
	task_wait(0.1)
	return 0.1
end
function Signal:Fire(...)
	local args = table.pack(...)
	for _, c in ipairs(self.handlers) do
		if c.connected then
			local ok, err = xpcall(function() return c.fn(table.unpack(args, 1, args.n)) end, debug.traceback)
			if not ok then
				M.errors = M.errors or {}
				table.insert(M.errors, "[signal " .. tostring(self.name) .. "] " .. tostring(err))
			end
		end
	end
end

-- ---------- instances ----------
local BASECHAIN = {
	Part = { "BasePart", "PVInstance" },
	MeshPart = { "BasePart", "PVInstance" },
	Model = { "PVInstance" },
	Script = { "BaseScript", "LuaSourceContainer" },
	LocalScript = { "BaseScript", "LuaSourceContainer" },
	ModuleScript = { "LuaSourceContainer" },
	SpawnLocation = { "BasePart", "PVInstance" },
	Folder = {},
}

local SIGNALS = {
	"Touched", "TouchEnded", "ChildAdded", "ChildRemoved", "DescendantAdded", "Changed",
	"Died", "StateChanged", "OnServerEvent", "OnClientEvent", "Activated",
	"MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "MouseEnter", "MouseLeave", "TouchTap",
	"InputBegan", "InputEnded", "InputChanged", "JumpRequest",
	"PlayerAdded", "PlayerRemoving", "CharacterAdded", "CharacterRemoving",
	"Heartbeat", "RenderStepped", "Stepped", "Ended", "Completed", "Triggered",
}

local instMt = {}

local function newInstance(className, parent)
	local inst = {
		ClassName = className,
		Name = className,
		__children = {},
		__props = {},
		__signals = {},
		__attrs = {},
	}
	for _, s in ipairs(SIGNALS) do
		inst.__signals[s] = Signal.new(s)
	end
	if className == "Part" or className == "MeshPart" or className == "SpawnLocation" then
		inst.__props.Position = vec(0, 0, 0)
		inst.__props.CFrame = cframe()
		inst.__props.Size = vec(4, 1, 2)
		inst.__props.Transparency = 0
		inst.__props.Anchored = true
		inst.__props.CanCollide = true
		inst.__props.AssemblyLinearVelocity = vec(0, 0, 0)
		inst.__props.AssemblyAngularVelocity = vec(0, 0, 0)
		inst.__props.Material = Enum.Material.Plastic
		inst.__props.Color = color(0.6, 0.6, 0.6)
	end
	if className == "Camera" then
		inst.__props.CFrame = cframe()
		inst.__props.FieldOfView = 70
		inst.__props.CameraType = Enum.CameraType.Custom
	end
	if className == "Humanoid" then
		inst.__props.Health = 100
		inst.__props.MaxHealth = 100
		inst.__props.WalkSpeed = 16
		inst.__props.JumpPower = 50
	end
	setmetatable(inst, instMt)
	if parent then inst.Parent = parent end
	return inst
end

local METHODS = {}

function METHODS:FindFirstChild(name, recursive)
	for _, c in ipairs(self.__children) do
		if c.Name == name then return c end
	end
	if recursive then
		for _, c in ipairs(self.__children) do
			local f = c:FindFirstChild(name, true)
			if f then return f end
		end
	end
	return nil
end

function METHODS:FindFirstChildOfClass(cls)
	for _, c in ipairs(self.__children) do
		if c.ClassName == cls then return c end
	end
	return nil
end

function METHODS:FindFirstAncestorOfClass(cls)
	local p = self.Parent
	while p do
		if p.ClassName == cls then return p end
		p = p.Parent
	end
	return nil
end

function METHODS:FindFirstAncestorOfClass(cls)
	local p = self.Parent
	while p do
		if p:IsA(cls) then return p end
		p = p.Parent
	end
	return nil
end

function METHODS:GetChildren()
	local out = {}
	for i, c in ipairs(self.__children) do out[i] = c end
	return out
end

function METHODS:GetDescendants()
	local out = {}
	local function rec(n)
		for _, c in ipairs(n.__children) do
			table.insert(out, c)
			rec(c)
		end
	end
	rec(self)
	return out
end

function METHODS:WaitForChild(name, timeout)
	local c = self:FindFirstChild(name)
	if c then return c end
	-- fabricate on demand so constructors that expect a child still run
	local made = newInstance(name == "Humanoid" and "Humanoid" or "Folder", self)
	made.Name = name
	return made
end

function METHODS:IsA(cls)
	if cls == "Instance" or cls == self.ClassName then return true end
	local chain = BASECHAIN[self.ClassName]
	if chain then
		for _, c in ipairs(chain) do
			if c == cls then return true end
		end
	end
	return false
end

function METHODS:Destroy()
	self.Parent = nil
	self.__destroyed = true
end

function METHODS:Remove()
	self:Destroy()
end

function METHODS:Clone()
	return newInstance(self.ClassName, nil)
end

function METHODS:GetAttribute(k) return self.__attrs[k] end
function METHODS:SetAttribute(k, v) self.__attrs[k] = v end
function METHODS:GetAttributeChangedSignal() return Signal.new("attr") end
function METHODS:GetPropertyChangedSignal() return Signal.new("prop") end
function METHODS:PivotTo(cf)
	if getmetatable(cf) ~= CF then return end
	if rawget(self, "__props").CFrame ~= nil then
		rawget(self, "__props").CFrame = cf
		rawget(self, "__props").Position = cf.__pos
	end
	for _, c in ipairs(self.__children) do
		if getmetatable(c) == instMt then c:PivotTo(cf) end
	end
end
function METHODS:GetPivot() return cframe(self.__props.Position or vec(0, 0, 0)) end
function METHODS:ScaleTo() end
function METHODS:SetPrimaryPartCFrame() end
function METHODS:BreakJoints() end
function METHODS:Play() end
function METHODS:Stop() end
function METHODS:MoveTo() end

function METHODS:TakeDamage(amount)
	local hp = (self.Health or 100) - (amount or 0)
	self.Health = math.max(0, hp)
	if self.Health <= 0 then self.__signals.Died:Fire() end
end
function METHODS:MoveTo2() end

function METHODS:GetPlayers()
	return M.players or {}
end
function METHODS:GetPlayerFromCharacter(model)
	return model and model.__player or nil
end

M.log = {}
local LOG_MAX = 200000
local function logRemote(kind, name, args)
	if #M.log >= LOG_MAX then return end
	table.insert(M.log, { kind = kind, name = name, arg1 = args[1], arg2 = args[2], arg3 = args[3] })
end
function METHODS:Fire(...)
	local p = rawget(self, "__props")
	if p.__bindSignal then p.__bindSignal:Fire(...) else logRemote("bind", self.Name, table.pack(...)) end
end
function METHODS:FireClient(plr, ...) logRemote("client", self.Name, table.pack(...)) end
function METHODS:FireAllClients(...) logRemote("all", self.Name, table.pack(...)) end
function METHODS:FireServer(...) logRemote("server", self.Name, table.pack(...)) end

instMt.__index = function(t, k)
	local m = METHODS[k]
	if m then return m end
	local s = rawget(t, "__signals")[k]
	if s then return s end
	if k == "Event" then
		--// BindableEvent.Event
		local p = rawget(t, "__props")
		if not p.__bindSignal then p.__bindSignal = Signal.new("Bindable") end
		return p.__bindSignal
	end
	local props = rawget(t, "__props")
	if props[k] ~= nil then return props[k] end
	if k == "Parent" then return rawget(t, "__parent") end
	if k == "ClassName" or k == "Name" then return rawget(t, k) end
	return nil
end

instMt.__newindex = function(t, k, v)
	if k == "Parent" then
		local old = rawget(t, "__parent")
		if old then
			for i, c in ipairs(old.__children) do
				if c == t then table.remove(old.__children, i) break end
			end
		end
		rawset(t, "__parent", v)
		if v then table.insert(v.__children, t) end
		return
	end
	if k == "Name" then
		rawset(t, "Name", v)
		return
	end
	if k == "Position" then
		rawget(t, "__props")[k] = v
		if getmetatable(v) == V3 then rawget(t, "__props").CFrame = cframe(v) end
		return
	end
	if k == "CFrame" then
		rawget(t, "__props")[k] = v
		if getmetatable(v) == CF then rawget(t, "__props").Position = v.__pos end
		return
	end
	rawget(t, "__props")[k] = v
end

-- ---------- globals ----------
local services = {}
local function service(name)
	if services[name] then return services[name] end
	local s = newInstance(name == "Workspace" and "Workspace" or "Service", nil)
	s.Name = name
	services[name] = s
	return s
end

local Workspace = service("Workspace")
local Players = service("Players")
local ReplicatedStorage = service("ReplicatedStorage")
local Lighting = service("Lighting")
Lighting.Brightness = 1
Lighting.Ambient = color(0.3, 0.3, 0.3)
Lighting.OutdoorAmbient = color(0.3, 0.3, 0.3)
Lighting.FogColor = color(0.5, 0.5, 0.5)
Lighting.FogEnd = 400
Lighting.FogStart = 0
Lighting.ExposureCompensation = 0
Lighting.ClockTime = 14
Lighting.GlobalShadows = true
local SoundService = service("SoundService")
local Debris = service("Debris")
local TweenService = service("TweenService")
local RunService = service("RunService")
local UserInputService = service("UserInputService")
local TextChatService = service("TextChatService")

function Debris:AddItem(inst, life) return inst end
function TweenService:Create(target, info, props)
	return {
		Play = function() end,
		Cancel = function() end,
		Pause = function() end,
	}
end
function RunService:BindToRenderStep() end
function RunService:UnbindFromRenderStep() end
function RunService:IsClient() return true end
function RunService:IsServer() return true end
function RunService:IsStudio() return false end

Workspace.CurrentCamera = newInstance("Camera", Workspace)
Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom

M.game = newInstance("DataModel", nil)
M.game.Name = "DataModel"

local SERVICE_MAP = {
	Workspace = Workspace, Players = Players, ReplicatedStorage = ReplicatedStorage,
	Lighting = Lighting, SoundService = SoundService, Debris = Debris,
	TweenService = TweenService, RunService = RunService,
	UserInputService = UserInputService, TextChatService = TextChatService,
}

function M.game:GetService(name)
	if SERVICE_MAP[name] then return SERVICE_MAP[name] end
	return service(name)
end

function Players:GetPlayers() return M.players or {} end

-- workspace api bits the scripts touch
Workspace.Gravity = 196.2
-- real ray-vs-AABB so wall collisions behave like the game does
local function rayBox(origin, dir, part)
	local pos = part.__props.Position
	local size = part.__props.Size
	if not pos or not size then return nil end
	local minv = { pos.X - size.X / 2, pos.Y - size.Y / 2, pos.Z - size.Z / 2 }
	local maxv = { pos.X + size.X / 2, pos.Y + size.Y / 2, pos.Z + size.Z / 2 }
	local o = { origin.X, origin.Y, origin.Z }
	local d = { dir.X, dir.Y, dir.Z }
	local tmin, tmax = -math.huge, math.huge
	for i = 1, 3 do
		if math.abs(d[i]) < 1e-9 then
			if o[i] < minv[i] or o[i] > maxv[i] then return nil end
		else
			local t1 = (minv[i] - o[i]) / d[i]
			local t2 = (maxv[i] - o[i]) / d[i]
			if t1 > t2 then t1, t2 = t2, t1 end
			if t1 > tmin then tmin = t1 end
			if t2 < tmax then tmax = t2 end
			if tmin > tmax then return nil end
		end
	end
	if tmax < 0 or tmin > 1 then return nil end
	local t = tmin >= 0 and tmin or 0
	local hit = vec(o[1] + d[1] * t, o[2] + d[2] * t, o[3] + d[3] * t)
	return { Instance = part, Position = hit, Normal = vec(0, 0, 0), Distance = t }
end

local function inFilter(inst, filter)
	for _, f in ipairs(filter or {}) do
		local n = inst
		while n do
			if n == f then return true end
			n = n.Parent
		end
	end
	return false
end

local function collectParts(root, out)
	for _, c in ipairs(root.__children) do
		if c.ClassName == "Part" or c.ClassName == "MeshPart" or c.ClassName == "SpawnLocation" then
			table.insert(out, c)
		end
		collectParts(c, out)
	end
end

function Workspace:Raycast(origin, dir, params)
	if getmetatable(origin) ~= V3 or getmetatable(dir) ~= V3 then return nil end
	local filter = params and params.FilterDescendantsInstances or {}
	local parts = {}
	collectParts(self, parts)
	local best, bestT = nil, math.huge
	local len = dir.Magnitude
	for _, part in ipairs(parts) do
		if part.__props.CanQuery ~= false and not inFilter(part, filter) then
			local res = rayBox(origin, dir, part)
			if res and res.Distance <= 1 and res.Distance < bestT then
				best, bestT = res, res.Distance
			end
		end
	end
	return best
end
function Workspace:FindPartOnRay() return nil end
function Workspace:GetPartBoundsInRadius() return {} end

-- ---------- global environment ----------
local env = {}

env.Instance = {
	new = function(cls, parent) return newInstance(cls, parent) end,
}

env.Vector3 = { new = vec, zero = vec(0, 0, 0), one = vec(1, 1, 1) }
env.Vector2 = {
	new = function(x, y) return { X = x or 0, Y = y or 0 } end,
}
env.Color3 = {
	new = color,
	fromRGB = function(r, g, b) return color((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
	fromHSV = function(h, s, v)
		local function f(n)
			local k = (n + h * 12) % 12
			return v - v * s * math.max(-1, math.min(k - 3, math.min(9 - k, 1)))
		end
		return color(f(5), f(3), f(1))
	end,
}
env.UDim = { new = function(a, b) return setmetatable({ Scale = a or 0, Offset = b or 0 }, UD) end }
env.UDim2 = {
	new = function(a, b, c, d)
		return setmetatable({ X = { Scale = a or 0, Offset = b or 0 }, Y = { Scale = c or 0, Offset = d or 0 } }, UD2)
	end,
	fromScale = function(a, b) return env.UDim2.new(a, 0, b, 0) end,
	fromOffset = function(a, b) return env.UDim2.new(0, a, 0, b) end,
}
local function axesFromLook(look, up)
	up = up or vec(0, 1, 0)
	local dir = look
	if dir.Magnitude < 1e-9 then dir = vec(0, 0, -1) end
	local zAxis = -dir.Unit
	local xAxis = up:Cross(zAxis)
	if xAxis.Magnitude < 1e-6 then
		xAxis = vec(1, 0, 0)
	else
		xAxis = xAxis.Unit
	end
	local yAxis = zAxis:Cross(xAxis)
	return {
		{ xAxis.X, yAxis.X, zAxis.X },
		{ xAxis.Y, yAxis.Y, zAxis.Y },
		{ xAxis.Z, yAxis.Z, zAxis.Z },
	}
end

env.CFrame = {
	new = function(a, b, c, ...)
		if getmetatable(a) == V3 then
			if getmetatable(b) == V3 then
				return cframe(a, axesFromLook(b))
			end
			return cframe(a)
		end
		if type(a) == "number" then
			local extra = select("#", ...)
			if extra >= 9 then
				local r = { ... }
				return cframe(vec(a, b or 0, c or 0), {
					{ r[1], r[2], r[3] },
					{ r[4], r[5], r[6] },
					{ r[7], r[8], r[9] },
				})
			end
			return cframe(vec(a, b or 0, c or 0))
		end
		return cframe()
	end,
	lookAt = function(pos, target, up)
		return cframe(pos, axesFromLook((target or vec(0, 0, -1)) - pos, up))
	end,
	Angles = function(x, y, z)
		return cframe(nil, matMul(matMul(matRX(x or 0), matRY(y or 0)), matRZ(z or 0)))
	end,
	fromEulerAnglesXYZ = function(x, y, z)
		return cframe(nil, matMul(matMul(matRX(x or 0), matRY(y or 0)), matRZ(z or 0)))
	end,
	fromAxisAngle = function(v, r)
		local u = (v or vec(0, 1, 0)).Unit
		local x, y, z = u.X, u.Y, u.Z
		local co, si = math.cos(r or 0), math.sin(r or 0)
		local k = 1 - co
		return cframe(nil, {
			{ co + x * x * k, x * y * k - z * si, x * z * k + y * si },
			{ y * x * k + z * si, co + y * y * k, y * z * k - x * si },
			{ z * x * k - y * si, z * y * k + x * si, co + z * z * k },
		})
	end,
	identity = cframe(),
}
env.TweenInfo = { new = function(t, s, d) return { Time = t, Style = s, Direction = d } end }
env.NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }
env.NumberSequence = { new = function(a) return { a } end }
env.NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
env.ColorSequence = { new = function(a, b) return { a, b } end }
env.ColorSequenceKeypoint = { new = function(t, c) return { Time = t, Value = c } end }
env.RaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = nil } end }
env.OverlapParams = { new = function() return {} end }
env.Ray = { new = function(o, d) return { Origin = o, Direction = d } end }
env.BrickColor = { new = function() return { Color = color(0.5, 0.5, 0.5) } end }
env.PhysicalProperties = { new = function() return {} end }
env.Random = { new = function() return { NextNumber = function() return 0.5 end } end }
env.DateTime = { now = function() return { UnixTimestamp = 0 } end }

env.Enum = Enum
env.game = M.game
env.Workspace = Workspace
env.workspace = Workspace
env.script = newInstance("Script", nil)
env.shared = {}
env._G = env

env.task = {
	wait = task_wait,
	spawn = spawn,
	defer = spawn,
	delay = function(t, f, ...)
		local args = table.pack(...)
		table.insert(pending, {
			due = vclock + (t or 0),
			fn = function()
				spawn(f, table.unpack(args, 1, args.n))
			end,
		})
	end,
	cancel = function() end,
}
env.wait = task_wait
env.spawn = spawn
env.delay = function(t, f) table.insert(pending, { due = vclock + (t or 0), fn = f }) end

env.os = setmetatable({ clock = function() return vclock end, time = function() return vclock end, date = os.date }, { __index = os })
env.tick = function() return vclock end
env.time = function() return vclock end
env.typeof = function(v)
	local t = type(v)
	if t == "table" then
		local mt = getmetatable(v)
		if mt == V3 then return "Vector3" end
		if mt == CF then return "CFrame" end
		if mt == C3 then return "Color3" end
		if mt == UD or mt == UD2 then return "UDim2" end
		if mt == instMt then return "Instance" end
	end
	return t
end

-- Luau-only table/string helpers the game scripts use
table.clear = function(t) for k in pairs(t) do t[k] = nil end end
table.find = function(t, v)
	for i, x in ipairs(t) do if x == v then return i end end
	return nil
end
table.create = function(n, v)
	local t = {}
	for i = 1, n do t[i] = v end
	return t
end
if not string.split then
	string.split = function(str, sep)
		local out = {}
		for piece in string.gmatch(str, "([^" .. sep .. "]+)") do table.insert(out, piece) end
		return out
	end
end
math.noise = function() return 0 end
math.atan2 = function(y, x) return math.atan(y or 0, x or 0) end
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
math.round = function(v) return math.floor(v + 0.5) end
math.sign = function(v) return v > 0 and 1 or (v < 0 and -1 or 0) end

env.print = function(...)
	local parts = {}
	for i = 1, select('#', ...) do parts[i] = tostring((select(i, ...))) end
	io.write("[print] " .. table.concat(parts, " ") .. "\n")
end
env.warn = function(...)
	local parts = {}
	for i = 1, select('#', ...) do parts[i] = tostring((select(i, ...))) end
	io.write("[warn] " .. table.concat(parts, " ") .. "\n")
end

-- standard library pass-through (the chunk runs with this env as _ENV)
for _, k in ipairs({ "ipairs", "pairs", "next", "select", "type", "tostring", "tonumber",
	"pcall", "xpcall", "error", "assert", "unpack", "rawget", "rawset", "rawequal",
	"setmetatable", "getmetatable", "require", "collectgarbage" }) do
	env[k] = _G[k]
end
env.math, env.string, env.table, env.coroutine, env.utf8, env.debug = math, string, table, coroutine, utf8, debug
setmetatable(env, { __index = _G })

M.lastError = nil

-- ---------- harness ----------
M.Vector3 = vec
M.Color3 = color
M.CFrame = cframe
M.Instance = newInstance
M.Signal = Signal
M.services = {
	Workspace = Workspace, Players = Players, ReplicatedStorage = ReplicatedStorage,
	Lighting = Lighting, SoundService = SoundService, Debris = Debris,
	TweenService = TweenService, RunService = RunService, UserInputService = UserInputService,
}
M.env = env
M.setPlayers = function(list) M.players = list end
env.__setPlayers = M.setPlayers
env.__steps = function() return M.steps end
env.__log = function() return M.log end
env._log = function() return M.log end

function M.runChunk(chunk, name)
	local fn, err = load(chunk, "=" .. (name or "chunk"), "t", env)
	if not fn then
		M.errors = M.errors or {}
		table.insert(M.errors, "LOAD: " .. tostring(err))
		return false
	end
	local ok, e = pcall(fn)
	if not ok then
		M.errors = M.errors or {}
		table.insert(M.errors, "RUN: " .. tostring(e))
		return false
	end
	return true
end

return M
