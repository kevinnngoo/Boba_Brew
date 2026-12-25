-- Minimal Roblox API mock for headless SMOKE tests. It executes our Roblox-facing code to
-- catch runtime errors (nil access, typos, bad colors). It does NOT validate rendering,
-- physics, replication or real API property names. Real Studio playtests are still required.
local M = { created = 0, byClass = {}, apiChecks = 0, now = 0, errors = {} }

-- ---------------------------------------------------------------- cooperative scheduler (virtual time)
local sleeping = {} -- { { co = thread, wake = number, args = {...} } }
local function schedule(co, wake, ...)
	table.insert(sleeping, { co = co, wake = wake, args = table.pack(...) })
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(M.errors, tostring(err))
	end
end
function M.clock() return M.now end
-- Advance virtual time, waking threads in order.
function M.runFor(seconds)
	local target = M.now + seconds
	for _ = 1, 200000 do
		local best, bi = nil, nil
		for i, item in sleeping do
			if item.wake <= target and (best == nil or item.wake < best.wake) then
				best, bi = item, i
			end
		end
		if not best then break end
		table.remove(sleeping, bi)
		M.now = math.max(M.now, best.wake)
		resume(best.co, table.unpack(best.args, 1, best.args.n))
	end
	M.now = target
end
local function sleep(t)
	t = math.max(t or 0, 0.0166)
	if coroutine.isyieldable() then
		schedule(coroutine.running(), M.now + t, t)
		return coroutine.yield()
	end
	M.runFor(t) -- main test thread: just advance time
	return t
end
M.sleep = sleep
local Api = require("tests/smoke/RobloxApi")

-- Find a member's kind on a class or its ancestors ("P", "R", "F", "E", "C", maybe +"d" if deprecated).
local function memberKind(className, name)
	local c = Api.Classes[className]
	while c do
		local k = c.members[name]
		if k then return k end
		c = Api.Classes[c.super]
	end
	return nil
end
M.memberKind = memberKind
local function apiKnows(className) return Api.Classes[className] ~= nil end

-- ---------------------------------------------------------------- signals
local Signal = {}
Signal.__index = Signal
function Signal.new() return setmetatable({ fns = {} }, Signal) end
function Signal:Connect(fn) table.insert(self.fns, fn); return { Disconnect = function() end, Connected = true } end
Signal.Once = Signal.Connect
function Signal:Wait() return sleep(self.waitTime or 0) end
function Signal:Fire(...) for _, f in self.fns do f(...) end end
M.Signal = Signal

-- ---------------------------------------------------------------- Vector3 / CFrame (real math)
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
	if k == "Unit" then local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z); return V3.new(v.X / m, v.Y / m, v.Z / m) end
	return V3[k]
end
function V3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __t = "Vector3" }, V3) end
V3.__add = function(a, b) return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return V3.new(a.X * b, a.Y * b, a.Z * b) end
	return V3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__unm = function(a) return V3.new(-a.X, -a.Y, -a.Z) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.zero = V3.new(0, 0, 0)
V3.one = V3.new(1, 1, 1)

local CF = {}
local function mkcf(p, r)
	return setmetatable({ p = p, r = r, __t = "CFrame" }, CF)
end
local function matmul(a, b)
	local r = {}
	for i = 0, 2 do for j = 0, 2 do
		local s = 0
		for k = 0, 2 do s += a[i * 3 + k + 1] * b[k * 3 + j + 1] end
		r[i * 3 + j + 1] = s
	end end
	return r
end
local function rotv(r, v)
	return V3.new(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z)
end
local I3 = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
CF.__index = function(c, k)
	if k == "Position" then return c.p end
	if k == "X" then return c.p.X end
	if k == "Y" then return c.p.Y end
	if k == "Z" then return c.p.Z end
	if k == "LookVector" then return V3.new(-c.r[3], -c.r[6], -c.r[9]) end
	if k == "RightVector" then return V3.new(c.r[1], c.r[4], c.r[7]) end
	if k == "UpVector" then return V3.new(c.r[2], c.r[5], c.r[8]) end
	return CF[k]
