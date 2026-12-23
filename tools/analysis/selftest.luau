-- Headless runner for the pure shared modules under plain `luau` (no Studio).
-- check.ps1 prepends `local SOURCES = { ["shared/Orders"] = [[...]], ... }` and runs the result.
-- Loads every module, calls each Module.selfTest(), and decodes every mesh data module.
-- shortcut: shims cover only the Roblox datatypes the shared modules use; add members when a test errors on one.

local function shimType(name, getters, methods, ops)
	local mt = ops or {}
	mt.__type = name
	mt.__index = function(self, k)
		local g = getters[k]
		if g then
			return g(self)
		end
		return methods[k] or error(name .. ": no member '" .. tostring(k) .. "' in shim", 2)
	end
	return mt
end

-- Vector3 / Vector2 ---------------------------------------------------------
local V3 = {}
local V3mt
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3mt)
end
local function isV3(v)
	return getmetatable(v) == V3mt
end
local v3getters = {
	Magnitude = function(a)
		return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
	end,
	Unit = function(a)
		local m = math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
		return v3(a.X / m, a.Y / m, a.Z / m)
	end,
}
local v3methods = {
	Dot = function(a, b)
		return a.X * b.X + a.Y * b.Y + a.Z * b.Z
	end,
	Cross = function(a, b)
		return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
	end,
	Lerp = function(a, b, t)
		return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)
	end,
	Abs = function(a)
		return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
	end,
	Min = function(a, b)
		return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
	end,
	Max = function(a, b)
		return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
	end,
	FuzzyEq = function(a, b, eps)
		eps = eps or 1e-5
		return math.abs(a.X - b.X) <= eps and math.abs(a.Y - b.Y) <= eps and math.abs(a.Z - b.Z) <= eps
	end,
}
local function arith(f)
	return function(a, b)
		if type(a) == "number" then
			return v3(f(a, b.X), f(a, b.Y), f(a, b.Z))
		elseif type(b) == "number" then
			return v3(f(a.X, b), f(a.Y, b), f(a.Z, b))
		end
		assert(isV3(a) and isV3(b), "Vector3 arithmetic with a non-Vector3")
		return v3(f(a.X, b.X), f(a.Y, b.Y), f(a.Z, b.Z))
	end
end
V3mt = shimType("Vector3", v3getters, v3methods, {
	__add = arith(function(a, b) return a + b end),
	__sub = arith(function(a, b) return a - b end),
	__mul = arith(function(a, b) return a * b end),
	__div = arith(function(a, b) return a / b end),
	__unm = function(a)
		return v3(-a.X, -a.Y, -a.Z)
	end,
	__eq = function(a, b)
		return a.X == b.X and a.Y == b.Y and a.Z == b.Z
	end,
	__tostring = function(a)
		return string.format("%g, %g, %g", a.X, a.Y, a.Z)
	end,
})
V3.new = v3
V3.zero, V3.one = v3(0, 0, 0), v3(1, 1, 1)
V3.xAxis, V3.yAxis, V3.zAxis = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)

local V2mt
local function v2(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, V2mt)
end
local function arith2(f)
	return function(a, b)
		if type(a) == "number" then
			return v2(f(a, b.X), f(a, b.Y))
		elseif type(b) == "number" then
			return v2(f(a.X, b), f(a.Y, b))
		end
		assert(getmetatable(a) == V2mt and getmetatable(b) == V2mt, "Vector2 arithmetic with a non-Vector2")
		return v2(f(a.X, b.X), f(a.Y, b.Y))
	end
end
V2mt = shimType("Vector2", {
	Magnitude = function(a)
		return math.sqrt(a.X * a.X + a.Y * a.Y)
	end,
	Unit = function(a)
		local m = math.sqrt(a.X * a.X + a.Y * a.Y)
		return v2(a.X / m, a.Y / m)
	end,
}, {
	Dot = function(a, b)
		return a.X * b.X + a.Y * b.Y
	end,
}, {
	__add = arith2(function(a, b) return a + b end),
	__sub = arith2(function(a, b) return a - b end),
	__mul = arith2(function(a, b) return a * b end),
	__div = arith2(function(a, b) return a / b end),
	__unm = function(a)
		return v2(-a.X, -a.Y)
	end,
})
local V2 = { new = v2 }
V2.zero = V2.new(0, 0)