end
CF.__mul = function(a, b)
	if getmetatable(b) == CF then return mkcf(a.p + rotv(a.r, b.p), matmul(a.r, b.r)) end
	return a.p + rotv(a.r, b)
end
CF.__add = function(a, v) return mkcf(a.p + v, a.r) end
CF.__sub = function(a, v) return mkcf(a.p - v, a.r) end
function CF.new(x, y, z)
	if type(x) == "table" then return mkcf(x, I3) end
	return mkcf(V3.new(x or 0, y or 0, z or 0), I3)
end
function CF.Angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local rx = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local ry = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local rz = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return mkcf(V3.zero, matmul(matmul(rx, ry), rz))
end
function CF.lookAt(pos, target)
	local f = (target - pos)
	local m = f.Magnitude
	assert(m > 1e-9, "CFrame.lookAt with identical points")
	f = f * (1 / m)
	local up = V3.new(0, 1, 0)
	local rx = V3.new(up.Y * -f.Z - up.Z * -f.Y, up.Z * -f.X - up.X * -f.Z, up.X * -f.Y - up.Y * -f.X)
	local rm = rx.Magnitude
	if rm < 1e-6 then rx = V3.new(1, 0, 0) else rx = rx * (1 / rm) end
	local b = -f
	local uy = V3.new(b.Y * rx.Z - b.Z * rx.Y, b.Z * rx.X - b.X * rx.Z, b.X * rx.Y - b.Y * rx.X)
	return mkcf(pos, { rx.X, uy.X, b.X, rx.Y, uy.Y, b.Y, rx.Z, uy.Z, b.Z })
end
function CF:Inverse() return self end
function CF:PointToObjectSpace(v)
	local d, r = v - self.p, self.r
	return V3.new(r[1] * d.X + r[4] * d.Y + r[7] * d.Z, r[2] * d.X + r[5] * d.Y + r[8] * d.Z, r[3] * d.X + r[6] * d.Y + r[9] * d.Z)
end
function CF:Lerp(o) return o end

-- ---------------------------------------------------------------- Color3 / UDim / misc
local C3 = {}
C3.__index = C3
function C3.new(r, g, b) return setmetatable({ R = r, G = g, B = b, __t = "Color3" }, C3) end
function C3.fromRGB(r, g, b)
	assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "fromRGB needs numbers")
	return C3.new(r / 255, g / 255, b / 255)
end
function C3.fromHex(h)
	assert(type(h) == "string" and string.match(h, "^#?%x%x%x%x%x%x$"), "Color3.fromHex: invalid hex " .. tostring(h))
	h = string.gsub(h, "#", "")
	return C3.fromRGB(tonumber(string.sub(h, 1, 2), 16), tonumber(string.sub(h, 3, 4), 16), tonumber(string.sub(h, 5, 6), 16))
end
function C3:Lerp(o, t) return C3.new(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end

local UDimM = { new = function(s, o) return { Scale = s, Offset = o, __t = "UDim" } end }
local UD2 = {}
UD2.__index = UD2
UD2.__add = function(a, b) return a end
function UD2.new(xs, xo, ys, yo) return setmetatable({ X = UDimM.new(xs or 0, xo or 0), Y = UDimM.new(ys or 0, yo or 0), __t = "UDim2" }, UD2) end
function UD2.fromScale(x, y) return UD2.new(x, 0, y, 0) end
function UD2.fromOffset(x, y) return UD2.new(0, x, 0, y) end
local V2 = { new = function(x, y) return { X = x or 0, Y = y or 0, __t = "Vector2" } end }
V2.zero = V2.new(0, 0)

local function enumType(name)
	local items = Api.Enums[name]
	assert(items, "Enum." .. tostring(name) .. " is not a valid Enum")
	return setmetatable({ Name = name }, { __index = function(_, k)
		if k == "GetEnumItems" then return function() return {} end end
		assert(items[k], tostring(k) .. " is not a valid EnumItem of Enum." .. name)
		M.apiChecks += 1
		return { Name = k, EnumType = name, __t = "EnumItem" }
	end })
end
local EnumRoot = setmetatable({}, { __index = function(_, k) return enumType(k) end })

-- ---------------------------------------------------------------- Instances
local ISA = {
	Part = { "BasePart", "PVInstance" }, Model = { "PVInstance" }, Frame = { "GuiObject", "GuiBase2d" },
	TextLabel = { "GuiObject", "GuiBase2d" }, TextButton = { "GuiObject", "GuiButton", "GuiBase2d" },
	ScrollingFrame = { "GuiObject", "GuiBase2d" }, ViewportFrame = { "GuiObject", "GuiBase2d" },
	ScreenGui = { "LayerCollector" }, SurfaceGui = { "LayerCollector" }, BillboardGui = { "LayerCollector" },
	PointLight = { "Light" }, RemoteEvent = {}, RemoteFunction = {},
}
local Inst = {}
local DEFAULTS = { ZIndex = 1, Visible = true, Transparency = 0, BackgroundTransparency = 0, TextTransparency = 0, Text = "", Enabled = true }
local function isGui(c) return ISA[c] and table.find(ISA[c], "GuiObject") end

function Inst.new(className, parent)
	M.created += 1
	M.byClass[className] = (M.byClass[className] or 0) + 1
	local self = { __t = "Instance", ClassName = className, Name = className, _children = {}, _attrs = {}, _attrSignals = {}, _signals = {}, _props = {} }
	for k, v in DEFAULTS do self._props[k] = v end
	if className == "Part" or className == "SpawnLocation" then
		self._props.Size = V3.new(4, 1, 2); self._props.CFrame = CF.new()
	elseif isGui(className) then
		self._props.Size = UD2.new(); self._props.Position = UD2.new()
		self._props.AnchorPoint = V2.new(0, 0)
		self._props.AutomaticSize = { Name = "None", EnumType = "AutomaticSize" }
	end
	if className == "Sound" then
		-- Not loaded in the mock: no length, not playing, at the start.
		self._props.TimeLength = 0; self._props.TimePosition = 0; self._props.IsPlaying = false; self._props.Volume = 0.5
	end
	if className == "ScreenGui" then
		self._props.AbsoluteSize = V2.new(0, 0); self._props.AbsolutePosition = V2.new(0, 0)
	end
	local obj = setmetatable(self, Inst)
	if parent then obj.Parent = parent end
	return obj
end
local function check(self, k, writing)
	local cn = rawget(self, "ClassName")
	if not apiKnows(cn) then return end -- classes outside the generated subset are not validated
	local kind = memberKind(cn, k)
	if not kind then
		error(string.format("%s is not a valid member of %s", tostring(k), cn), 3)
	end
	M.apiChecks += 1
	if string.find(kind, "d") then
		M.deprecated[cn .. "." .. k] = true
	end
	local first = string.sub(kind, 1, 1)
	if writing and first ~= "P" and first ~= "C" then
		error(string.format("Unable to assign %s.%s (read-only or not a property)", cn, k), 3)
	end
	return kind
end
M.deprecated = {}

Inst.__index = function(self, k)
	if k == "Parent" then return rawget(self, "_parent") end
	-- Children are found by name (Roblox resolves properties first, but names here never collide).
	local props = rawget(self, "_props")
	local v = props[k]
	if v ~= nil and not rawget(Inst, k) then
		return v
	end
	for _, c in rawget(self, "_children") do
		if c.Name == k then return c end
	end
	local kind = check(self, k, false)
	local own = rawget(Inst, k)
	if own ~= nil then return own end
	if kind and string.sub(kind, 1, 1) == "F" then
		return function() return nil end
	end
	if k == "Position" and (rawget(self, "ClassName") == "Part" or rawget(self, "ClassName") == "SpawnLocation") then return props.CFrame.Position end
	-- Events (and unset properties) resolve to a signal object.
	local sig = rawget(self, "_signals")[k]
	if not sig then sig = Signal.new(); rawget(self, "_signals")[k] = sig end
	return sig
end
Inst.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old then
			local i = table.find(old._children, self)
			if i then table.remove(old._children, i) end
		end
		rawset(self, "_parent", v)
		if v then table.insert(v._children, self) end
		return
	end
	check(self, k, true)
	if k == "Name" then rawset(self, "Name", v); return end
	if k == "Position" and (rawget(self, "ClassName") == "Part" or rawget(self, "ClassName") == "SpawnLocation") then
		self._props.CFrame = CF.new(v); return
	end
	self._props[k] = v
end
-- Test-only setter that bypasses validation (for read-only engine-owned values like UserId).
function M.setInternal(inst, k, v) rawget(inst, "_props")[k] = v end
function Inst:GetChildren() return table.clone(self._children) end
function Inst:GetDescendants()
	local out = {}
	local function walk(o) for _, c in o._children do table.insert(out, c); walk(c) end end
	walk(self)
	return out
end
function Inst:IsA(c) return self.ClassName == c or (ISA[self.ClassName] and table.find(ISA[self.ClassName], c) ~= nil) or c == "Instance" end
function Inst:FindFirstChild(n) for _, c in self._children do if c.Name == n then return c end end return nil end
function Inst:FindFirstChildOfClass(cn) for _, c in self._children do if c.ClassName == cn then return c end end return nil end
function Inst:WaitForChild(n)
	local c = self:FindFirstChild(n)
	if c then return c end
	local hook = rawget(self, "__waitHook"); if hook then return hook(n) end
	return Inst.new("Folder", nil)
end
function Inst:Destroy() self.Parent = nil; rawset(self, "_destroyed", true) end
function Inst:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end
function Inst:SetAttribute(k, v)
	local old = self._attrs[k]
	self._attrs[k] = v
	local sig = self._attrSignals and self._attrSignals[k]
	if sig and old ~= v then sig:Fire() end
end
function Inst:GetAttributeChangedSignal(k)
	self._attrSignals = self._attrSignals or {}
	self._attrSignals[k] = self._attrSignals[k] or Signal.new()
	return self._attrSignals[k]
end
function Inst:GetAttribute(k) return self._attrs[k] end
function Inst:GetPropertyChangedSignal(p) check(self, p, false); return Signal.new() end
function Inst:GetPivot() return self.PrimaryPart and self.PrimaryPart.CFrame or CF.new() end
function Inst:PivotTo(cf) if self.ClassName == "Part" then self.CFrame = cf end end
-- Size of the axis-aligned box around all descendant parts (good enough for layout code).
function Inst:GetExtentsSize()
	local lo, hi
	for _, d in self:GetDescendants() do
		if d.ClassName == "Part" then
			local p, sz = d.CFrame.Position, d.Size
			local m = math.max(sz.X, sz.Y, sz.Z) / 2 -- rotation-safe upper bound
			local a, b = V3.new(p.X - m, p.Y - m, p.Z - m), V3.new(p.X + m, p.Y + m, p.Z + m)
			lo = if lo then V3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) else a
			hi = if hi then V3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) else b
		end
	end
	if not lo then return V3.new(0, 0, 0) end
	return V3.new(hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z)