-- Color3 ------------------------------------------------------------------
local C3mt
local function c3(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3mt)
end
C3mt = shimType("Color3", {}, {
	Lerp = function(a, b, t)
		return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end,
}, {
	__eq = function(a, b)
		return a.R == b.R and a.G == b.G and a.B == b.B
	end,
})
local C3 = {
	new = c3,
	fromRGB = function(r, g, b)
		return c3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
	end,
	fromHex = function(h)
		h = string.gsub(h, "^#", "")
		assert(#h == 6 and tonumber(h, 16), "Color3.fromHex: bad hex '" .. h .. "'")
		return c3(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255)
	end,
}

-- CFrame (position + row-major 3x3) -----------------------------------------
local CFmt
local function cf(p, m)
	return setmetatable({ p = p, m = m }, CFmt)
end
local I3 = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function mulM(a, b)
	local r = {}
	for i = 0, 2 do
		for j = 0, 2 do
			r[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
		end
	end
	return r
end
local function rotV(m, v)
	return v3(m[1] * v.X + m[2] * v.Y + m[3] * v.Z, m[4] * v.X + m[5] * v.Y + m[6] * v.Z, m[7] * v.X + m[8] * v.Y + m[9] * v.Z)
end
local function transpose(m)
	return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
end
CFmt = shimType("CFrame", {
	Position = function(c) return c.p end,
	X = function(c) return c.p.X end,
	Y = function(c) return c.p.Y end,
	Z = function(c) return c.p.Z end,
	RightVector = function(c) return v3(c.m[1], c.m[4], c.m[7]) end,
	UpVector = function(c) return v3(c.m[2], c.m[5], c.m[8]) end,
	LookVector = function(c) return v3(-c.m[3], -c.m[6], -c.m[9]) end,
	Rotation = function(c) return cf(V3.zero, c.m) end,
}, {
	Inverse = function(c)
		local t = transpose(c.m)
		return cf(-rotV(t, c.p), t)
	end,
	PointToWorldSpace = function(c, v) return c.p + rotV(c.m, v) end,
	VectorToWorldSpace = function(c, v) return rotV(c.m, v) end,
	PointToObjectSpace = function(c, v) return rotV(transpose(c.m), v - c.p) end,
	VectorToObjectSpace = function(c, v) return rotV(transpose(c.m), v) end,
}, {
	__mul = function(a, b)
		if isV3(b) then
			return a.p + rotV(a.m, b)
		end
		return cf(a.p + rotV(a.m, b.p), mulM(a.m, b.m))
	end,
	__add = function(a, v) return cf(a.p + v, a.m) end,
	__sub = function(a, v) return cf(a.p - v, a.m) end,
})
local function fromAxes(pos, right, up, back)
	return cf(pos, { right.X, up.X, back.X, right.Y, up.Y, back.Y, right.Z, up.Z, back.Z })
end
local CF = {}
CF.identity = cf(V3.zero, I3)
function CF.new(x, y, z, ...)
	if x == nil then
		return CF.identity
	elseif isV3(x) then
		if y then
			return CF.lookAt(x, y)
		end
		return cf(x, I3)
	end
	assert(select("#", ...) == 0, "CFrame.new with 12 numbers: not shimmed")
	return cf(v3(x, y, z), I3)
end
function CF.Angles(rx, ry, rz)
	local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local mx = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local my = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local mz = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return cf(V3.zero, mulM(mulM(mx, my), mz))
end
CF.fromEulerAnglesXYZ = CF.Angles
function CF.lookAt(eye, target, up)
	local back = (eye - target).Unit
	local right = (up or V3.yAxis):Cross(back)
	if right.Magnitude < 1e-6 then
		right = V3.xAxis
	end
	right = right.Unit
	return fromAxes(eye, right, back:Cross(right), back)
end

-- Random (Park-Miller; deterministic, not Roblox's sequence) ---------------------
local RNGmt
RNGmt = shimType("Random", {}, {
	NextNumber = function(self, lo, hi)
		self.s = self.s * 48271 % 2147483647
		lo, hi = lo or 0, hi or 1
		return lo + (hi - lo) * (self.s - 1) / 2147483646
	end,
	NextInteger = function(self, lo, hi)
		assert(lo <= hi, "Random:NextInteger min > max")
		self.s = self.s * 48271 % 2147483647
		return lo + self.s % (hi - lo + 1)
	end,
	Shuffle = function(self, t)
		for i = #t, 2, -1 do
			local j = self:NextInteger(1, i)
			t[i], t[j] = t[j], t[i]
		end
	end,
	Clone = function(self)
		return setmetatable({ s = self.s }, RNGmt)
	end,
})
local RandomShim = {
	new = function(seed)
		local s = math.floor(math.abs(seed or os.clock() * 1e6)) % 2147483646 + 1
		return setmetatable({ s = s }, RNGmt)
	end,
}

local function typeofShim(v)
	local mt = getmetatable(v)
	return if type(mt) == "table" and mt.__type then mt.__type else typeof(v)
end

-- Fake instance tree + require ----------------------------------------------
local loaded = {}
local makeEnv

local Node = {}
Node.__index = function(self, k)
	local raw = rawget(Node, k)
	if raw then
		return raw
	end
	local child = rawget(self, "children")[k]
	if child then
		return child
	end
	error(rawget(self, "path") .. ": no child '" .. tostring(k) .. "'", 2)
end
function Node.WaitForChild(self, name)
	return self.children[name] or error(self.path .. ": WaitForChild('" .. name .. "') would hang", 2)
end
function Node.FindFirstChild(self, name)
	return self.children[name]
end
function Node.GetChildren(self)
	local out = {}
	for _, c in self.children do
		table.insert(out, c)
	end
	return out
end

local root = setmetatable({ Name = "root", path = "", children = {} }, Node)
for path in SOURCES do
	local node = root
	for name in string.gmatch(path, "[^/]+") do
		local child = node.children[name]
		if not child then
			child = setmetatable({ Name = name, path = node.path .. "/" .. name, children = {}, Parent = node }, Node)
			node.children[name] = child
		end
		node = child
	end
end

local function requireShim(node)
	assert(getmetatable(node) == Node, "require() given a non-module (only script-relative requires are shimmed)")
	local path = string.sub(node.path, 2)
	if loaded[path] == nil then
		local src = SOURCES[path] or error("no module at " .. path)
		local fn, err = loadstring(src, "=" .. path)
		if not fn then
			error(err, 0)
		end
		setfenv(fn, makeEnv(node))
		loaded[path] = fn()
	end
	return loaded[path]
end

function makeEnv(node)
	return setmetatable({
		script = node,
		require = requireShim,
		Vector3 = V3,
		Vector2 = V2,
		Color3 = C3,
		CFrame = CF,
		Random = RandomShim,
		typeof = typeofShim,
		warn = function(...)
			print("[warn]", ...)
		end,
		tick = os.clock,
		task = { wait = function() end, spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end },
	}, { __index = _G })
end

local function find(path)
	local node = root
	for name in string.gmatch(path, "[^/]+") do
		node = node.children[name]
	end
	return node
end

-- Run -------------------------------------------------------------------------
local failures = 0
local function check(label, f)
	local ok, err = xpcall(f, debug.traceback)
	print((if ok then "  ok   " else "  FAIL ") .. label)
	if not ok then
		failures += 1
		print("        " .. string.gsub(tostring(err), "\n", "\n        "))
	end
end

local paths = {}
for path in SOURCES do
	table.insert(paths, path)
end
table.sort(paths)

for _, path in paths do
	if not string.find(path, "/meshes/") then
		check("load " .. path, function()
			requireShim(find(path))
		end)
		local m = loaded[path]
		if type(m) == "table" and type(rawget(m, "selfTest")) == "function" then
			check(path .. ".selfTest()", function()
				assert(m.selfTest() ~= false, "selfTest returned false")
			end)
		end
	end
end

local MeshData = loaded["shared/MeshData"]
for _, path in paths do
	if MeshData and string.find(path, "/meshes/") and string.find(SOURCES[path], "format%s*=") then
		check("decode " .. path, function()
			local d = MeshData.decode(requireShim(find(path)))
			local n = #d.positions
			assert(n > 0 and #d.tris > 0, "empty mesh")
			for i, tri in d.tris do
				for _, v in tri do
					assert(v >= 1 and v <= n, "triangle " .. i .. " has vertex " .. v .. " out of 1.." .. n)
				end
			end
			for i = 1, n do
				assert(d.colors[i] ~= nil, "vertex " .. i .. " palette colour missing")
				assert(d.tags[i] ~= nil, "vertex " .. i .. " tag missing")
				local m = d.normals[i].Magnitude
				assert(m == m, "vertex " .. i .. " normal is NaN")
				for _, b in d.skin[i].ids do
					assert(d.bones[b], "vertex " .. i .. " uses missing bone " .. b)
				end
			end
		end)
	end
end

-- The live path on the real head: server State.new -> snapshot -> client State.restore -> score.
local State, Orders = loaded["shared/CustomerState"], loaded["shared/Orders"]
if MeshData and State and Orders and SOURCES["shared/meshes/HeadData"] then
	check("real head: generate/new/snapshot/restore/score", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local all = {}
		for _, u in requireShim(find("shared/Config")).UNLOCKS do
			all[u.id] = true
		end
		local rng = RandomShim.new(3)
		for seed = 1, 25 do
			local order = Orders.generate(rng, if seed % 5 == 0 then {} else all)
			local state = State.new(head, order, seed)
			local a = Orders.score(state, order, 10)
			local b = Orders.score(State.restore(head, State.snapshot(state)), order, 10)
			assert(a.total == a.total and a.stars >= 1 and a.stars <= 5, "bad score for seed " .. seed)
			assert(a.total == b.total, "snapshot/restore changed the score for seed " .. seed .. ": " .. a.total .. " vs " .. b.total)
		end
	end)
end

print(if failures == 0 then "selftest: all passed" else "selftest: " .. failures .. " failed")
if failures > 0 then
	error("selftest failed", 0)
end