end
function Inst:ScaleTo(s) assert(type(s) == "number" and s > 0, "ScaleTo") end
function Inst:FireClient() end
function Inst:Fire(...) self.Event:Fire(...) end -- BindableEvent
function Inst:FireServer() end
function Inst:InvokeServer() return true end
function Inst:Kick(msg) error("KICKED: " .. tostring(msg)) end
function Inst:Play() end
function Inst:Cancel() end
function Inst:GetPlayers()
	local out = {}
	for _, c in self:GetChildren() do
		if c.ClassName == "Player" then table.insert(out, c) end
	end
	return out
end
function Inst:GetTagged() return {} end
function Inst:AddTag() end
M.Instance = Inst

-- ---------------------------------------------------------------- services
local services = {}
local function service(name)
	local s = services[name]
	if s then return s end
	s = Inst.new(name)
	services[name] = s
	if name == "TweenService" then
		rawset(s, "Create", function(_, inst, info, props)
			for k, v in props do inst[k] = v end -- jump to end state (validates property names too)
			local done = Signal.new()
			done.waitTime = (info and info[1]) or 0 -- Completed:Wait() lasts the tween's duration
			return { Play = function() end, Cancel = function() end, Completed = done }
		end)
	elseif name == "CollectionService" then
		local tags = {}
		rawset(s, "AddTag", function(_, i, t) tags[t] = tags[t] or {}; table.insert(tags[t], i) end)
		rawset(s, "GetTagged", function(_, t) return tags[t] or {} end)
		rawset(s, "GetInstanceAddedSignal", function() return Signal.new() end)
	elseif name == "UserInputService" then
		M.setInternal(s, "TouchEnabled", false)
	elseif name == "HttpService" then
		rawset(s, "JSONEncode", function(_, v) return tostring(v) .. tostring(math.random()) end)
	elseif name == "RunService" then
		rawset(s, "IsServer", function() return true end)
		rawset(s, "IsStudio", function() return true end)
		rawset(s, "IsClient", function() return true end)
	elseif name == "TextService" then
		-- Stand-in filter: hashes the word "badword"; M.filterDown makes the service error.
		rawset(s, "FilterStringAsync", function(_, text, userId, ctx)
			assert(type(text) == "string" and type(userId) == "number", "FilterStringAsync(text, userId)")
			if M.filterDown then error("TextService unavailable") end
			local out = text:gsub("[Bb][Aa][Dd][Ww][Oo][Rr][Dd]", "#######")
			return { GetNonChatStringForBroadcastAsync = function() return out end }
		end)
	elseif name == "DataStoreService" then
		rawset(s, "GetDataStore", function() return { GetAsync = function() error("no api access in smoke") end } end)
	end
	return s
end
M.workspace = Inst.new("Workspace")
local cam = Inst.new("Camera")
M.setInternal(cam, "ViewportSize", V2.new(844, 390)) -- iPhone landscape logical size
M.workspace.CurrentCamera = cam
services.Workspace = M.workspace

M.game = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then return function(_, n) return service(n) end end
	if k == "JobId" then return "smoke-job" end
	if k == "BindToClose" then return function() end end
	return nil
end })

function M.install(sharedPathProxy)
	_G.game = M.game
	_G.workspace = M.workspace
	_G.Instance = { new = Inst.new }
	_G.Vector3 = V3
	_G.CFrame = CF
	_G.Color3 = C3
	_G.UDim = UDimM
	_G.UDim2 = UD2
	_G.Vector2 = V2
	_G.NumberRange = {
		new = function(a, b)
			b = b or a
			assert(type(a) == "number" and type(b) == "number" and a <= b, "NumberRange.new: min must be <= max")
			return { Min = a, Max = b }
		end,
	}
	_G.NumberSequence = { new = function(a, b)
		assert(type(a) == "number" or type(a) == "table", "NumberSequence.new: number or keypoints")
		return { Keypoints = if type(a) == "table" then a else { { Time = 0, Value = a }, { Time = 1, Value = b or a } } }
	end }
	_G.ColorSequence = { new = function(a, b)
		assert(type(a) == "table", "ColorSequence.new: Color3 or keypoints")
		return { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } } }
	end }
	_G.RaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = nil } end }
	_G.Enum = EnumRoot
	_G.TweenInfo = { new = function(...) return { ... } end }
	_G.Random = { new = function() return { NextNumber = function(_, a, b) return (a or 0) + ((b or 1) - (a or 0)) * 0.5 end, NextInteger = function(_, a, b) return a end } end }
	_G.warn = function() end
	_G.task = {
		spawn = function(fn, ...)
			local co = coroutine.create(fn)
			resume(co, ...)
			return co
		end,
		defer = function(fn, ...)
			local co = coroutine.create(fn)
			schedule(co, M.now, ...)
			return co
		end,
		delay = function(t, fn, ...)
			local co = coroutine.create(fn)
			schedule(co, M.now + (t or 0), ...)
			return co
		end,
		wait = sleep,
	}
	local rs = service("ReplicatedStorage")
	rawset(rs, "__waitHook", function(n)
		if n == "Shared" then return sharedPathProxy end
		return Inst.new("Folder", rs)
	end)
	local players = service("Players")
	local lp = Inst.new("Player")
	M.setInternal(lp, "UserId", 1)
	M.setInternal(lp, "DisplayName", "Tester")
	local pg = Inst.new("PlayerGui", lp)
	pg.Name = "PlayerGui"
	M.setInternal(players, "LocalPlayer", lp)
	M.localPlayer = lp
	return M
end

return M
