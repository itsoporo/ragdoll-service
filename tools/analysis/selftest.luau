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
	Min = function(a, b)
		return v2(math.min(a.X, b.X), math.min(a.Y, b.Y))
	end,
	Max = function(a, b)
		return v2(math.max(a.X, b.X), math.max(a.Y, b.Y))
	end,
	Dot = function(a, b)
		return a.X * b.X + a.Y * b.Y
	end,
	Lerp = function(a, b, t)
		return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)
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
V2.zero, V2.one = v2(0, 0), v2(1, 1)

-- Color3 ------------------------------------------------------------------
local C3mt
local function c3(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3mt)
end
C3mt = shimType("Color3", {}, {
	ToHex = function(a)
		return string.format("%02x%02x%02x", math.round(a.R * 255), math.round(a.G * 255), math.round(a.B * 255))
	end,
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
	ToObjectSpace = function(c, d) return c:Inverse() * d end,
	Orthonormalize = function(c) return c end,
	GetComponents = function(c)
		return c.p.X, c.p.Y, c.p.Z, table.unpack(c.m)
	end,
	ToAxisAngle = function(c)
		local m = c.m
		local axis = v3(m[8] - m[6], m[3] - m[7], m[4] - m[2])
		return if axis.Magnitude > 1e-9 then axis.Unit else V3.yAxis, math.acos(math.clamp((m[1] + m[5] + m[9] - 1) / 2, -1, 1))
	end,
	Lerp = function(c, d, t)
		local axis, angle = (d.Rotation * c.Rotation:Inverse()):ToAxisAngle()
		local x, y, z, co, s = axis.X, axis.Y, axis.Z, math.cos(angle * t), math.sin(angle * t)
		local k = 1 - co
		local turn = { co + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, co + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, co + z * z * k }
		return cf(c.p:Lerp(d.p, t), mulM(turn, c.m))
	end,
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
	if ... then
		return cf(v3(x, y, z), { ... })
	end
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
function CF.fromEulerAnglesYXZ(rx, ry, rz)
	return CF.Angles(0, ry, 0) * CF.Angles(rx, 0, 0) * CF.Angles(0, 0, rz)
end
function CF.fromMatrix(pos, right, up, back)
	return fromAxes(pos, right, up, back or right:Cross(up))
end
function CF.fromAxisAngle(axis, angle)
	local u, c, s = axis.Unit, math.cos(angle), math.sin(angle)
	local x, y, z, k = u.X, u.Y, u.Z, 1 - c
	return cf(V3.zero, { c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k })
end
function CF.lookAlong(eye, dir, up)
	return CF.lookAt(eye, eye + dir, up)
end
function CF.lookAt(eye, target, up)
	local back = (eye - target).Unit
	local right = (up or V3.yAxis):Cross(back)
	if right.Magnitude < 1e-6 then
		right = V3.xAxis
	end
	right = right.Unit
	return fromAxes(eye, right, back:Cross(right), back)
end

function CF.lookAlong(pos, dir, up)
	return CF.lookAt(pos, pos + dir, up)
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

if PAD_SOURCES then
	PAD_SOURCES.LostProperty = SOURCES["shared/meshes/LostProperty"]
	local run = setfenv(assert(loadstring(PAD_SOURCES.tests, "=controller")), makeEnv(root))
	run(PAD_SOURCES, check, loaded)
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

check("shared/DecorList: every design has a model and its moving piece can be separated", function()
	for _, item in loaded["shared/DecorList"].items do
		local raw = requireShim(find("shared/meshes/decor/" .. item.id))
		local motion = raw.motion
		if motion then
			local mesh = MeshData.decode(raw)
			local moving = 0
			for _, tri in mesh.tris do
				if mesh.tags[tri[1]] == motion.piece then
					moving += 1
				end
			end
			assert(moving > 0 and moving < #mesh.tris, item.id .. " needs both a body and a moving piece")
			assert(V3.new(table.unpack(motion.axis)).Magnitude > 0 and #motion.pivot == 3, item.id .. " motion axis or pivot")
			assert(motion.speed ~= 0 and (motion.kind == "spin" or (motion.amplitude or 0) > 0), item.id .. " has no motion")
		end
	end
end)

check("shared/MeshData: a rigid shell shares one immutable root influence", function()
	local d = MeshData.decode(requireShim(find("shared/meshes/Shop1")))
	local rootWeight = d.skin[1]
	assert(#rootWeight.ids == 1 and rootWeight.ids[1] == 1 and rootWeight.weights[1] == 1)
	assert(table.isfrozen(rootWeight) and table.isfrozen(rootWeight.ids) and table.isfrozen(rootWeight.weights))
	for _, s in d.skin do
		assert(s == rootWeight)
	end
end)

check("shared/Street and meshes/BarberPole: turned by poleTurn, the stripes climb", function()
	local d, Street = MeshData.decode(requireShim(find("shared/meshes/BarberPole"))), requireShim(find("shared/Street"))
	-- the stripe seen at height y, straight from the street (-Z), once the drum has turned by `turn`
	local function seen(y: number, turn: number): string
		local a = math.pi - turn -- (angles from +Z towards +X)
		local p = V3.new(math.sin(a), 0, math.cos(a))
		for _, t in d.tris do
			if d.tags[t[1]] == "stripes" then
				local inside = true
				for k = 1, 3 do
					local u, v = d.positions[t[k]], d.positions[t[k % 3 + 1]]
					-- on the drum laid flat round p
					local function flat(q) return math.atan2(q.X * p.Z - q.Z * p.X, q:Dot(p)), q.Y - y end
					local ux, uy = flat(u)
					local vx, vy = flat(v)
					inside = inside and math.abs(ux) < 1 and ux * vy - uy * vx >= -1e-7
				end
				if inside then return d.colors[t[1]]:ToHex() end
			end
		end
		error("a hole in the pole at " .. y)
	end
	local kinds, n = {}, 0
	for i = -30, 30 do
		local y = i * 0.05 + 0.007
		local was = seen(y, 0)
		n += if kinds[was] then 0 else 1
		kinds[was] = true
		if y < 1.2 then -- a quarter of a turn on, the same colour is a quarter of the pitch higher
			local t = math.pi / 2 / -Street.poleTurn(1, true)
			assert(seen(y + 0.4, Street.poleTurn(t, true)) == was, "the stripes do not climb at " .. y)
		end
	end
	assert(n == 3, "red, white and blue: " .. n)
	for v, p in d.positions do -- the light on the glass is in front of the drum, on the street's side
		assert(d.tags[v] == "stripes" or (p.Z < 0 and math.sqrt(p.X * p.X + p.Z * p.Z) > 0.32), "the sheen is in the pole")
	end
end)

-- Jewellery: a mesh for each item of the list and no other, on the glove's own bones, and what it costs a phone.
check("shared/JewelryList and its meshes", function()
	local glove, most, total = {}, 0, 0
	for _, b in MeshData.decode(requireShim(find("shared/meshes/HandData"))).bones do
		glove[b.name] = b.position
	end
	local left = 0
	for _, path in paths do
		left += if string.find(path, "/meshes/jewelry/") then 1 else 0
	end
	local t0 = os.clock()
	for _, it in loaded["shared/JewelryList"] do
		left -= 1
		local d = MeshData.decode(table.clone(requireShim(find("shared/meshes/jewelry/" .. it.id))))
		for _, b in d.bones do
			assert(if b.name == "Sweep" then it.kind == "watch" else (b.position - glove[b.name]).Magnitude < 1e-3, it.id .. ": bone " .. b.name)
		end
		for _, tri in d.tris do
			local tag = d.tags[tri[1]]
			assert((tag == "metal" or tag == "soft") and d.tags[tri[2]] == tag and d.tags[tri[3]] == tag, it.id .. ": metal and stone share a triangle")
		end
		assert(#d.tris <= (if #it.occupies == 2 then 3200 else 1900), it.id .. " is over the triangle budget")
		most, total = math.max(most, #d.tris), total + #d.tris
	end
	assert(left == 0, "a mesh without an item")
	print(string.format("  jewellery: %d triangles in all, %d at most, %.0f ms to decode one", total, most, (os.clock() - t0) * 1000 / 50))
end)

-- client/Jewelry on the real meshes and rules, with a stand-in for the mesh builder that is out of memory the first time.
check("client/Jewelry: on, off, both sides, and nothing comes in after it was taken off", function()
	local MC, waiting, builds, moved, mirrored = loaded["shared/MetaConfig"], {}, 0, 0, 0
	local function spawn(f, ...)
		local co = coroutine.create(f)
		local ok, err = coroutine.resume(co, ...)
		assert(ok, err)
		if coroutine.status(co) ~= "dead" then
			table.insert(waiting, co)
		end
	end
	local function run()
		for _ = 1, 400 do
			local now = waiting
			waiting = {}
			for _, co in now do
				spawn(function()
					local ok, err = coroutine.resume(co)
					assert(ok, err)
					if coroutine.status(co) ~= "dead" then
						table.insert(waiting, co)
					end
				end)
			end
		end
		assert(#waiting == 0, "still building")
	end
	local function newPart(bones)
		local p = { bones = {} }
		for name in bones do
			table.insert(p.bones, { Name = name, IsA = function(_, c) return c == "Bone" end })
		end
		function p.GetDescendants() return p.bones end
		function p.Destroy() p.gone = true end
		function p.Clone()
			local c = newPart(bones)
			for _, k in { "Material", "Reflectance", "tag", "mirrored", "Color" } do
				c[k] = p[k]
			end
			return c
		end
		return p
	end
	local thrown = 0
	local builder = { build = function(d, opts)
		builds += 1
		local nth = builds -- (several are under way at once)
		coroutine.yield()
		if nth == 1 then
			return nil
		elseif nth <= 3 then -- could not be frozen
			local junk = { Destroy = function() thrown += 1 end }
			return { part = junk, mesh = junk, center = V3.new(0, 0, 0.1) }
		end
		local names = {}
		for _, b in d.bones do
			names[b.name] = true
		end
		local part = newPart(names)
		part.tag, part.mirrored = d.tags[(opts.tris or d.tris)[1][1]], d.mirrored
		return { part = part, center = V3.new(0, 0, 0.1) }
	end }
	local shared = { MetaConfig = MC, MeshData = loaded["shared/MeshData"], meshes = { jewelry = {} } }
	for _, t in { shared, shared.meshes, shared.meshes.jewelry } do
		t.WaitForChild = function(s, k) return s[k] or requireShim(find("shared/meshes/jewelry/" .. k)) end
	end
	local siblings = {
		Body = { image = function() return "knit" end }, MeshBuilder = builder,
		Hands = { mirror = function(d)
			local m = table.clone(d)
			m.mirrored = true
			return m
		end },
		WaitForChild = function(s, k) return s[k] end,
	}
	local fn = assert(loadstring(JEWELRY_SOURCE, "=client/Jewelry"))
	setfenv(fn, setmetatable({
		game = { GetService = function() return { WaitForChild = function() return shared end } end }, script = { Parent = siblings },
		require = function(m) return m end, warn = error, task = { spawn = spawn, wait = function() coroutine.yield() end },
		Vector3 = V3, Vector2 = V2, CFrame = CF, Color3 = C3, Enum = { Material = {}, BulkMoveMode = {} },
		workspace = { BulkMoveTo = function(_, list, cfs)
			assert(#list == #cfs)
			moved, mirrored = #list, 0
			for _, p in list do
				mirrored += if p.mirrored then 1 else 0
			end
		end },
	}, { __index = _G }))
	local Jewelry = fn()
	local function hand(left)
		local at = {}
		local h = { left = left, cf = CF.new(1, 2, 3), sleeve = "teal", ghost = 0.5, model = { Parent = true } }
		h.mesh = { bones = {}, vertexId = { 1, 2 }, decoded = { tags = { "glove", "cuff" }, positions = { V3.new(0, 0, 0), V3.new(0.3, 0, 0.2) } },
			mesh = { SetPosition = function(_, id, p) at[id] = p end } }
		for _, b in shared.MeshData.decode(requireShim(find("shared/meshes/HandData"))).bones do
			h.mesh.bones[b.name] = { Transform = b.name }
		end
		h.at = at
		return h
	end
	local R, L = hand(false), hand(true)
	local function put(text)
		local equip = MC.parseEquip(text)
		Jewelry.apply(R, equip)
		Jewelry.apply(L, equip)
	end
	put("glove_lilac,pattern_none,tool_classic,,,,")
	run()
	Jewelry.update()
	assert(moved == 0 and builds == 0 and next(R.at) == nil, "a bare glove is left alone")
	put("glove_lilac,pattern_none,tool_classic,watch_nocturne,ring_amour,watch_nocturne,ring_amour")
	assert(R.at[2].Magnitude < 0.15 and L.at[2].Magnitude < 0.15 and not R.at[1], "the cuff goes, the glove stays")
	run()
	Jewelry.update()
	local parts, ring = 0, 0
	for _, id in { "watch_nocturne", "ring_amour" } do
		local tags = {}
		local d = shared.MeshData.decode(requireShim(find("shared/meshes/jewelry/" .. id)))
		for _, t in d.tris do
			tags[d.tags[t[1]]] = true
		end
		for _ in tags do
			parts += 2
			ring += if id == "ring_amour" then 1 else 0
		end
	end
	assert(moved == parts + 2, "two watches, two rings and two hems, " .. moved .. " parts")
	assert(thrown == 4, "a piece that could not be frozen is given back and made again")
	assert(mirrored == ring, "the left ring is mirrored, a dial never")
	local before = builds
	put("glove_lilac,pattern_none,tool_classic,,ring_amour,,")
	assert(R.at[2].X == 0.3, "the cuff is back")
	put("skin_03,pattern_none,tool_classic,,,,")
	assert(R.at[2].X == 0, "no cuff on a bare hand")
	run()
	Jewelry.update()
	assert(moved == 2 and builds == before, "only the hems, and nothing was built twice")
	put("glove_lilac,pattern_none,tool_classic,,ring_talon,,")
	put("glove_lilac,pattern_none,tool_classic,,,,")
	run()
	moved = 0
	Jewelry.update()
	assert(moved == 0, "taken off while it was being made")
	put("glove_lilac,pattern_none,tool_classic,,ring_talon,,")
	run()
	R.model.Parent = nil
	Jewelry.update()
	assert(moved == 0, "a partner who left")
end)

-- Shop shells (client/Scenery): every placed piece exists, has triangles and a material Scenery can set.
for _, path in paths do
	if MeshData and string.find(path, "/meshes/Shop%d$") then
		check("placement " .. path, function()
			local have = {}
			for _, name in { path, "shared/meshes/ShopKit" } do
				local data = requireShim(find(name))
				local d = MeshData.decode(data)
				for _, tri in d.tris do
					have[d.tags[tri[1]]] = data.pieces[d.tags[tri[1]]].material
				end
			end
			for i, p in requireShim(find(path)).place do
				local mat = have[p[1]]
				assert(mat, "place " .. i .. " uses unknown piece " .. tostring(p[1]))
				assert(mat == "SmoothPlastic" or mat == "Metal" or mat == "Neon", p[1] .. " has material " .. mat)
				assert(p[5] % 90 == 0 and (p[6] == nil or #p[6] == 7), "place " .. i .. " has a bad yaw or tint")
				local repairs = requireShim(find("shared/Repairs")).BY_ID
				assert((not p.fix or repairs[p.fix]) and (not p.unless or repairs[p.unless]) and (not p.paint or #p.paint == 7), "place " .. i .. " has a bad repair")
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
			for _, s in order.services do
				assert(s.kind ~= "pimples" or #state.pimples >= 3, "too few reachable pimples for seed " .. seed)
			end
			local a = Orders.score(state, order, 10)
			local b = Orders.score(State.restore(head, State.snapshot(state)), order, 10)
			assert(a.total == a.total and a.stars >= 1 and a.stars <= 5, "bad score for seed " .. seed)
			assert(a.total == b.total, "snapshot/restore changed the score for seed " .. seed .. ": " .. a.total .. " vs " .. b.total)
		end
	end)
	check("real head: popping orders keep spots clear of the beard and hairline", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local order = { name = "Bartholomew J.", services = { { kind = "pimples" } } }
		local looks, faces = loaded["shared/Looks"], loaded["shared/Faces"]
		local bearded = 0
		for seed = 1, 80 do
			local beard = faces.traits(looks.get(seed), nil, order.name).beard
			local covered = beard == "full" or beard == "goatee" or beard == "chinstrap"
			if covered then bearded += 1 end
			local state = State.new(head, order, seed)
			assert(#state.pimples >= 3)
			for _, spot in state.pimples do
				local y = head.positions[spot.v].Y
				assert(y < 3.62 and (not covered or y > 2.62), "obscured spot on seed " .. seed)
			end
		end
		assert(bearded > 0)
	end)
	check("real head: the bars under the guards are the haircut's grade", function()
		local realHead = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local GUARDS = loaded["shared/Config"].GUARDS
		for style, steps in Orders.GUARD_STEPS do
			local order = { services = { { kind = "haircut", style = style, label = style } }, price = 30, personality = "chill", patience = 100 }
			local state = State.new(realHead, order, 1)
			local patch, named = {}, {}
			for c, v in state.scalp do
				local target = Orders.hairTarget(style, realHead.positions[v], realHead.normals[v])
				if target == 1 then continue end -- left as it came: no part of the job
				local g = Orders.nearestGuard(target)
				patch[g] = patch[g] or {}
				table.insert(patch[g], c)
			end
			for _, step in steps do
				for _, g in step.guards do named[g] = true end
			end
			local function bars()
				local all, good, cells = Orders.guardProgress(state, style), 0, 0
				for _, p in all do
					good += p.good
					cells += p.cells
				end
				local grade = Orders.score(state, order, 0).steps[1].score
				assert(math.abs(100 * good / cells - grade) <= 0.51, style .. ": bars say " .. 100 * good / cells .. ", the grade " .. grade)
				for _, step in Orders.guardSteps(state, style) do
					local every = true
					for _, g in step.guards do every = every and all[g].done end
					assert(step.done or not every, style .. ": every bar of a step is done, the ticket's step is not")
				end
				return all
			end
			for g, p in bars() do
				assert((p.cells > 0) == (named[g] == true), style .. ": guard " .. g .. " is needed exactly when the ticket names it")
				assert(not p.done and not p.spoilt and p.short == 0 and p.good < 0.5 * p.cells + 1e-6, style .. ": untouched, guard " .. g)
			end
			for g = #GUARDS, 1, -1 do -- half of a patch, then the rest of it (a partner's strokes land in the same state)
				if not patch[g] then continue end
				local halves = { {}, {} }
				for i, c in patch[g] do table.insert(halves[i % 2 + 1], c) end
				State.apply(state, { t = "cut", cells = halves[1], len = GUARDS[g] })
				local half = bars()[g]
				assert(not half.done and half.good >= #halves[1] and half.good < half.cells, style .. ": half of guard " .. g)
				State.apply(state, { t = "cut", cells = halves[2], len = GUARDS[g] })
				for other, p in bars() do
					assert(p.cells == 0 or p.done == (other >= g), style .. ": guard " .. other .. " after guard " .. g)
				end
				local whole = bars()[g]
				assert(math.abs(whole.good - whole.cells) < 1e-6 and whole.short == 0 and not whole.spoilt, style .. ": guard " .. g .. " full")
			end
			for c in state.scalp do state.hair[c] = 0 end
			local last = steps[#steps].guards
			local longest = last[#last] -- (the ones before it may lie in the blend, where shorter will do)
			for g, p in bars() do -- shaved: nothing left to cut, and it shows on every guard but the shortest
				assert(p.long == 0 and (p.spoilt or p.cells == 0 or g < longest) and not (p.spoilt and (p.cells == 0 or g == 1)), style .. ": shaved, guard " .. g)
				assert(math.abs(p.good + p.short - p.cells) < 1e-6, style .. ": good and lost make up the whole bar of guard " .. g)
			end
		end
	end)
	check("real head: a mohawk is done with a third of each patch too long, other cuts with a fifth", function()
		local realHead = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		for style, steps in Orders.GUARD_STEPS do
			local order = { services = { { kind = "haircut", style = style, label = style } }, price = 30, personality = "chill", patience = 100 }
			local state = State.new(realHead, order, 1)
			local function leave(share: number) -- of every patch, uncut; the rest is right
				local patch = {}
				for c, v in state.scalp do
					local target = Orders.hairTarget(style, realHead.positions[v], realHead.normals[v])
					local g = Orders.nearestGuard(target)
					state.hair[c] = math.min(state.hair0[c], target)
					if target < 1 and state.hair0[c] > 0 then
						patch[g] = patch[g] or {}
						table.insert(patch[g], c)
					end
				end
				for _, cells in patch do
					for i = 1, math.floor(share * #cells) do state.hair[cells[i]] = state.hair0[cells[i]] end
				end
				local result, done = Orders.score(state, order, 0), true
				for _, step in Orders.guardSteps(state, style) do done = done and step.done end
				return done, result.steps[1].score
			end
			local most = if style == "mohawk" then 0.35 else 0.2
			local done, score = leave(most)
			assert(done and score >= Orders.DONE, `{style}: {most} left is done, and graded so: {score}`)
			done, score = leave(most + 0.08)
			assert(not done and score < Orders.DONE, `{style}: more is not: {score}`)
			assert(select(2, leave(0)) == 100, style .. ": perfect")
		end
	end)
	check("real head: every clip in its own zone, with sloppy borders, fills every bar", function()
		local realHead, GUARDS = MeshData.decode(requireShim(find("shared/meshes/HeadData"))), loaded["shared/Config"].GUARDS
		local P, N = realHead.positions, realHead.normals
		local function finish(style: string, slip: number, level: (number) -> number, what: string)
			local order = { services = { { kind = "haircut", style = style, label = style } }, price = 30, personality = "chill", patience = 100 }
			local state, rng, moved = State.new(realHead, order, 1), RandomShim.new(7), 0
			local function own(v: number): number
				return Orders.nearestGuard(Orders.hairTarget(style, P[v], N[v]))
			end
			for c, v in state.scalp do
				local near = {} -- the border runs up to `slip` studs off: this hair gets the level of any other that close
				for _, u in state.scalp do
					if (P[u] - P[v]).Magnitude <= slip then table.insert(near, u) end
				end
				local g = level(own(near[rng:NextInteger(1, #near)]))
				moved += if g ~= own(v) then 1 else 0
				if g < 5 then State.apply(state, { t = "cut", cells = { c }, len = GUARDS[g] }) end -- (5: what a taper leaves alone)
			end
			local worst = 1
			for g, p in Orders.guardProgress(state, style) do
				if p.cells > 0 and g < 5 then
					worst = math.min(worst, p.good / p.cells)
					assert(p.done and not p.spoilt and p.good >= 0.85 * p.cells, `{style}, {what}: bar {g} is at {100 * p.good / p.cells}%`)
				end
			end
			local grade = Orders.score(state, order, 0).steps[1].score
			assert(grade >= 95, `{style}, {what}: graded {grade}`)
			print(string.format("       %s, %s: %d hairs over the border, emptiest bar %d%%, grade %d", style, what, moved, 100 * worst, grade))
		end
		local function same(g) return g end
		for style in Orders.GUARD_STEPS do
			finish(style, 0.12, same, "borders a cell off")
		end
		finish("mohawk", 0.2, same, "borders half the blend off")
		finish("mohawk", 0.12, function(g) return if g == 2 then 1 elseif g == 3 then 4 else g end, "only levels 1 and 4")
		-- and it is still a haircut: the wrong level on the strip or the sides is seen
		for _, wrong in { 1, 3, 4 } do
			local order = { services = { { kind = "haircut", style = "mohawk", label = "" } }, price = 30, personality = "chill", patience = 100 }
			local state = State.new(realHead, order, 1)
			for c in state.scalp do state.hair[c] = math.min(state.hair0[c], GUARDS[wrong]) end
			local all = Orders.guardProgress(state, "mohawk")
			assert(not all[1].done or all[4].spoilt, "level " .. wrong .. " all over is no mohawk")
		end
	end)
	check("real head: every guard on the ticket has hair to cut", function()
		local realHead = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		for style, steps in Orders.GUARD_STEPS do
			local order = { services = { { kind = "haircut", style = style, label = style } }, price = 30, personality = "chill", patience = 100 }
			local state = State.new(realHead, order, 1)
			local now = Orders.guardSteps(state, style)
			assert(#now == #steps, style .. ": every step is there")
			for i, step in now do
				assert(not step.done and step.score < 50, style .. ": nothing to do in step " .. i .. ", score " .. step.score)
			end
			-- the ticket asks for each of its guards in turn before it says to ring
			local asked, wanted = {}, {}
			for i, step in steps do
				table.move(step.guards, 1, #step.guards, #wanted + 1, wanted)
				while not Orders.guardSteps(state, style)[i].done do
					assert(Orders.nextStep(state, order, Orders.score(state, order, 0).steps) == 1, style .. ": rings before step " .. i)
					local use = Orders.guardSteps(state, style)[i].guard
					assert(use ~= asked[#asked], style .. ": guard " .. use .. " does not finish step " .. i)
					table.insert(asked, use)
					for c, v in state.scalp do
						if Orders.nearestGuard(Orders.hairTarget(style, realHead.positions[v], realHead.normals[v])) == use then
							state.hair[c] = math.min(state.hair[c], loaded["shared/Config"].GUARDS[use])
						end
					end
				end
			end
			assert(Orders.nextStep(state, order, Orders.score(state, order, 0).steps) == 2, style .. ": then the sweeping")
			print("       " .. style .. ": guards " .. table.concat(asked, ", ") .. " of " .. table.concat(wanted, ", "))
		end
	end)
end

-- The slit brows on a morphed head: whole they cover the forehead, cut to the skin they are gone, whatever the face's brow is like.
local function checkBrows(Brows, d, who)
	local BrowCut = loaded["shared/BrowCut"]
	local COLS, ROWS = BrowCut.COLS, BrowCut.ROWS
	local forehead = {}
	for _, t in d.tris do
		local a, tag = d.positions[t[1]], d.tags[t[1]]
		if a.Z < 0 and a.Y > 3 and (tag == "face" or tag == "scalp" or tag == "nose") then
			table.insert(forehead, { a, d.positions[t[2]], d.positions[t[3]] })
		end
	end
	local function buried(p): boolean? -- behind the skin, seen from the front
		for _, t in forehead do
			local a, b, c = t[1], t[2], t[3]
			local det = (b.X - a.X) * (c.Y - a.Y) - (c.X - a.X) * (b.Y - a.Y)
			if det ~= 0 then
				local v = ((p.X - a.X) * (c.Y - a.Y) - (c.X - a.X) * (p.Y - a.Y)) / det
				local w = ((b.X - a.X) * (p.Y - a.Y) - (p.X - a.X) * (b.Y - a.Y)) / det
				if v >= 0 and w >= 0 and v + w <= 1 then
					return p.Z > a.Z + (b.Z - a.Z) * v + (c.Z - a.Z) * w
				end
			end
		end
		return nil
	end
	local shapes, b = Brows.measure(d), d.looks.brows
	local still = setmetatable({}, { __mul = function(_, p) return p end }) -- a head that does not move
	local rests = { Brows.rest(shapes[1]), Brows.rest(shapes[2]) }
	local cutter = setmetatable({ view = { _invOf = function() return still end }, sides = { { rest = rests[1] }, { rest = rests[2] } } }, Brows)
	for side = 1, 2 do
		local shape = shapes[side]
		-- one pull across the middle of the brow, bottom to top, in one frame
		local score = {}
		for tool, radius in BrowCut.BLADE do
			local brow, rest = BrowCut.full(), rests[side]
			for _, c in cutter:cellsAt(rest[BrowCut.cell(1, 16, 1)].p, rest[BrowCut.cell(1, 16, ROWS)].p, radius) do
				assert(BrowCut.at(c) == side or b.uni, who .. ": the other brow is out of reach")
				brow[c] = 0
			end
			for row = 1, ROWS do
				assert(brow[BrowCut.cell(side, 16, row)] == 0, `{who}: {tool} leave row {row} standing`)
			end
			score[tool] = BrowCut.score(brow, { { side = side, at = 0.5, slant = 0 } })
			if tool == "proscissors" then
				assert(BrowCut.harm(brow) >= 6, who .. ": shaving a brow nobody ordered costs")
			end
		end
		assert(score.trimmer > 0.85 and score.proscissors > 0.1 and score.proscissors <= score.trimmer, `{who}: the trimmer is the precise one: {score.trimmer} / {score.proscissors}`)
		local s = if side == 1 then 1 else -1
		assert(#shape.stations > 4 and (shape.outer.X - shape.inner.X) * s > 0.25 * b.len, who .. ": brow length")
		for _, value in { 0, 1, 2 } do
			local brow = setmetatable({ shapes = shapes, brow = table.create(BrowCut.SIDE * 2, value), color = C3.new(0.2, 0.1, 0) }, Brows)
			local pos, nrm = brow:_shape(side)
			for col = 1, COLS do
				for row = 0, ROWS + 1 do
					local v = col * (ROWS + 2) + row + 1
					assert(nrm[v].Magnitude > 0.99 and nrm[v].Magnitude < 1.01, who .. ": brow normal") -- NaN fails
					local under = buried(pos[v])
					local want = value == 0 or row == 0 or row == ROWS + 1
					assert(under == nil or under == want, `{who}: brow cell {col},{row} holding {value} is {if want then "over" else "under"} the skin`)
				end
			end
		end
	end
end

-- The pore field on a morphed head: every pore lies on the skin, moves with it and has texels of its own.
local function checkPores(Pores, d, spots, who)
	local g, P = Pores.graft(d, spots), d.positions
	local A = Pores.AREA
	assert(#spots >= 200 and #spots <= loaded["shared/CustomerState"].MAX_PORES, who .. ": " .. #spots .. " pores")
	assert(#g.riders == 5 * #spots and #g.poreTris == 3 * #spots, who .. ": a pore without skin to lie on")
	assert(#P == #d.tags and #d.uvs == #P and g.tris == d.tris, "the head itself is untouched")
	local near = {} -- [vertex] = skin triangles at it
	for _, t in d.tris do
		local x0, x1, y0, y1 = 512, 0, 512, 0
		for _, v in t do
			near[v] = near[v] or {}
			table.insert(near[v], t)
			local uv = d.uvs[v]
			x0, x1, y0, y1 = math.min(x0, uv.X * 512), math.max(x1, uv.X * 512), math.min(y0, uv.Y * 512), math.max(y1, uv.Y * 512)
		end
		assert(x1 < A[1] or x0 > A[3] + 1 or y1 < A[2] or y0 > A[4] + 1, who .. ": " .. d.tags[t[1]] .. " uses the pores' texels")
	end
	for _, px in d.solid or {} do
		assert(px.X + 3 < A[1] or px.X - 3 > A[3] or px.Y + 3 < A[2] or px.Y - 3 > A[4], who .. ": an eye colour in the pores' texels")
	end
	for _, r in g.riders do
		local at, p = r[1], g.positions[r[1]]
		local glued = P[r[2]] * r[5] + P[r[3]] * r[6] + P[r[4]] * r[7] + r[8]
		assert(math.abs(r[5] + r[6] + r[7] - 1) < 1e-6 and (glued - p).Magnitude < 1e-4, who .. ": rider off its triangle") -- NaN fails
		assert(math.min(r[5], r[6], r[7]) >= 0, who .. ": pore hangs over the edge of its triangle")
		local uv, s, sum = g.uvs[at], g.skin[at], 0
		assert(uv.X * 512 > A[1] and uv.X * 512 < A[3] + 1 and uv.Y * 512 > A[2] and uv.Y * 512 < A[4] + 1, who .. ": sprite outside its corner")
		for _, w in s.weights do
			sum += w
		end
		assert(#s.ids <= 4 and math.abs(sum - 1) < 1e-6, who .. ": pore weights")
		for k = 2, 4 do -- not under the skin next to it either
			for _, t in near[r[k]] do
				local a = P[t[1]]
				local e1, e2, q = P[t[2]] - a, P[t[3]] - a, p - a
				local n = e1:Cross(e2)
				if n.Magnitude > 1e-9 then
					local v, w = q:Cross(e2):Dot(n) / n:Dot(n), e1:Cross(q):Dot(n) / n:Dot(n)
					if v >= 0 and w >= 0 and v + w <= 1 then
						local over = q:Dot(n.Unit)
						local same = n.Unit:Dot(g.normals[at]) > 0.5 -- the other side of a crease does not count
						assert(not same or over > -0.002 or over < -0.05, who .. ": pore under the skin")
					end
				end
			end
		end
	end
	local hidden = 0 -- behind the tip of an upturned nose
	for _, s in g.poreAt do
		hidden += if s.n.Z < 0.35 then 0 else 1
	end
	assert(hidden <= 0.05 * #spots, `{who}: {hidden} pores face away from the stylist`) -- 90% of the field counts as all of it
end

-- Dragging the nozzle to the nearest pore still plugged at a stroking pace, through the real Pores and PoreStream: what the skin
-- image shows, layer after layer, and where every plug ends up. `parts` = every Part they made, `heard` = sounds played.
local function checkVacuum(Pores, PoreStream, State, head, d, order, parts, heard, Quality)
	local V, state = State.VAC, State.new(head, order, 1)
	local L = 256
	local skin = { base = buffer.create(512 * 512 * 4), foam = false, marks = 0, writes = 0 }
	function skin:covered() return self.foam end
	buffer.fill(skin.base, 0, 200)
	skin.img = { WritePixelsBuffer = function() skin.writes += 1 end }
	function skin:nearestCell() return 1 end
	function skin:mark() self.marks += 1 end
	local view = { state = state, skin = skin, decoded = d, dom = {}, pts = {}, t = 0, chair = 1, iHead = 1, model = {} }
	function view:_pt(p) return p end
	function view._world() return CF.identity end
	local pores = Pores.new(view, Pores.graft(d, state.poreAt))
	local function core(i) -- red, green in the middle of pore i's sprite
		local o = (((i - 1) // 12 * 5 + 2) * pores.w + (i - 1) % 12 * 5 + 2) * 4
		return buffer.readu8(pores.buf, o), buffer.readu8(pores.buf, o + 1)
	end
	assert(core(1) ~= 200, "a plugged pore shows")
	pores:flush()
	pores:flush()
	assert(skin.writes == 1, "written once")
	skin.foam = true
	local patch = buffer.create(512 * 512 * 4)
	buffer.fill(patch, 0, 180)
	pores:shade(0, 0, 511, 511, patch)
	assert(core(1) == 180, "not through the foam")
	skin.foam = false
	pores:shade(0, 0, 511, 511, patch)
	assert(core(1) ~= 180, "back after the rinse")

	-- a wand that points straight at the face, with its nozzle on the tip
	local wand = { Parent = {} }
	local nozzle = V3.new(0, 0, -0.82)
	local rig = PoreStream.dress(wand, nozzle)
	local tip = pores.spots[1].pos
	wand.GetPivot = function() return CF.Angles(0, math.pi, 0) + (tip - CF.Angles(0, math.pi, 0) * nozzle) end
	assert(pores:closeUp(tip), "the camera comes in")
	for _, left in { false, true } do -- the chamber (0.35 to 0.8 behind the nozzle) lies beside the pores, whichever hand and cheek
		for x = -0.6, 0.6, 0.1 do
			local back = -PoreStream.lean(CF.identity, left, V3.new(x, 0, 0), V3.new(x, 0, 1).Unit)
			assert(math.sqrt(back.X ^ 2 + back.Y ^ 2) > 0.6 and back.Y < 0 and back.Z > 0.1, "the wand covers its own work")
		end
	end
	local total, most, all, waves, landed, gap = #state.pores * V.layers, nil, nil, 0, 0, 0
	assert(State.poresLeft(state) == total and total >= 800, "a big number to run down")
	local fill = rig.fill
	function rig:fill(share, layer)
		landed += 1
		fill(self, share, layer)
	end
	while not all do
		view.t += 1 / 60
		local top = pores.top
		local count, touching = pores:suck(tip, 1 / 60)
		assert(count == 0 or touching)
		local op = { t = "vac", amt = count, left = top - 1 }
		local cells = State.pulled(state, op)
		assert(#cells == count, "as many as the nozzle asks for")
		for _, i in cells do
			assert(state.pores[i] == top, "only the layer being cleared")
		end
		if #cells > 0 then
			assert(#cells <= V.rate[V.layers + 1 - top] * 0.3, "no faster than the pressure builds")
			assert(State.apply(state, op), "every plug offered can be pulled")
			pores:pull(cells)
			assert(core(cells[1]) ~= 180, "an open hole")
		end
		waves += if pores.top < top then 1 else 0
		pores:update(1 / 60)
		assert(#pores.stream.plugs <= Quality.get("plugs"), "too many plugs in the air")
		for _, pl in pores.stream.plugs do
			local p = pl.part
			if p.CFrame then
				local far = (p.CFrame.Position - pl.spot.pos).Magnitude
				assert(far < 2.5 and p.Size.X > 0 and p.Size.X < 0.5 and p.Size.Y > 0 and p.Size.Y < 0.1, "a plug lost its shape") -- NaN fails
			end
		end
		local goal, gd = nil, math.huge
		for i, s in pores.spots do
			if state.pores[i] == pores.top and (s.pos - tip).Magnitude < gd then
				goal, gd = s.pos, (s.pos - tip).Magnitude
			end
		end
		local left = State.poresLeft(state)
		most = most or (left <= total * 0.1 and view.t or nil)
		all = left == 0 and view.t or nil
		if goal then
			tip += (goal - tip) * math.min(1, 1.2 / 60 / math.max(gd, 1e-6))
		end
		assert(view.t < 60, "the vacuum never gets there")
	end
	assert(waves == V.layers and pores.top == 0 and pores.doneAt, "every layer cleared once")
	assert(most > 4 and all < 10, string.format("a full clean is about 8 s, not %.1f / %.1f", most, all))
	local r, gr = core(1)
	assert(r > 145 and math.abs(r - gr) < 25, "a clean dimple where a plug came out, not a wound")
	assert(pores:closeUp(tip), "the camera stays for the payoff")
	for _ = 1, 400 do
		view.t += 1 / 60
		pores:update(1 / 60)
	end
	r, gr = core(1)
	assert(math.abs(r - gr) < 25 and r > 150 and next(pores.heal) == nil and next(pores.rise) == nil, "then calm, the holes all but shut")
	assert(not pores:closeUp(tip), "and goes back")
	assert(#pores.stream.plugs == 0 and rig.shown == Quality.get("beads") and landed > total * 0.15, "everything in the chamber, and it is full")
	for name, n in heard do
		assert(find("shared/Config") and loaded["shared/Config"].SFX[name] ~= nil, "no sound called " .. name)
		assert(n / all < 25, name .. " plays " .. n .. " times")
	end
	print(string.format("       %d plugs in %d pores: 90%% after %.1f s of dragging, all after %.1f s; %d parts, %d plugs seen to land", total, #state.pores, most, all, #parts, landed))
	-- a fresh customer empties the chamber; a wand put away is forgotten
	fill(rig, 0.01, 1)
	assert(rig.shown == 1, "emptied")
	wand.Parent = nil
	local late = State.restore(head, State.snapshot(State.new(head, order, 1)))
	State.apply(late, { t = "vac", amt = 2, left = 2 })
	view.state = late
	local joined = Pores.new(view, Pores.graft(d, late.poreAt))
	assert(joined.top == 4 and joined.rest == #late.pores - 2, "whoever joins late picks up the same layer")
	local third = State.pulled(late, { amt = 1, left = 3 })
	State.apply(late, { t = "vac", amt = 1, left = 3 })
	joined:pull(third)
	for _ = 1, 60 do
		view.t += 1 / 60
		joined:update(1 / 60)
	end
	assert(#joined.stream.plugs == 0, "a plug with no nozzle over it still goes away")
	State.rewind(late, State.snapshot(State.new(head, order, 1)))
	joined:reset()
	local count = 0
	for i, plugs in late.pores do
		count += if plugs == joined.top then 1 else 0
		assert(joined.had[i] == plugs, "the Time Stone puts every plug back")
	end
	assert(joined.top == State.poreTop(late) and joined.rest == count and next(joined.rise) == nil, "and the count of what is left")
	return all
end

-- The same field with a hand tool of the ladder: whole pores, also those a partner's vacuum has already been at. Returns the seconds.
local function checkPluck(Pores, State, head, d, order, id)
	local state, T = State.new(head, order, 1), State.SKIN[id]
	local view = { state = state, decoded = d, dom = {}, pts = {}, t = 0, chair = 1, iHead = 1, model = {} }
	function view:_pt(p) return p end
	function view._world() return CF.identity end
	local pores = Pores.new(view, Pores.graft(d, state.poreAt))
	local two = State.pulled(state, { amt = 2, left = 2 })
	State.apply(state, { t = "vac", amt = 2, left = 2 })
	pores:pull(two)
	local tip = pores.spots[1].pos
	while State.poresLeft(state) > 0 do
		view.t += 1 / 60
		local op = { t = "vac", amt = pores:pluck(tip, 1 / 60, T), left = 0 }
		local cells = State.pulled(state, op)
		if op.amt > 0 then
			assert(#cells == op.amt and State.apply(state, op), "every pore offered can be emptied")
			pores:pull(cells)
		end
		pores:update(1 / 60)
		local goal, gd = tip, math.huge
		for i, s in pores.spots do
			if state.pores[i] > 0 and (s.pos - tip).Magnitude < gd then
				goal, gd = s.pos, (s.pos - tip).Magnitude
			end
		end
		tip += (goal - tip) * math.min(1, 1.2 / 60 / math.max(gd, 1e-6))
		assert(view.t < 60, id .. " never gets there")
	end
	assert(pores.top == 0 and pores.doneAt, "done")
	print(string.format("       %s: all %d pores after %.1f s of dragging", id, #state.pores, view.t))
	return view.t
end

-- A nose strip on a morphed head: within its triangles on every phone, on the skin and not in it, and in one piece at every stage.
local function checkStrip(NoseStrip, State, head, d, order, seed, who)
	local state = State.new(head, order, seed)
	assert(State.apply(state, { t = "strip" }) and #state.strip.pores > 80, who .. ": a forest needs pores")
	local most = {}
	for tier, fine in NoseStrip.FINE do
		local s, cols = NoseStrip.shape(state, d, fine)
		most[tier] = #s.tris
		assert(#s.tris <= NoseStrip.MAX_TRIS and #s.bones == 2 * #cols, `{who}: {#s.tris} triangles on {tier}`)
		for v, p in s.positions do
			assert(p.Magnitude < 10 and math.abs(s.normals[v].Magnitude - 1) < 1e-3, who .. ": bad strip vertex") -- NaN fails both
			assert(s.bones[s.skin[v].ids[1]], who .. ": a vertex without a bone")
		end
		for side = -1, 1, 2 do
			for p = 0, 1, 0.125 do
				local at = NoseStrip.pose(cols, side, p)
				for i, c in cols do
					local from = at[i].Position
					assert((from - c.pos).Magnitude < 3, who .. ": the strip flew off") -- NaN fails
					local before = at[i - 1]
					assert(not before or (from - before.Position).Magnitude < 2.2 * (c.pos - cols[i - 1].pos).Magnitude + 0.02, `{who}: torn at {p}`)
					local u = (i - 1) / (#cols - 1)
					assert((if side > 0 then 1 - u else u) < p or from == c.pos, who .. ": let go too early")
				end
			end
		end
	end
	assert(most.low < most.mid and most.mid < most.high, "less on a weaker phone")
	return most
end

-- Taken hold of anywhere on its rim, as seen from the player's camera, and dragged any way: the mask comes off from there, the fingers are
-- there, and a drag from the middle goes the way it is dragged.
local function checkGrab(MaskSheet, sh, who)
	local Orbit = loaded["shared/Orbit"]
	local eye = (Orbit.eye(CF.identity, 0, 0, 0) * CF.new(0, 0, Orbit.back(Orbit.START, 0, 0))).Position
	local function onGlass(p) -- as Tools.tugMask has the cursor: on a plane in front of the nose
		return eye + (p - eye) * ((-1.2 - eye.Z) / (p.Z - eye.Z))
	end
	local function skinAt(g) -- the bone nearest to an angle
		local best, off = nil, math.huge
		for k in sh.used do
			local d = (MaskSheet.angles(sh.rest[k]) - g).Magnitude
			if d < off then
				best, off = sh.rest[k], d
			end
		end
		return best
	end
	local mid = sh.lo + sh.size / 2
	local function peel(p, drag, then_)
		local part = {}
		local sheet = setmetatable({ sh = sh, p = 0, shown = false, built = { part = part },
			view = { iHead = 1, _invOf = function() return CF.identity end, skin = { drawn = { mask = 1 }, lift = function() end } } }, MaskSheet)
		sheet:pull(0, onGlass(p), p)
		sheet:pull(0.04, onGlass(p) + V3.new(drag.X, drag.Y, 0) * 0.1, p)
		assert(sheet.shown, who .. ": it does not follow the hand")
		if then_ then -- let go of when hardly begun, and taken hold of somewhere else
			sheet.p = 0.1
			sheet:pull(nil)
			sheet:pull(0.1, onGlass(then_), then_)
			assert(sheet.p == 0.1, who .. ": a touch without a drag starts it over")
			sheet:pull(0.1, onGlass(then_) + V3.new(drag.X, drag.Y, 0) * -0.1, then_)
		end
		local at, hold = MaskSheet.pose(sh, 0.12, { fold = 2.2, lean = 0, pull = 0 })
		local sum, n = V2.new(0, 0), 0
		for k in sh.used do
			if at[k] then
				sum, n = sum + sh.g[k], n + 1
			end
		end
		return (sum / math.max(n, 1) - mid) / sh.size * 2, sheet.grip, hold
	end
	for name, way in { left = V2.new(1, 0), right = V2.new(-1, 0), top = V2.new(0, 1), bottom = V2.new(0, -1), ["top left"] = V2.new(0.7, 0.7), ["bottom right"] = V2.new(-0.7, -0.7) } do
		local rim, far = nil, -math.huge -- the outermost spot that way which the camera sees
		for _, g in sh.spots do
			local d = (g - mid):Dot(way) - 0.4 * math.abs((g - mid):Dot(V2.new(-way.Y, way.X)))
			if math.abs(g.X) < 1 and d > far then
				rim, far = g, d
			end
		end
		local p = skinAt(rim)
		for to, drag in { inward = -way, outward = way, along = V2.new(-way.Y, way.X), back = V2.new(way.Y, -way.X) } do
			local from, grip = peel(p, drag)
			assert(from:Dot(way) > 0.35 and from:Dot(way) > 1.2 * math.abs(from:Dot(V2.new(-way.Y, way.X))), `{who}: held at the {name}, dragged {to}, it comes off from {from.X}, {from.Y}`)
			local jump = (onGlass(grip) - onGlass(p)).Magnitude
			assert(jump < 0.75, `{who}: held at the {name}, dragged {to}, the fingers jump {jump} studs`)
		end
	end
	local left, right = skinAt(mid - V2.new(1, 0)), skinAt(mid + V2.new(1, 0))
	assert(peel(left, V2.new(1, 0)).X < -0.35 and peel(left, V2.new(1, 0), right).X > 0.35, who .. ": taken hold of on the other side, it goes on from the first")
	for turn = 0, 7 do
		local a = turn * math.pi / 4
		local drag = V2.new(math.cos(a), math.sin(a))
		local from = peel(skinAt(mid), drag)
		assert(from:Dot(drag) < -0.35, `{who}: dragged towards {drag.X}, {drag.Y} from the middle, it comes off from {from.X}, {from.Y}`)
	end
end

-- The clay mask as a sheet on a morphed head: within its triangles on every phone, clear of the skin, and in one piece from whichever
-- side it is pulled. The rays are answered here by the head's own triangles, sorted by direction.
local function checkMask(MaskSheet, State, head, d, order, seed, who)
	local state = State.new(head, order, seed)
	local P, T, on, bins = d.positions, d.tags, {}, {}
	local lo, hi = V2.new(9, 9), V2.new(-9, -9)
	for _, v in state.face do
		local g = MaskSheet.angles(P[v])
		on[v], lo, hi = true, lo:Min(g), hi:Max(g)
	end
	local seen = { face = true, nose = true, lip = true, lid = true, eye = true, eyewhite = true, pupil = true, scalp = true, ear = true }
	local BIN, middle = 0.1, V3.new(0, 2.85, 0)
	for _, t in d.tris do
		if seen[T[t[1]]] and P[t[1]].Z < 0.3 then
			local a, b, c = MaskSheet.angles(P[t[1]]), MaskSheet.angles(P[t[2]]), MaskSheet.angles(P[t[3]])
			local from, to = a:Min(b):Min(c), a:Max(b):Max(c)
			for x = math.floor(from.X / BIN), math.floor(to.X / BIN) do
				for y = math.floor(from.Y / BIN), math.floor(to.Y / BIN) do
					local key = x * 1000 + y
					bins[key] = bins[key] or {}
					table.insert(bins[key], t)
				end
			end
		end
	end
	local function cast(dir)
		local g = MaskSheet.angles(middle + dir)
		local best, at, near, cover = 0, nil, nil, 0
		for _, t in bins[math.floor(g.X / BIN) * 1000 + math.floor(g.Y / BIN)] or {} do
			local a, e, f = P[t[1]] - middle, P[t[2]] - P[t[1]], P[t[3]] - P[t[1]]
			local h = dir:Cross(f)
			local det = e:Dot(h)
			if math.abs(det) > 1e-9 then
				local u = -a:Dot(h) / det
				local q = (-a):Cross(e)
				local w, r = dir:Dot(q) / det, f:Dot(q) / det
				if u >= 0 and w >= 0 and u + w <= 1 and r > best then
					best, at, near = r, middle + dir * r, t[1]
					cover = (if on[t[1]] then 1 - u - w else 0) + (if on[t[2]] then u else 0) + (if on[t[3]] then w else 0)
				end
			end
		end
		return at, near, cover, V2.new(0.5, 0.5)
	end
	local plugs, most = {}, {}
	for _, v in state.poreAt do
		table.insert(plugs, { p = P[v] })
	end
	lo, hi = (lo - V2.new(0.14, 0.14)):Max(V2.new(-1.75, -1.05)), (hi + V2.new(0.14, 0.14)):Min(V2.new(1.75, 1.15)) -- as MaskSheet.new
	for tier, fine in MaskSheet.FINE do
		local s, sh = MaskSheet.shape(cast, lo, hi, fine, plugs)
		assert(s, who .. ": no sheet for a whole mask")
		most[tier] = #s.tris
		assert(#s.tris <= MaskSheet.MAX_TRIS and #s.bones == #sh.rest and #sh.rest < 200, `{who}: {#s.tris} triangles, {#s.bones} bones on {tier}`)
		for v, p in s.positions do
			assert(p.Magnitude < 10 and math.abs(s.normals[v].Magnitude - 1) < 1e-3, who .. ": bad mask vertex") -- NaN fails both
			local sum = 0
			for i, id in s.skin[v].ids do
				sum += s.skin[v].weights[i]
				assert(s.bones[id] and sh.used[id], who .. ": a vertex without a bone")
			end
			assert(math.abs(sum - 1) < 0.01, who .. ": weights")
		end
		checkGrab(MaskSheet, sh, who)
		for turn = 0, 7 do
			local a = turn * math.pi / 4
			local u = V2.new(math.cos(a), math.sin(a))
			MaskSheet.aim(sh, u, sh.lo + sh.size / 2 - u * 0.5)
			for p = 0, 1, 0.125 do
				local at, hold = MaskSheet.pose(sh, p, { fold = 2.3, lean = 0.3, pull = 1 })
				assert((hold - middle).Magnitude < 4, who .. ": the fingers left the face") -- NaN fails
				local free = 0
				for k in sh.used do
					local now = if at[k] then at[k].Position else sh.rest[k]
					free += if at[k] then 1 else 0
					assert((now - middle).Magnitude < 6.5, who .. ": the mask flew off")
					for _, o in { 1, sh.kx } do
						if sh.used[k + o] and not (o == 1 and k % sh.kx == 0) then
							local next = if at[k + o] then at[k + o].Position else sh.rest[k + o]
							assert((now - next).Magnitude < 2.5 * (sh.rest[k] - sh.rest[k + o]).Magnitude + 0.25, `{who}: torn at {p}, pulled towards {turn}`)
						end
					end
				end
				local all = 0
				for _ in sh.used do
					all += 1
				end
				assert(if p == 0 then free == 0 elseif p == 1 then free == all else free > 0 and (p > 0.5 or free < all), `{who}: {free} of {all} loose at {p}`)
			end
		end
	end
	assert(most.low < most.mid and most.mid < most.high, "less on a weaker phone")
	return most
end

-- Faces on the real head, through the real client/Variety.
local Faces = loaded["shared/Faces"]
if MeshData and Faces and SOURCES["shared/meshes/HeadData"] then
	check("real head: 28 faces, every nose", function()
		local function client(source, name)
			local fn = assert(loadstring(source, name))
			setfenv(fn, setmetatable({
				game = { GetService = function() return { WaitForChild = function() return find("shared") end } end },
				script = { Parent = { WaitForChild = function() return "Quality" end } },
				require = function(m) return if m == "Quality" then { yieldSlice = function() end } else requireShim(m) end,
			}, { __index = makeEnv(root) }))
			return fn()
		end
		local Variety, Brows = client(VARIETY_SOURCE, "=client/Variety"), client(BROWS_SOURCE, "=client/Brows")
		local State, made, heard = loaded["shared/CustomerState"], {}, {}
		local tier = { tier = "mid", isFocus = function() return true end, get = function(k) return ({ plugs = 32, beads = 28 })[k] end }
		local function vacuumModule(source, name, others) -- Pores and PoreStream: parts that only remember what they are told
			local fn = assert(loadstring(source, name))
			local bulk = { BulkMoveTo = function(_, list, cfs)
				for i, p in list do
					p.CFrame = cfs[i]
				end
			end }
			setfenv(fn, setmetatable({
				game = { GetService = function(_, s) return if s == "Workspace" then bulk else { WaitForChild = function() return find("shared") end } end },
				script = { Parent = { WaitForChild = function(_, n) return n end } },
				require = function(m) return if type(m) == "string" then others[m] else requireShim(m) end,
				task = { spawn = function(f, ...) f(...) end, delay = function(_, f, ...) f(...) end },
				Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }),
				Instance = { new = function()
					local p = {}
					table.insert(made, p)
					return p
				end },
			}, { __index = makeEnv(root) }))
			return fn()
		end
		local PoreStream = vacuumModule(PORESTREAM_SOURCE, "=client/PoreStream", { MeshBuilder = { build = function() return nil end }, Quality = tier })
		local Pores = vacuumModule(PORES_SOURCE, "=client/Pores", { PoreStream = PoreStream, Quality = tier, Sfx = { play = function(n) heard[n] = (heard[n] or 0) + 1 end } })
		local NoseStrip = vacuumModule(NOSESTRIP_SOURCE, "=client/NoseStrip", { MeshBuilder = {}, Quality = tier, Sfx = {} })
		local MaskSheet = vacuumModule(MASKSHEET_SOURCE, "=client/MaskSheet", { MeshBuilder = {}, Quality = { yieldSlice = function() end }, Sfx = {}, Skin = {} })
		local strips, masks = {}, {}
		local sausage = PoreStream.sausage()
		for i, n in sausage.normals do
			assert(math.abs(n.Magnitude - 1) < 1e-3 and sausage.positions[i].Magnitude < 0.8, "a plug's mesh")
		end
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local P, T = head.positions, head.tags
		local poreOrder = { services = { { kind = "pores" } }, personality = "chill", patience = 100 }
		local spots = State.new(head, poreOrder, 1).poreAt
		local before, twin, at = table.clone(P), {}, {}
		for v, p in P do
			local key = tostring(p) .. T[v]
			twin[v] = at[key]
			at[key] = at[key] or v
		end
		local function normal(list, t)
			return (list[t[2]] - list[t[1]]):Cross(list[t[3]] - list[t[1]])
		end
		local names = { "Gertrude", "Boris", "Priya", "Mabel", "Desmond", "Yuki", "Hank", "Penelope" }
		local noses = table.clone(Faces.NOSES)
		for i = 1, 28 do
			table.clear(Faces.NOSES) -- every nose twice: this one is the only one to pick from
			Faces.NOSES[1] = noses[i % #noses + 1]
			local look = { skin = C3.fromRGB(240, 195, 150), hair = if i % 3 == 0 then C3.fromRGB(150, 150, 155) else C3.fromRGB(90, 55, 30), eyes = C3.fromRGB(60, i, 200), scale = V3.one }
			local name = names[i % 8 + 1] .. " " .. i
			local d = Variety.morph(head, i, look, name)
			Faces.check(d.looks, P, T)
			assert(d.tris == head.tris and d.tags == T and #d.positions == #P, "same topology")
			for v, q in d.positions do
				local n = d.normals[v]
				assert(q.Magnitude < 10 and math.abs(n.Magnitude - 1) < 1e-3, name .. ": bad vertex " .. v) -- NaN fails both
				assert(not twin[v] or (q - d.positions[twin[v]]).Magnitude < 1e-4, name .. ": seam opened at vertex " .. v)
			end
			for _, t in head.tris do
				local a, b = normal(P, t), normal(d.positions, t)
				local c = a:Dot(b) / math.max(a.Magnitude * b.Magnitude, 1e-12)
				if a.Magnitude > 1e-6 and T[t[1]] ~= "lid" and T[t[1]] ~= "torso" then -- lashes and the cape turn on purpose
					assert(c > -0.1, name .. ": folded skin near " .. tostring(P[t[1]]))
				end
			end
			checkBrows(Brows, d, name)
			checkPores(Pores, d, spots, name)
			for t, n in checkStrip(NoseStrip, State, head, d, poreOrder, i, name) do
				strips[t] = math.max(strips[t] or 0, n)
			end
			if i % 4 == 1 then
				for t, n in checkMask(MaskSheet, State, head, d, poreOrder, i, name) do
					masks[t] = math.max(masks[t] or 0, n)
				end
			end
			if i == 1 then
				local vacuum = checkVacuum(Pores, PoreStream, State, head, d, poreOrder, made, heard, tier)
				local cream, tweezers = checkPluck(Pores, State, head, d, poreOrder, "cream"), checkPluck(Pores, State, head, d, poreOrder, "extractor")
				assert(cream < 13 and cream > 1.2 * tweezers and tweezers > 1.1 * vacuum, "every rung clears the field faster, and the first at a bearable pace")
				local again = Variety.morph(head, i, look, name)
				for v, q in again.positions do
					assert(q == d.positions[v], "same person, same head")
				end
			end
			local tip = d.points.noseTip
			local near = math.huge
			for v, q in d.positions do
				if T[v] == "nose" then
					near = math.min(near, (q - tip).Magnitude)
				end
			end
			assert(near < 0.12, name .. ": a boop on the nose tip misses the nose")
		end
		print(string.format("       a nose strip has %d triangles at the most (mid %d, low %d)", strips.high, strips.mid, strips.low))
		print(string.format("       a clay mask has %d triangles at the most (mid %d, low %d)", masks.high, masks.mid, masks.low))
		for i, no in noses do
			Faces.NOSES[i] = no
		end
		-- Eyeball and lids turn about one point: a lid nearer to it than the eyeball reaches is cut by the eye in some look or blink.
		local C, lids = V3.new(0.36, 3.06, -0.83), {}
		for _, t in head.tris do
			local out = P[t[1]].X > 0 and T[t[1]] == "lid"
			for _, v in t do
				out = out and (P[v] - C).Magnitude > 0.26 -- not the lower lid's lining: no one sees it
			end
			if out then
				table.insert(lids, t)
			end
		end
		assert(#lids > 200, "the lids are found")
		for i = 1, 8 do
			local size = V3.new(if i % 2 == 0 then 0.9 else 1.12, if i % 4 < 2 then 0.94 else 1.08, if i % 8 < 4 then 0.92 else 1.08) -- Orders' extremes
			local d = Variety.morph(head, i, { skin = C3.fromRGB(240, 195, 150), hair = C3.fromRGB(90, 55, 30), eyes = C3.fromRGB(60, i, 200), scale = size }, "Somebody " .. i)
			local at, reach, near = nil, 0, math.huge
			for _, b in d.bones do
				at = if b.name == "EyeR" then b.position else at
			end
			for v, q in d.positions do
				if P[v].X > 0 and (T[v] == "eye" or T[v] == "eyewhite" or T[v] == "pupil") then
					reach = math.max(reach, (q - at).Magnitude)
				end
			end
			for _, t in lids do
				local a, b, c = d.positions[t[1]] - at, d.positions[t[2]] - at, d.positions[t[3]] - at
				near = math.min(near, (a + b).Magnitude / 2, (b + c).Magnitude / 2, (c + a).Magnitude / 2, (a + b + c).Magnitude / 3) -- flat faces sag in the middle
			end
			assert(reach > 0.15 and near > reach, string.format("Somebody %d: the eyeball (%.4f) comes out through a lid (%.4f)", i, reach, near))
		end
		for v, p in P do
			assert(p == before[v], "the shared head was changed")
		end
	end)
end

-- What the tutorial's glow covers on Tilly's real head: client/Hair against a mesh that only remembers its points.
if MeshData and Faces and SOURCES["shared/meshes/HeadData"] then
	local State, edits, clock = loaded["shared/CustomerState"], 0, 0
	local function newMesh()
		return {
			at = {}, colors = {},
			BatchAdd = function(em, kind, list)
				local ids = {}
				em.faces = if kind == "Face" then #list else em.faces
				em.tris = if kind == "Face" then list else em.tris
				for i, value in list do
					ids[i] = i
					em.at[i] = if kind == "Vertex" then value else em.at[i]
				end
				return ids
			end,
			BatchSetFaceAttributes = function() end,
			AddVertex = function() return 1 end, AddNormal = function() return 1 end, AddTriangle = function() return 1 end, SetFaceNormals = function() end,
			BatchSetValues = function(em, ids, list)
				edits += 1
				for i, id in ids do
					if typeofShim(list[i]) == "Color3" then
						em.colors[id] = list[i]
					end
				end
			end,
			Destroy = function() end,
		}
	end
	local fakes = {
		ReplicatedStorage = { WaitForChild = function() return find("shared") end },
		GuiService = { ReducedMotionEnabled = false },
		AssetService = {
			CreateEditableMesh = newMesh,
			CreateMeshPartAsync = function(_, em)
				return { mesh = em, Destroy = function() end }
			end,
		},
		Quality = { tier = "high", get = function() return { 112, 20, 3, 12, 5, 3 } end, yieldSlice = function() end },
		MeshBuilder = { compact = function(em) return em end, freeze = function(em) return em end },
	}
	local function client(source, name)
		local fn = assert(loadstring(source, name))
		setfenv(fn, setmetatable({
			game = { GetService = function(_, service) return fakes[service] end },
			script = { Parent = { WaitForChild = function(_, module) return fakes[module] end } },
			require = function(m) return if getmetatable(m) == Node then requireShim(m) else m end,
			Content = { fromObject = function(em) return em end },
			Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, item) return item end }) end }),
			os = { clock = function() return clock end },
		}, { __index = makeEnv(root) }))
		return fn()
	end
	local Variety, Hair = client(VARIETY_SOURCE, "=client/Variety"), client(HAIR_SOURCE, "=client/Hair")
	check("client/Hair: the tutorial glow lies on hair that is too long, and nowhere else", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local order = Orders.generate(RandomShim.new(1), {}, true)
		local state = State.new(head, order, 328) -- (328: Shift's Tilly)
		local tilly = Variety.morph(head, 328, order.look, order.name)
		local real = tilly.looks.hair
		for _, name in { "classic", "long", "curly", "spiky", "horseshoe", "mullet", "rattail", "quiff", "bowl" } do
			tilly.looks.hair = name
			local mesh = assert(Hair.new(tilly, state, order.look, RandomShim.new(1))).mesh
			assert(mesh.faces > 10000 and mesh.faces < 20000, name .. " at the highest quality: " .. mesh.faces .. " triangles; the engine takes 20000 a mesh")
		end
		tilly.looks.hair = real
		local compact, create, freed = fakes.MeshBuilder.compact, fakes.AssetService.CreateMeshPartAsync, 0
		fakes.MeshBuilder.compact = function(em) em:Destroy() freed += 1 return nil end
		fakes.AssetService.CreateMeshPartAsync = function() error("drew the growing mesh") end
		assert(Hair.new(tilly, state, order.look, RandomShim.new(1)) == nil and freed == 1, "no memory for the copy: no hair, nothing kept")
		fakes.MeshBuilder.compact, fakes.AssetService.CreateMeshPartAsync = compact, create
		for _, job in { { 35, 25, 20 }, { 180, 60, 30, true }, { 255, 100, 190, true }, { 200, 150, 70 }, { 240, 220, 150 } } do
			local c = C3.fromRGB(job[1], job[2], job[3])
			assert((Hair.longTint(c).G > 0.5) == (job[4] == true), "yellow says too long on red and pink hair, red on the rest")
		end
		local hair = assert(Hair.new(tilly, state, order.look, RandomShim.new(1)))
		hair.part.Parent = "model"
		local function glows(v: number): boolean -- is this point's colour one that pulses
			return hair.lit[hair.cid[v]] ~= nil
		end
		local goals = {}
		for cell, v in state.scalp do
			goals[cell] = Orders.hairTarget("trim", head.positions[v], head.normals[v])
		end
		-- lit points by the side of the head they face; fails when anything lights up wrongly
		local function look(when: string)
			local sides, lit = { front = 0, back = 0, left = 0, right = 0 }, 0
			local function judge(on: boolean, cells, out, what: string)
				local long = 0
				for _, cell in cells do
					long += if state.hair[cell] > goals[cell] + 0.12 then 1 else 0
				end
				assert(long > 0 or not on, `{when}: {what} glows although it is right`)
				assert(long < #cells or on, `{when}: {what} is too long and does not glow`)
				if on then
					lit += 1
					sides[if math.abs(out.X) > math.abs(out.Z) then (if out.X > 0 then "right" else "left") else (if out.Z > 0 then "back" else "front")] += 1
				end
			end
			for v = 1, hair.A * hair.rows do
				judge(glows(v), hair.grid.cells[v], hair.out[v], "undercoat")
			end
			for _, st in hair.strands do
				local v = st.at + 1
				if st.run > 0 then
					judge(glows(v), st.cells, st.root, "strand")
				end
			end
			return sides, lit
		end
		local function tick(seconds: number)
			clock += seconds
			hair:update(seconds, CF.identity)
		end
		local function cut(where: (Vector3) -> boolean)
			local cells = {}
			for cell, v in state.scalp do
				if where(head.positions[v]) then
					table.insert(cells, cell)
				end
			end
			State.apply(state, { t = "cut", cells = cells, len = 0.05 }) -- (order.minLen keeps it at the goal)
			hair:refresh(cells)
		end

		assert(next(hair.lit) == nil, "dark until the scissors are in hand")
		hair:setGuide(goals)
		assert(next(hair.lit) ~= nil, "shown")
		-- a hand on the crown (Grip) squashes the hair under it, leaves the rest alone, and it stands up again after
		local before, crown = table.clone(hair.pos), hair.middle + V3.yAxis
		local function checkRay()
			local origin, dir = crown + V3.yAxis * 3, -V3.yAxis
			local best, at, normal, cell = math.huge
			for _, st in hair.strands do
				if st.len > 0.67 then
					for i = 0.5, hair.S, 0.5 do
						local p = st.line[math.floor(i)]:Lerp(st.line[math.ceil(i)], 0.5)
						local t = (p - origin):Dot(dir)
						if t > 0 and t < best and (origin + dir * t - p).Magnitude < st.wide * 0.7 then
							best, at, normal, cell = t, p, st.out[math.min(#st.out, i // 1 + 1)], st.cells[1]
						end
					end
				end
			end
			local p, n, c = hair:hit(origin, dir)
			assert(c == cell and n == normal and (not p and not at or (p - at).Magnitude < 1e-6), "ray follows the current strands")
			return cell
		end
		assert(checkRay(), "the crown is under the ray")
		hair:press(crown)
		checkRay()
		local moved, lower = 0, 0
		for v = 1, hair.A * hair.rows do
			local far = (before[v] - crown).Magnitude
			if (hair.pos[v] - before[v]).Magnitude > 0.01 then
				moved += 1
				lower += (before[v] - hair.pos[v]):Dot(hair.out[v])
				assert(far < 0.8, "hair away from the hand moved")
			end
		end
		assert(moved > 10 and lower / moved > 0.03, `the hair under the hand is not squashed: {moved} points, {lower} studs`)
		hair:press(nil)
		for v, p in before do
			assert((hair.pos[v] - p).Magnitude < 1e-6, "and does not come back up")
		end
		local all = look("untouched")
		for side, count in all do
			assert(count > 20, "nothing glows on the " .. side)
		end
		-- a level picked: only its patches glow ("trim" is one level all over)
		local function litPoints()
			tick(1)
			local n = 0
			for v = 1, hair.A * hair.rows do
				n += if glows(v) then 1 else 0
			end
			return n
		end
		local whole, mine = litPoints(), Orders.nearestGuard(goals[1])
		hair:setPick(mine % 5 + 1, C3.fromRGB(1, 2, 3))
		assert(litPoints() == 0, "another level's patches do not glow")
		for id, c in hair.over do
			assert(hair.mesh.colors[id] == c, "and are left in their own colour")
		end
		hair:setPick(mine, C3.fromRGB(1, 2, 3))
		assert(litPoints() == whole, "this level's do")
		hair:setPick(nil)
		tick(1)
		local one, dim, bright = next(hair.lit), 1, 0
		for _ = 1, 30 do
			tick(0.05)
			dim, bright = math.min(dim, hair.mesh.colors[one].G), math.max(bright, hair.mesh.colors[one].G)
		end
		assert(bright - dim > 0.4, "it pulses, in brightness too")
		hair:press(crown) -- a redraw between two beats keeps the glow
		for id, c in hair.lit do
			assert(hair.mesh.colors[id] == c:Lerp(hair.glowTo, 0.8), "a redraw put the glow out")
		end
		hair:press(nil)

		edits = 0
		cut(function(p) return p.Z < 0 end)
		cut(function(p) return p.X > 0 end)
		assert(edits == 6, "a cut edits the hair only: position, normal, colour")
		tick(0.13)
		assert(edits == 7, "and the glow follows in one edit")
		local sides = look("front and one side cut")
		assert(sides.front < 20 and sides.back > 20 and sides.left > 20 and sides.right < 20, "only the uncut quarter glows")
		cut(function() return true end)
		tick(0.13)
		local _, lit = look("all cut")
		assert(not checkRay(), "no stale hits on cropped strands")
		assert(lit == 0 and Orders.score(state, order, 0).steps[1].score > 97, "done: nothing glows")
		hair:setGuide(nil)
		assert(next(hair.lit) == nil, "off with the scissors put down")
	end)
	check("client/Hair: every hair the ticket still counts glows in its level, on every grid", function()
		local head, usual = MeshData.decode(requireShim(find("shared/meshes/HeadData"))), fakes.Quality.get
		for _, grid in { { 112, 20, 3, 12, 5, 3 }, { 88, 13, 3, 8, 4, 1.5 }, { 56, 10, 2, 6, 3, 1 } } do -- (Quality.hairGrid)
			fakes.Quality.get = function() return grid end
			for style in Orders.GUARD_STEPS do
				local order = Orders.generate(RandomShim.new(1), {}, true)
				order.tutorial, order.minLen = nil, nil
				order.services = { { kind = "haircut", style = style, label = style } }
				local state, goals = State.new(head, order, 328), {}
				local hair = assert(Hair.new(Variety.morph(head, 328, order.look, order.name), state, order.look, RandomShim.new(1)))
				hair.part.Parent = "model"
				for cell, v in state.scalp do
					goals[cell] = Orders.hairTarget(style, head.positions[v], head.normals[v])
					state.hair[cell] = math.min(state.hair0[cell], goals[cell])
				end
				local plan = Orders.hairPlan(head, state.scalp, style)
				hair:setGuide(plan.at, plan.low, plan.high)
				assert(next(hair.over) == nil, style .. ": all right, and something glows")
				for cell = 1, #goals, 7 do -- one hair is left: its level lights it, no other does
					if Orders.lengthOff(state.hair0[cell], goals[cell]) ~= 1 then continue end
					local g = Orders.nearestGuard(goals[cell])
					state.hair[cell] = state.hair0[cell]
					hair:refresh({ cell })
					hair:setPick(g, C3.fromRGB(1, 2, 3))
					local lit = false
					for id in hair.lit do lit = lit or id <= hair.A * hair.rows end -- (the coat: a strand may be folded away)
					assert(lit, `{style}, {grid[1]} columns: cell {cell} waits for level {g} in the dark`)
					hair:setPick(g % 5 + 1, C3.fromRGB(1, 2, 3))
					assert(next(hair.lit) == nil, style .. ": lit for another level")
					state.hair[cell] = math.min(state.hair0[cell], goals[cell])
					hair:refresh({ cell })
				end
			end
		end
		fakes.Quality.get = usual
	end)
	check("client/Puppet: hair nobody cuts gets longer and its roots stay on the scalp, in every style and on every head", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local usual, copy, make, freeze = fakes.Quality.get, fakes.AssetService.CreateEditableMeshAsync, fakes.AssetService.CreateMeshPartAsync, fakes.MeshBuilder.freeze
		fakes.Body, fakes.HudCover = {}, {}
		local Puppet = client(PUPPET_SOURCE, "=client/Puppet")
		fakes.AssetService.CreateEditableMeshAsync = function()
			return { BatchSetValues = function(em, _, list) em.points = table.clone(list) end, Destroy = function() end }
		end
		fakes.MeshBuilder.freeze = function(em) return { points = em.points } end
		fakes.AssetService.CreateMeshPartAsync = function(_, mesh)
			local p = { points = mesh.points, Destroy = function() end }
			p.Clone = function() return table.clone(p) end
			return p
		end
		for i, grid in { { 112, 20, 3, 12, 5, 3 }, { 56, 10, 2, 6, 3, 1 } } do -- the finest and the coarsest
			fakes.Quality.get = function() return grid end
			for j, style in { "classic", "long", "curly", "spiky", "horseshoe", "mullet", "rattail", "quiff", "bowl" } do
				local seed = 40 + i * 131 + j * 17
				local order = Orders.generate(RandomShim.new(seed), {}, true)
				order.look.scale = V3.new(0.9 + j % 3 * 0.11, 1.08 - j % 2 * 0.14, 0.92 + i * 0.08)
				local state, d = State.new(head, order, seed), Variety.morph(head, seed, order.look, order.name)
				d.looks = table.clone(d.looks)
				d.looks.hair = style
				for cell in state.hair do state.hair[cell] = 1 end
				local hair = assert(Hair.new(d, state, order.look, RandomShim.new(seed)))
				local where = `{style}, {grid[1]} columns`
				local own, at = { Name = "Hair" }, CF.new(hair.center)
				local one = setmetatable({ model = {}, parts = { { part = own, at = at } }, mould = { long = Puppet.lengths(hair) } }, Puppet)
				assert(#one.mould.long == 3, where .. ": no longer hair")
				local reach = 0
				for _, k in { 1.2, 1.45, 1.7 } do
					one:grow(k)
					local now = one:hair()
					assert(now.part ~= own and now.part.Size == nil, where .. ": the whole mesh is stretched, scalp and all")
					for v = 1, hair.A * hair.rows do
						assert((now.at * now.part.points[v] - hair.pos[v]).Magnitude < 1e-4, where .. ": the coat left the scalp")
					end
					local sum = 0
					for _, st in hair.strands do
						local root, tip = V3.zero, now.at * now.part.points[st.at + hair.S * hair.M + 1]
						for m = 1, hair.M do
							root += now.at * now.part.points[st.at + m] / hair.M
							assert((now.at * now.part.points[st.at + m] - st.line[0]).Magnitude <= k * (hair.pos[st.at + m] - st.line[0]).Magnitude + 1e-4, where .. ": a root left the scalp")
						end
						assert((root - st.line[0]).Magnitude < 0.15, `{where}: a root is {(root - st.line[0]).Magnitude} studs off at {k}`)
						sum += (tip - st.line[0]).Magnitude
					end
					assert(sum > reach, where .. ": it does not grow")
					reach = sum
				end
				one:grow(1)
				assert(one:hair().part == own and one:hair().at == at, where .. ": the first cut does not come back")
			end
		end
		fakes.Quality.get, fakes.AssetService.CreateEditableMeshAsync, fakes.AssetService.CreateMeshPartAsync, fakes.MeshBuilder.freeze = usual, copy, make, freeze
	end)
	check("client/Skin: the makeup stripes are on every spot the ticket still counts, and on no other", function()
		fakes.Variety = Variety
		local image = buffer.create(512 * 512 * 4)
		fakes.AssetService.CreateEditableImage = function()
			return { Destroy = function() end, WritePixelsBuffer = function(_, at, size, buf)
				for y = 0, size.Y - 1 do
					buffer.copy(image, ((at.Y + y) * 512 + at.X) * 4, buf, y * size.X * 4, size.X * 4)
				end
			end }
		end
		local Skin = client(SKIN_SOURCE, "=client/Skin")
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		for _, tone in { C3.fromRGB(255, 224, 196), C3.fromRGB(70, 42, 30) } do
			for color = 1, #Orders.MAKEUP do
				local kind = ({ "lips", "blush", "shadow" })[color % 3 + 1]
				for _, kind in if color == 4 then { "lips", "blush", "shadow" } else { kind } do
					local order = Orders.generate(RandomShim.new(1), {}, true)
					order.look.skin = tone
					order.services = { { kind = "makeup", style = kind, color = color, label = "" } }
					local state = State.new(head, order, 5)
					local skin = assert(Skin.new(Variety.morph(head, 5, order.look, order.name), state, order.look, RandomShim.new(1)))
					local zone = state.zones[kind]
					local where = `{kind} in {Orders.MAKEUP[color].name}`
					local function look(when: string)
						local left = Orders.makeupLeft(state, kind, color)
						skin:setGuide(kind, zone, left)
						skin:update(0)
						assert((next(left) == nil) == (Orders.score(state, order, 0).steps[1].score == 100), `{where}, {when}: the stripes and the ticket disagree`)
						assert((Orders.nextStep(state, order, Orders.score(state, order, 0).steps) == nil) == (next(left) == nil), `{where}, {when}: ticked off with stripes left`)
						local due = {}
						for c in left do -- a cell, or the one that has its pixel (cells can lie closer than a pixel)
							due[c], due[buffer.readu16(skin.guide, (skin.cellY[c] // 2 * 256 + skin.cellX[c] // 2) * 2)] = true, true
						end
						for _, phase in if skin.under then { 1, 3 } else { 1 } do -- at its brightest and at its dimmest
							if skin.under then
								skin.glowT, skin.glowClock, skin.glowRow = 2.6 * phase / 4 - 0.1, 1, nil
								repeat skin:_breathe(if skin.glowRow then 0 else 0.1) until not skin.glowRow
							end
						local seen, marked = 0, 0
						for y = skin.box.guide[2] // 1, skin.box.guide[4] // 1 do
							for x = skin.box.guide[1] // 1, skin.box.guide[3] // 1 do
								local c, o = buffer.readu16(skin.guide, ((y // 2) * 256 + x // 2) * 2), (y * 512 + x) * 4
								if c > 0 then
									local off = 0
									for k = o, if skin.under then o + 2 else o - 1 do
										off += math.abs(buffer.readu8(image, k) - buffer.readu8(skin.under, k))
									end
									local striped = off > 0
									seen, marked = seen + off, marked + (if striped then 1 else 0)
									assert(striped == (due[c] == true), `{where}, {when}: cell {c} is {if due[c] then "to do and bare" else "done and striped"}`)
								end
							end
						end
						assert(marked == 0 or seen / marked > 50, `{where}, {when}: stripes nobody can see ({seen / marked})`)
						end
						return left
					end
					look("untouched")
					for _, shape in State.SHAPES[kind] do -- (a shape is painted whole, so the stripes have to cover the shape as drawn, not each cell)
						local drawn, bare = 0, 0
						for i = 0, 256 * 256 - 1 do
							if buffer.readu8(skin.mkA, i) > 25 and buffer.readu8(skin.mkShape, i) == table.find({ "shadow", "blushL", "blushR", "lips" }, shape) then
								drawn, bare = drawn + 1, bare + (if buffer.readu16(skin.guide, i * 2) == 0 then 1 else 0)
							end
						end
						assert(drawn > 50 and bare < 0.05 * drawn, `{where}: {bare} of the {drawn} pixels of {shape} never get a stripe`)
					end
					local function paint(shape, c, amt)
						State.apply(state, { t = "makeup", kind = shape, color = c, amt = amt })
						skin:sync()
						repeat skin:update(0) until not skin.fadeRow
					end
					for _, shape in State.SHAPES[kind] do -- one cheek after the other
						paint(shape, color % 7 + 1, 0.5)
						look(shape .. " half in the wrong colour")
						for _, amt in { 0.3, 0.3, 0.3, 0.3 } do
							paint(shape, color, amt)
							look(`{shape} {amt} more`)
						end
					end
					assert(next(look("painted")) == nil, where .. ": all painted, still striped")
				end
			end
		end
	end)
	-- The age rating's "free-form user creation": no stroke may ever show where it was made. So whatever was rubbed on, every pixel of
	-- the shape is as far along as all the others, and nothing beside it has changed.
	check("client/Skin: half rubbed in is the whole shape, half as solid, never a part of it", function()
		fakes.Variety = Variety
		local image = buffer.create(512 * 512 * 4)
		fakes.AssetService.CreateEditableImage = function()
			return { Destroy = function() end, WritePixelsBuffer = function(_, at, size, buf)
				for y = 0, size.Y - 1 do
					buffer.copy(image, ((at.Y + y) * 512 + at.X) * 4, buf, y * size.X * 4, size.X * 4)
				end
			end }
		end
		local Skin = client(SKIN_SOURCE, "=client/Skin")
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local order = Orders.generate(RandomShim.new(1), {}, true)
		for _, c in { { "wash" }, { "mask" }, { "cream" }, { "lips", 1 }, { "blushL", 2 }, { "blushR", 3 }, { "shadow", 4 } } do
			local name, color = c[1], c[2]
			local state = State.new(head, order, 5)
			local skin = assert(Skin.new(Variety.morph(head, 5, order.look, order.name), state, order.look, RandomShim.new(1)))
			skin:update(0)
			local function rub(amt): buffer
				-- (what a modified client might add says nothing either)
				State.apply(state, { t = if color then "makeup" else "paint", kind = name, layer = name, color = color, amt = amt, cells = { 1, 2, 3 } })
				skin:sync()
				repeat skin:update(0) until not skin.fadeRow
				local copy = buffer.create(buffer.len(image))
				buffer.copy(copy, 0, image)
				return copy
			end
			local bare = buffer.create(buffer.len(image))
			buffer.copy(bare, 0, image)
			local some, half, full = rub(0.2), rub(0.3), rub(1)
			local most, changed = 0, 0
			for o = 0, 512 * 512 * 4 - 1 do
				local a, z = buffer.readu8(bare, o), buffer.readu8(full, o)
				changed += if a ~= z then 1 else 0
				most = math.max(most, math.abs(a + (z - a) * 0.2 - buffer.readu8(some, o)), math.abs(a + (z - a) * 0.5 - buffer.readu8(half, o)))
			end
			assert(changed > 1000 and most <= 2.5, `{name}: {changed} bytes, off by up to {most}`)
		end
	end)
	check("makeup: both cheeks finish the blush, one does not, another colour goes first, and an old save keeps its work", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local function fresh(kind)
			local order = Orders.generate(RandomShim.new(1), {}, true)
			order.services = { { kind = "makeup", style = kind, color = 2, label = "" } }
			local state = State.new(head, order, 5)
			return state, function(shape, amt, color)
				State.apply(state, { t = "makeup", kind = shape, color = color or 2, amt = amt })
				local steps = Orders.score(state, order, 0).steps
				return steps[1].score, Orders.nextStep(state, order, steps) == nil, Orders.makeupLeft(state, kind, 2)
			end
		end
		local state, paint = fresh("blush")
		local score, done, left = paint("blushL", 1)
		assert(score == 50 and not done, `one cheek: {score}`)
		for c in left do assert(head.positions[state.face[c]].X >= 0, "the finished cheek still glows") end
		score, done, left = paint("blushR", 0.6)
		assert(score == 80 and not done and next(left) ~= nil, `stripes left: {score}`)
		score, done, left = paint("blushR", 0.6)
		assert(score == 100 and done and next(left) == nil, `both: {score}`)
		for _, kind in { "blush", "lips", "shadow" } do
			state, paint = fresh(kind)
			for _, shape in State.SHAPES[kind] do
				score, done = paint(shape, 1, 3)
				assert(score == 0 and not done, "the wrong color")
			end
			for _, shape in State.SHAPES[kind] do
				paint(shape, 0.5)
				assert(math.abs(Orders.makeupLook(state.makeup[shape]) - 1) < 1e-6 and math.abs(state.makeup[shape][3] - 0.5) < 1e-6, "half one, half the other")
				score, done = paint(shape, 0.5)
				assert(next(state.makeup[shape]) == 2 and next(state.makeup[shape], 2) == nil, "nothing of it is left")
			end
			assert(done and score == 100, `{kind} painted over: {score}`)
		end
		local snap = State.snapshot(state)
		assert(Orders.makeupLook(State.restore(head, snap).makeup.shadow) == 1, "there and back")
		-- what a solo save held while strokes still painted cells
		snap.makeup, snap.wash, snap.mask, snap.cream, snap.lips, snap.blush, snap.shadow = nil, {}, {}, {}, {}, {}, {}
		for c = 1, #state.face do table.insert(snap.wash, c) end
		for c = 1, 3 * #state.face // 8 do table.insert(snap.cream, c) end
		for _, c in state.zones.lips do table.insert(snap.lips, { c, 5 }) end
		local old = State.restore(head, snap)
		assert(old.wash == 1 and old.mask == 0 and math.abs(old.cream - 0.5) < 0.01 and old.makeup.lips[5] == 1 and next(old.makeup.shadow) == nil, "an old save: as far along, not where")
	end)
	check("client/Skin: a painted mask without a sheet peels off from the side it is pulled at", function()
		fakes.Variety = Variety
		local Skin = client(SKIN_SOURCE, "=client/Skin")
		for _, c in { { V2.new(1, 0.4), 1, 0, 100 }, { V2.new(-1, 0.4), -1, 0, -300 }, { V2.new(0.4, -1), 0, 1, 50 }, { V2.new(0.4, 1), 0, -1, -250 } } do
			local drawn
			local skin = setmetatable({ box = { face = { 100, 50, 300, 250 } }, drawn = { mask = 1 }, _dirty = function(_, x0, y0, x1, y1) drawn = { x0, y0, x1, y1 } end }, Skin)
			skin:peelTo(0, c[1])
			assert(skin.peelU == c[2] and skin.peelV == c[3] and skin.peelY == c[4], "it starts at that edge")
			skin:peelTo(0.1, c[1])
			assert(skin.peelY > c[4] and drawn[1] < drawn[3] and drawn[2] < drawn[4] and (drawn[3] - drawn[1]) * (drawn[4] - drawn[2]) < 0.2 * 200 * 200, "a narrow band is drawn")
			skin:startPeel()
			assert(skin.peelU == c[2] and skin.peelV == c[3], "the rest goes the same way")
			skin:_peelAt(1)
			for x = 100, 300, 200 do
				for y = 50, 250, 200 do
					assert(x * skin.peelU + y * skin.peelV < skin.peelY, "a corner stays on")
				end
			end
		end
	end)
	check("client/Skin: a plug that comes out takes only its own dot along", function()
		fakes.Variety = Variety
		local Skin = client(SKIN_SOURCE, "=client/Skin")
		local function blank()
			local s = setmetatable({ cellX = {}, cellY = {}, cellR = {}, region = buffer.create(256 * 256), drawn = { wash = 0, mask = 0 }, dotted = {}, dirty = {} }, Skin)
			buffer.fill(s.region, 0, 1)
			for c = 1, 60 do -- a clump whose dots overlap, and one cell far off
				s.cellX[c], s.cellY[c], s.cellR[c] = 100 + c * 37 % 61, 100 + c * 23 % 47, 4 + c % 9
			end
			s.cellX[61], s.cellY[61], s.cellR[61] = 400, 400, 6
			return s
		end
		local s, left = blank(), {}
		for c = 1, 61 do
			table.insert(left, c)
		end
		while true do
			table.clear(s.dirty)
			s:setDots(left)
			local whole = blank()
			whole:setDots(left)
			assert(buffer.tostring(s.dots) == buffer.tostring(whole.dots), "wrong dots with " .. #left .. " left")
			if #left == 0 then
				break
			end
			if #left < 61 then
				for _, d in s.dirty do
					assert(d[3] < 300, "the far dot was redrawn too")
				end
			end
			table.remove(left, #left // 2 + 1)
			if #left == 1 then
				left = {}
			end
		end
		-- the glow breathes over the skin it lies on, weaker as a spot is rubbed in, and leaves nothing behind
		local g, image = blank(), nil
		g.box = {}
		g.img = { WritePixelsBuffer = function(_, _, _, buf) image = buf end }
		g:setDots({ 61 })
		buffer.fill(g.under, 0, 128)
		local function range()
			local low, high = 255, 0
			for _ = 1, 30 do
				g:_breathe(0.1)
				local top = 0
				for o = 2, buffer.len(image) - 1, 4 do
					top = math.max(top, buffer.readu8(image, o))
				end
				low, high = math.min(low, top), math.max(high, top)
			end
			return low, high
		end
		local low, high = range()
		assert(low > 145 and high - low > 30 and high < 215, "it breathes, softly: " .. low .. " to " .. high)
		g:setDots({ 61 }, { [61] = 0.4 })
		local _, rubbed = range()
		assert(rubbed < high - 30, "half rubbed in, half as blue")
		g:setDots({})
		assert(g.under == nil and #buffer.tostring(g.dots):gsub("%z", "") == 0, "done: no blue left")
		local all = {}
		for c = 1, 61 do
			all[c] = c
		end
		g:setDots(all)
		g:_breathe(0.1)
		assert(buffer.len(image) / 4 <= 12000, "a whole face is never blended in one frame")
	end)
	-- Where the stylist sees a point of the face, on a plane in front of it, and how far off it is: the camera nobody touched.
	local Orbit = loaded["shared/Orbit"]
	local spot = Orbit.eye(CF.identity, 0, 0)
	local lens = spot.Position - spot.LookVector * Orbit.back(Orbit.START, 0, 0)
	local function seen(p: Vector3): (number, number, number)
		local k = (-1 - lens.Z) / (p.Z - lens.Z)
		return lens.X + (p.X - lens.X) * k, lens.Y + (p.Y - lens.Y) * k, p.Z - lens.Z
	end
	-- Share of the points that hair covers.
	local function covered(hair, points): number
		local tris, n = {}, 0
		for _, t in hair.mesh.tris do
			local a, b, c = hair.pos[t[1]], hair.pos[t[2]], hair.pos[t[3]]
			if a.Z < -0.4 and a.Y < 4.8 then
				local ax, ay, az = seen(a)
				local bx, by, bz = seen(b)
				local cx, cy, cz = seen(c)
				table.insert(tris, { math.min(ax, bx, cx), math.max(ax, bx, cx), math.min(ay, by, cy), math.max(ay, by, cy), (az + bz + cz) / 3, ax, ay, bx, by, cx, cy })
			end
		end
		assert(#tris > 300, "looked through the hair")
		for _, p in points do
			local x, y, z = seen(p)
			for _, t in tris do
				if x >= t[1] and x <= t[2] and y >= t[3] and y <= t[4] and t[5] < z then
					local ax, ay, bx, by, cx, cy = t[6], t[7], t[8], t[9], t[10], t[11]
					local det = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
					local v, w = ((x - ax) * (cy - ay) - (cx - ax) * (y - ay)) / det, ((bx - ax) * (y - ay) - (x - ax) * (by - ay)) / det
					if v >= 0 and w >= 0 and v + w <= 1 then
						n += 1
						break
					end
				end
			end
		end
		return n / #points
	end
	local function browsOf(d, up: number)
		local points = {}
		for v, tag in d.tags do
			if tag == "brow" then
				table.insert(points, d.positions[v] + V3.new(0, up, 0))
			end
		end
		return points
	end
	check("client/Hair: no haircut hides a brow from the stylist, raised or not, whatever the head", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local rng, who, old, raised = RandomShim.new(5), 0, 0, 0
		for _, style in { "classic", "long", "curly", "spiky", "horseshoe", "crown", "mullet", "rattail", "quiff", "bowl" } do
			for i = 1, 5 do
				who += 1
				local order = { name = (if i == 5 then "Granny " else "Somebody ") .. who, services = {}, look = {
					skin = C3.new(0.9, 0.7, 0.6), hair = if i == 4 then C3.new(0.6, 0.6, 0.62) else C3.new(0.3, 0.2, 0.1), eyes = C3.new(0, 0, 0), shirt = C3.new(1, 0, 0),
					scale = V3.new(rng:NextNumber(0.9, 1.12), rng:NextNumber(0.94, 1.08), rng:NextNumber(0.92, 1.08)), -- as Orders.generate rolls it
				} }
				local state = State.new(head, order, 100 + who * 37)
				for cell in state.hair do
					state.hair[cell] = 1
				end
				local d = Variety.morph(head, 100 + who * 37, order.look, order.name)
				d.looks.hair = style
				old += if d.looks.age > 0.7 then 1 else 0
				local hair = assert(Hair.new(d, state, order.look, RandomShim.new(who)))
				local share, up = covered(hair, browsOf(d, 0)), covered(hair, browsOf(d, 0.12))
				assert(share == 0, `{style} on {order.name}: {share * 100}% of the brows under hair`)
				assert(up < 0.15, `{style} on {order.name}: {up * 100}% of the raised brows under hair`)
				raised = math.max(raised, up)
			end
		end
		assert(old >= 10, "old heads too")
		print(string.format("  %d uncut customers, no brow under hair; raised, at most %d%% of it", who, raised * 100))
	end)
	check("client/Hair: a fringe held back clears the brows, swings, cuts where the blades close, and falls back as it was", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local order = Orders.generate(RandomShim.new(1), {}, true)
		for _, style in { "classic", "long", "curly", "mullet", "bowl" } do
			local state = State.new(head, order, 328)
			for cell in state.hair do
				state.hair[cell], state.hair0[cell] = 1, 1
			end
			local tilly = Variety.morph(head, 328, order.look, order.name)
			tilly.looks = table.clone(tilly.looks)
			tilly.looks.hair = style
			local hair = assert(Hair.new(tilly, state, order.look, RandomShim.new(1)))
			local knot, out = hair:fringe()
			assert(knot and knot.X == 0 and knot.Y > hair.middle.Y + 0.8 and out.Y > 0.5, style .. ": held over the forehead, on top")
			local function tick(seconds: number)
				for _ = 1, seconds * 60 do
					clock += 1 / 60
					hair:update(1 / 60, CF.identity)
				end
			end
			local before, lens = table.clone(hair.pos), table.clone(state.hair)
			local low = hair:cellsNear(hair.knot.hem, 0.12)
			edits = 0
			tick(0.5)
			assert(edits == 0, "hair nobody touches costs nothing")
			hair:hold(true)
			local last, step, top = table.clone(hair.pos), 0, 0
			for _ = 1, 150 do
				tick(1 / 60)
				for v = 1, #last, 7 do
					step = math.max(step, (hair.pos[v] - last[v]).Magnitude)
				end
				last, top = table.clone(hair.pos), math.max(top, hair.swing.w)
			end
			assert(step < 0.75 and top > 1.05 and top < 1.4, `{style}: swings up instead of jumping: {step} studs a step, over by {top}`)
			assert(covered(hair, browsOf(tilly, 0)) == 0, style .. ": held hair in front of the brows")
			assert(#low > 0 and #hair:cellsNear(hair.knot.hem, 0.12) <= #low, "there is no hair left to cut where the fringe hung")
			local moved = 0
			for v, p in before do
				local far = (hair.pos[v] - p).Magnitude
				moved += if far > 0.3 then 1 else 0
				assert(far < 0.01 or p.Z < hair.middle.Z + 0.6, "only the hair over the face moves")
				assert(hair.pos[v] == hair.pos[v], "a hole in the hair")
			end
			assert(moved > 100, "a handful of hair, not a wisp")
			for _, st in hair.fringed do
				local long = 0
				for k = 1, hair.S do
					long += (st.line[k] - st.line[k - 1]).Magnitude
				end
				assert(st.run == 0 or (long > st.run * 0.6 and long < st.run * 1.5), `{style}: a strand of {st.run} looks {long} long`)
			end
			edits = 0
			tick(0.5)
			assert(edits == 0, "and none while it is held still")
			for cell, len in lens do
				assert(state.hair[cell] == len, "holding hair back does not cut it")
			end
			hair:hold(false)
			tick(3)
			for v, p in before do
				assert((hair.pos[v] - p).Magnitude < 1e-6, "it falls back exactly as it was")
			end
			for cell in state.hair do
				state.hair[cell] = 0.3
			end
			local all = {}
			for cell in state.hair do
				all[cell] = cell
			end
			hair:refresh(all)
			assert(hair:fringe() == nil, "cropped: nothing to hold back")
		end
	end)
	check("client/Hair: whatever was cut off, a photo finds the hair in the middle of its mesh and on the head", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local order = Orders.generate(RandomShim.new(1), {}, true)
		local d, most = Variety.morph(head, 328, order.look, order.name), 0
		for _, name in { "classic", "mullet", "quiff" } do
			d.looks.hair = name
			for _, style in { "mohawk", "buzz" } do
				local state = State.new(head, order, 328)
				local hair = assert(Hair.new(d, state, order.look, RandomShim.new(1)))
				hair:update(0, CF.identity)
				local all = {}
				for cell, v in state.scalp do
					all[cell] = cell
					state.hair[cell] = math.min(state.hair[cell], Orders.hairTarget(style, head.positions[v], head.normals[v]))
				end
				hair:refresh(all)
				local was, at = hair.center, nil
				hair.mesh.BatchSetValues = function(_, ids, list)
					assert(ids == hair.vid, "only the points move")
					at = list
				end
				hair:recentre()
				most = math.max(most, (hair.center - was).Magnitude)
				if at then
					local lo, hi = V3.one * math.huge, -V3.one * math.huge
					for v, p in at do
						lo, hi = lo:Min(p), hi:Max(p)
						assert((hair.part.CFrame * p - hair.pos[v]).Magnitude < 1e-4, name .. ", " .. style .. ": the hair moved on the head")
					end
					assert((lo + hi).Magnitude < 1e-4, name .. ", " .. style .. ": still off its middle")
				end
				at = nil
				hair:recentre()
				assert(at == nil, "once is enough")
			end
		end
		assert(most > 0.4, "a mullet cut to a mohawk is what this is for")
	end)
	-- Seconds of cutting until the haircut is `done` % right (nil: until the ticket clears).
	local function cutting(head, order, style: string, seed: number, id: string, aim: number, done: number?, wet: number?)
		local rng = RandomShim.new(9)
		local state = State.new(head, order, seed)
		local hair = assert(Hair.new(Variety.morph(head, seed, order.look, order.name), state, order.look, RandomShim.new(1)))
		local tool = State.CUT[id]
		local goals = {}
		for cell, v in state.scalp do
			goals[cell] = Orders.hairTarget(style, head.positions[v], head.normals[v])
		end
		local bites = 0
		local result = Orders.score(state, order, 0)
		while bites < 900 and (if done then result.steps[1].score < done else Orders.nextStep(state, order, result.steps) ~= nil) do
			bites += 1
			local worst, most = nil, 0.12 -- the hand goes for what still looks wrong, not quite accurately
			for _ = 1, 60 do
				local cell = rng:NextInteger(1, #state.scalp)
				if state.hair[cell] - goals[cell] > most then
					worst, most = cell, state.hair[cell] - goals[cell]
				end
			end
			if worst and rng:NextNumber() < aim then
				local p = hair.p[worst] + hair.nrm[worst] * 0.05 + V3.new(rng:NextNumber(-0.1, 0.1), rng:NextNumber(-0.1, 0.1), rng:NextNumber(-0.1, 0.1))
				local old = table.clone(state.hair)
				local level = if Orders.guarded(id) then loaded["shared/Config"].GUARDS[Orders.nearestGuard(goals[worst])] else nil
				for len, cells in hair:snip(p, tool.radius * (if wet then 1.25 else 1), tool.trim * (wet or 1), level or goals) do
					if level then -- (Tools.levelBite: what the level takes too short is spared)
						local fits = {}
						for _, c in cells do
							if Orders.lengthOff(len, goals[c]) ~= -1 then table.insert(fits, c) end
						end
						cells = fits
					end
					State.apply(state, { t = "cut", len = len, cells = cells })
					hair:refresh(cells, old)
				end
				result = Orders.score(state, order, 0)
			end
		end
		return bites / tool.beat, result
	end
	check("client/Hair: every pair of scissors finishes every haircut, each faster than the last", function()
		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local styles = 0
		for _, job in { { "trim", 328, { 8, 30 } }, { "mohawk", 328, { 8, 45 } }, { "buzz", 328, { 8, 45 } }, { "lowfade", 12, { 8, 45 } }, { "taper", 40, { 4, 45 } }, { "highfade", 12, { 8, 45 } }, { "burstfade", 40, { 8, 45 } }, { "curtains", 328, { 4, 45 } } } do
			local took, order = {}, Orders.generate(RandomShim.new(1), {}, true)
			styles += 1
			order.tutorial, order.minLen = nil, nil
			order.services = { { kind = "haircut", style = job[1], label = job[1] } }
			for i, id in loaded["shared/Config"].LADDERS.cut do
				local secs, result = cutting(head, order, job[1], job[2], id, 0.75, 85)
				took[i] = secs
				assert(result.steps[1].score >= 85, job[1] .. " cannot be finished with " .. id)
				assert(i == 1 or secs < took[i - 1], job[1] .. ": " .. id .. " is no faster than the pair before")
			end
			print(string.format("  %s: %.1f s safety, %.1f s kitchen, %.1f s barber, %.1f s pro", job[1], took[1], took[2], took[3], took[4]))
			assert(took[1] >= job[3][1] and took[1] <= job[3][2], job[1] .. ": the first scissors take a reasonable time, not " .. took[1])
		end
		local all = 0
		for _ in Orders.GUARD_STEPS do
			all += 1
		end
		assert(styles == all, "a haircut is missing here")
	end)
	check("client/Hair: Tilly's first ticket-complete bell prompt earns a tip before the lesson timeout", function()
		local head, L = MeshData.decode(requireShim(find("shared/meshes/HeadData"))), loaded["shared/Config"].LESSON
		for _, who in { { "good aim", 0.75, 1 }, { "poor aim", 0.4, 1 }, { "poor aim at half the speed", 0.4, 2 } } do
			local order = Orders.generate(RandomShim.new(1), {}, true)
			assert(order.tutorial, "Tilly comes first")
			local secs, result = cutting(head, order, "trim", 328, "safetyscissors", who[2], nil)
			secs *= who[3]
			print(string.format("  Tilly's ticket clear at %d%%, %s: %d s of cutting", result.accuracy, who[1], secs))
			assert(result.accuracy > L.cut and result.tip > 0, "prompted finish should earn a tip")
			assert(secs < L.secs, who[1] .. ": lesson took too long: " .. secs)
			local wet = cutting(head, order, "trim", 328, "safetyscissors", who[2], nil, 1.4) * who[3] -- (client/Tools WET)
			print(string.format("    with wet hair: %d s", wet))
			assert(wet < secs, "'Wet hair cuts faster!' is not true")
		end
	end)
	check("client/Hair: scissors that go on over a finished cut warn first, then take too much, but never a disaster", function()
		for _, id in loaded["shared/Config"].LADDERS.cut do
		local head, O, beat = MeshData.decode(requireShim(find("shared/meshes/HeadData"))), State.OVERCUT, 1 / State.CUT[id].beat
		local bite = { n = 0, at = 0 }
		assert(State.overBite(bite, 1, false) == nil and State.overBite(bite, 1 + beat, false) == "warn", "one bite on finished hair says nothing, the next one does")
		assert(State.overBite(bite, 1 + 2 * beat, true) == nil and State.overBite(bite, 1 + 3 * beat, false) == nil, "useful work starts it over")
		assert(State.overBite(bite, 1 + 3 * beat + O.forget + 1, false) == nil and bite.n == 1, "so does letting go")
		for _, style in { "trim", "mohawk" } do
			local order = Orders.generate(RandomShim.new(1), {}, true)
			order.tutorial, order.minLen = nil, nil
			order.services = { { kind = "haircut", style = style, label = style } }
			local state = State.new(head, order, 328)
			local hair = assert(Hair.new(Variety.morph(head, 328, order.look, order.name), state, order.look, RandomShim.new(1)))
			local tool, goals, short = State.CUT[id], {}, {}
			for cell, v in state.scalp do
				goals[cell] = Orders.hairTarget(style, head.positions[v], head.normals[v])
				short[cell] = math.max(0, goals[cell] - O.depth)
			end
			local rng, run, t, warned, first = RandomShim.new(5), { n = 0, at = 0 }, 0, nil, nil
			local function snip(cell: number, trim: number, least, radius: number?)
				local n, old = 0, table.clone(state.hair)
				for len, cells in hair:snip(hair.p[cell] + hair.nrm[cell] * 0.05, radius or tool.radius, trim, least) do
					n += State.workIn(state, { t = "cut", len = len, cells = cells })
					State.apply(state, { t = "cut", len = len, cells = cells })
					hair:refresh(cells, old)
				end
				return n
			end
			for _ = 1, 8 do
				for cell in state.scalp do
					if state.hair[cell] > goals[cell] + 0.05 then
						snip(cell, tool.trim, goals)
					end
				end
			end
			local clean = Orders.score(state, order, 0).steps[1].score
			assert(clean >= 95, style .. ": stopping at the ordered length is a clean cut, got " .. clean)
			local function careless(seconds: number)
				for _ = 1, seconds / beat do
					t += beat
					local cell = rng:NextInteger(1, #state.scalp)
					local what = State.overBite(run, t, snip(cell, tool.trim, goals) > 0)
					warned = warned or (what == "warn" and t)
					if what == "cut" then
						first = first or t
						snip(cell, O.step, short, O.radius)
					end
				end
				return Orders.score(state, order, 0).steps[1].score
			end
			local some, lots = careless(10), careless(80)
			print(string.format("  %s, %s: %d%%, 10 s too long %d%%, 90 s too long %d%%", id, style, clean, some, lots))
			assert(first and warned and first - warned >= 0.6, "time to let go after the warning")
			assert(some <= clean and some >= clean - 30 and lots <= clean - (if style == "mohawk" then 5 else 12) and lots >= 35, style .. ": it costs, but it is no disaster")
			for cell, len in state.hair do
				assert(len >= short[cell] - 0.05, "never much too short")
			end
		end
		end
	end)
end

local Config, MC = loaded["shared/Config"], loaded["shared/MetaConfig"]
Config.CALLS = false -- (nobody answers a phone in these salons; surprises.luau has it on where it matters)

do
	local F = loaded["shared/Furnishings"]
	check("shared/Furnishings: every ticket of every box gives the odds on its label, for the price on its label", function()
		local layout = F.layout({}, {})
		for _, box in F.boxes do
			local p, got = { cash = 0, stamps = 0 }, {}
			local open = { action = "open", box = box.id, revision = 0, price = 0, id = "royal_broadcast" }
			local ticket = 0
			for tier, odds in box.odds do
				local size = 0
				for _, item in F.items do
					size += if item.tier == tier and not item.retired then 1 else 0
				end
				assert(math.abs(F.share(box, tier) * size - odds) < 1e-9, "the odds of one design")
				for _ = 1, odds do
					ticket += 1
					for i = 1, size do
						local rng = { NextInteger = function(_, lo, hi)
							assert(lo == 1 and (hi == 100 or hi == size))
							return if hi == 100 then ticket else i
						end }
						p.cash = box.price - 1
						assert(not F.request(p, layout, 1, open, rng, true) and p.cash == box.price - 1, "a dollar short")
						p.cash = box.price + 7
						assert(not F.request(p, layout, 1, open, rng, false) and not F.request(p, layout, 1, open, rng) and p.cash == box.price + 7, "not sold to everybody")
						local ok, id = F.request(p, layout, 1, open, rng, true)
						assert(ok and p.cash == 7 and p.stamps == 0 and F.byId[id].tier == tier)
						got[id] = (got[id] or 0) + 1
						assert(not F.request(p, layout, 1, open, rng, true) and p.cash == 7, "one press, one box")
						open.revision += 1
					end
				end
			end
			assert(ticket == 100)
			for _, item in F.items do
				assert((got[item.id] or 0) == (if item.retired then 0 else box.odds[item.tier]) and (p.furniture[item.id] or 0) == (got[item.id] or 0), "same chance for each design in a rarity")
			end
		end
		for _, bad in { false, "huge", 5, {} } do
			assert(not F.request({ cash = 1e6 }, layout, 1, { action = "open", box = bad, revision = 0 }, nil, true))
		end
	end)
	check("shared/Furnishings: a retired design stays in its owner's book, on its spot and in the tray", function()
		local n = 0
		for _, item in F.items do
			if item.retired then
				n += 1
				local me, at, to = { UserId = 1 }, F.mounts[item.mount][1].key, F.mounts[item.mount][3].key
				local p = { furniture = { [item.id] = 2 }, placed = { [at] = { id = item.id, turn = 0 } } }
				local layout = F.layout({ me }, { [me] = p })
				assert(layout.places[at].id == item.id and F.available(p, item.id) == 1, item.id)
				assert(F.request(p, layout, 1, { action = "place", id = item.id, to = to, turn = 0, revision = 0 }), item.id .. " can still be placed")
			end
		end
		assert(n > 0)
	end)
	check("shared/Pets: the Pet Box: every ticket gives the odds shown, never a pet twice, and it stops at ten", function()
		local Pets = loaded["shared/Pets"]
		local p = { cash = 0, stamps = 30 }
		local open = { action = "open", box = "pet", revision = 0, id = "gala", price = 0 }
		local function ticket(n)
			return { NextInteger = function(_, lo, hi)
				assert(lo == 1 and n <= hi)
				return n
			end }
		end
		local got = {}
		for n = 1, 200 do -- a fresh player each time
			local q = { cash = Pets.BOX.price }
			local ok, id = F.request(q, nil, 1, open, ticket(n), true)
			assert(ok and q.cash == 0 and q.pets[id] and not q.pet)
			got[id] = (got[id] or 0) + 1
		end
		assert(not pcall(F.request, { cash = Pets.BOX.price }, nil, 1, open, ticket(201), true), "200 tickets")
		for id, chance in Pets.odds(nil) do
			assert(got[id] / 2 == chance, id .. " comes as often as the page says")
		end
		open.free = true
		assert(F.request(p, nil, 1, open, { NextInteger = function() return 1 end }, true) and not p.pets and next(p.furniture), "Stamps only ever open the Ribbon box")
		open.free = nil
		open.revision += 1
		for n = 1, #Pets.items do
			p.cash = Pets.BOX.price - 1
			assert(not F.request(p, nil, 1, open, ticket(1), true) and p.cash == Pets.BOX.price - 1, "a dollar short")
			p.cash = Pets.BOX.price + 7
			assert(not F.request(p, nil, 1, open, ticket(1), false) and not F.request(p, nil, 1, open, ticket(1)) and p.cash == Pets.BOX.price + 7, "not sold to everybody")
			local was = p.pets or {}
			local ok, id = F.request(p, nil, 1, open, ticket(1), true)
			assert(ok and p.cash == 7 and not was[id] and p.pets[id], "one they did not have")
			assert(not F.request(p, nil, 1, open, ticket(1), true) and p.cash == 7, "one press, one box")
			open.revision += 1
			local count = 0
			for _ in p.pets do count += 1 end
			assert(count == n)
		end
		p.cash = 1e6
		assert(not F.request(p, nil, 1, open, ticket(1), true) and p.cash == 1e6, "all ten: nothing left to sell")
		local out = { action = "pet", id = "miso", revision = open.revision }
		assert(F.request(p, nil, 1, out, nil, false) and p.pet == "miso", "a pet that is theirs comes out wherever boxes are not sold")
		assert(not F.request(p, nil, 1, out, nil, false), "a stale press")
		for _, bad in { "dragon", 5, {}, false, "rabbit_block" } do
			assert(not F.request(p, nil, 1, { action = "pet", id = bad, revision = out.revision + 1 }, nil, true) and p.pet == "miso")
		end
		assert(F.request(p, nil, 1, { action = "pet", revision = out.revision + 1 }, nil, true) and p.pet == nil, "put away")
	end)
	check("shared/meshes/pets: every pet is modelled, in the joints the walk moves, as big as the catalogue says", function()
		local Pets = loaded["shared/Pets"]
		for _, pet in Pets.items do
			local raw = requireShim(find("shared/meshes/pets/" .. pet.id))
			local route = { lap = 10 }
			local pose = Pets.pose(pet.bird, 0.5, route, 1, 1, nil, 0)
			for part in pose do
				assert(raw.pivots[part], pet.id .. " has no " .. part)
			end
			for part, pivot in raw.pivots do
				assert(#pivot == 3 and (pose[part] or part == "body"), pet.id .. ": nothing moves " .. part)
			end
			assert((V3.new(table.unpack(raw.size)) - pet.size).Magnitude < 0.05, pet.id .. " changed size: Pets.items")
		end
	end)
	check("shared/Furnishings: three Stamps open a free Ribbon box, whoever may buy one", function()
		local rng = { NextInteger = function(_, lo) return lo end }
		local function count(stamps, buys)
			local p, n = { cash = 5, stamps = stamps }, 0
			while F.request(p, nil, 1, { action = "open", free = true, box = "grand", revision = n }, rng, buys) do
				n += 1
			end
			assert(p.cash == 5 and p.stamps >= 0 and p.stamps < F.COST)
			return n
		end
		for _, buys in { true, false } do
			assert(count(0, buys) == 0 and count(2, buys) == 0 and count(3, buys) == 1 and count(10, buys) == 3)
		end
		-- OPEN ALL: every free box and nothing else, one step; it never pays for one
		local p = { cash = 1e6, stamps = 10, furniture = {} }
		local ok, won = F.request(p, nil, 1, { action = "open", free = true, all = true, box = "grand", revision = 0 }, rng, true)
		assert(ok and #won == 3 and p.furniture[won[1]] == 3 and p.stamps == 1 and p.cash == 1e6 and p.buildRevision == 1)
		assert(not F.request(p, nil, 1, { action = "open", free = true, all = true, revision = 1 }, rng, true) and p.stamps == 1, "none left")
		local _, one = F.request(p, nil, 1, { action = "open", all = true, box = "ribbon", revision = 1 }, rng, true)
		assert(type(one) == "string" and p.cash == 1e6 - F.boxById.ribbon.price, "a paid box is one box")
		p.stamps = 1000
		_, won = F.request(p, nil, 1, { action = "open", free = true, all = true, revision = 2 }, rng, true)
		assert(#won == F.ALL and p.stamps == 1000 - F.ALL * F.COST)
	end)
	check("shared/Furnishings: the grid: free cells, blocked ones, neighbours, partners and old saves", function()
		local me, mate = { UserId = 17 }, { UserId = 18 }
		local p, q = { furniture = { tall_grass = 3, sideboard_six = 2 }, placed = {} }, { furniture = { tall_grass = 1 }, placed = {} }
		local function layout()
			return F.layout({ me, mate }, { [me] = p, [mate] = q })
		end
		local function change(who, uid, id, from, to, turn)
			return F.request(who, layout(), uid, { revision = who.buildRevision or 0, action = "place", id = id, from = from, to = to, turn = turn or 0 })
		end
		local function floor(x, z)
			return string.format("f%d_%d", x * 2, z * 2)
		end
		local size = F.byId.sideboard_six.size
		assert(F.byId.tall_grass.mount == "floor" and change(p, 17, "sideboard_six", nil, floor(49, -4)), "by the east window, out past the fourth bay")
		for _, bad in { floor(0, 0), floor(53.5, -4), floor(49, 9.5), "f01_1", "f1e3_1", "n0_19", "u10_3", floor(500, 0), 5, {} } do
			assert(not change(p, 17, "tall_grass", nil, bad), "not at " .. tostring(bad))
		end
		assert(not change(p, 17, "sideboard_six", nil, floor(49, -4)) and not change(p, 17, "sideboard_six", nil, floor(49, -4 + math.floor(size.Z))), "in the way")
		assert(change(p, 17, "sideboard_six", nil, floor(49, -4 + math.ceil(size.Z * 2) / 2)), "side by side")
		assert(not change(q, 18, "tall_grass", nil, floor(49, -4)), "nor into a partner's")
		assert(change(p, 17, "sideboard_six", floor(49, -4), floor(49, -4.5), 0) and p.placed[floor(49, -4.5)], "half a stud over, through itself")
		-- placed at home, covered in a shared salon: hidden, never lost
		q.placed = { [floor(49, -4)] = { id = "tall_grass", turn = 0 } }
		assert(layout().count == 2 and not layout().places[floor(49, -4)])
		assert(F.layout({ mate }, { [mate] = q }).count == 1)
		assert(change(q, 18, "tall_grass", floor(49, -4), floor(49, 3)) and layout().count == 3, "and can be moved out")
		-- through a save: grid cells and first-builder spots alike, but nothing that stands in the chairs
		local saved = { furniture = { tall_grass = 3, rabbit_block = 1 }, placed = {
			[floor(49, 3)] = { id = "tall_grass", turn = 3 }, West1 = { id = "tall_grass", turn = 1 }, a1 = { id = "rabbit_block", turn = 2 }, [floor(0, 0)] = { id = "tall_grass", turn = 0 },
		} }
		local back = {}
		F.load(back, saved)
		assert(back.placed[floor(49, 3)].turn == 3 and back.placed.West1.turn == 1 and back.placed.a1.turn == 2 and not back.placed[floor(0, 0)])
		assert(F.available(back, "tall_grass") == 1, "what no longer fits is back in the bag")
		-- pointing at a piece finds it, pointing past it does not
		local from = V3.new(49, 12, -4.5)
		local at = F.site(floor(49, -4.5)).at.Position
		assert(F.pick(layout(), from, at - from) == floor(49, -4.5) and F.pick(layout(), from, at - from, 18) == nil and F.pick(layout(), from, from - at) == nil)
	end)
	check("shared/Furnishings: a finger that misses gets the nearest cell that will have the piece", function()
		local free = { ["f4_0"] = true, ["f8_8"] = true, ["n2_3"] = true }
		local function fits(k) return free[k] == true end
		assert(F.near("f4_0", fits, 0.5, 4) == "f4_0" and F.near("f0_0", fits, 0.5, 4) == "f4_0")
		assert(F.near("f0_0", fits, 2, 4) == "f4_0" and F.near("n0_0", fits, 0.5, 4) == "n2_3")
		assert(F.near("f-20_0", fits, 0.5, 4) == nil and F.near("a1", fits, 0.5, 4) == nil)
	end)
	check("shared/Furnishings: mount, ownership, rotation, overlap, move, mood, return and limits", function()
		local me = { UserId = 17 }
		local p = { furniture = {}, placed = {} }
		local function layout()
			return F.layout({ me }, { [me] = p })
		end
		local function change(id, from, to, turn)
			return F.request(p, layout(), 17, {
				revision = p.buildRevision or 0, action = if to then "place" else "store", id = id, from = from, to = to, turn = turn,
			})
		end
		assert(not change("rabbit_block", nil, "a1", 0))
		for _, item in F.items do
			p.furniture[item.id] = 1
			local spots = F.mounts[item.mount]
			assert(#spots >= 2)
			local a, b = spots[1].key, spots[2].key
			assert(change(item.id, nil, a, 0))
			assert(not change(item.id, nil, b, 0) and F.available(p, item.id) == 0)
			for _, turn in { -1, 0.5, F.turns(spots[1]), math.huge, 0/0, "1", {} } do
				assert(not change(item.id, a, b, turn) and p.placed[a].turn == 0)
			end
			assert(not change(item.id, a, if item.mount == "wall" then "a1" else "East3", 0))
			assert(change(item.id, a, b, 1) and not p.placed[a] and p.placed[b].turn == 1)
			assert(change(item.id, b, b, 2) and layout().mood == item.mood)
			assert(change(item.id, b) and not change(item.id, b) and F.available(p, item.id) == 1)
		end
		p.furniture.royal_broadcast = 2
		assert(change("royal_broadcast", nil, "West1", 0) and change("royal_broadcast", nil, "East1", 1))
		assert(not change("sideboard_six", nil, "West1", 1) and layout().mood == 5)
		assert(change("honeymoon_isle", nil, "West2", 0) and change("crown_light", nil, "a1", 0))
		assert(layout().mood == 10)
		local n = 4
		for _, site in F.spots do
			if not p.placed[site.key] then
				local id = ({ floor = "tall_grass", counter = "tin_vanilla", ceiling = "oak_cross", wall = "tin_whisk" })[site.mount]
				p.furniture[id] = 20
				assert(change(id, nil, site.key, 0) == (n < F.LIMIT))
				n += 1
			end
		end
		assert(layout().count == F.LIMIT and change("crown_light", "a1", "a1", 1))
	end)
end

-- server/Save against a fake data store that can go down, on a virtual clock (threads sleep in task.wait).
do
	local clock, sleepers = 0, {}
	local function step(co, ...)
		local ok, secs = coroutine.resume(co, ...)
		assert(ok, secs)
		if coroutine.status(co) ~= "dead" then
			table.insert(sleepers, { co = co, at = clock + math.max(secs or 0, 0.03) })
		end
	end
	local function spawn(f, ...)
		step(coroutine.create(f), ...)
	end
	local function run(seconds)
		local stop = clock + seconds
		while true do
			table.sort(sleepers, function(a, b)
				return a.at < b.at
			end)
			local s = sleepers[1]
			if not s or s.at > stop then
				break
			end
			table.remove(sleepers, 1)
			clock = s.at
			step(s.co)
		end
		clock = stop
	end
	local cloud, down, opens = {}, false, 0
	local function newServer(net) -- net.down = only this server cannot reach the store; net.owns() = Roblox's answer about the slots pass
		net = net or {}
		net.owns = net.owns or function() return false end
		local guid = 0
		local services = {
			DataStoreService = {
				GetDataStore = function()
					opens += 1
					assert(not down, "outage")
					return {
						UpdateAsync = function(_, key, transform)
							coroutine.yield(0.2)
							assert(not down and not net.down, "outage")
							local new = transform(if cloud[key] then table.clone(cloud[key]) else nil)
							cloud[key] = if new then table.clone(new) else cloud[key]
							return new
						end,
					}
				end,
			},
			HttpService = {
				GenerateGUID = function()
					guid += 1
					return tostring(clock) .. "-" .. guid .. "-" .. math.random()
				end,
			},
			ReplicatedStorage = { Shared = { AfterHours = loaded["shared/AfterHours"], SaveLock = loaded["shared/SaveLock"], CoverWall = loaded["shared/CoverWall"], Orders = Orders, Config = Config, Repairs = loaded["shared/Repairs"], Slots = loaded["shared/Slots"], Stylist = loaded["shared/Stylist"], Furnishings = loaded["shared/Furnishings"], Surprises = loaded["shared/Surprises"], Callers = loaded["shared/Callers"] } },
			RunService = { IsStudio = function() return false end },
		}
		local fn = assert(loadstring(SAVE_SOURCE, "=server/Save"))
		setfenv(fn, setmetatable({
			game = { PlaceId = 1, GetService = function(_, name) return services[name] end },
			script = { Parent = { Passes = { gifted = function() end, owns = function(_, pass)
				assert(pass == "moreSlots")
				return net.owns()
			end } } },
			require = function(m) return m end,
			task = { wait = function(s) coroutine.yield(s) end, spawn = spawn },
			os = { clock = function() return clock end, time = function() return math.floor(clock) end },
			warn = function() end,
		}, { __index = _G }))
		return fn()
	end
	local function join(server, says, slot) -- (slot: only once they have an account; the first visit is always slot 1)
		local p = { UserId = 7, Parent = true, Kick = function() end }
		local got = {}
		spawn(function()
			got.profile, got.persistent = server.load(p, function(text)
				table.insert(says or {}, text)
			end, slot)
		end)
		return p, got
	end

	check("server/Save: old saves, removed stamps and malformed pins leave the card unpinned", function()
		for _, data in { {}, { pin = "unknown" }, { pin = { id = "pop_star" } }, { pin = 1 } } do
			cloud, down = { u_7 = data }, false
			local _, got = join(newServer())
			run(2)
			assert(got.profile and got.profile.pin == nil)
		end
		cloud = {}
	end)
	check("server/Save: Stamps, inventory and layout follow a slot, never account cash", function()
		local A = newServer()
		local p, got = join(A)
		run(1)
		assert(got.profile.stamps == 0 and not next(got.profile.furniture))
		got.profile.stamps = 9
		got.profile.furniture = { rabbit_block = 1, fake = 88, tall_grass = -2 }
		assert(not next(got.profile.pets) and got.profile.pet == nil)
		got.profile.pets, got.profile.pet = { miso = true, gala = true, dragon = true, pip = 1, velvet = false }, "gala"
		got.profile.placed = { a1 = { id = "rabbit_block", turn = 2 }, a2 = { id = "rabbit_block", turn = 3 },
			West1 = { id = "rabbit_block", turn = 0 }, fake = { id = "fake", turn = 2 } }
		spawn(A.save, p, got.profile, true)
		run(2)
		local q, second = join(A, nil, 2)
		run(2)
		assert(second.profile.stamps == 0 and not next(second.profile.placed))
		assert(not next(second.profile.pets) and not second.profile.pet)
		second.profile.pets, second.profile.pet = { suds = true }, "gala" -- not one of theirs
		spawn(A.save, q, second.profile, true)
		run(2)
		local _, again = join(A, nil, 1)
		run(2)
		local back = again.profile
		assert(back.stamps == 9 and back.furniture.rabbit_block == 1 and not back.furniture.fake and not back.furniture.tall_grass)
		assert(back.placed.a1.turn == 2 and not back.placed.a2 and not back.placed.West1 and not back.placed.fake)
		assert(back.pets.miso and back.pets.gala and not back.pets.dragon and not back.pets.pip and back.pets.velvet == nil and back.pet == "gala")
		spawn(A.save, p, back, true)
		run(2)
		local _, other = join(A, nil, 2)
		run(2)
		assert(other.profile.pets.suds and not other.profile.pets.gala and other.profile.pet == nil)
		cloud = {}
	end)
	check("server/Save: an outage on exit loses nothing while the server lives", function()
		local A = newServer()
		local p, got = join(A)
		run(1)
		assert(got.profile and got.persistent, "first load")
		got.profile.cash = 500
		down = true
		p.Parent = nil
		spawn(A.save, p, got.profile, true)
		run(600)
		local says = {}
		local _, again = join(A, says) -- back on the same server, still down: waits, never an empty salon
		run(60)
		assert(not again.profile and #says > 0, "must wait for the pending save")
		down = false
		run(30)
		assert(again.profile and again.profile.cash == 500, "progress came through")
		assert(cloud.u_7.cash == 500, "written")
	end)
	check("server/Save: a server that starts during an outage waits for the store", function()
		cloud, down, opens = { u_7 = { cash = 90, unlocked = { starter = true, wash = true } } }, true, 0
		local B = newServer()
		local p, got = join(B)
		run(60)
		assert(not got.profile and opens > 1, "no memory-only session on a live server")
		down = false
		run(30)
		assert(got.profile and got.persistent and got.profile.cash == 90, "loaded once it is back")
		assert(got.profile.unlocked.wash and not got.profile.unlocked.teeth, "a first salon gets no kit")
		got.profile.cash, got.profile.franchise = 120, 1
		spawn(B.save, p, got.profile, true)
		run(5)
		assert(cloud.u_7.cash == 120 and cloud.u_7.lock == nil, "saved and released")
		local _, again = join(newServer()) -- a franchise saved before neighbourhoods: keeps its unlocks, gains the kit
		run(5)
		assert(again.profile and again.profile.unlocked.wash and again.profile.unlocked.teeth, "old franchise save gets its kit")
		assert(again.profile.chair == "stool" and again.profile.cape == "towel", "saved before chairs and capes: the starting ones")
	end)
	check("server/Save: chair and cape are kept, junk falls back to the starting ones", function()
		cloud, down = { u_7 = { cash = 5, chair = "barber", cape = "stool" } }, false
		local C = newServer()
		local p, got = join(C)
		run(5)
		assert(got.profile.chair == "barber" and got.profile.cape == "towel" and got.profile.cash == 5, "a chair is no cape")
		got.profile.cape = "silk"
		got.profile.repairs.leak = true
		assert(got.profile.voices == nil, "customers talk until somebody switches it off")
		got.profile.voices = false
		spawn(C.save, p, got.profile, true)
		run(5)
		assert(cloud.u_7.chair == "barber" and cloud.u_7.cape == "silk" and cloud.u_7.repairs.leak, "written")
		cloud.u_7.repairs.roof, cloud.u_7.repairs.mold = true, "yes"
		local _, again = join(newServer())
		run(5)
		assert(again.profile.voices == false, "voices stay off")
		assert(again.profile.repairs.leak and not again.profile.repairs.roof and not again.profile.repairs.mold, "repairs are kept, junk is not")
	end)
	check("server/Save: what is switched off is kept, junk is not, and never asked stays never asked", function()
		cloud, down = { u_7 = { cash = 5 } }, false
		local C = newServer()
		local p, got = join(C)
		run(5)
		assert(got.profile.off == nil and got.profile.tracksOff == nil, "not asked yet")
		got.profile.off, got.profile.tracksOff = {}, { music_towel = true, noise = true }
		spawn(C.save, p, got.profile, true)
		run(5)
		local _, again = join(newServer())
		run(5)
		assert(again.profile.off and next(again.profile.off) == nil, "asked: everything on")
		assert(again.profile.tracksOff.music_towel and not again.profile.tracksOff.noise, "a track that is none")
		cloud.a_7.settings.off, cloud.u_7.lock = { pores = true, pimples = "yes", cash = true }, nil
		_, again = join(newServer())
		run(5)
		assert(again.profile.off.pores and not again.profile.off.pimples and not again.profile.off.cash, "only the services, only true")
	end)
	check("server/Save: the day is kept; a save from before days starts where its salon is", function()
		cloud, down = { u_7 = { cash = 5, served = 9, unlocked = { wash = true, taper = true, pores = true } } }, false
		local C = newServer()
		local p, got = join(C)
		run(5)
		assert(got.profile.day == 8 and got.profile.cash == 5 and got.profile.unlocked.pores, "as far as its last kit, nothing lost: day " .. got.profile.day)
		got.profile.day = 12
		spawn(C.save, p, got.profile, true)
		run(5)
		assert(cloud.u_7.day == 12, "written")
		local _, again = join(newServer())
		run(5)
		assert(again.profile.day == 12, "and read")
		cloud = { u_7 = { day = "x" } }
		_, again = join(newServer())
		run(5)
		assert(again.profile.day == 1, "junk is day 1")
	end)
	check("server/Save: a save from before the tool ladders keeps the tools it had, once", function()
		local function load(data)
			cloud, down = { u_7 = data }, false
			local C = newServer()
			local p, got = join(C)
			run(5)
			return got.profile, C, p
		end
		local prof, C, p = load({ cash = 5, served = 9, day = 6, unlocked = { wash = true, taper = true, pores = true } })
		for _, id in { "proscissors", "barberscissors", "scissors", "spray", "towel", "suction", "extractor" } do
			assert(Config.owns(Config.TOOL_BY_ID[id], prof.unlocked), "lost the " .. id)
		end
		local sells = {}
		for id in prof.unlocked do
			for _, s in Config.UNLOCK_BY_ID[id].services do
				sells[s] = true
			end
		end
		assert(sells.buzz and sells.lowfade and sells.trim, "lost a haircut")
		assert(prof.day == 6 and not prof.unlocked.fan and not prof.unlocked.brush, "sweeping up is new to everybody")
		assert(Config.supplies(prof)[1].item.id == "brush", "what is new in between is for sale")
		prof.unlocked = { starter = true } -- a franchise starts over
		spawn(C.save, p, prof, true)
		run(5)
		assert(not load(cloud.u_7).unlocked.clippers, "only once")
		prof = load({ cash = 5, served = 3, unlocked = { starter = true } })
		assert(prof.unlocked.clippers and not prof.unlocked.skinvac and not prof.unlocked.hottowel and prof.day == 1, "the starter kit had clippers, but no vacuum or towel")
		assert(not load({ served = 0, unlocked = { starter = true } }).unlocked.kitchen and not load(nil).unlocked.kitchen, "new players start with safety scissors")
	end)
	check("server/Save: the card's counters are kept; an older save starts with what it must have earned", function()
		cloud, down = { u_7 = { cash = 5, served = 9, stars = 30, unlocked = { wash = true } } }, false
		local C = newServer()
		local p, got = join(C)
		run(5)
		local earned = 5 + Config.UNLOCK_BY_ID.wash.price -- (the old tools it may keep were never bought)
		assert(got.profile.life.earned == earned and got.profile.life.slaps == 0 and got.profile.cash == 5 and got.profile.stars == 30, "nothing lost, nothing made up")
		got.profile.life.slaps, got.profile.life.time = 3, 61.5
		spawn(C.save, p, got.profile, true)
		run(5)
		local _, again = join(newServer())
		run(5)
		assert(again.profile.life.slaps == 3 and again.profile.life.time == 61.5 and again.profile.life.earned == earned, "written and read")
	end)
	check("server/Save: rejoining another server after a long outage waits for the old one's save", function()
		for _, stays in { false, true } do -- the old server knows the player left (last save), or has not noticed (60 s rounds)
			cloud, down = {}, false
			local A, B = newServer(), newServer()
			local p, got = join(A)
			run(1)
			local playing = true
			spawn(function()
				while playing do
					coroutine.yield(60)
					if playing then
						spawn(A.save, p, got.profile)
					end
				end
			end)
			run(30)
			down = true
			got.profile.cash = 500
			if not stays then
				playing, p.Parent = false, nil
				spawn(A.save, p, got.profile, true)
			end
			run(400)
			local _, again = join(B)
			run(100)
			assert(not again.profile, "the store is still down")
			down = false
			run(70)
			assert(cloud.u_7.cash == 500, "the old server's save got in first")
			if stays then
				playing = false
				spawn(A.save, p, got.profile, true)
			end
			run(10)
			assert(again.profile and again.profile.cash == 500, "and the new server has it")
		end
	end)
	check("server/Save: a server cut off alone loses to the newer session, once, and never undoes it", function()
		cloud, down = {}, false
		local net = {}
		local A, B = newServer(net), newServer()
		local p, got = join(A)
		run(1)
		got.profile.cash = 100
		spawn(A.save, p, got.profile)
		run(1)
		net.down, got.profile.cash, p.Parent = true, 500, nil
		spawn(A.save, p, got.profile, true)
		local q, again = join(B)
		run(170)
		assert(not again.profile, "the lease still holds")
		run(20)
		assert(again.profile and again.profile.cash == 100, "last good write, no longer wait than the lease")
		again.profile.cash = 130
		spawn(B.save, q, again.profile)
		run(1)
		net.down = false
		run(30)
		assert(cloud.u_7.cash == 130, "the late save is refused")
	end)
	check("server/Save: slot 1 is the save from before, the others start empty, settings follow the player", function()
		cloud, down = { u_7 = { cash = 80, served = 4, unlocked = { starter = true, wash = true }, voices = false, distance = 0.3, receipts = { "old" } } }, false
		local A = newServer()
		local p, got = join(A)
		run(2)
		assert(A.slotOf(p) == 1 and got.profile.cash == 80 and got.profile.unlocked.wash, "today's save is slot 1")
		assert(cloud.a_7.receipts[1] == "old" and cloud.a_7.settings.voices == false and cloud.a_7.settings.distance == 0.3, "receipts and settings moved to the account")
		assert(got.profile.off == nil, "not asked about the skin services yet")
		got.profile.off, got.profile.tracksOff = { pores = true }, { music_towel = true }
		got.profile.cash = 95
		spawn(A.save, p, got.profile, true)
		local two = {}
		spawn(function() -- as Shift.switch does: at once, the load waits for that save
			two.profile = A.load(p, function() end, 2)
		end)
		run(5)
		assert(cloud.u_7.cash == 95 and cloud.u_7.lock == nil, "slot 1 is put away")
		assert(two.profile.cash == 0 and not two.profile.unlocked.wash and two.profile.served == 0 and A.slotOf(p) == 2, "slot 2 is a new salon")
		assert(two.profile.voices == false and two.profile.distance == 0.3, "with the player's settings")
		assert(two.profile.off.pores and not two.profile.off.pimples and two.profile.tracksOff.music_towel, "what is switched off is off in every slot")
		two.profile.off = {} -- on again, from slot 2
		assert(A.slots(p)["1"].cash == 95 and A.slots(p)["1"].served == 4 and not A.slots(p)["2"], "the picker knows slot 1")
		two.profile.cash, two.profile.voices = 7, nil
		spawn(A.save, p, two.profile, true)
		run(5)
		assert(cloud.u_7_s2.cash == 7 and cloud.u_7.cash == 95, "each slot under its own key")
		local B = newServer()
		local q, again = join(B)
		run(5)
		assert(B.slotOf(q) == 2 and again.profile.cash == 7 and again.profile.voices == nil, "back in the slot played last, settings as they were left")
		spawn(B.save, q, again.profile, true)
		run(5)
		q, again = join(B, nil, 5)
		run(5)
		assert(again.profile.off and not again.profile.off.pores and again.profile.tracksOff.music_towel, "and on again in slot 1 too")
		assert(B.slotCount(q) == 4 and B.slotOf(q) == 1 and again.profile.cash == 95 and not cloud.u_7_s5, "nobody gets a slot they do not have")
		local done
		spawn(function() done = { B.delete(q, 1), B.delete(q, 2) } end)
		run(30)
		assert(done and done[1] == false and done[2] == true, "never the open save")
		assert(cloud.u_7.cash == 95 and cloud.u_7_s2.cash == 0 and cloud.u_7_s2.lock == nil, "slot 2 is a new salon again")
		assert(not B.slots(q)["2"] and B.slots(q)["1"], "and gone from the picker")
	end)
	check("server/Save: the pass opens slots 5 to 8, and what is in them stays when it is gone", function()
		cloud, down = { u_7 = { cash = 80, served = 4 }, a_7 = { last = 1 } }, false
		local function visit(owns, slot) -- one session on a server of its own
			local S = newServer({ owns = function() return owns end })
			local p, got = join(S, nil, slot)
			run(5)
			return S, p, got.profile, function()
				spawn(S.save, p, got.profile, true)
				run(5)
			end
		end
		local S, p, six, leave = visit(true, 6)
		assert(S.slotCount(p) == 8 and S.slotOf(p) == 6 and six.cash == 0, "slot 6 is theirs")
		six.cash, six.timeStone = 44, true
		leave()
		S, p, six, leave = visit(nil) -- Roblox does not say
		assert(S.slotOf(p) == 6 and S.slotCount(p) == 6 and six.cash == 44 and six.timeStone == true, "nobody is put out of their salon by an outage")
		leave()
		local one
		S, p, one, leave = visit(nil, 5)
		assert(S.slotOf(p) == 1 and not cloud.u_7_s5, "an outage cannot open another paid slot")
		leave()
		cloud.a_7.last = 6
		S, p, one, leave = visit(false)
		assert(S.slotOf(p) == 1 and S.slotCount(p) == 4 and one.cash == 80 and one.timeStone == nil and cloud.u_7_s6.cash == 44, "without it: slot 1, and slot 6 waits")
		leave()
	end)
	check("server/Save: a co-op slot needs no pass, keeps its own till and is where a rejoin returns, even in an outage", function()
		for _, owns in { "no", "outage" } do
			cloud, down = { u_7 = { cash = 80, served = 4 }, a_7 = { last = 1 } }, false
			local net = { owns = function() return if owns == "no" then false else nil end }
			local A = newServer(net)
			local p, got = join(A, nil, 9)
			run(5)
			assert(A.slotOf(p) == 9 and got.profile.cash == 0 and A.slotCount(p) == 4, "opened, and no extra solo slots")
			spawn(A.daily, p, 100, 35)
			spawn(A.purchase, p, "r9", 500, 9)
			run(2)
			spawn(A.save, p, got.profile, true) -- (gone before either reached the till)
			run(5)
			assert(cloud.u_7_s9 and not cloud.u_7_s9.lock and cloud.u_7.cash == 80 and cloud.a_7.last == 9 and cloud.a_7.slots["9"], "under its own key; slot 1 untouched")
			local B = newServer(net)
			local q, again = join(B)
			run(5)
			assert(B.slotOf(q) == 9 and again.profile.cash == 535, "back in it, with what was bought and earned there")
			again.profile.cash = 540
			spawn(B.save, q, again.profile, true)
			run(5)
			q, again = join(B, nil, 5)
			run(5)
			assert(B.slotOf(q) == 1 and again.profile.cash == 80 and not cloud.u_7_s5, "paid slots stay locked")
			assert(B.slots(q)["9"].cash == 540 and cloud.a_7.bought["9"] == 535, "its line and what it was paid survive the other salon")
			local done
			spawn(function() done = B.delete(q, 9) end)
			run(5)
			assert(done == true and not B.slots(q)["9"] and cloud.u_7_s9.cash == 0 and cloud.u_7.cash == 80, "and it can be thrown away")
		end
	end)
	check("server/Save: after a visit to a server without co-op slots, the next purchase in one is still paid", function()
		-- that server dropped bought["9"] and the slot's line, and sent them back to slot 1
		cloud, down = { u_7_s9 = { cash = 40, day = 12, served = 30, kit = 2, claimed = 500 }, a_7 = { last = 1, receipts = { "r1" }, bought = {}, slots = {} } }, false
		local A = newServer()
		local p, got = join(A, nil, 9)
		run(5)
		assert(got.profile.cash == 40 and got.profile.day == 12, "the save is as it was, and nothing is paid twice")
		spawn(A.purchase, p, "r2", 500, 9)
		run(2)
		assert(A.claim(p, got.profile) == 500 and got.profile.cash == 540, "bought cash arrives")
		cloud = {}
	end)
	check("server/Save: closing a paid slot retries an outstanding daily bonus before handoff", function()
		cloud, down = { a_7 = { last = 8 } }, false
		local A = newServer({ owns = function() return true end })
		local p, got = join(A)
		run(2)
		down = true
		spawn(A.daily, p, 100, 35)
		run(12) -- all four attempts failed
		spawn(A.save, p, got.profile, true)
		down = false
		run(15)
		local B = newServer({ owns = function() return true end })
		local q, again = join(B)
		run(3)
		assert(B.slotOf(q) == 8 and again.profile.cash == 35 and cloud.a_7.paidDay == 100, "the daily is waiting in slot 8")
		assert(not cloud.a_7.bought["1"] and B.claim(q, again.profile) == 0, "only once, in the original salon")
	end)
	check("server/Save: the daily bonus is paid once per account and day: not after a rejoin, nor in another slot, nor lost in a crash", function()
		cloud, down = {}, false
		local A = newServer()
		local p, got = join(A)
		run(5)
		local function daily(server, who, day)
			local out
			spawn(function()
				out = server.daily(who, day, 30)
			end)
			run(1)
			return out
		end
		assert(daily(A, p, 100) and A.claim(p, got.profile) == 30 and got.profile.cash == 30, "the first shift of the day")
		assert(not daily(A, p, 100) and A.claim(p, got.profile) == 0, "not the second")
		local B = newServer() -- (A dies before the slot was saved)
		local q, again = join(B)
		run(300)
		assert(again.profile and again.profile.cash == 30 and not daily(B, q, 100), "still theirs, once: " .. tostring(again.profile and again.profile.cash))
		spawn(B.save, q, again.profile, true)
		run(5)
		q, again = join(B, nil, 2)
		run(5)
		assert(B.slotOf(q) == 2 and again.profile.cash == 0 and not daily(B, q, 100) and not daily(B, q, 99), "another slot, the same day")
		assert(daily(B, q, 101) and B.claim(q, again.profile) == 30, "tomorrow, in whatever slot")
	end)
	check("server/Save: a teleport that overlaps release sees the latest House Rules", function()
		cloud, down = {}, false
		local A, B = newServer(), newServer()
		local p, got = join(A)
		run(2)
		got.profile.off = { pores = true }
		got.profile.cash = 50
		spawn(A.save, p, got.profile, true)
		run(0.05)
		local _, again = join(B)
		run(10)
		assert(again.profile.cash == 50 and again.profile.off and again.profile.off.pores, "a handoff must keep the content switches")
	end)
	check("server/Save: switching slots waits out an outage writing the account at release", function()
		cloud, down = {}, false
		local A = newServer()
		local p, got = join(A)
		run(2)
		got.profile.voices, got.profile.cash = false, 75
		spawn(A.save, p, got.profile, true)
		run(0.25) -- the profile made it, the account write did not
		down = true
		local _, again = join(A, nil, 2)
		run(20)
		down = false
		run(20)
		assert(again.profile.voices == false and cloud.a_7.slots["1"].cash == 75 and not cloud.u_7.lock, "account changes survived the outage")
	end)
	check("server/Save: an outage between the slot and the account record loses neither", function()
		cloud, down = { u_7 = { cash = 80, receipts = { "old" }, voices = false } }, false
		local net = {}
		local A = newServer(net)
		local p, got = join(A)
		run(0.45) -- both are read and slot 1 is locked; the account is not written yet
		assert(cloud.u_7.lock and not cloud.a_7 and not got.profile, "test setup")
		net.down = true
		run(30)
		assert(not got.profile, "not without the account: old receipts would pay again")
		net.down = false
		run(30)
		assert(got.profile.cash == 80 and got.profile.voices == false and cloud.a_7.receipts[1] == "old", "and then all of it")
		p.Parent = nil
	end)

	check("cash value: extra cash per Robux uses the smallest pack and rounds down", function()
		local bonus, best = Config.cashValue({25, 60, 150, 350})
		assert(not bonus[1] and bonus[2] == 16 and bonus[3] == 33 and bonus[4] == 42 and best == 4)
	end)
	check("cash value: regional prices can change the winner, even with identical rounded percentages", function()
		local bonus, best = Config.cashValue({25, 80, 149, 373})
		assert(not bonus[2] and bonus[3] == 34 and bonus[4] == 34 and best == 3)
	end)
	check("cash value: equal best rates or no improvement have no badge", function()
		assert(not select(2, Config.cashValue({25, 60, 150, 375})))
		assert(not select(2, Config.cashValue({25, 80, 210, 520})))
	end)
	check("cash value: no claims on an incomplete or invalid price list", function()
		for _, prices in {{25, 60}, {false, 60, 150, 350}, {25, 0, 150, 350}} do
			local bonus, best = Config.cashValue(prices)
			assert(next(bonus) == nil and not best)
		end
	end)

	-- server/Purchases on the real Save: every way a Robux purchase can be interrupted, against the same fake store.
	local PACK = Config.CASH_PACKS[2]
	local function shopServer(net)
		local save, profiles, here = newServer(net), {}, {}
		local closed -- the server's PromptProductPurchaseFinished
		local came = {} -- its PlayerAdded
		local market = { windows = {}, PromptProductPurchaseFinished = { Connect = function(_, f) closed = f end } }
		function market:PromptProductPurchase(_, product)
			table.insert(self.windows, product)
		end
		local told = {} -- toasts, in order
		local services = {
			MarketplaceService = market,
			MessagingService = { PublishAsync = function() end, SubscribeAsync = function() end },
			Players = { GetPlayerByUserId = function(_, id) return here[id] end, GetNameFromUserIdAsync = function(_, id) return "user" .. id end,
				PlayerAdded = { Connect = function(_, f) table.insert(came, f) end }, GetPlayers = function() return {} end },
			ReplicatedStorage = { Shared = { Config = Config, Slots = loaded["shared/Slots"] } },
		}
		local sales = {}
		local parent = { Save = save, Analytics = { cash = function() end, sold = function(_, id) table.insert(sales, id) end } }
		local env = setmetatable({
			game = { GetService = function(_, name) return services[name] end },
			script = { Parent = parent },
			require = function(m) return m end,
			task = { wait = function(s) coroutine.yield(s) end, spawn = spawn },
			warn = function() end,
			os = { clock = function() return clock end, time = function() return math.floor(clock) end },
			Enum = { ProductPurchaseDecision = { PurchaseGranted = "granted", NotProcessedYet = "open" }, ProductPurchaseChannel = { AdReward = "ad", InExperience = "shop" } },
		}, { __index = _G })
		for name, source in { GiftShop = GIFTSHOP_SOURCE, PromoCodes = PROMOCODES_SOURCE } do
			local m = assert(loadstring(source, "=server/" .. name))
			setfenv(m, env)
			parent[name] = m()
		end
		local fn = assert(loadstring(PURCHASES_SOURCE, "=server/Purchases"))
		setfenv(fn, env)
		local remotes = { Shop = { FireClient = function(_, _, kind, text)
			if kind == "toast" then table.insert(told, text) end
		end }, Gift = {}, Redeem = {} }
		fn().start(remotes, profiles)
		local s = { told = told, sales = sales, remotes = remotes, market = market, closed = function(product, bought) closed(7, product, bought) end }
		function s.join()
			local p, got = join(save)
			here[7] = p
			for _, f in came do
				spawn(f, p)
			end
			spawn(function() -- as Shift.onPlayer does
				while not got.profile do
					coroutine.yield(0.1)
				end
				profiles[p] = got.profile
			end)
			return p
		end
		function s.leave(p) -- as Shift.onLeave does
			local prof = profiles[p]
			p.Parent, profiles[p], here[7] = nil, nil, nil
			spawn(save.save, p, prof, true)
		end
		function s.switch(p, slot) -- as Shift.switch does
			local prof = profiles[p]
			profiles[p] = nil
			spawn(save.save, p, prof, true)
			spawn(function()
				profiles[p] = save.load(p, function() end, slot)
			end)
		end
		function s.cash(p)
			return profiles[p] and profiles[p].cash
		end
		function s.profile(p)
			return profiles[p]
		end
		function s.round(p) -- Shift's save every minute
			spawn(save.save, p, profiles[p])
		end
		function s.receipt(id, product, channel)
			local r = {}
			spawn(function()
				r.answer = market.ProcessReceipt({ PlayerId = 7, ProductId = product or PACK.product, PurchaseId = id, ProductPurchaseChannel = channel or "shop" })
			end)
			return r
		end
		function s.ask(remote, ...) -- a client's InvokeServer
			local r, args = {}, table.pack(...)
			spawn(function()
				r.done = table.pack(remotes[remote].OnServerInvoke(here[7], table.unpack(args, 1, args.n)))
			end)
			return r
		end
		return s
	end
	-- server/Daily on the real Save: the punch card and the doorstep against the same fake store. s.days moves its calendar.
	local function dailyServer(sameSave)
		local save = sameSave or newServer()
		local s = { save = save, told = {}, days = 0, staff = 1 }
		local Room = { profiles = {}, profile = function() end, face = function(p) return s.visiting or s.profiles[p] end }
		s.profiles = Room.profiles
		local remotes = { Daily = {}, Shop = { FireClient = function(_, _, kind, view, got, away)
			if kind == "daily" then
				table.insert(s.told, { view = view, got = got, away = away })
			end
		end } }
		local MC = loaded["shared/MetaConfig"]
		local ready = {}
		local shared = { Config = Config, Net = { get = function() return remotes end }, Orders = Orders, Daily = loaded["shared/Daily"], Slots = loaded["shared/Slots"], Stylist = loaded["shared/Stylist"] }
		local parent = { Save = save, Room = Room, Analytics = { cash = function() end }, Meta = { memory = function(prof)
			if not ready[prof] then
				prof.meta, ready[prof] = MC.sanitize(prof.meta or {}), true
			end
			return prof.meta
		end } }
		local fn = assert(loadstring(DAILY_SOURCE, "=server/Daily"))
		setfenv(fn, setmetatable({
			game = { GetService = function() return { Shared = shared } end },
			script = { Parent = parent }, require = function(m) return m end, warn = function() end,
			task = { wait = function(t) coroutine.yield(t) end, spawn = spawn },
			os = { clock = function() return clock end, time = function() return (20000 + s.days) * 86400 + math.floor(clock) % 80000 end },
		}, { __index = _G }))
		s.daily = fn()
		s.daily.multiplier = function() return s.staff end
		s.daily.start()
		function s.join(slot)
			local p, got = join(save, nil, slot)
			p.GetAttribute = function(_, name) return if name == "StaffGift" then "disabled" else nil end
			p.SetAttribute = function(_, name, v) p[name] = v end
			spawn(function() -- as Shift.open does
				while not got.profile do
					coroutine.yield(0.1)
				end
				s.profiles[p] = got.profile
				s.daily.collect(p, got.profile)
			end)
			run(3)
			return p, got.profile
		end
		function s.press(p)
			return remotes.Daily.OnServerInvoke(p, "stay")
		end
		function s.leave(p)
			local prof = s.profiles[p]
			p.Parent, s.profiles[p] = nil, nil
			spawn(save.save, p, prof, true)
			run(3)
		end
		function s.ask(p, action)
			local r = {}
			spawn(function() r.view, r.gift, r.why = remotes.Daily.OnServerInvoke(p, action) end)
			run(3)
			return r
		end
		return s
	end
	local function regular(over) -- somebody past the first lesson
		local data = { cash = 0, served = 9, unlocked = { starter = true }, day = 3, kit = 2 }
		for k, v in over or {} do
			data[k] = v
		end
		return data
	end
	local BONUS = Config.dailyBonus(1)
	check("server/Daily: one hole a day for the account: not again after a rejoin, a server hop, in another slot or for a double press", function()
		cloud, down = { u_7 = regular(), u_7_s2 = regular() }, false
		local A = dailyServer()
		local p, prof = A.join()
		assert(A.ask(p, "get").view.punched == 0 and prof.cash == 0, "looking pays nothing")
		spawn(A.daily.punch, p)
		A.ask(p, "punch")
		run(2)
		assert(prof.cash == BONUS and #A.told == 1 and A.told[1].got.hole == 1 and not A.told[1].away, "paid once")
		assert(cloud.a_7.daily.n == 1 and cloud.a_7.bought["1"] == BONUS and cloud.u_7.cash == BONUS and cloud.u_7.claimed == BONUS, "written")
		A.ask(p, "punch")
		A.leave(p)
		local B = dailyServer()
		local q, again = B.join()
		assert(B.ask(q, "get").view.done, "the other server knows")
		B.ask(q, "punch")
		B.leave(q)
		local r, second = B.join(2)
		B.ask(r, "punch")
		assert(again.cash == BONUS and second.cash == 0 and #B.told == 0 and cloud.a_7.daily.n == 1, "nor in another slot")
		-- past midnight UTC while they play, visiting a friend: the next hole, into their own salon
		B.days, B.visiting = 1, {}
		B.ask(r, "punch")
		assert(second.stamps == 1 and second.perks == 1 and B.told[1].got.hole == 2 and B.told[1].away, "a gift box stamp for the slot that was open")
		B.days, B.staff = 9, 1.1 -- a week away: the card waited; Staff get a little more
		B.ask(r, "punch")
		assert(second.cash == math.round(BONUS * 1.5 * 1.1) and cloud.a_7.daily.n == 3, "the third hole")
		B.leave(r)
		cloud = {}
	end)
	check("server/Daily: two devices at once, the account pays one", function()
		cloud, down = { u_7 = regular(), u_7_s2 = regular() }, false
		local A, B = dailyServer(), dailyServer()
		local p, one = A.join(1)
		local q, two = B.join(2)
		spawn(A.daily.punch, p)
		spawn(B.daily.punch, q)
		run(3)
		assert(one.cash + two.cash == BONUS and cloud.a_7.daily.n == 1 and #A.told + #B.told <= 2)
		cloud = {}
	end)
	check("server/Daily: the first lesson, a demo and a test slot get no card", function()
		cloud, down = { u_7 = { served = 0 } }, false
		local A = dailyServer()
		local p, prof = A.join()
		assert(A.ask(p, "get").view == nil)
		A.ask(p, "punch")
		assert(prof.cash == 0 and cloud.a_7.daily.n == 0, "not before the lesson")
		prof.served = 4 -- the first day is over: NEXT DAY punches
		spawn(A.daily.punch, p)
		run(2)
		assert(prof.cash == BONUS)
		A.days = 1
		for _, mark in { "demo", "testSlot" } do
			prof[mark] = true
			assert(A.ask(p, "get").view == nil and A.ask(p, "open").view == nil)
			A.ask(p, "punch")
			prof[mark] = nil
		end
		assert(prof.stamps == 0 and cloud.a_7.daily.n == 1, "nothing real in a test salon")
		cloud = {}
	end)
	check("server/Daily: an outage loses no day and pays none twice, here or on the way out", function()
		cloud, down = { u_7 = regular() }, false
		local A = dailyServer()
		local p, prof = A.join()
		down = true
		A.ask(p, "punch")
		run(40)
		A.ask(p, "punch")
		assert(prof.cash == 0 and #A.told == 0, "nothing before it is written")
		A.days = 1 -- midnight during the outage
		A.ask(p, "punch")
		down = false
		run(40)
		assert(prof.cash == BONUS and prof.stamps == 1 and cloud.a_7.daily.n == 2, "both days came through")
		A.days = 2
		down = true
		A.ask(p, "punch")
		A.leave(p)
		run(30)
		down = false
		run(30)
		assert(cloud.a_7.daily.n == 3 and cloud.u_7.lock == nil, "the last save booked it")
		local _, back = dailyServer().join()
		assert(back.cash == BONUS + math.round(BONUS * 1.5) and back.stamps == 1, "and the slot has it at the next visit")
		cloud = {}
	end)
	check("server/Daily: a crash between the account and the slot loses neither Stamps nor the seventh hole", function()
		cloud, down = { u_7 = regular(), a_7 = { v = 1, last = 1, daily = { day = 19999, n = 6, stamps = { ["1"] = 3 } } } }, false
		cloud.u_7.perks, cloud.u_7.stamps = 1, 1
		local A = dailyServer()
		local p, prof = A.join()
		assert(prof.stamps == 3 and prof.perks == 3, "two were still due")
		A.ask(p, "punch")
		local id = A.told[1].got.id
		assert(A.told[1].view.punched == 7 and prof.meta.owned[id], "the week's piece")
		cloud.u_7 = regular() -- the slot as it was before all that
		local _, back = dailyServer().join() -- (this server never saved: its lock went with it)
		run(3)
		assert(back.meta.owned[id] and back.stamps == 3, "taken again from the account")
		cloud = {}
	end)
	local NEED, GIFT = Config.STAY.secs, Config.STAY.times * BONUS
	local function stayed(s, p) -- has it been offered, and what does a press give?
		return p.StayAt, s.ask(p, "stay").view
	end
	check("server/Daily: the playtime gift: after 15 minutes, once, not again after a rejoin, a server hop or in another slot", function()
		cloud, down = { u_7 = regular(), u_7_s2 = regular() }, false
		local A = dailyServer()
		local p, prof = A.join()
		local at, cash = stayed(A, p)
		assert(at and not cash and prof.cash == 0 and p.StayCash == GIFT, "not yet, whatever the client says; and it says what is in it")
		run(600)
		A.leave(p)
		assert(cloud.a_7.stay.secs >= 600 and cloud.a_7.stay.secs < 620, "ten minutes kept: " .. cloud.a_7.stay.secs)
		local B = dailyServer()
		local q, again = B.join()
		assert(not B.ask(q, "stay").view, "ten minutes are not enough")
		run(NEED - 640)
		assert(not B.ask(q, "stay").view, "nor nearly fifteen")
		run(60)
		local one, two = {}, {}
		local press = function(r) spawn(function() r.view = B.press(q) end) end
		press(one)
		press(two)
		run(3)
		assert((one.view == GIFT) ~= (two.view == GIFT) and not (one.view and two.view) and again.cash == GIFT, "a double press pays once")
		assert(cloud.a_7.stayDay == 20000 and cloud.a_7.bought["1"] == GIFT and cloud.u_7.cash == GIFT and q.StayAt == nil, "written, and gone from the screen")
		run(NEED + 10)
		local offered, more = stayed(B, q)
		assert(not offered and not more, "not a second one the same day")
		B.leave(q)
		local C = dailyServer()
		local r, other = C.join(2)
		run(NEED + 10)
		offered, more = stayed(C, r)
		assert(not offered and not more and other.cash == 0, "nor in another slot on another server")
		C.days = 1
		run(5)
		assert(r.StayAt and not C.ask(r, "stay").view, "tomorrow it counts from nothing")
		run(NEED + 5)
		assert(C.ask(r, "stay").view == GIFT and other.cash == GIFT, "and opens again")
		C.leave(r)
		cloud = {}
	end)
	check("server/Daily: the playtime gift: two devices, an outage, a crash and midnight pay it once", function()
		cloud, down = { u_7 = regular(), u_7_s2 = regular() }, false
		local A, B = dailyServer(), dailyServer()
		local p, one = A.join(1)
		local q, two = B.join(2)
		run(NEED + 5)
		spawn(function() A.press(p) end)
		spawn(function() B.press(q) end)
		run(3)
		assert(one.cash + two.cash == GIFT and cloud.a_7.stayDay == 20000, "two devices")
		A.leave(p)
		B.leave(q)
		-- a ready one waits past midnight; the store is down when it is opened, and again as they leave
		cloud = { u_7 = regular() }
		A = dailyServer()
		p, one = A.join()
		run(NEED + 5)
		A.days = 1
		run(3)
		assert(p.StayAt, "ready at midnight")
		down = true
		spawn(function() A.press(p) end)
		run(40)
		spawn(function() A.press(p) end)
		run(40)
		assert(one.cash == 0, "nothing before it is written")
		A.leave(p)
		run(30)
		down = false
		run(30)
		assert(cloud.a_7.stayDay == 20001 and cloud.a_7.bought["1"] == GIFT, "the last save booked it, once")
		B = dailyServer()
		B.days = 1
		q, two = B.join()
		run(NEED + 5)
		local offered, more = stayed(B, q)
		assert(two.cash == GIFT and not offered and not more, "it is in the till, and there is no second one")
		cloud = {}
	end)
	check("server/Daily: no playtime gift in the first lesson, a demo or a test slot", function()
		cloud, down = { u_7 = { served = 0 } }, false
		local A = dailyServer()
		local p, prof = A.join()
		run(NEED + 5)
		local offered, more = stayed(A, p)
		assert(not offered and not more and prof.cash == 0, "the lesson")
		prof.served = 4
		for _, mark in { "demo", "testSlot" } do
			prof[mark] = true
			assert(not A.ask(p, "stay").view)
			prof[mark] = nil
		end
		run(2)
		assert(p.StayAt and A.ask(p, "stay").view == GIFT, "the lesson's minutes count")
		cloud = {}
	end)
	check("server/Daily: a present is opened once a day, and what is owned is not given again", function()
		cloud, down = { u_7 = regular({ meta = { regs = { kevin = { hearts = 6, visits = 3 } } } }) }, false
		local A = dailyServer()
		local p, prof = A.join()
		while not A.ask(p, "get").view.from do
			A.days += 1
		end
		down = true
		local stuck = A.ask(p, "open")
		run(20)
		assert(stuck.why and not stuck.gift and stuck.view.from == "kevin", "store down: it stays on the doorstep")
		down = false
		local one, two = {}, {}
		one = A.ask(p, "open")
		two = A.ask(p, "open")
		assert(one.gift.from == "kevin" and not one.view.from and not two.gift and cloud.a_7.daily.gift == 20000 + A.days, "one a day")
		local seen = {}
		for _ = 1, 90 do
			A.days += 1
			local had, cash = table.clone(prof.furniture), prof.cash
			local r = A.ask(p, "open")
			if r.gift then
				seen[r.gift.kind] = true
				if r.gift.kind == "decor" then
					assert(not had[r.gift.id] and prof.furniture[r.gift.id] == 1, "a new one")
				else
					assert(r.gift.kind == "cash" and prof.cash == cash + r.gift.cash, "cash, and no treat without a pet")
				end
			end
		end
		assert(seen.decor and seen.cash)
		cloud = {}
	end)
	check("server/GiftShop: who a gift is for is saved before the window, delivered once, granted after both writes", function()
		cloud, down = {}, false
		local GIFT = Config.CASH_PACKS[1]
		local A = shopServer()
		local p = A.join()
		p.Name, p.GetAttribute = "Pip", function() return nil end
		run(2)
		local none = A.receipt("g0", GIFT.gift)
		run(2)
		assert(none.answer == "granted" and cloud.a_7.sent.g0 == 7 and A.cash(p) == GIFT.cash and not cloud.a_9, "nobody picked: the buyer has it")
		local self = A.ask("Gift", "pick", 7, GIFT.gift)
		run(2)
		assert(self.done[1] == false, "not for yourself")
		run(2)
		local pick = A.ask("Gift", "pick", 9, GIFT.gift)
		run(2)
		assert(pick.done[1] == true and cloud.a_7.giftFor[tostring(GIFT.gift)] == 9, "saved before the window opens")
		down = true
		local r = A.receipt("g1", GIFT.gift)
		run(30)
		assert(not r.answer and not cloud.a_9, "store down: not granted")
		down = false
		run(20)
		assert(r.answer == "granted" and cloud.a_7.sent.g1 == 9 and cloud.a_9.bought["1"] == GIFT.cash and cloud.a_9.unvisited, "delivered, then granted")
		assert(A.cash(p) == GIFT.cash and next(cloud.a_7.giftFor) == nil, "the buyer's till is not touched; the pick is used up")
		local again = A.receipt("g1", GIFT.gift)
		run(5)
		assert(again.answer == "granted" and cloud.a_9.bought["1"] == GIFT.cash and #cloud.a_9.news == 1, "a receipt that comes again pays nothing more")
		assert(string.find(A.told[#A.told], "user9", 1, true), "the buyer hears who got it")
		-- a pass they already have is refused before the window
		A.market.UserOwnsGamePassAsync = function() return false end
		cloud.a_9.passes = { boombox = true }
		local owned = A.ask("Gift", "pick", 9, Config.PASS_GIFTS[2].product)
		run(2)
		assert(owned.done[1] == false and string.find(owned.done[2], "already"), "already theirs")
	end)
	check("server/GiftShop: a second pick never takes the first one's gift, and nobody stays unable to send", function()
		cloud, down = {}, false
		local GIFT, OTHER = Config.CASH_PACKS[1], Config.CASH_PACKS[2]
		local k = tostring(GIFT.gift)
		local function buyer(A)
			local p = A.join()
			p.Name, p.GetAttribute = "Pip", function() return nil end
			run(2)
			return p
		end
		local function pick(A, uid, product)
			run(1.5)
			local r = A.ask("Gift", "pick", uid, product or GIFT.gift)
			run(2)
			return r.done[1], r.done[2]
		end
		local A = shopServer()
		local p = buyer(A)
		-- Alice (9) is paid for, the store is down, and Bob (10) is picked before her receipt binds
		assert(pick(A, 9) and #A.market.windows == 1 and A.market.windows[1] == GIFT.gift, "the server opens the window")
		assert(not pick(A, 10) and cloud.a_7.giftFor[k] == 9, "not while her window is up")
		down = true
		local r = A.receipt("alice", GIFT.gift)
		A.closed(GIFT.gift, true)
		run(3)
		A.closed(GIFT.gift, false) -- (an event out of order frees nothing)
		down = false
		assert(not pick(A, 10) or r.answer == "granted", "not before her receipt is bound")
		run(30)
		assert(r.answer == "granted" and cloud.a_9.bought["1"] == GIFT.cash and cloud.a_7.sent.alice == 9, "Alice has hers")
		cloud.a_10 = nil
		assert(pick(A, 10), "bound: the next gift")
		A.closed(GIFT.gift, true)
		local r2 = A.receipt("bob", GIFT.gift)
		run(5)
		assert(r2.answer == "granted" and cloud.a_10.bought["1"] == GIFT.cash and cloud.a_9.bought["1"] == GIFT.cash, "and Bob his")
		-- closed unpaid: free at once, for anybody
		assert(pick(A, 9))
		A.closed(GIFT.gift, false)
		assert(pick(A, 10) and cloud.a_7.giftFor[k] == 10, "called off")
		assert(pick(A, 9, OTHER.gift), "another gift has a window of its own")
		-- two picks at once are one
		A.closed(GIFT.gift, false)
		run(2)
		local one = A.ask("Gift", "pick", 9, GIFT.gift)
		run(0.05)
		local two = A.ask("Gift", "pick", 10, GIFT.gift)
		run(3)
		assert(one.done[1] and not two.done[1] and cloud.a_7.giftFor[k] == 9, "two picks at once")
		-- paid, and the server dies before the receipt: the next one gets it at the join, before anybody else can be picked
		A.closed(GIFT.gift, true)
		A.leave(p)
		run(3)
		local B = shopServer()
		p = buyer(B)
		local ok, why = pick(B, 10)
		assert(not ok and string.find(why, "Checking"), "not known here yet")
		local late = B.receipt("late", GIFT.gift)
		run(5)
		assert(late.answer == "granted" and cloud.a_7.sent.late == 9, "still Alice's")
		-- the window's end was never heard: rejoining frees it
		assert(pick(B, 9) and not pick(B, 10))
		B.leave(p)
		run(3)
		local C = shopServer()
		p = buyer(C)
		assert(not pick(C, 10))
		run(60)
		assert(pick(C, 10) and cloud.a_7.giftFor[k] == 10, "no receipt came: free again")
		-- a store that says no leaves nothing locked
		C.closed(GIFT.gift, false)
		down = true
		local failed = C.ask("Gift", "pick", 9, GIFT.gift)
		run(30)
		down = false
		assert(failed.done[1] == false and pick(C, 9), "tried again")
		C.leave(p)
		run(3)
	end)
	check("server/PromoCodes: a code pays once per account, over every slot, and only after it is stored", function()
		cloud, down = {}, false
		local A = shopServer()
		local p = A.join()
		p.GetAttribute = function() return nil end
		run(2)
		local wrong = A.ask("Redeem", "nope")
		run(3)
		assert(wrong.done[1] == false and A.cash(p) == 0, "an unknown code pays nothing")
		down = true
		local r = A.ask("Redeem", " welcome ")
		run(30)
		assert(r.done and r.done[1] == false and A.cash(p) == 0, "store down: nothing paid")
		down = false
		run(3)
		r = A.ask("Redeem", "WelCome")
		run(3)
		local paid = A.cash(p)
		assert(r.done[1] == true and paid > 0 and cloud.a_7.codes.WELCOME, "redeemed, any case")
		A.switch(p, 2)
		run(5)
		r = A.ask("Redeem", "WELCOME")
		local quick = A.ask("Redeem", "WELCOME")
		run(3)
		assert(r.done[1] == false and string.find(r.done[2], "already") and A.cash(p) == 0, "not again in another slot")
		assert(quick.done[1] == false and string.find(quick.done[2], "Wait"), "rate limited")
	end)
	check("server/Purchases: paid once, acknowledged only when the store has it", function()
		cloud, down = {}, false
		local A = shopServer()
		local p = A.join()
		local early, junk = A.receipt("one"), A.receipt("junk", 1) -- a receipt from the last visit is there before the profile
		assert(junk.answer == "open", "an unknown product is never acknowledged")
		assert(not early.answer, "waits for the profile")
		run(2)
		assert(early.answer == "granted" and cloud.a_7.receipts[1] == "one" and cloud.a_7.bought["1"] == PACK.cash and cloud.u_7.cash == PACK.cash, "stored, then acknowledged")
		local again, other = A.receipt("one"), A.receipt("two")
		run(2)
		assert(again.answer == "granted" and other.answer == "granted" and cloud.u_7.cash == 2 * PACK.cash, "the same receipt pays once, another one pays")
		down = true
		local r = A.receipt("three")
		run(60)
		assert(not r.answer and A.cash(p) == 2 * PACK.cash and cloud.a_7.bought["1"] == 2 * PACK.cash, "store down: neither paid nor acknowledged")
		down = false
		run(20)
		assert(r.answer == "granted" and A.cash(p) == 3 * PACK.cash and cloud.u_7.cash == 3 * PACK.cash, "both once it is written")
	end)
	check("server/Purchases: leaving, crashing or changing server loses and doubles nothing", function()
		for _, case in { "leaves in an outage", "leaves with saves queued", "crash before the write", "crash between the writes", "crash after the writes" } do
			cloud, down = {}, false
			local net = {}
			local A, B = shopServer(net), shopServer()
			local p = A.join()
			run(2)
			local r
			if case == "leaves with saves queued" then
				A.round(p) -- a write is under way, the purchase queues behind it and the last save overtakes it
				r = A.receipt("x")
				A.leave(p)
				run(2)
				assert(r.answer ~= "granted" or cloud.a_7.bought["1"] == PACK.cash, case)
			elseif case == "leaves in an outage" then
				down = true
				r = A.receipt("x")
				run(20)
				A.leave(p)
				run(60)
				assert(r.answer == "open", case .. ": not acknowledged")
				down = false
			elseif case == "crash before the write" then
				net.down = true
				r = A.receipt("x")
				run(1)
				assert(not r.answer and not cloud.a_7.bought["1"] and not cloud.u_7.cash, case) -- only the lock is stored so far
			else
				r = A.receipt("x")
				local both = case == "crash after the writes"
				run(if both then 1 else 0.25)
				assert(cloud.a_7.bought["1"] == PACK.cash and (cloud.u_7.cash == PACK.cash) == both, case)
				net.down = true -- Roblox never got the answer
			end
			local q = B.join()
			local back = B.receipt("x")
			run(600)
			B.round(q)
			run(5)
			assert(back.answer == "granted" and B.cash(q) == PACK.cash and cloud.u_7.cash == PACK.cash, case .. ": exactly once, got " .. tostring(cloud.u_7.cash))
		end
	end)
	check("server/Purchases: a receipt pays into the slot it was bought in, once over all slots", function()
		cloud, down = { u_7 = { cash = 5, receipts = { "before slots" } } }, false
		local A = shopServer()
		local p = A.join()
		run(2)
		A.switch(p, 2)
		run(5)
		local r, old = A.receipt("x"), A.receipt("before slots")
		run(2)
		assert(r.answer == "granted" and old.answer == "granted" and A.cash(p) == PACK.cash, "paid; one from before there were slots is only acknowledged")
		A.switch(p, 3)
		run(5)
		assert(A.cash(p) == 0, "slot 3 has its own till")
		r = A.receipt("x")
		run(2)
		assert(r.answer == "granted" and A.cash(p) == 0, "the same receipt again: nothing for slot 3")
		-- bought in slot 3 and gone from it before the store answers: slot 3 has it coming
		r = A.receipt("y")
		A.switch(p, 1)
		run(5)
		assert(r.answer == "granted" and A.cash(p) == 5, "slot 1 is left alone")
		A.switch(p, 3)
		run(5)
		assert(A.cash(p) == PACK.cash, "paid where it was bought")
		A.switch(p, 2)
		run(5)
		assert(A.cash(p) == PACK.cash and cloud.u_7.cash == 5 and cloud.u_7_s3.cash == PACK.cash and #cloud.a_7.receipts == 3, "and nowhere twice")
	end)
	check("server/Purchases: the Starter Pack is cash and gloves in one write, once per receipt and per account", function()
		local PACK, ID = Config.STARTER, 424242
		cloud, down = {}, false
		local zero = shopServer()
		zero.join()
		run(2)
		local off = zero.receipt("no", 0)
		local unlisted = zero.receipt("no", ID)
		run(2)
		assert(off.answer == "open" and unlisted.answer == "open" and not cloud.a_7.passes.starterPack, "no product yet: nothing is ever granted")
		Config.CASH_BY_PRODUCT[ID] = PACK
		local ok, why = pcall(function()
			for _, case in { "twice", "outage", "crash after the account", "slot switch" } do
				cloud, down = {}, false
				local net = {}
				local A, B = shopServer(net), shopServer()
				local p = A.join()
				run(2)
				if case == "twice" then
					local r, same = A.receipt("s", ID), A.receipt("s", ID)
					run(3)
					assert(r.answer == "granted" and same.answer == "granted", case)
				elseif case == "outage" then
					down = true
					local r = A.receipt("s", ID)
					run(30)
					assert(not r.answer and A.cash(p) == 0 and not cloud.a_7.passes.starterPack, "nothing before it is stored")
					down = false
					run(20)
					assert(r.answer == "granted", case)
				elseif case == "crash after the account" then
					A.receipt("s", ID)
					run(0.25)
					assert(cloud.a_7.passes.starterPack and cloud.a_7.bought["1"] == PACK.cash and not cloud.u_7.cash, "both in the same write")
					net.down = true
				else
					A.receipt("s", ID)
					A.switch(p, 2)
					run(5)
					assert(A.cash(p) == 0 and cloud.a_7.passes.starterPack, "the cash waits in slot 1, the gloves are the account's")
				end
				if not net.down then
					A.leave(p)
					run(2)
				end
				local q = B.join() -- another server, and the same receipt again
				local back = B.receipt("s", ID)
				run(600)
				if case == "slot switch" then
					B.switch(q, 1)
					run(5)
				end
				assert(back.answer == "granted" and B.cash(q) == PACK.cash and cloud.a_7.passes.starterPack and #cloud.a_7.receipts == 1, case)
				-- a second paid receipt (two devices): Roblox keeps the Robux, so it is worth its cash, never a second pack
				local more = B.receipt("t", ID)
				run(3)
				assert(more.answer == "granted" and B.cash(q) == 2 * PACK.cash and cloud.a_7.passes.starterPack == true, case)
			end
		end)
		Config.CASH_BY_PRODUCT[ID] = nil
		assert(ok, why)
		local worth = Config.CASH_PACKS[1]
		assert(PACK.cash <= 2 * worth.cash and not Config.GIFT_BY_PRODUCT[ID], "no better than two Tip Jars, and not a gift")
	end)
	check("server/Purchases: Nose Plugs from an ad: half an hour, once per receipt, kept through an outage, a rejoin and another slot", function()
		local PLUGS, ID = Config.PLUGS, 515151
		assert(PLUGS.product > 0 or not Config.CASH_BY_PRODUCT[ID], "test setup")
		assert(loaded["shared/Slots"].clean({}).plugs == nil and loaded["shared/Slots"].clean({ plugs = "x" }).plugs == nil, "an old account has none")
		Config.CASH_BY_PRODUCT[ID] = PLUGS
		local ok, why = xpcall(function()
			cloud, down = { u_7 = { cash = 40, day = 3 } }, false -- (a save from before them)
			local A, B = shopServer(), shopServer()
			local p = A.join()
			run(2)
			down = true
			local r = A.receipt("ad", ID)
			run(20)
			assert(not r.answer and not cloud.a_7.plugs, "nothing before it is stored")
			down = false
			run(20)
			local ends = cloud.a_7.plugs
			assert(r.answer == "granted" and ends > clock + PLUGS.plugs - 45 and ends <= clock + PLUGS.plugs, "half an hour from then")
			local same = A.receipt("ad", ID)
			run(3)
			assert(same.answer == "granted" and cloud.a_7.plugs == ends and A.cash(p) == 40, "the same receipt again adds nothing, and there is no cash in it")
			A.switch(p, 2)
			run(5)
			assert(cloud.a_7.plugs == ends, "another slot")
			A.leave(p)
			run(5)
			B.join()
			run(5)
			assert(cloud.a_7.plugs == ends and B.receipt("ad", ID), "a rejoin")
			run(3)
			assert(cloud.a_7.plugs == ends, "and that receipt on another server")
			B.receipt("ad2", ID)
			run(3)
			assert(cloud.a_7.plugs == ends + PLUGS.plugs, "a second ad: on top of what is left")
			assert(A.sales[1] == "nosePlugs" and #B.sales == 2, "bought ones count as sales")
			local before = #B.sales
			B.receipt("ad3", ID, "ad")
			run(3)
			assert(cloud.a_7.plugs == ends + 2 * PLUGS.plugs and #B.sales == before, "an ad pays the same and is no sale")
		end, debug.traceback)
		Config.CASH_BY_PRODUCT[ID] = nil
		assert(ok, why)
	end)
	check("server/Purchases: a bought After Hours play is kept in its slot until it is used, once per receipt", function()
		local PLAY, ID, Rules = Config.AFTER, 434343, loaded["shared/AfterHours"]
		cloud, down = {}, false
		local zero = shopServer()
		zero.join()
		run(2)
		local off = zero.receipt("no", ID)
		run(2)
		assert(PLAY.product > 0 or off.answer == "open" and not cloud.a_7.plays["1"], "no product yet: nothing is granted")
		Config.CASH_BY_PRODUCT[ID] = PLAY
		local ok, why = xpcall(function()
			for _, case in { "twice", "outage", "crash after the account", "slot switch" } do
				cloud, down = { u_7 = { cash = 40, day = 3 } }, false -- (a save from before the minigames)
				local net = {}
				local A, B = shopServer(net), shopServer()
				local p = A.join()
				run(2)
				assert(not Rules.ready(A.profile(p)) and Rules.wait(A.profile(p)) == 1, "an old save gets its first free play at the next closing time")
				Rules.dayDone(A.profile(p))
				Rules.spend(A.profile(p))
				if case == "twice" then
					local r, same = A.receipt("s", ID), A.receipt("s", ID)
					run(3)
					assert(r.answer == "granted" and same.answer == "granted" and A.profile(p).plays == 1 and #A.told == 1, case)
				elseif case == "outage" then
					down = true
					local r = A.receipt("s", ID)
					run(30)
					assert(not r.answer and not A.profile(p).plays and not Rules.ready(A.profile(p)), "nothing before it is stored")
					down = false
					run(20)
					assert(r.answer == "granted", case)
				elseif case == "crash after the account" then
					A.receipt("s", ID)
					run(0.25)
					assert(cloud.a_7.plays["1"] == 1 and not cloud.u_7.plays, case)
					net.down = true
				else
					A.receipt("s", ID)
					A.switch(p, 2)
					run(5)
					assert(not A.profile(p).plays, "slot 2 did not buy it")
				end
				if not net.down then
					A.leave(p)
					run(2)
				end
				local q = B.join()
				local back = B.receipt("s", ID)
				run(600)
				if case == "slot switch" then
					B.switch(q, 1)
					run(5)
				end
				local prof = B.profile(q)
				assert(back.answer == "granted" and prof.plays == 1 and prof.cash == 40 and Rules.ready(prof), case)
				-- used up, and it stays used up; so does the free one
				Rules.spend(prof)
				local turn = Rules.gameFor(prof)
				B.leave(q)
				run(2)
				q = B.join()
				run(2)
				prof = B.profile(q)
				assert(not prof.plays and prof.playsGot == 1 and Rules.wait(prof) == (if case == "crash after the account" then 1 else PLAY.every) and not Rules.ready(prof), case .. ": a rejoin gives nothing back")
				assert(prof.afterLast and Rules.gameFor(prof) == turn, case .. ": the next game's turn is kept")
				-- an older server lost the account's count: the next one bought still counts
				B.leave(q)
				run(2)
				cloud.a_7.plays = nil
				q = B.join()
				B.receipt("t", ID)
				run(5)
				assert(B.profile(q).plays == 1 and B.profile(q).playsGot == 2, case)
			end
		end, debug.traceback)
		Config.CASH_BY_PRODUCT[ID] = nil
		assert(ok, why)
	end)
	check("server/Purchases: retrying an account write after a slot switch still credits the original till", function()
		cloud, down = {}, false
		local A = shopServer()
		local p = A.join()
		run(2)
		down = true
		local receipt = A.receipt("delayed")
		run(11) -- all four writes failed, waiting for the next attempt
		down = false
		A.switch(p, 2)
		run(10)
		assert(receipt.answer == "granted" and A.cash(p) == 0 and cloud.a_7.bought["1"] == PACK.cash, "slot 2 never gets slot 1's purchase")
		A.switch(p, 1)
		run(5)
		assert(A.cash(p) == PACK.cash, "waiting for the buyer in slot 1")
	end)
	check("server/Purchases: a late duplicate after 100 other grants is still just acknowledged", function()
		cloud, down = {}, false
		local A = shopServer()
		local p = A.join()
		run(2)
		A.receipt("delayed acknowledgement")
		for i = 1, 100 do
			run(1)
			A.receipt("later" .. i)
		end
		run(1)
		local again = A.receipt("delayed acknowledgement")
		run(1)
		assert(again.answer == "granted" and A.cash(p) == PACK.cash * 101, "the oldest receipt paid twice")
	end)
	check("server/Save: a save that the last save overtook does not report success", function()
		cloud, down = {}, false
		local A = newServer()
		local p, got = join(A)
		run(1)
		local queued
		spawn(A.save, p, got.profile)
		spawn(function()
			queued = A.save(p, got.profile)
		end)
		spawn(A.save, p, got.profile, true)
		run(5)
		assert(queued == false and cloud.u_7.lock == nil, "skipped is not saved")
	end)

	-- server/Room, Shift, Lobby, Meta and Cards: a whole server on fake remotes, the stub head, one shared set of leaderboards and one
	-- shared memory store of salon codes. room.join() = into the salon of whoever came first, room.alone() = into their own.
	local boards, boardsDown, epoch = {}, false, 100 * 86400 -- (on day 0 every daily reward counts as paid)
	local namesDown = false -- UserService
	local codes, codesDown = {}, false -- [code] = {value, untilT}
	local function signal()
		local fns = {}
		return {
			Connect = function(_, f)
				table.insert(fns, f)
			end,
			fire = function(...)
				for _, f in fns do
					spawn(f, ...)
				end
			end,
		}
	end
	local function seated(p, chair) -- the customer this client sees there: {order, seed, state, visit} or nil
		for i = #p.got, 1, -1 do
			if p.got[i][1] == "customer" and p.got[i][2] == chair then
				return p.got[i][3]
			elseif p.got[i][1] == "enter" then
				return p.got[i][2].chairs[chair] or nil
			end
		end
		return nil
	end
	local function newRoom(job: string?, restless: boolean?, saves) -- optional real server/Reactions and server/Save
		local players, folder, made, closing = {}, {}, { reads = {}, batches = {}, budget = 1000 }, signal() -- made.reads = when a board was read, .batches = the keys of each friends read
		local awards = {} -- attempts by this server only
		local soundDelay = {}
		local group = { owner = 7, calls = 0, members = {}, checks = 0 }
		function folder.FindFirstChild(_, name)
			local r = folder[name]
			if not r then
				r = { OnServerEvent = signal() }
				function r.FireClient(_, p, ...)
					local m = { ... }
					m.from = name
					table.insert(p.got, m)
				end
				folder[name] = r
			end
			r.Parent = folder
			return r
		end
		local remotes = {}
		for _, name in { "Op", "Hands", "Look", "Shop", "Request", "After", "AfterHit", "Staff", "Daily", "Plugs" } do
			remotes[name] = folder:FindFirstChild(name)
		end
		local shared = {
			Furnishings = loaded["shared/Furnishings"], Pets = loaded["shared/Pets"],
			Config = loaded["shared/Config"], Orders = Orders, Patience = loaded["shared/Patience"], BrowCut = loaded["shared/BrowCut"], CustomerState = State, SaveLock = loaded["shared/SaveLock"], Motion = loaded["shared/Motion"], Repairs = loaded["shared/Repairs"], Stylist = loaded["shared/Stylist"], Taste = loaded["shared/Taste"],
			CoverWall = loaded["shared/CoverWall"], Gestures = loaded["shared/Gestures"], ReactionRules = loaded["shared/ReactionRules"], Codes = loaded["shared/Codes"], Modes = loaded["shared/Modes"], Slots = loaded["shared/Slots"], Daily = loaded["shared/Daily"],
			CardStyle = loaded["shared/CardStyle"], MetaConfig = loaded["shared/MetaConfig"], Spectate = loaded["shared/Spectate"], AfterHours = loaded["shared/AfterHours"], CrewGoal = loaded["shared/CrewGoal"], Vip = loaded["shared/Vip"], Surprises = loaded["shared/Surprises"], Callers = loaded["shared/Callers"], Net = { get = function() return remotes end },
			MeshData = { decode = Orders.stubHead }, meshes = { WaitForChild = function() return {} end },
		}
		shared.SalonEvents = setmetatable({ forDay = function() -- made.event = the id of today's; none: ordinary days only
			return loaded["shared/SalonEvents"].byId(made.event or "revenge")
		end }, { __index = function(_, k)
			return if k == "FIRST" and not made.event then math.huge else loaded["shared/SalonEvents"][k]
		end })
		shared.Config = table.clone(shared.Config) -- let badge tests supply IDs without editing the shared catalogue
		function shared.WaitForChild(_, name)
			return shared[name]
		end
		local function openBoard(_, name, scope)
			assert(not boardsDown, "outage")
			local key = name .. (scope or "")
			local board = boards[key] or {}
			boards[key] = board
			local function call(f)
				return function(_, id, arg)
					coroutine.yield(0.2)
					assert(not boardsDown, "outage")
					board[id] = f(board[id], arg)
				end
			end
			return {
				SetAsync = call(function(_, v) return v end),
				IncrementAsync = call(function(old, n) return (old or 0) + n end),
				UpdateAsync = call(function(old, f)
					local new = f(old)
					return if new == nil then old else new
				end),
				BatchGetAsync = function(_, keys)
					assert(not boardsDown and #keys >= 1 and #keys <= 100, "outage, or more keys than Roblox takes")
					made.budget -= #keys
					table.insert(made.batches, #keys)
					local got = {}
					for _, id in keys do
						got[id] = board[id] and { value = board[id] }
					end
					return got
				end,
				GetSortedAsync = function(_, _, size)
					table.insert(made.reads, clock)
					local page = {}
					for id, v in board do
						table.insert(page, { key = id, value = v })
					end
					table.sort(page, function(a, b) return a.value > b.value end)
					return { GetCurrentPage = function() return table.move(page, 1, math.min(size, #page), 1, {}) end }
				end,
			}
		end
		local services = {
			Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayerByUserId = function() end, GetPlayers = function()
				local list = {}
				for p in players do
					table.insert(list, p)
				end
				return list
			end },
			ReplicatedStorage = { Shared = shared, WaitForChild = function() return shared end },
			GroupService = { GetGroupsAsync = function(_, uid)
				group.checks += 1
				local yes = group.members[uid]
				if group.lag then coroutine.yield(group.lag) end
				assert(not group.offline, "membership outage")
				return { { Id = if yes then 1234 else 4321 } }
			end, GetGroupInfoAsync = function(_, id)
				group.calls += 1
				if group.delay then coroutine.yield(group.delay) end
				assert(not group.down and id == 1234, "group unavailable")
				return { Id = id, Owner = group.owner and { Id = group.owner } }
			end },
			DataStoreService = { GetOrderedDataStore = openBoard, GetRequestBudgetForRequestType = function() return made.budget end },
			UserService = { GetUserInfosByUserIdsAsync = function(_, ids)
				assert(not namesDown and #ids <= 50, "outage")
				local infos = {}
				for _, id in ids do
					table.insert(infos, { Id = id, DisplayName = "Display" .. id, Username = "user" .. id })
				end
				return infos
			end },
			RunService = { IsStudio = function() return made.studio == true end },
			PolicyService = { GetPolicyInfoForPlayerAsync = function(_, p)
				coroutine.yield(0.2)
				p.asked = p.policy ~= nil
				assert(p.asked, "outage")
				return { ArePaidRandomItemsRestricted = p.policy, AreAdsAllowed = p.ads == true }
			end },
			AdService = {
				CreateAdRewardFromDevProductId = function(_, id) return id end,
				ShowRewardedVideoAdAsync = function(_, p, reward)
					table.insert(p.adsSeen, reward)
					coroutine.yield(2)
					return p.adEnds
				end,
			},
			MarketplaceService = { GetProductInfoAsync = function(_, id, kind)
				if soundDelay[id] then coroutine.yield(soundDelay[id]) end
				assert(kind == "asset" and id ~= 404404, "no such asset")
				return { AssetTypeId = if id == 1234567 then 1 else 3, Name = "Song " .. id }
			end },
			MemoryStoreService = { GetHashMap = function()
				local function call(f)
					return function(_, key, ...)
						coroutine.yield(0.2)
						assert(not codesDown, "outage")
						if codes[key] and codes[key].untilT <= clock then
							codes[key] = nil
						end
						return f(key, ...)
					end
				end
				return {
					SetAsync = call(function(key, value, ttl) codes[key] = { value = value, untilT = clock + ttl } end),
					GetAsync = call(function(key) return codes[key] and codes[key].value end),
					RemoveAsync = call(function(key) codes[key] = nil end),
					UpdateAsync = call(function(key, f, ttl)
						local value = f(codes[key] and codes[key].value)
						codes[key] = if value ~= nil then { value = value, untilT = clock + ttl } else codes[key]
						return value
					end),
				}
			end },
			TeleportService = { TeleportInitFailed = signal(), TeleportAsync = function(_, place, list, options)
				coroutine.yield(0.2)
				table.insert(made, { place = place, player = list[1], options = options })
			end },
			BadgeService = {
				GetUserBadgesAsync = function(_, uid, ids)
					coroutine.yield(0.2)
					return if table.find(ids, 502) then { { BadgeId = 502 } } else {}
				end,
				AwardBadgeAsync = function(_, uid, id)
					coroutine.yield(0.2)
					table.insert(awards, string.format("%d:%.0f", uid, id))
					assert(id ~= 503, "badge service is down")
					return id ~= 504
				end,
			},
		}
		local nop = function() end
		local lobbyRequest
		local siblings = {
			Save = { save = nop, close = nop, load = function(p, _, slot)
				p.slot = slot or p.slot
				p.saves[p.slot] = p.saves[p.slot] or { cash = 0, unlocked = { starter = true }, stars = 0, served = 5, decor = {} }
				p.profile = p.saves[p.slot]
				if made.prepare then made.prepare(p.profile) end
				p.profile.off = p.profile.off or p.off
				return p.profile, true
			end, paidDay = function(p, field)
				return if p.acc then p.acc[field] else 0
			end, daily = function(p, day, cash, field)
				local slot = p.slot
				coroutine.yield(0.2)
				p.acc = p.acc or shared.Slots.clean(nil)
				return shared.Slots.daily(p.acc, slot, day, cash, field or "paidDay")
			end, claim = function(p, prof) return shared.Slots.claim(p.acc, p.slot, prof) end,
			account = function(uid, _, change) -- (of somebody who has left; those here have p.acc)
				coroutine.yield(0.2)
				made.gone = made.gone or {}
				made.gone[uid] = made.gone[uid] or shared.Slots.clean(nil)
				change(made.gone[uid])
				return made.gone[uid]
			end,
			staffGift = function() return nil, false end, record = function(p) return made.record and made.record(p) end,
			slotOf = function(p) return p.slot end, slotCount = function(p)
				if p.slotsDelay then coroutine.yield(p.slotsDelay) end
				return shared.Slots.count(p.more, p.slot), p.more
			end, slots = function() return {} end, delete = function(p, n) p.deleted = n return true end },
			Reactions = { start = nop, decorate = nop, observe = nop, onReact = nop, onFinish = nop, tip = nop, fits = function() return true end },
			Purchases = { start = nop },
			Passes = { start = nop, testing = function(p) return p.simulated ~= nil end, known = function(p, pass)
				local has = (p.simulated or p.owned or {})[pass] or false
				return if has == "?" then nil else has
			end, simulate = function(p, passes) p.simulated = passes end, owns = function(p, pass) -- p.owned[pass] = nil: no; "?" = Roblox does not say
				if p.simulated then return p.simulated[pass] == true end
				if p.passDelay and p.passDelay[pass] then coroutine.yield(p.passDelay[pass]) end
				local has = (p.owned or {})[pass] or false
				return if has == "?" then nil else has
			end },
		}
		local function load(name, source)
			local fn = assert(loadstring(source, "=server/" .. name))
			setfenv(fn, setmetatable({
				game = { PlaceId = 1, CreatorId = 1234, CreatorType = "group", JobId = job or "here", PrivateServerId = string.match(job or "", "^vip%u") or "", GetService = function(_, s) return services[s] end, BindToClose = function(_, f) closing:Connect(f) end },
				script = { Parent = siblings },
				Instance = { new = function(class)
					local inst = { SetTeleportData = function(o, data) o.data = data end }
					lobbyRequest = if class == "RemoteFunction" then inst else lobbyRequest
					return inst
				end },
				require = function(m) return m end,
				warn = if restless then error else nop,
				task = {
					wait = function(s) return coroutine.yield(s) end,
					spawn = spawn,
					delay = function(s, f)
						spawn(function()
							coroutine.yield(s)
							f()
						end)
					end,
				},
				os = { clock = function() return clock end, time = function() return epoch + math.floor(clock) end },
				Random = RandomShim, Vector3 = V3, Color3 = C3, typeof = typeofShim,
				Enum = { CreatorType = {Group = "group"}, DataStoreRequestType = { OrderedRead = "orderedRead" }, PlayerPresence = { Connected = 1 }, InfoType = { Asset = "asset" }, ShowAdResult = { ShowCompleted = "seen" }, TeleportResult = { GameFull = "full", GameEnded = "ended", GameNotFound = "lost", Unauthorized = "private", Flooded = "busy", Failure = "failure" },
					AnalyticsEconomyFlowType = { Source = "Source", Sink = "Sink" } },
			}, { __index = _G }))
			return fn()
		end
		local events, funnels, guid = {}, {}, 0 -- funnels = everything newer than FirstSalon, SalonDay, SalonShop and SalonExit
		services.HttpService = { GenerateGUID = function() guid += 1 return "guid-" .. guid end }
		services.AnalyticsService = {
			LogFunnelStepEvent = function(_, p, name, id, n, label, fields)
				table.insert(if string.match(name, "^Salon") or name == "FirstSalon" then events else funnels, { name, id, n, label, fields, uid = p.UserId })
			end,
			LogCustomEvent = function(_, p, name, value, fields)
				table.insert(if name == "SalonExit" then events else funnels, { name, value, fields, uid = p.UserId })
			end,
			LogOnboardingFunnelStepEvent = nop,
			LogEconomyEvent = nop,
		}
		siblings.Analytics = load("Analytics", ANALYTICS_SOURCE)
		siblings.Room = load("Room", ROOM_SOURCE)
		siblings.Room.IDLE = math.huge -- (nobody's client reports in here: only the test of that pause wants it)
		siblings.Continue = load("Continue", CONTINUE_SOURCE)
		siblings.Rewind = load("Rewind", REWIND_SOURCE)
		siblings.Boombox = load("Boombox", BOOMBOX_SOURCE)
		siblings.Gifts = load("Gifts", GIFTS_SOURCE)
		siblings.PairGloves = load("PairGloves", PAIRGLOVES_SOURCE)
		siblings.Meta = load("Meta", META_SOURCE)
		siblings.Cards = load("Cards", CARDS_SOURCE)
		siblings.AfterHours = load("AfterHours", AFTERHOURS_SOURCE)
		siblings.NosePlugs = load("NosePlugs", NOSEPLUGS_SOURCE)
		siblings.Reactions = if restless then load("Reactions", REACTIONS_SOURCE) else siblings.Reactions
		local Room, order = siblings.Room, {} -- order = who is on this server, first come first
		local room = { Meta = siblings.Meta, Room = Room, trips = made, TeleportService = services.TeleportService, shutdown = closing.fire, soundDelay = soundDelay }
		room.config, room.awards, room.reactions = shared.Config, awards, siblings.Reactions
		room.events, room.marker = events, remotes.Shop.OnServerEvent.fire
		room.funnels, room.analytics = funnels, siblings.Analytics
		function room.client(p)
			services.Players.LocalPlayer = p
			return load("ClientLobby", CLIENT_LOBBY_SOURCE)
		end
		function room.start()
			siblings.Save = saves or siblings.Save
			siblings.Staff = load("Staff", STAFF_SOURCE)
			room.staff = siblings.Staff
			siblings.Vip = load("Vip", VIP_SOURCE)
			siblings.Surprises = load("Surprises", SURPRISES_SOURCE)
			room.Surprises = siblings.Surprises
			siblings.Callers = load("Callers", CALLERS_SOURCE)
			room.Callers, room.Config = siblings.Callers, shared.Config -- (its own copy)
			for _, ask in { "due", "must" } do
				local real = siblings.Vip[ask]
				siblings.Vip[ask] = function(s, ...) -- room.vip = the Daily VIP comes here too
					return (room.vip or s.vipCall ~= nil) and real(s, ...)
				end
			end
			siblings.CrewGoal = load("CrewGoal", CREWGOAL_SOURCE) -- (after the real Save, if there is one)
			siblings.Daily = load("Daily", DAILY_SOURCE)
			siblings.OwnerTools = load("OwnerTools", OWNERTOOLS_SOURCE)
			room.ownerActions = siblings.OwnerTools.actions
			room.punchDaily = siblings.Daily.punch
			siblings.Shift = load("Shift", SHIFT_SOURCE)
			room.group, room.profiles, room.Shift = group, siblings.Shift.profiles, siblings.Shift
			siblings.Shift.start()
			room.plugsStart = siblings.NosePlugs.start
			load("Lobby", LOBBY_SOURCE).start()
		end
		function room.alone(uid, unlocked, title, brought, off, served) -- title = still looking at it: Play not pressed; brought = their join data; off = services switched off, false = never asked
			local p = { UserId = uid, DisplayName = "P" .. uid, Name = "p" .. uid, Parent = true, Presence = 1, SetAttribute = nop, got = {}, slot = 1 }
			local attrs = {}
			p.SetAttribute = function(_, name, v) attrs[name] = v end
			p.GetAttribute = function(_, name)
				if name == "TestingSalon" then return p.simulated ~= nil end
				if name:sub(1, 5) == "Staff" or name == "MetaEquip" then return attrs[name] end
				return p.giftTier
			end
			p.off = if off == nil then {} else off or nil -- (the account's: the same in every slot)
			p.saves = { { cash = 0, unlocked = unlocked or { starter = true }, stars = 0, served = served or 5, decor = {}, day = room.day } }
			p.GetJoinData = function() return brought or {} end
			players[p] = true
			table.insert(order, p)
			services.Players.PlayerAdded.fire(p)
			if saves then
				run(1) -- account and slot loaded from the simulated store
				for _ = 1, 10 do -- (a rejoin can have to wait for the last save)
					if siblings.Shift.profiles[p] then break end
					run(1)
				end
				p.profile = siblings.Shift.profiles[p]
			end
			assert(remotes.Request.OnServerInvoke(p, "sync") == true, "Sync")
			assert(title or remotes.Request.OnServerInvoke(p, "play"), "Play")
			return p
		end
		function room.join(uid, unlocked, title, off)
			local p = room.alone(uid, unlocked, title, nil, off)
			if order[1] ~= p then
				siblings.Shift.move(p, Room.of(order[1]))
			end
			return p
		end
		function room.quit(p)
			p.Parent, players[p] = nil, nil
			table.remove(order, table.find(order, p))
			services.Players.PlayerRemoving.fire(p)
		end
		function room.look(p) -- what clients were told their salon looks like
			return Room.of(p).shared.look
		end
		function room.op(p, chair, op, visit)
			remotes.Op.OnServerEvent.fire(p, chair, op, visit or (seated(p, chair) or {}).visit)
		end
		function room.hands(p, packet, stream)
			if not packet then
				packet = buffer.create(4 + 21)
				for i = 0, 2 do
					buffer.writeu8(packet, i, 1)
				end
				buffer.writei8(packet, 4 + 14, -127)
				buffer.writei8(packet, 4 + 16, 127)
			end
			remotes.Hands.OnServerEvent.fire(p, packet, stream or Room.of(p).stream[p])
			return packet
		end
		function room.spectate(p, packet) -- a spectator's camera (shared/Spectate)
			remotes.Look.OnServerEvent.fire(p, packet)
		end
		function room.request(p, kind, ...)
			local arg, visit = ...
			if kind == "song" then
				visit = visit or Room.of(p).stream[p]
			elseif kind == "finish" or kind == "stuck" or kind == "rewind" then
				visit = visit or (seated(p, arg) or {}).visit
			end
			local ok, more = remotes.Request.OnServerInvoke(p, kind, arg, visit)
			if kind == "sync" then -- the answer comes as an "enter"
				for i = #p.got, 1, -1 do
					if p.got[i][1] == "enter" then
						return p.got[i][2]
					end
				end
			end
			return ok, more
		end
		function room.invokeLobby(p, kind, arg)
			return lobbyRequest.OnServerInvoke(p, kind, arg)
		end
		function room.lobby(p, kind, arg) -- (may yield)
			local out
			spawn(function()
				out = table.pack(lobbyRequest.OnServerInvoke(p, kind, arg))
			end)
			for _ = 1, 50 do
				if out then
					break
				end
				run(0.2)
			end
			return table.unpack(out, 1, out.n)
		end
		function room.meta(p, kind, arg, friends)
			if kind ~= "board" then
				return folder.MetaRequest.OnServerInvoke(p, kind, arg)
			end
			local out -- a board may yield: it asks who has Plus
			spawn(function()
				out = table.pack(folder.MetaRequest.OnServerInvoke(p, kind, arg, friends))
			end)
			for _ = 1, 50 do
				if out then
					break
				end
				run(0.2)
			end
			return table.unpack(out, 1, out.n)
		end
		function room.daily(p, action)
			return remotes.Daily.OnServerInvoke(p, action)
		end
		function room.staffRequest(p, action)
			return remotes.Staff.OnServerInvoke(p, action)
		end
		function room.card(p, ...)
			return folder.CardRequest.OnServerInvoke(p, ...)
		end
		function room.plugs(p) -- asks for the ad; the answer, once there is one
			local out = {}
			spawn(function()
				out.ran = remotes.Plugs.OnServerInvoke(p)
			end)
			return out
		end
		function room.after(p, ...)
			return remotes.After.OnServerInvoke(p, ...)
		end
		function room.afterHit(p, ...)
			remotes.AfterHit.OnServerEvent.fire(p, ...)
		end
		return room
	end
	local function count(p, kind, text) -- messages of a kind this client got; for toasts, only those that say `text`
		local n = 0
		for _, m in p.got do
			n += if m[1] == kind and (if text then string.find(m[2], text, 1, true) ~= nil else m[3] ~= nil) then 1 else 0
		end
		return n
	end

	check("server/Staff: fresh server checks, co-op, loss, retry and one wrapped gift across slots", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local store = newServer()
		local room = newRoom(nil, nil, store)
		room.start()
		room.group.members[7] = true
		local host = room.alone(7)
		assert(host:GetAttribute("StaffGift") == "wrapped" and room.staff.multiplier(host) == 1.1 and host.profile.cash == 0)
		assert(room.meta(host, "equip", "glove_staff"))
		local mate = room.join(8)
		assert(room.card(mate, "get", 7).staff and host:GetAttribute("MetaEquip"):match("^glove_staff,"), "late join sees host")
		assert(not room.meta(mate, "buy", "glove_staff") and not room.meta(mate, "equip", "glove_staff"))
		assert(room.staffRequest(mate, "open") == "error" and room.staff.multiplier(mate) == 1, "cannot self-certify")
		room.group.members[8] = true
		spawn(function() assert(room.staffRequest(mate, "check") == "member") end)
		assert(room.staffRequest(mate, "check") == "wait")
		run(1)
		assert(room.card(host, "get", 8).staff and mate:GetAttribute("StaffGift") == "wrapped", "joined without a rejoin")
		spawn(function() assert(room.staffRequest(mate, "open") == "opened") end)
		assert(room.staffRequest(mate, "open") == "wait")
		run(1)
		assert(mate.profile.cash == 150 and host.profile.cash == 0 and cloud.a_8.staffGift == 1, "guest keeps their own gift")
		run(9)
		room.group.members[8] = false
		assert(room.staffRequest(mate, "check") == "missing" and not room.card(host, "get", 8).staff)
		assert(room.staff.multiplier(mate) == 1 and room.staffRequest(mate, "open") == "error")
		room.group.members[7] = false
		run(123)
		assert(host:GetAttribute("Staff") == false and host:GetAttribute("MetaEquip"):match("^glove_lilac,"))
		assert(cloud.a_7.staffGift == "wrapped", "earned present stays")
		room.quit(mate)
		run(2)
		local other = newRoom(nil, nil, newServer())
		other.start()
		other.group.members[8] = true
		local again = other.alone(8)
		assert(again.profile.cash == 150 and other.staffRequest(again, "open") == "error")
		assert(other.lobby(again, "slot", 2))
		assert(other.profiles[again].cash == 0 and other.staffRequest(again, "open") == "error")
		assert(other.lobby(again, "delete", 1) and other.lobby(again, "slot", 1))
		assert(other.profiles[again].cash == 0 and other.profiles[again].staffPaid, "a wipe does not recreate a present")
	end)

	check("server/Staff: leaving mid-lookup settles the punch at the verified rate, including a delayed no", function()
		local before = epoch
		epoch = 20000 * 86400
		for _, yes in { true, false } do
			table.clear(sleepers)
			cloud, down = { u_7 = regular() }, false
			local room = newRoom(nil, nil, newServer())
			room.start()
			room.group.members[7], room.group.lag = yes, 4
			local p = room.alone(7, nil, true)
			spawn(room.punchDaily, p)
			room.quit(p)
			run(1)
			assert(cloud.a_7.daily.n == 0, "unknown is not a negative")
			run(5)
			local expected = if yes then math.round(BONUS * 1.1) else BONUS
			assert(cloud.a_7.daily.n == 1 and cloud.a_7.bought["1"] == expected and not cloud.a_7.staffDue)
			local q = room.alone(7, nil, true)
			spawn(room.punchDaily, q)
			run(5)
			assert(q.profile.cash == expected and cloud.a_7.daily.n == 1, "exactly once on rejoin")
		end
		epoch = before
	end)

	check("server/Staff: an unavailable check reserves only the punch difference until the next answer", function()
		local before = epoch
		epoch = 20000 * 86400
		for _, yes in { true, false } do
			table.clear(sleepers)
			cloud, down = { u_7 = regular() }, false
			local room = newRoom(nil, nil, newServer())
			room.start()
			room.group.offline = true
			local p = room.alone(7, nil, true)
			spawn(room.punchDaily, p)
			run(2)
			assert(p.profile.cash == BONUS and cloud.a_7.staffDue["1"] == math.round(BONUS * 1.1) - BONUS)
			room.quit(p)
			run(2)
			room.group.offline, room.group.members[7] = false, yes
			local q = room.alone(7, nil, true)
			run(2)
			assert(not cloud.a_7.staffDue and q.profile.cash == (if yes then math.round(BONUS * 1.1) else BONUS))
			assert(cloud.a_7.daily.n == 1)
		end
		epoch = before
	end)

	check("server/Staff: simultaneous servers opening one gift into different saves", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local first, second = newRoom(nil, nil, newServer()), newRoom(nil, nil, newServer())
		first.start()
		second.start()
		first.group.members[7], second.group.members[7] = true, true
		local a = first.alone(7)
		cloud.a_7.last = 2 -- open another slot under its own lease while the first server still has slot 1
		local b = second.alone(7)
		assert(a:GetAttribute("StaffGift") == "wrapped" and b:GetAttribute("StaffGift") == "wrapped")
		spawn(first.staffRequest, a, "open")
		spawn(second.staffRequest, b, "open")
		run(2)
		assert(a.profile.cash + b.profile.cash == 150 and (cloud.u_7.cash or 0) + (cloud.u_7_s2.cash or 0) == 150)
		assert((cloud.a_7.staffGift == 1 and a.profile.staffPaid) or (cloud.a_7.staffGift == 2 and b.profile.staffPaid))
	end)

	check("server/Staff: no grant on failed lookups, stale replies, a lost account write or leaving during a claim", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local net = {}
		local room = newRoom(nil, nil, newServer(net))
		room.start()
		room.group.members[7], room.group.lag = true, 18
		local p = room.alone(7)
		run(13)
		assert(p:GetAttribute("StaffError") and not p:GetAttribute("Staff") and not cloud.a_7.staffGift)
		room.group.lag, room.group.offline = nil, true
		assert(room.staffRequest(p, "check") == "error" and room.staffRequest(p, "check") == "wait")
		run(9)
		assert(not cloud.a_7.staffGift and not p:GetAttribute("Staff"), "the late yes did not win")
		room.group.offline = false
		spawn(function() room.staffRequest(p, "check") end)
		run(1)
		assert(cloud.a_7.staffGift == "wrapped")
		net.down = true
		spawn(function() assert(room.staffRequest(p, "open") == "error") end)
		run(11)
		assert(p.profile.cash == 0 and cloud.a_7.staffGift == "wrapped")
		net.down = false
		spawn(function() room.staffRequest(p, "open") end)
		room.quit(p)
		run(2)
		assert(cloud.a_7.staffGift == "wrapped" and (cloud.u_7.cash or 0) == 0) -- (the quit save may not have landed)
		local again = room.alone(7)
		spawn(function() room.staffRequest(again, "open") end)
		run(0.3)
		assert(cloud.a_7.staffGift == 1 and not cloud.u_7.staffPaid, "booking precedes the slot save")
		local recovered = { cash = 0 }
		local slots = loaded["shared/Slots"]
		assert(slots.claim(slots.clean(cloud.a_7), 1, recovered) == 150 and slots.claim(cloud.a_7, 1, recovered) == 0)
		run(1)
		assert(cloud.u_7.staffPaid and cloud.u_7.cash == 150)
	end)

	check("server/Meta: jewellery is bought and worn by the server's rules, both hands only with the Jewelry Box", function()
		table.clear(sleepers)
		local room = newRoom()
		local p = { UserId = 7, got = {}, seen = {} }
		function p.GetAttribute(_, name) return p.seen[name] end
		function p.SetAttribute(_, name, v)
			p.seen[name] = v
		end
		local prof = { cash = 1000, stars = 0, served = 9, unlocked = { starter = true }, meta = { owned = { ring_band = true, watch_meridian = true, watch_nocturne = true },
			equip = { ring = "ring_band", wristR = "watch_meridian", wristL = "watch_nocturne" } } }
		room.Meta.start({ profiles = { [p] = prof } })
		run(3)
		assert(p.seen.MetaEquip == "glove_lilac,pattern_none,tool_classic,watch_meridian,ring_forge_band,,", "an old ring carried over, one hand without the box: " .. p.seen.MetaEquip)
		local function ask(kind, arg)
			run(1) -- (the request budget)
			return (room.meta(p, kind, arg))
		end
		assert(ask("buy", "ring_amour") and prof.cash == 670 and prof.meta.equip.fingerR == "ring_amour", "bought and on")
		assert(not ask("buy", "ring_amour") and not ask("buy", "ring_continuum") and not ask("buy", "ring_crown_solitaire") and prof.cash == 670, "not twice, not too early, not a book reward")
		assert(ask("wear", { id = "ring_forge_band", left = true, box = true }) and not prof.meta.equip.fingerR, "a client cannot claim the box")
		for _, junk in { "ring_amour", { id = "ring_talon" }, { id = "glove_lilac" }, { id = {} }, {}, 5 } do
			assert(not ask("wear", junk), "junk worn")
		end
		assert(not ask("wear", nil) and not ask("equip", "ring_amour") and prof.meta.equip.fingerL == "ring_forge_band", "jewellery goes on a hand")
		p.owned = { jewelryBox = true }
		assert(ask("wear", { id = "ring_amour" }) and ask("wear", { id = "watch_nocturne", left = true }), "with the box")
		assert(p.seen.MetaEquip == "glove_lilac,pattern_none,tool_classic,watch_meridian,ring_amour,watch_nocturne,ring_forge_band", "both hands: " .. p.seen.MetaEquip)
		assert(ask("wear", { id = "watch_nocturne", off = true }) and prof.meta.equip.wristR == "watch_meridian", "it is not on that hand")
		assert(ask("wear", { id = "watch_nocturne", left = true, off = true }) and not prof.meta.equip.wristL, "off")
		assert(not ask("equip", "glove_gold") and not prof.meta.pickedLilac, "no unowned colour")
		assert(ask("equip", "glove_lilac") and string.match(p.seen.MetaEquip, ",picked$"), "choosing classic lilac replicates")
		assert(ask("equip", "skin_07") and not prof.meta.pickedLilac and string.match(p.seen.MetaEquip, "^skin_07,"), "a skin replaces lilac")
	end)
	check("server/Meta: switching profiles during a pass check cancels the pending sale", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.alone(7)
		p.profile.cash, p.profile.served, p.passDelay = 1000, 9, { jewelryBox = 1 }
		local bought
		spawn(function()
			bought = room.meta(p, "buy", "ring_amour")
		end)
		assert(room.lobby(p, "slot", 2))
		p.profile.cash, p.profile.served = 1000, 9
		run(2)
		assert(not bought and p.saves[1].cash == 1000 and p.saves[2].cash == 1000, "no charge in either till")
	end)
	check("server/Meta: opening the book before the equipment poll still checks a saved two-hand outfit", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.alone(7)
		p.owned = { jewelryBox = false }
		p.profile.meta = { owned = { watch_meridian = true, watch_nocturne = true }, equip = { wristR = "watch_meridian", wristL = "watch_nocturne" } }
		assert(room.meta(p, "get").meta.equip.wristL, "loaded both saved watches")
		run(3)
		assert(p.profile.meta.equip.wristR and not p.profile.meta.equip.wristL, "a confirmed non-owner can only wear one watch")
	end)
	check("server/Passes: only Roblox's answer counts, a failed question is asked again", function()
		local finished, asked, answer = signal(), 0, nil
		local fn = assert(loadstring(PASSES_SOURCE, "=server/Passes"))
		local services = {
			MarketplaceService = { PromptGamePassPurchaseFinished = finished, UserOwnsGamePassAsync = function(_, uid, id)
				asked += 1
				assert(uid == 7 and answer ~= nil, "outage")
				return answer and id == Config.PASSES.jewelryBox
			end },
			Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return {} end },
			ReplicatedStorage = { Shared = { Config = Config } },
		}
		local sold = 0
		local analytics = { sold = function(_, pass)
			assert(pass == "jewelryBox")
			sold += 1
		end }
		setfenv(fn, setmetatable({ game = { GetService = function(_, name) return services[name] end }, script = { Parent = { Analytics = analytics } }, require = function(m) return m end, task = { wait = function(s) coroutine.yield(s) end, spawn = spawn } }, { __index = _G }))
		local Passes, seen = fn(), {}
		local p = { UserId = 7, Parent = true, SetAttribute = function(_, name, v) seen[name] = v end }
		Passes.start()
		assert(Passes.owns(p, "jewelryBox") == nil, "an outage is not a no")
		answer = false
		assert(Passes.owns(p, "jewelryBox") == false and Passes.owns(p, "jewelryBox") == false and asked == 2, "asked until it is known")
		finished.fire(p, Config.PASSES.jewelryBox, true) -- an exploiter can fire this one
		assert(seen.JewelryBox == false and Passes.owns(p, "jewelryBox") == false, "saying so is not owning it")
		answer = true
		finished.fire(p, Config.PASSES.jewelryBox, false)
		finished.fire(p, 1, true)
		assert(seen.JewelryBox == false, "cancelled, or another pass")
		finished.fire(p, Config.PASSES.jewelryBox, true)
		assert(seen.JewelryBox == true and Passes.owns(p, "jewelryBox") == true, "bought while playing")
		finished.fire(p, Config.PASSES.jewelryBox, true)
		assert(sold == 1, "a sale counts once, on Roblox's answer")
		Passes.simulate(p, { timeStone = true })
		assert(Passes.owns(p, "timeStone") and not Passes.owns(p, "jewelryBox") and seen.TestingSalon)
		Passes.simulate(p, nil)
		assert(not Passes.owns(p, "timeStone") and Passes.owns(p, "jewelryBox") and not seen.TestingSalon)
		answer = nil
		table.clear(sleepers)
		local late, shown = { UserId = 7, Parent = true }, {}
		late.SetAttribute = function(_, name, v) shown[name] = v end
		services.Players.PlayerAdded.fire(late)
		run(5)
		assert(next(shown) == nil, "nothing is said while Roblox does not answer")
		answer = true
		run(60)
		assert(shown.JewelryBox == true and shown.TimeStone == false and shown.Boombox == false and shown.MoreSlots == false, "asked again until all of them are known")
		-- A prior negative answer must not suppress verification after a purchase during an outage.
		local other = { UserId = 7, SetAttribute = function() end }
		answer = false
		assert(Passes.owns(other, "jewelryBox") == false)
		answer = nil
		finished.fire(other, Config.PASSES.jewelryBox, true)
		assert(Passes.owns(other, "jewelryBox") == nil, "no benefits without verification")
		answer = true
		assert(Passes.owns(other, "jewelryBox") == true, "retry after the outage even after a cached no")
	end)
	check("server/Passes: a pass without an id is nobody's, Roblox is not asked, and the Starter Pack comes from the account", function()
		table.clear(sleepers)
		local cfg = table.clone(Config)
		cfg.PASSES = { fancyCard = 0, jewelryBox = 5 }
		local asked, studio = {}, false
		local services = {
			MarketplaceService = { PromptGamePassPurchaseFinished = signal(), UserOwnsGamePassAsync = function(_, _, id)
				table.insert(asked, id)
				return true
			end },
			Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return {} end },
			ReplicatedStorage = { Shared = { Config = cfg } }, RunService = { IsStudio = function() return studio end },
		}
		local fn = assert(loadstring(PASSES_SOURCE, "=server/Passes"))
		setfenv(fn, setmetatable({ game = { GetService = function(_, name) return services[name] end }, script = { Parent = { Analytics = { sold = function() end } } }, require = function(m) return m end, task = { wait = function(s) coroutine.yield(s) end, spawn = spawn } }, { __index = _G }))
		local Passes, seen = fn(), {}
		local p = { UserId = 7, Parent = true, SetAttribute = function(_, name, v) seen[name] = v end, GetAttribute = function(_, name) return seen[name] end }
		Passes.start()
		services.Players.PlayerAdded.fire(p)
		run(1)
		assert(Passes.owns(p, "fancyCard") == false and Passes.owns(p, "fancyCard", true) == false and Passes.known(p, "fancyCard") == false, "nobody's")
		assert(#asked == 1 and asked[1] == 5 and seen.JewelryBox and Passes.known(p, "jewelryBox"), "and it holds no other pass up")
		services.MarketplaceService.PromptGamePassPurchaseFinished.fire(p, 0, true)
		assert(Passes.known(p, "fancyCard") == false and Passes.owns(p, "starterPack") == false and seen.StarterPack == nil, "no account yet: no answer for the screens")
		Passes.gifted(p, {})
		assert(seen.StarterPack == false)
		Passes.gifted(p, { starterPack = true })
		assert(seen.StarterPack == true and Passes.owns(p, "starterPack") and Passes.known(p, "starterPack"))
		Passes.simulate(p, { fancyCard = true })
		assert(Passes.testing(p) and Passes.known(p, "fancyCard") and seen.FancyCard and seen.StarterPack == false, "a test salon has only what is switched on")
		Passes.simulate(p, nil)
		assert(not Passes.testing(p) and not Passes.known(p, "fancyCard") and not seen.FancyCard and seen.StarterPack, "and leaves nothing behind")
		seen.Test_fancyCard = true
		assert(not Passes.owns(p, "fancyCard"), "the playtest switch does nothing in a live game")
		studio = true
		assert(Passes.owns(p, "fancyCard") and Passes.known(p, "fancyCard"))
	end)
	-- Matching gloves: a salon of people with attributes, whose own meta says what they wear.
	local function dressed(room, uid, how)
		local p = if how == "join" then room.join(uid) else room.alone(uid)
		p.seen = {}
		p.GetAttribute = function(_, name)
			if name == "TestingSalon" then return p.simulated ~= nil end
			return p.seen[name]
		end
		p.SetAttribute = function(_, name, v) p.seen[name] = v end
		return p
	end
	local function glove(p)
		return string.split(p.seen.MetaEquip or "", ",")[1]
	end
	local function wear(room, p, kind, arg)
		run(1)
		return room.meta(p, kind, arg)
	end
	check("server/PairGloves: friends match the host by their own yes, and only while both are there", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = dressed(room, 1)
		host.owned = { matchingGloves = true }
		run(3)
		assert(wear(room, host, "equip", "pair_polka") and glove(host) == "pair_polka", "the host wears a pair")
		local mate = dressed(room, 2, "join") -- comes in the middle of the day
		run(3)
		assert(mate.seen.PairOffer == "pair_polka" and mate.seen.PairHost == "P1" and not mate.seen.PairGlove and glove(mate) == "glove_lilac", "asked, not dressed")
		assert(count(mate, "pair") == 0 and #mate.got > 0)
		local asks = 0
		for _, m in mate.got do asks += if m[1] == "pair" then 1 else 0 end
		assert(asks == 1, "asked once")
		assert(not wear(room, mate, "equip", "pair_polka") and not wear(room, mate, "buy", "pair_polka"), "it is not theirs")
		assert(wear(room, mate, "pair", true) and glove(mate) == "pair_polka" and mate.seen.PairGlove == "pair_polka", "yes")
		assert(mate.profile.meta.equip.glove == "glove_lilac" and not mate.profile.meta.owned.pair_polka, "nothing of it in their save")
		assert(wear(room, host, "equip", "pair_checker"))
		run(1)
		assert(glove(mate) == "pair_checker", "still the same pair")
		assert(wear(room, host, "equip", "glove_lilac"))
		run(1)
		assert(glove(mate) == "glove_lilac" and not mate.seen.PairOffer and not wear(room, mate, "pair", true), "the host took it off")
		assert(wear(room, host, "equip", "pair_twinkle"))
		run(1)
		assert(glove(mate) == "pair_twinkle")
		mate.profile.meta.owned.glove_mint = true
		assert(wear(room, mate, "equip", "glove_mint") and glove(mate) == "glove_mint" and not mate.seen.PairGlove, "their own choice goes first")
		run(3)
		asks = 0
		for _, m in mate.got do asks += if m[1] == "pair" then 1 else 0 end
		assert(asks == 1 and glove(mate) == "glove_mint", "nobody asks again")
		assert(wear(room, mate, "pair", true) and glove(mate) == "pair_twinkle", "it stays in the book")
		-- another save slot of the guest: a salon of their own
		assert(room.lobby(mate, "slot", 2))
		run(3)
		assert(not mate.seen.PairOffer and not mate.seen.PairGlove and glove(mate) == "glove_lilac", "gone on leaving")
		mate.saves[1] = table.clone(mate.saves[1]) -- the store hands out a new table
		assert(room.lobby(mate, "slot", 1))
		run(3)
		assert(glove(mate) == "glove_mint" and not mate.seen.PairGlove, "their own are as they left them")
	end)
	check("server/PairGloves: a host who leaves takes the pair along, a new host needs a new yes", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = dressed(room, 1)
		host.owned = { matchingGloves = true }
		run(3)
		assert(wear(room, host, "equip", "pair_polka"))
		local a, b = dressed(room, 2, "join"), dressed(room, 3, "join")
		a.owned = { matchingGloves = true }
		run(3)
		assert(wear(room, a, "equip", "pair_checker") and wear(room, a, "pair", true) and wear(room, b, "pair", true))
		assert(glove(a) == "pair_polka" and glove(b) == "pair_polka" and not host.seen.PairOffer, "guests match the host, not each other")
		room.quit(host)
		run(1)
		assert(room.Room.of(a).host == a and glove(a) == "pair_checker" and not a.seen.PairGlove, "the new host has their own back")
		assert(glove(b) == "glove_lilac" and b.seen.PairOffer == "pair_checker" and b.seen.PairHost == "P2", "a yes was to the host before")
		assert(wear(room, b, "pair", true) and glove(b) == "pair_checker")
		a.owned = { matchingGloves = "?" }
		run(3)
		assert(a.profile.meta.equip.glove == "pair_checker" and glove(b) == "glove_lilac", "Roblox does not say: the owner keeps it on, nobody borrows")
		a.owned = {}
		run(3)
		assert(glove(a) == "glove_lilac" and a.profile.meta.equip.glove == "glove_lilac", "no pass, no pair")
	end)
	check("server/PairGloves: nobody is asked in Compete, and a spectator has nothing to borrow", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = dressed(room, 1)
		host.owned = { matchingGloves = true }
		run(3)
		assert(wear(room, host, "equip", "pair_polka"))
		room.Room.of(host).mode = "compete"
		local mate = dressed(room, 2, "join")
		local watcher = dressed(room, 3)
		room.Room.look(watcher, room.Room.of(host))
		run(3)
		room.Room.of(host).mode = "compete"
		for _, m in mate.got do assert(m[1] ~= "pair", "a race is no moment for it") end
		assert(not watcher.seen.PairOffer and not wear(room, watcher, "pair", true) and glove(watcher) == "glove_lilac")
		assert(mate.seen.PairOffer and wear(room, mate, "pair", true) and glove(mate) == "pair_polka", "the book has it all the same: it is only a colour")
	end)
	check("server/Cards: the bought border and seal are the owner's, on every copy of the card", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = dressed(room, 1), dressed(room, 2, "join")
		run(3)
		local ok = room.card(host, "style", "candy,heart")
		assert(ok == false and not host.profile.card, "not without the pass")
		host.owned = { fancyCard = true }
		assert(room.card(host, "style", "candy,heart") and room.card(mate, "get", 1).style == "candy,heart", "friends see it")
		run(3)
		assert(room.card(host, "style", "crown,star") and not room.card(mate, "get", 1).style, "only styles there are")
		assert(room.card(host, "style", ",moon"))
		host.owned = {}
		assert(not room.card(mate, "get", 1).style and host.profile.card == ",moon", "no pass: a plain card, and the choice waits")
		run(3)
		assert(room.card(host, "style", "") and not host.profile.card, "taking it off needs no pass")
	end)
	check("server/Meta: leaderboard retries keep the newest total and the week the stars were earned in", function()
		table.clear(sleepers)
		local head = Orders.stubHead()
		local function server()
			local room, p = newRoom(), { UserId = 7, SetAttribute = function() end, GetAttribute = function() end, got = {} }
			local profiles, present = { [p] = { cash = 0, stars = 0, served = 5, unlocked = { starter = true } } }, { [p] = true }
			room.Meta.start({ profiles = profiles })
			return function(stars) -- one finished customer
				local order = Orders.generate(RandomShim.new(1), {})
				room.Meta.onFinish({ salon = { present = present }, order = order, state = State.new(head, order, 1), helpers = { [p] = true } },
					{ stars = stars, cash = 10, tip = 1, total = 80, accuracy = 80, steps = {} })
				profiles[p].stars += stars
			end, profiles[p]
		end
		local WEEK = 7 * 86400
		epoch = 100 * WEEK + 4 * 86400 - 90 - math.floor(clock) -- 90 s before a Monday
		local week = MC.weekOf(MC.dayOf(epoch + clock))
		assert(MC.weekOf(MC.dayOf(epoch + clock + 91)) == week + 1, "test setup")
		boardsDown = true
		local finishA, profA = server()
		finishA(5)
		run(65) -- first try fails in the old week
		run(60) -- so does the second, in the new one
		finishA(3)
		boards.FloppySalon_Stars = { ["7"] = 40 } -- meanwhile another server wrote a newer total
		boardsDown = false
		run(65)
		local old, new = boards["FloppySalon_WeekStarsw" .. week] or {}, boards["FloppySalon_WeekStarsw" .. week + 1] or {}
		assert(boards.FloppySalon_Stars["7"] == 40, "an old total overwrote a newer one: " .. boards.FloppySalon_Stars["7"])
		assert(old["7"] == 5 and new["7"] == 3, "week credit " .. tostring(old["7"]) .. " / " .. tostring(new["7"]))
		profA.stars = 60
		finishA(4)
		run(65)
		assert(boards.FloppySalon_Stars["7"] == 64 and new["7"] == 7, "a normal flush still counts, once")
	end)
	check("server/Meta: a lower-star slot cannot replace a higher total waiting to flush", function()
		table.clear(sleepers)
		boards, boardsDown = {}, false
		local room = newRoom()
		room.start()
		local p = room.alone(7)
		local function finish(stars)
			local order = Orders.generate(RandomShim.new(1), {})
			room.Meta.onFinish({ salon = room.Room.of(p), order = order, state = State.new(Orders.stubHead(), order, 1), helpers = { [p] = true } },
				{ stars = stars, cash = 10, tip = 1, total = 80, accuracy = 80, steps = {} })
			p.profile.stars += stars
		end
		p.profile.stars = 60
		finish(5)
		assert(room.lobby(p, "slot", 2))
		finish(3)
		run(65)
		assert(boards.FloppySalon_Stars["7"] == 65, "the best slot's stars must reach the board")
	end)
	check("server/Meta: money earned just before a slot switch or midnight reaches the boards, on its own day, best slot kept", function()
		table.clear(sleepers)
		boards, boardsDown = {}, false
		local Stylist = loaded["shared/Stylist"]
		local calendar = epoch
		epoch = 300 * 86400 - 200 - math.floor(clock) -- 200 s before a midnight
		local day = MC.dayOf(epoch + clock)
		local room = newRoom()
		room.start()
		local p = room.alone(7)
		run(5)
		local function today(d) return (boards["FloppySalon_DayCash" .. "d" .. d] or {})["7"] or 0 end
		local life = Stylist.life(p.profile)
		local base = life.earned
		life.earned += 500 -- and the slot is closed before anybody looks
		assert(room.lobby(p, "slot", 2))
		run(5)
		Stylist.life(p.profile).earned += 20
		assert(room.lobby(p, "slot", 1))
		run(120)
		-- just before midnight, on the board after it
		local left = 86400 - (epoch + math.floor(clock)) % 86400
		assert(MC.dayOf(epoch + clock) == day and left > 3, "test setup")
		run(left - 0.6)
		Stylist.life(p.profile).earned += 70
		run(3)
		Stylist.life(p.profile).earned += 9
		run(130)
		assert(today(day) == 590 and today(day + 1) == 9, "by day: " .. today(day) .. " / " .. today(day + 1))
		-- the poorer slot is open when the all-time board is written
		assert(room.lobby(p, "slot", 2))
		run(400)
		assert(boards.FloppySalon_Earned["7"] == base + 579, "best slot: " .. tostring(boards.FloppySalon_Earned["7"]))
		-- leaving: the last look counts too
		Stylist.life(p.profile).earned += 33
		room.quit(p)
		run(5)
		assert(today(day + 1) == 42, "left with it: " .. today(day + 1))
		epoch = calendar
	end)
	check("server/Meta: a board has display names and usernames, and does without them when the lookup fails", function()
		table.clear(sleepers)
		boards, boardsDown = { FloppySalon_PlayTime = { ["101"] = 50, ["102"] = 90 }, FloppySalon_Served = { ["103"] = 5 } }, false
		local room = newRoom()
		room.start()
		local p = room.alone(7)
		local rows = room.meta(p, "board", "time")
		assert(#rows == 2 and rows[1].id == 102 and rows[1].name == "Display102" and rows[1].username == "user102" and rows[1].value == 90)
		namesDown = true
		rows = room.meta(p, "board", "served")
		assert(#rows == 1 and rows[1].name == "Player 103" and rows[1].username == nil and rows[1].value == 5, "a failed lookup broke the board")
		namesDown = false
		p.HasRobloxSubscription = true
		run(5)
		boards.FloppySalon_Earned = { ["7"] = 9, ["102"] = 3 }
		rows = room.meta(p, "board", "earned")
		assert(rows[1].id == 7 and rows[1].plus and not rows[2].plus, "only a Plus player gets the sign")
	end)
	check("server/Meta: a friends board has you and the friends who have played, whatever their place in the world", function()
		table.clear(sleepers)
		local world = { ["201"] = 5, ["202"] = 90, ["7"] = 10 }
		for id = 1001, 1100 do
			world[tostring(id)] = 1e6 + id -- a hundred strangers, all better
		end
		boards, boardsDown = { FloppySalon_PlayTime = world, FloppySalon_Stars = table.clone(world) }, false
		local room = newRoom()
		room.start()
		local p, made = room.alone(7), room.trips
		local played, asks = { 201, 202, 203 }, 0
		p.GetFriendsWhoPlayedAsync = function()
			asks += 1
			return assert(played, "outage")
		end
		run(3)
		local function ids(rows)
			local out = {}
			for _, r in rows do
				table.insert(out, r.id)
			end
			return table.concat(out, " ")
		end
		for _, kind in { "time", "global" } do
			local rows = room.meta(p, "board", kind, true)
			assert(ids(rows) == "202 7 201" and rows[1].value == 90 and rows[1].name == "Display202" and rows[3].value == 5, kind .. ": " .. ids(rows))
		end
		local life = loaded["shared/Stylist"].life(p.profile)
		assert(life.place == 0, "second among friends is no place on the world's board")
		life.earned += 30 -- not on the board yet: your own row has it all the same, for today and ever
		boards["FloppySalon_DayCash" .. "d" .. MC.dayOf(epoch + clock)] = { ["201"] = 20 }
		local rows = room.meta(p, "board", "daily", true)
		assert(ids(rows) == "7 201" and rows[1].value == 30, "today: " .. ids(rows))
		assert(room.meta(p, "board", "earned", true)[1].id == 7)
		assert(asks == 1 and #made.batches == 4 and made.batches[1] == 4, "one look at the friends list, one read a board")
		room.meta(p, "board", "time", true)
		assert(#made.batches == 4, "a board that was just read is read again")
		-- what a client may send
		assert(room.meta(p, "board", "friends", true) == nil and room.meta(p, "board", {}, true) == nil)
		assert(room.meta(p, "board", "time", 1)[1].id == 1100, "only true means friends")
		-- no answer, nothing left of this minute's reads, and more friends than one read takes
		made.budget = 3
		assert(room.meta(p, "board", "served", true) == nil and #made.batches == 4, "read past the budget")
		made.budget = 1000
		run(301)
		played = nil
		assert(room.meta(p, "board", "time", true) == nil, "a failed friends list")
		played = table.create(150, 0)
		for i = 1, 150 do
			played[i] = 200 + i
		end
		assert(ids(room.meta(p, "board", "global", true)) == "202 7 201" and made.batches[5] == 100)
		run(301)
		played = {}
		assert(ids(room.meta(p, "board", "global", true)) == "7", "no friends: you alone")
	end)
	check("server/Meta: the boards are read one at a time, and what the round read is what players get", function()
		table.clear(sleepers)
		boards, boardsDown = {}, false
		local room = newRoom()
		room.start()
		local p, reads = room.alone(7), room.trips.reads
		run(150)
		assert(#reads == 5, #reads .. " reads in the first round")
		for i = 2, 5 do
			assert(reads[i] - reads[i - 1] >= 14.9, "two reads at once")
		end
		for _, kind in { "daily", "time", "earned", "served", "rating" } do
			assert(room.meta(p, "board", kind), kind)
		end
		assert(#reads == 5, "a board that was just read is read again")
		run(300)
		assert(#reads == 10, "every round reads them all: " .. #reads)
	end)
	check("server/Shift: customers wait in line for Play, and nothing runs out while they walk", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local M = loaded["shared/Motion"]
		local host = room.join(1, nil, true)
		run(300)
		local c = seated(host, 1)
		assert(c and c.queue and c.walk == -1 and c.patience == 1, "in line, in no hurry")
		assert(not room.request(host, "finish", 1), "nobody in the chair yet")
		assert(room.request(host, "play"), "Play")
		assert(count(host, "customer") == 1 and host.got[#host.got][1] == "walk" and host.got[#host.got][2] == 1, "the same one sets off")
		run(3)
		local late = room.join(2, nil, true)
		run(1)
		local there = room.request(late, "sync").chairs[1]
		assert(there.queue and math.abs(there.walk - 4) < 0.3, "a late joiner is told how far along they are")
		room.op(host, 1, { t = "cut", cells = { 1 }, len = 0.05 })
		run(M.QUEUE - 4.5)
		assert(room.request(late, "sync").chairs[1].patience == 1 and count(host, "say") == 0, "no clock and no order on the way")
		assert(room.request(late, "sync").seq == 0 and room.request(late, "sync").chairs[1].seq == 0, "nor any cutting")
		run(2)
		assert(count(host, "say") == 1 and room.request(late, "sync").chairs[1].patience < 1, "seated: orders, and the clock runs")
		assert(not seated(host, 2) and room.Room.of(host).mode == "coop", "a guest makes it Co-op: still the one customer")
	end)
	local function mow(room, p, chair, partner) -- everything off, at a human pace
		local c = seated(p, chair)
		local cells = #State.new(Orders.stubHead(), c.order, c.seed).scalp
		for from = 1, cells, 20 do
			local list = {}
			for i = from, math.min(from + 19, cells) do
				table.insert(list, i)
			end
			room.op(p, chair, { t = "cut", cells = list, len = 0.3 })
			if partner then
				p, partner = partner, p
			end
			run(0.5)
		end
	end
	check("server/Analytics.selfTest(): first salon, optional purchases, recurring days and exit", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7, nil, true)
		local s, events = room.Room.of(p), room.events
		local function hint(key)
			room.marker(p, key, s.stream[p], 1, s.chairs[1] and s.chairs[1].visit)
		end
		run(12)
		assert(#events == 3 and events[3][4] == "Save opened", "the shift behind the title is not play")
		assert(room.request(p, "play") and room.request(p, "play"))
		run(12)
		room.marker(p, "tool", s.stream[p] + 1, 1, s.chairs[1].visit)
		hint("Bought")
		hint("truck")
		hint("tick")
		assert(#events == 4, "stale stream, spoofed purchase, early truck and unearned tick")
		run(5)
		hint("seat")
		hint("tool")
		hint("tool")
		local function closeDay()
			s.shift.spawned = s.shift.size -- one more customer, whatever the configured day length
			mow(room, p, 1)
			run(15)
			hint("tick")
			assert(room.request(p, "finish", 1))
			run(10)
			hint("summary")
			hint("truck")
			hint("truck")
		end
		closeDay()
		assert(events[10][4] == "Supply truck" and events[11][1] == "SalonShop")
		assert(events[11][5].CustomField02 == "New player day 1", "first-day shop conversion")
		assert(not room.request(p, "buy", "unknown") and #events == 11)
		assert(room.request(p, "nextShift"))
		run(12)
		for n = 1, 11 do
			local e = events[if n < 11 then n else 12]
			assert(e[1] == "FirstSalon" and e[2] == events[1][2] and e[3] == n, "onboarding " .. n)
		end
		assert(events[12][4] == "Day 2 started", "no purchase required")
		closeDay()
		p.profile.cash = 5000
		assert(room.request(p, "buy", "mold") and room.request(p, "buy", "sweep"))
		assert(room.request(p, "nextShift"))
		run(12)
		local day, shop, sold = {}, {}, 0
		for _, e in events do
			if e[1] == "SalonDay" then
				table.insert(day, e)
			elseif e[1] == "SalonShop" then
				if e[3] == 1 then shop[e[2]] = true else
					assert(shop[e[2]] and e[2] ~= events[11][2])
					sold += 1
				end
			end
		end
		assert(sold == 1 and #day == 6 and day[6][2] ~= day[1][2], "one conversion per shop, fresh day id")
		for n = 1, 5 do assert(day[n][2] == day[1][2] and day[n][3] == n) end
		hint("catalogue")
		room.quit(p)
		run(4)
		assert(events[#events][1] == "SalonExit" and events[#events][3].CustomField01 == "Last - Catalogue")
		local before = #events
		p = room.alone(7, nil, true)
		assert(#events == before and cloud.a_7.firstSalon.step == 11, "rejoin must not repeat onboarding")
		assert(room.request(p, "play"))
		run(5)
		s = room.Room.of(p)
		assert(room.request(p, "dev", "start", s.stream[p]))
		before = #events
		run(5)
		room.quit(p)
		assert(#events == before, "test salon produced events")
		table.clear(sleepers)
		cloud = {}
	end)
	check("server/Analytics: the first visit, new services, decorating, Robux offers and friends, from hints nobody can fake", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local function steps(name, uid) -- "1 2 3" in the order sent, and the last one's id
			local list, id = {}, nil
			for _, e in room.funnels do
				if e[1] == name and e.uid == uid then
					table.insert(list, tostring(e[3]))
					id = e[2]
				end
			end
			return table.concat(list, " "), id
		end
		local function told(name, field) -- custom events with this first field
			local n, value = 0, nil
			for _, e in room.funnels do
				if e[1] == name and e[3] and type(e[3]) == "table" and e[3].CustomField01 == field then
					n, value = n + 1, e[2]
				end
			end
			return n, value
		end
		local function expect(name, uid, want)
			local got = steps(name, uid)
			assert(got == want, name .. ": " .. got .. ", not " .. want)
		end
		local p = room.alone(7, nil, true, nil, nil, 0)
		local s = room.Room.of(p)
		local function hint(key, arg, visit)
			run(4)
			room.marker(p, key, s.stream[p], arg, visit)
		end
		local function onChair(key)
			hint(key, 1, s.chairs[1].visit)
		end
		assert(room.lobby(p, "slots") and room.lobby(p, "slots"))
		assert(told("SavePicker", "Result - Opened the picker") == 1)
		hint("picked")
		hint("reel") -- never began
		hint("montage")
		hint("reel", "skipped")
		hint("reel", "skipped")
		local shown, secs = told("OpeningMontage", "Result - Skipped")
		assert(shown == 1 and secs == 4 and told("OpeningMontage", "Result - Watched") == 0)
		expect("FirstVisit", 7, "1 2 3 4 5")
		assert(room.request(p, "play"))
		run(12)
		assert(s.chairs[1].order.tutorial, "a new account gets the lesson")
		for _, key in { "seat", "boop", "boop", "tool" } do
			onChair(key)
		end
		mow(room, p, 1)
		for _, key in { "hold", "walk", "tick" } do
			onChair(key)
		end
		expect("FirstVisit", 7, "1 2 3 4 5 6 7 8 9 10 11 12 13")
		assert(told("FirstLesson", "Note - Head held") == 1 and told("FirstLesson", "Note - Skipped") == 0)
		assert(room.request(p, "finish", 1))
		expect("FirstVisit", 7, "1 2 3 4 5 6 7 8 9 10 11 12 13 14")
		run(20)
		onChair("hold") -- a real customer is no lesson
		assert(told("FirstLesson", "Note - Head held") == 1)

		-- decorating: only what the server placed counts
		hint("piece")
		expect("Decorate", 7, "")
		p.profile.furniture = { tall_grass = 3 }
		hint("decorate")
		hint("piece")
		expect("Decorate", 7, "1 2")
		local function place(to, from)
			run(1)
			return room.request(p, "furnish", { action = "place", id = "tall_grass", to = to, from = from, turn = 0, revision = p.profile.buildRevision or 0 }, s.id)
		end
		local F, spots = loaded["shared/Furnishings"], {}
		for x = -90, 90, 15 do
			for z = -60, 60, 15 do
				local at = "f" .. x .. "_" .. z
				if #spots < 4 and F.site(at) and not F.check(p.profile, s.shared.furniture, 7, "tall_grass", nil, at, 0) then
					table.insert(spots, at)
				end
			end
		end
		assert(#spots == 4, "test setup: room for four")
		assert(place(spots[1]) and place(spots[4], spots[1]) and place(spots[2]))
		assert(not place("nowhere"))
		expect("Decorate", 7, "1 2 3")
		assert(place(spots[3]))
		expect("Decorate", 7, "1 2 3 4")

		-- offers: names off the server's list, a sale only from the server
		hint("offer", "free robux")
		hint("prompt", {})
		hint("offer", "cash")
		hint("offer", "cash") -- drawn again
		hint("prompt", "cash")
		expect("RobuxOffer", 7, "1 2")
		room.analytics.sold(p, "cash")
		room.analytics.sold(p, "cash")
		room.analytics.sold(p, "gift") -- a receipt from before: no try to finish
		expect("RobuxOffer", 7, "1 2 3")

		-- a purchase, until its customer is served
		s.shift.spawned = s.shift.size
		mow(room, p, 1)
		run(30)
		assert(room.request(p, "finish", 1))
		expect("FirstVisit", 7, "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15")
		expect("Campaign", 7, "1 2")
		run(10)
		p.profile.cash = 5000
		assert(room.request(p, "buy", "brush"))
		assert(room.request(p, "buy", "mold"), "a repair is no service")
		expect("NewService", 7, "1")
		assert(select(2, steps("NewService", 7)) == "7-1-0-brush")
		assert(room.request(p, "nextShift"))
		run(20)
		assert(s.chairs[1].fresh.id == "brush")
		onChair("seat")
		expect("NewService", 7, "1 2")
		mow(room, p, 1)
		expect("NewService", 7, "1 2 3")
		run(30)
		assert(room.request(p, "finish", 1))
		expect("NewService", 7, "1 2 3 4") -- nothing swept: served, not ticked

		-- friends: the knock, the door and the work are the server's
		run(60)
		hint("together")
		hint("invite")
		hint("invite")
		local code = room.lobby(p, "code")
		local guest = room.alone(8)
		assert(room.lobby(guest, "join", "CCCCCC") == false and told("Knock", "Result - Bad or old code") == 1)
		assert(room.lobby(guest, "join", code.text))
		expect("Friends", 7, "1 2 3")
		local ticket
		for _, m in p.got do
			ticket = if m[1] == "lobby" and m[2] == "ask" then m[3].ticket else ticket
		end
		assert(room.lobby(p, "answer", { id = 8, ticket = ticket, yes = true }))
		expect("Friends", 7, "1 2 3 4")
		assert(told("Knock", "Result - Let in") == 1)
		expect("Friends", 8, "")

		-- two customers beside them, the day's last bell, and the guest goes home
		run(30)
		for left = 1, 0, -1 do
			s.shift.spawned = s.shift.size - left
			mow(room, p, 1)
			run(30)
			assert(room.request(p, "finish", 1))
			run(30)
		end
		expect("Friends", 7, "1 2 3 4 5 6 7")
		assert(room.lobby(guest, "leave"))
		local visits = 0
		for _, e in room.funnels do
			visits += if e[1] == "FriendVisit" and e.uid == 8 then 1 else 0
			assert(not (e[1] == "FriendVisit" and e.uid == 7), "the host is nobody's guest")
		end
		assert(visits == 1, "one FriendVisit, not " .. visits)

		-- Roblox drops whatever goes over its limits
		local names, count = {}, 0
		for name in string.gmatch(ANALYTICS_SOURCE, 'step%(p, "(%a+)"') do
			count += if names[name] then 0 else 1
			names[name] = true
		end
		assert(count == 9, "nine named funnels beside the onboarding one, not " .. count)
		table.clear(sleepers)
		cloud = {}
	end)
	check("server/OwnerTools: no rights by name, group membership, client claims, old owner or late replies", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.alone(3)
		p.Name, p.DisplayName, p.owner, p.TestingSalon = "P7", "P7", true, true
		local s, prof = room.Room.of(p), p.profile
		local function dev(action)
			run(0.6)
			return room.request(p, "dev", action, s.stream[p])
		end
		for _, action in { "check", "start", "cash", "tomorrow", "unlock", "customer", "empty", "moreSlots", "reset", "exit", { owner = 7 }, 0/0 } do
			assert(not dev(action), "ordinary player got a response")
		end
		local tills = 0
		for action in room.ownerActions do
			assert(not dev(action), action .. " answered an ordinary player")
			tills += 1
		end
		assert(tills > 20 and prof == p.profile and prof.cash == 0 and prof.day == nil and not prof.pet and not p:GetAttribute("Staff"), "and did something")
		room.group.owner = 3
		for action in room.ownerActions do
			assert(not dev(action), action .. " touched a real slot")
		end
		assert(prof == p.profile and prof.cash == 0 and not prof.demo and not next(prof.decor) and not s.shared.goal)
		room.group.owner = nil
		assert(not dev("start"))
		room.group.owner, room.group.down = 3, true
		assert(not dev("start"), "failed lookup")
		room.group.down = false
		assert(dev("check") and not dev("cash") and not dev("reset"), "even the owner cannot edit a real slot")
		room.group.owner = 7
		assert(not dev("start"), "ownership was not checked again")
		assert(prof == p.profile and prof.cash == 0 and not p.simulated and s == room.Room.of(p))
		room.group.owner, room.group.delay = 3, 1
		local result
		spawn(function() result = room.request(p, "dev", "start", s.stream[p]) end)
		assert(room.lobby(p, "slot", 2))
		run(2)
		assert(not result and not p.profile.demo and not p.simulated, "lookup returned after the slot changed")
	end)
	check("server/OwnerTools + Save: test slots, mock passes and reset cannot write a real slot, account or daily payout", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local store = newServer()
		local room = newRoom(nil, nil, store)
		room.start()
		local p = room.alone(7)
		local function dev(kind)
			run(0.6)
			return room.request(p, "dev", kind, room.Room.of(p).stream[p])
		end
		p.profile.cash, p.profile.day = 317, 6
		assert(room.request(p, "off", {}))
		run(10)
		local seed = seated(p, 1).seed
		assert(dev("start").slot == 1)
		run(3)
		local test = room.profiles[p]
		assert(test.demo and test.testSlot == 1 and test.stamps == 30 and not cloud.u_7.lock)
		assert(room.staffRequest(p, "open") == "error" and room.staffRequest(p, "check") == "error" and room.staff.multiplier(p) == 1)
		room.group.owner = 8
		assert(not dev("cash") and test.cash == 0 and not dev("reset"), "owner changed while testing")
		room.group.owner = 7
		assert(dev("cash").cash == 10000 and dev("tomorrow").day == 2)
		run(8)
		assert(room.Room.of(p).chairs[1].order.lent, "+1 DAY from a new test salon shows the loan (Shared.Taste)")
		assert(dev("unlock") and test.unlocked.teeth and dev("wash"))
		local s = room.Room.of(p)
		assert(s.chairs[1].order.guide == "wash" and dev("empty") and s.chairs[1].drained > 0)
		assert(dev("time") and s.chairs[1].drained == 0)
		local lessons = 0
		repeat -- the lesson button: each press seats the how-to it named, to the last one and round again
			local name = dev("check").lesson
			assert(dev("lesson"), name)
			local guide, found = s.chairs[1].order.guide, false
			for _, u in Config.UNLOCKS do -- (a new tool's how-to goes by the unlock, a new service's by the service)
				found = found or (u.name == name and test.unlocked[u.id] and guide == (if u.job then u.id else u.services[1]))
			end
			assert(found, `asked for {name}, got {guide}`)
			lessons += 1
		until dev("check").lesson == "Brush"
		assert(lessons == 21, lessons)
		assert(not room.lobby(p, "slot", 8))
		assert(room.lobby(p, "slot", 9) and room.profiles[p].testSlot == 9, "co-op test slots need no pass")
		local tests = room.lobby(p, "slots")
		assert(tests.at == 9 and #tests.list == 4 and #tests.coop == 4 and tests.coop[1] and tests.coop[2] == false)
		assert(room.lobby(p, "slot", 1) and room.profiles[p] == test)
		run(3) -- (dev calls are rate limited)
		for pass in Config.PASSES do
			assert(dev(pass).passes[pass] and p.simulated[pass])
		end
		local cashBefore = test.cash
		assert(dev("starterPack").passes.starterPack and test.cash == cashBefore + Config.STARTER.cash, "the pack, for nothing")
		assert(not dev("starterPack").passes.starterPack and dev("friendPair").passes.friendPair)
		test.cash = cashBefore
		assert(room.request(p, "starterSeen", true) and test.starterSeen and not room.request(p, "starterSeen", 1))
		assert(room.request(p, "spraySeen", true) and test.spraySeen, "the spray bottle is explained once")
		for _, lesson in { "lipsSeen", "blushSeen", "shadowSeen" } do
			assert(room.request(p, lesson, true) and test[lesson], "each kind of makeup is explained once")
		end
		assert(room.request(p, "closingSeen", true) and test.closingSeen and not room.request(p, "closingSeen", 1))
		assert(room.request(p, "truckSeen", true) and test.truckSeen)
		assert(#room.lobby(p, "slots").list == 8 and room.lobby(p, "slot", 8))
		assert(room.profiles[p].testSlot == 8 and not dev("moreSlots"))
		assert(room.request(p, "builderSeen", true) and room.profiles[p].builderSeen)
		assert(dev("cash") and dev("reset").cash == 0 and room.profiles[p].testSlot == 8)
		assert(not room.profiles[p].builderSeen, "a reset slot shows the builder's tour again")
		assert(room.lobby(p, "slot", 1) and room.profiles[p] == test and test.cash == 10000)
		local guest = room.alone(8)
		assert(not room.lobby(guest, "watch", room.Room.of(p).id) and #room.lobby(guest, "salons") == 0)
		assert(not room.lobby(p, "code") and not room.lobby(p, "watch", room.Room.of(guest).id))
		run(10)
		s = room.Room.of(p)
		s.shift.size = 1
		mow(room, p, 1)
		run(30)
		assert(room.request(p, "finish", 1))
		run(80)
		assert(not cloud.u_7_s8 and cloud.u_7.cash == 317 and cloud.u_7.day == 6 and not cloud.u_7.demo and not cloud.u_7.lock)
		assert(cloud.a_7.last == 1 and not cloud.a_7.bought["1"] and not cloud.a_7.slots["8"])
		local left
		spawn(function() left = room.request(p, "dev", "exit", s.stream[p]) end)
		run(3)
		assert(left and not p.simulated and room.profiles[p].cash == 317 and not room.profiles[p].demo)
		assert(seated(p, 1).seed == seed and not store.save(p, test, true), "old demo cannot release a new lease")
		assert(dev("start") and dev("moreSlots"))
		room.quit(p)
		run(3)
		assert(not p.simulated and not cloud.u_7.lock and cloud.u_7.cash == 317)
	end)
	check("server/Room: solo pause holds clock, work, reactions and pay until resume, watching or a partner", function()
		table.clear(sleepers)
		local room = newRoom(nil, true)
		room.start()
		local p = room.join(1)
		run(12)
		local s = room.Room.of(p)
		local c, stream = s.chairs[1], s.stream[p]
		room.request(p, "seated", c.visit)
		run(2)
		local t, drain, life = room.Room.now(s), c.drained, p.profile.life.time
		s.stoneAt = t + 25
		assert(not room.request(p, "pause", true, stream + 1) and room.request(p, "pause", true, stream))
		p.profile.furniture = { rabbit_block = 1 }
		assert(room.request(p, "furnish", { action = "place", id = "rabbit_block", to = "a1", turn = 0, revision = 0 }, s.id))
		assert(s.shared.furniture.places.a1.uid == p.UserId and s.shared.paused, "decorating keeps the solo clock stopped")
		local hair = c.state.hair[1]
		run(50)
		room.op(p, 1, { t = "cut", cells = { 1 }, len = 0 })
		assert(not room.request(p, "finish", 1) and not room.request(p, "stuck", 1) and not room.request(p, "rewind", 1))
		assert(room.Room.now(s) == t and c.drained == drain and life == p.profile.life.time and not c.workAt and c.state.hair[1] == hair)
		assert(room.request(p, "pause", false, stream))
		local rest = p.got[#p.got]
		assert(rest[1] == "stoneRest" and math.abs(rest[2] - 25) < 0.01, "the HUD must resume the salon's cooldown")
		run(2)
		assert(c.drained > drain and c.drained <= drain + 2.25)
		local other = room.alone(2)
		assert(room.request(p, "pause", true, stream) and room.lobby(p, "watch", room.Room.of(other).id))
		assert(not s.shared.paused and s.pausedAt and not room.request(p, "pause", true, stream))
		assert(room.lobby(p, "watch") and not s.pausedAt and not room.request(p, "pause", true, stream))
		assert(room.lobby(p, "watch", room.Room.of(other).id) and room.lobby(p, "flip", 1))
		assert(room.Room.seen(p) == s and s.pausedAt and not s.stream[p], "their own salon, come round to by the arrows, is looked at, not worked")
		assert(room.lobby(p, "watch") and not s.pausedAt and s.stream[p], "and going home works it again")
		assert(math.abs(room.request(p, "sync").stoneRest - 23) < 0.1, "returning from spectate keeps the cooldown")
		assert(room.request(p, "pause", true, s.stream[p]))
		local q = room.join(3)
		assert(not s.pausedAt and not room.request(p, "pause", true, s.stream[p]) and not room.request(q, "pause", true, s.stream[q]))
	end)
	check("server/Room: a salon pauses itself once everybody in it has left the controls alone, and anybody resumes it", function()
		table.clear(sleepers)
		local room = newRoom(nil, true)
		room.start()
		local Room = room.Room
		Room.IDLE = 50
		local p = room.join(1)
		local s = Room.of(p)
		local function awake(...)
			for _, who in { ... } do room.marker(who, "awake") end
		end
		local function sit(...)
			for _ = 1, 20 do
				awake(...)
				run(1)
				local c = s.chairs[1]
				if c and c.waiting then room.request(p, "seated", c.visit) end
				if c and not c.waiting and not c.done and Room.now(s) > c.arriveAt then return c end
			end
			error("nobody sat down")
		end
		local c = sit(p)
		awake(p)
		run(45)
		assert(not s.shared.paused, "not yet")
		awake(p)
		run(45)
		assert(not s.shared.paused, "a touch starts the wait again")
		run(8)
		assert(s.shared.paused and s.shared.idle and s.pausedAt, "alone and away: paused, with the reason")
		local t, drain = Room.now(s), c.drained
		run(200)
		assert(Room.now(s) == t and c.drained == drain, "nothing runs meanwhile")
		assert(room.request(p, "pause", true, s.stream[p]) and s.shared.idle, "the sheet's own request changes nothing")
		assert(room.request(p, "pause", false, s.stream[p]) and not s.shared.paused and not s.shared.idle)
		run(45)
		assert(not s.shared.paused, "a full wait again after resuming")
		assert(room.request(p, "pause", true, s.stream[p]) and not s.shared.idle, "their own pause gives no reason")
		run(100)
		assert(s.shared.paused and not s.shared.idle and room.request(p, "pause", false, s.stream[p]))
		-- in company: only when it is all of them
		local q = room.join(2)
		sit(p, q)
		for _ = 1, 12 do
			awake(q)
			run(10)
		end
		assert(not s.shared.paused, "one of two is working")
		assert(not room.request(p, "pause", true, s.stream[p]), "and nobody stops the clock on a partner")
		run(52)
		assert(s.shared.paused and s.shared.idle, "both away")
		assert(room.request(q, "pause", false, s.stream[q]) and not s.shared.paused, "the guest resumes for both")
		run(52)
		assert(s.shared.idle)
		local r = room.join(3)
		assert(not s.shared.paused and not s.shared.idle and not s.pausedAt, "whoever comes in finds a running salon")
		sit(r)
		run(52)
		assert(s.shared.idle and room.request(p, "nextCustomer", 0) ~= nil and not s.shared.paused, "a key under another screen counts as coming back")
		for _ = 1, 6 do
			awake(r)
			run(10)
		end
		assert(not s.shared.paused)
		room.quit(r)
		run(1)
		assert(s.shared.idle, "the only one at work left: the others are away")
		room.quit(q)
		assert(s.shared.paused and room.request(p, "pause", false, s.stream[p]) and not s.shared.paused, "alone again, and still able to resume")
		-- never between days, nor in Compete
		s.shift.open = false
		s.shift.nextAt = math.huge
		s.shopping[p] = true
		run(120)
		assert(not s.shared.paused, "closing time waits by itself")
		s.shift.open, s.mode = true, "compete"
		assert(Room.asleep(s) and not Room.pause(s, true, true) and not s.shared.paused, "Compete never stops")
		s.mode, s.wanted = "shop", "compete"
		assert(not Room.pause(s, true, true))
		s.wanted, s.playing[p] = nil, nil
		assert(not Room.asleep(s), "nobody pressed Play: the title")
	end)
	check("client/Idle: any key, finger, mouse or stick reports in, a few seconds apart; a worn stick does not", function()
		local clock, loop, began, changed, sent, idle = 0, nil, nil, nil, 0, {}
		local told, shop = {}, false
		local Lobby, Input = { shared = {} }, { using = false, left = 0, up = 0 }
		local modules = { Lobby = Lobby, Input = Input,
			HudPause = { idle = function(free, back) table.insert(idle, { free, back }) end },
			Net = { get = function() return { Shop = { FireServer = function(_, key, on) if key == "inShop" then table.insert(told, on) else assert(key == "awake"); sent += 1 end end } } end } }
		local place = { WaitForChild = function(at, name) return modules[name] or at end }
		local keys = setmetatable({}, { __index = function(_, k) return k end })
		local uis = { InputBegan = { Connect = function(_, f) began = f end }, InputChanged = { Connect = function(_, f) changed = f end } }
		local fn = assert(loadstring(IDLE_SOURCE, "=client/Idle"))
		setfenv(fn, setmetatable({
			game = { GetService = function(_, name) return if name == "UserInputService" then uis else place end },
			script = { Parent = place }, require = function(m) return m end, os = { clock = function() return clock end },
			Enum = { KeyCode = keys, UserInputType = keys },
			task = { spawn = function(f) loop = coroutine.create(f); assert(coroutine.resume(loop)) end, wait = function() coroutine.yield() end },
		}, { __index = getfenv() }))
		local film, free = false, true
		fn().start({ busy = function() return film end, free = function() return free end, open = nop, inShop = function() return shop end })
		local function secs(n)
			sent = 0
			for _ = 1, n do
				clock += 1
				assert(coroutine.resume(loop))
			end
			return sent
		end
		local function io(kind, key, size) return { UserInputType = kind, KeyCode = key, Position = { Magnitude = size or 0 } } end
		secs(6)
		assert(secs(60) == 0, "nobody there: silence")
		began(io("Keyboard", "W"))
		assert(secs(1) == 1, "reported within a second")
		for _ = 1, 20 do
			changed(io("MouseMovement", "Unknown"))
			clock += 1
			assert(coroutine.resume(loop))
		end
		assert(sent <= 6 and sent >= 4, "one report every five seconds")
		secs(6)
		changed(io("Gamepad1", "Thumbstick1", 0.1))
		changed(io("Accelerometer", "Unknown", 9))
		assert(secs(6) == 0, "a worn stick and a phone on a table are nobody")
		changed(io("Gamepad1", "Thumbstick1", 0.6))
		assert(secs(6) == 1)
		Input.using = true
		assert(secs(10) == 2, "a tool held still")
		Input.using, film = false, true
		assert(secs(10) == 2, "a film asks for nothing")
		film = false
		secs(6)
		assert(#idle == 0)
		Lobby.shared.idle = true
		began(io("Touch", "Unknown"))
		secs(2)
		assert(#idle == 2 and idle[1][1] and idle[1][2] and not idle[2][2], "the sheet hears who is back")
		assert(#told == 0, "no shop, no word")
		shop = true
		secs(3)
		shop = false
		secs(3)
		assert(#told == 2 and told[1] == true and told[2] == false, "the shop is reported on a change only")
	end)
	check("server/Continue: same solo visit on rejoin, no early payout, no offline work credit and no second bell", function()
		cloud, down = { u_7 = { day = 3 } }, false
		local function rejoin()
			table.clear(sleepers)
			local store = newServer()
			local room = newRoom(nil, true, store)
			room.start()
			return room, room.alone(7, nil, true), store
		end
		local room, p, store = rejoin()
		assert(room.request(p, "off", {}) and room.request(p, "play"))
		run(12)
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1).cash > 0)
		assert(room.request(p, "nextCustomer", seated(p, 1).visit))
		local s = room.Room.of(p)
		local c = s.chairs[1]
		room.request(p, "seated", c.visit)
		run(8)
		local cash, seed = p.profile.cash, c.seed
		room.op(p, 1, { t = "cut", cells = { 1, 2 }, len = 0 })
		room.op(p, 1, { t = "react", k = "boop" })
		local drain, name, price, color, work, bonus = c.drained, c.order.name, c.order.price, c.order.look.hair, c.work[p], c.react.bonus
		spawn(store.save, p, p.profile)
		run(1)
		assert(cloud.u_7.resume.chair.seed == seed and not p.profile.resume, "private autosave")
		local function plain(value)
			if type(value) == "table" then
				assert(not getmetatable(value), "engine value in checkpoint")
				for k, v in value do
					assert(if #value > 0 then type(k) == "number" and k <= #value else type(k) == "string")
					plain(v)
				end
			else
				assert(type(value) == "string" or type(value) == "boolean" or (type(value) == "number" and math.abs(value) < math.huge))
			end
		end
		plain(cloud.u_7.resume)
		drain = c.drained
		room.quit(p)
		run(3)
		assert(cloud.u_7.cash == cash and cloud.u_7.served == 1 and not cloud.u_7.lock)
		for i = 1, 3 do
			room, p, store = rejoin()
			s = room.Room.of(p)
			c = s.chairs[1]
			assert(not room.request(p, "seated", c.visit) and c.waiting, "early ready must retry after Play")
			run(120)
			assert(c.seed == seed and c.order.name == name and c.order.price == price and c.order.look.hair == color)
			assert(c.state.hair[1] == 0 and c.work[p] == work and c.react.bonus == bonus and c.drained == drain)
			assert(s.tally[p].served == 1 and p.profile.cash == cash and room.Room.now(s) - c.workAt < 3)
			if i < 3 then
				assert(s.shift.size == (if i == 1 then 3 else 5), "a day keeps the size it was saved with")
				if i == 1 then room.quit(p) else room.shutdown() end
				run(3)
				cloud.u_7.resume.size = if i == 1 then 5 else 3 -- (as saved before an update that changed the days)
			end
		end
		assert(room.request(p, "play") and room.request(p, "seated", c.visit))
		mow(room, p, 1)
		run(10)
		spawn(store.save, p, p.profile) -- UpdateAsync will run after the bell
		assert(room.request(p, "finish", 1).cash > 0 and not room.request(p, "finish", 1))
		cash = p.profile.cash
		run(1)
		assert(not cloud.u_7.resume.chair and cloud.u_7.cash == cash, "no stale unpaid chair paired with the new till")
		room.quit(p)
		run(3)
		room, p = rejoin()
		assert(p.profile.cash == cash and p.profile.served == 2 and not room.request(p, "finish", 1))
		assert(room.request(p, "play"))
		run(10)
		assert(room.Room.of(p).shift.spawned == 3 and room.Room.of(p).tally[p].served == 2)
	end)
	check("server/Continue + Surprises: day 2's lost property is back after a rejoin, also in a day saved before it was promised, and paid once", function()
		for try = 1, 12 do
			cloud, down = { u_7 = { day = 2, served = 5 } }, false
			local function rejoin()
				table.clear(sleepers)
				local store = newServer()
				local room = newRoom(nil, true, store)
				room.start()
				local p = room.alone(7, nil, true)
				room.request(p, "play")
				local s = room.Room.of(p)
				for _ = 1, 40 do
					run(1)
					if s.chairs[1] then room.request(p, "seated", s.chairs[1].visit) end
				end
				return room, p, s, s.chairs[1]
			end
			local room, p, s, c = rejoin()
			for _, service in c.order.services do
				service.kind, service.style, service.label = "haircut", "trim", "Trim" -- (whoever came first: a plain cut)
			end
			c.order.lent, c.surprise = nil, nil -- (no tool on loan)
			assert(s.shift.n == 2 and not c.order.guide)
			if try % 2 == 0 then
				s.shift.had.surprise = nil -- as saved before this rule
			else
				s.shift.had.surprise = c.seed
			end
			room.quit(p)
			run(3)
			local seed = c.seed
			room, p, s, c = rejoin()
			local x = c.surprise
			assert(c.continued and c.seed == seed and x and x.def.id == "property" and s.shift.had.surprise == seed, "still in there")
			assert(seated(p, 1).surprise.id == "property", "and they are told")
			local turn = p.profile.propertyTurn
			assert(turn and s.shift.had.propertyTurn == turn and x.state.item == (turn - 1) % 3 + 1 and x.state.place == (turn - 1) % 7 + 1)
			room.quit(p)
			run(3)
			room, p, s, c = rejoin()
			x = c.surprise
			assert(x and p.profile.propertyTurn == turn and x.state.item == (turn - 1) % 3 + 1 and x.state.place == (turn - 1) % 7 + 1, "same object in the same place after reconnecting")
			x.state.p = 1
			run(1)
			assert(not c.surprise and s.shift.had.surprise == true and c.react.surprise > 0, "paid")
			room.quit(p)
			run(3)
			room, p, s, c = rejoin()
			assert(c.seed == seed and not c.surprise and s.shift.had.surprise == true, "not twice")
			room.quit(p)
			run(3)
		end
	end)
	check("server/Continue: untouched orders and progress belong to one slot, stale visits cannot claim them", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, true, newServer())
		room.start()
		local p = room.alone(7)
		assert(room.request(p, "off", {}))
		room.profiles[p].served, room.profiles[p].day = 6, 3
		run(12)
		local first = seated(p, 1)
		assert(room.lobby(p, "slot", 2))
		run(12)
		assert(seated(p, 1).order.tutorial and not room.profiles[p].resume)
		assert(room.lobby(p, "slot", 1))
		local again = seated(p, 1)
		assert(again.continued and first.seed == again.seed and first.order.name == again.order.name and first.visit ~= again.visit)
		assert(room.request(p, "seated", again.visit))
		room.op(p, 1, { t = "cut", cells = { 1 }, len = 0 }, first.visit)
		assert(not room.Room.of(p).chairs[1].workAt and not room.request(p, "finish", 1, first.visit))
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1).cash > 0 and room.profiles[p].served == 7)
		room.quit(p)
		run(3)
		assert(cloud.u_7.served == 7 and not cloud.u_7.resume.chair and cloud.u_7_s2.served == 0 and cloud.u_7_s2.cash == 0)
	end)
	check("server/Shift: solo NEXT seats once, with a full timer after a quick or lingering cover", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local p = room.alone(1)
		run(12)
		local function patience()
			return room.request(p, "sync").chairs[1].patience
		end
		assert(patience() == 1, "still waiting for the client to finish the walk")
		for i, seconds in { 0, 30 } do
			mow(room, p, 1)
			run(10)
			assert(room.request(p, "finish", 1))
			local visit = seated(p, 1).visit
			assert(room.request(p, "nextCustomer", visit - 1) and seated(p, 1).visit == visit, "a late dismissal cannot skip this reveal")
			run(seconds)
			assert(room.request(p, "nextCustomer", visit) and room.request(p, "nextCustomer", visit))
			local c = seated(p, 1)
			assert(c and c.waiting == "cover" and c.walk >= loaded["shared/Motion"].IN - 1e-6, "seated immediately")
			room.request(p, "seated", -1) -- stale message
			run(1) -- even the new mesh takes time to build
			assert(patience() == 1, "no drain behind a cover or while loading")
			assert(room.request(p, "seated", c.visit))
			run(7)
			assert(patience() < 1 and count(p, "customer") == i + 1, "timer runs, old reveal cannot replace them again")
		end
	end)
	check("server/Shift + Save: the last solo bell survives quitting before or after the reveal and shopping, exactly once", function()
		local function rejoin()
			table.clear(sleepers)
			local room = newRoom(nil, nil, newServer())
			room.start()
			return room, room.alone(7, nil, true)
		end
		for _, seconds in { 0, 4, 7 } do
			cloud, down = {}, false
			local room, p = rejoin()
			assert(room.request(p, "off", {}) and room.request(p, "play"))
			run(12)
			for n = 1, 2 do
				if n > 1 then
					assert(room.request(p, "nextCustomer", seated(p, 1).visit))
					assert(room.request(p, "seated", seated(p, 1).visit))
				end
				mow(room, p, 1)
				run(10)
				assert(room.request(p, "finish", 1).tip > 0, "paid trim")
			end
			local card = room.request(p, "sync").summary
			assert(card and card.served == 2 and card.bonus > 0 and card.bonus == math.floor(card.cash * Config.SHIFT.bonus), "settled at the bell")
			local cash = p.profile.cash + Config.dailyBonus(1) -- account write is still in flight
			assert(not room.request(p, "finish", 1), "no second bell")
			run(seconds)
			for visit = 1, 3 do
				room.quit(p)
				run(2)
				room, p = rejoin()
				local entry = room.request(p, "sync")
				assert(p.profile.day == 2 and p.profile.served == 2 and p.profile.cash == cash, "same pay, bonus and day after " .. seconds .. " seconds")
				assert(room.request(p, "play"))
				run(12)
				if visit < 3 then
					assert(entry.summary and entry.summary.bonus == card.bonus and not seated(p, 1), "still shopping")
					if visit == 1 then
						assert(room.request(p, "buy", "brush"), "kit immediately for sale")
						cash -= Config.UNLOCK_BY_ID.brush.price
					else
						assert(p.profile.unlocked.brush and not room.request(p, "buy", "brush"), "bought once")
						assert(room.request(p, "nextShift"))
						cash += Config.dailyBonus(1) -- the punch card: today's hole, once
					end
				else
					assert(not entry.summary and seated(p, 1), "NEXT DAY cleared the visit")
				end
			end
		end
	end)
	check("server/Shift: nobody walks out: past an empty timer they sit, pay for the work and give no tip", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		local c = seated(host, 1)
		mow(room, mate, 1) -- all the work is the partner's, who then leaves the bell alone
		assert(not room.request(host, "finish", 1), "in time, only who worked may ring")
		run(4 * c.order.patience)
		assert(seated(host, 1).seed == c.seed and room.request(host, "sync").chairs[1].patience == 0, "still in the chair, timer empty")
		local cash, full = host.profile.cash, mate.profile.cash
		local result = room.request(host, "finish", 1)
		assert(result and not result.unpaid and result.tip == 0 and result.cash > 0 and result.wait == 0, "anybody may ring now, and the work is paid")
		assert(mate.profile.life.walkouts == 1 and mate.profile.served == 6, "on whoever worked's card as kept waiting")
		assert(host.profile.cash == cash + result.cash and host.profile.life.walkouts == 0 and host.profile.served == 5, "one till, the owner's: paid once, and ringing alone is no work")
	end)
	check("server/Shift: a handover pays the owner who leaves, and nobody spends or pays out from outside", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		mow(room, host, 1)
		run(10)
		local s = room.Room.of(host)
		assert(not room.request(mate, "furnish", { action = "open" }, s.id), "only the owner furnishes")
		local other = room.alone(3)
		run(2)
		assert(room.lobby(host, "watch", room.Room.of(other).id))
		assert(not room.lobby(host, "modeNow", "compete") and not s.wanted, "not from outside the salon")
		assert(room.lobby(host, "watch"))
		local c = s.chairs[1]
		local result = Orders.score(c.state, c.order, c.drained)
		local a, b = host.profile.cash, mate.profile.cash
		room.quit(host)
		run(15)
		assert(host.profile.cash == a + result.cash - result.tip and mate.profile.cash == b, "paid for the work so far, into their own till")
		assert(s.chairs[1] ~= c and s.shift.n == (mate.profile.day or 1), "the next owner starts their own day")
	end)
	check("server/Shift: a shared shop has one till and one set of supplies, the owner's", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		host.profile.cash, mate.profile.cash = 1000, 7
		local ok, why = room.request(mate, "buy", "wash")
		assert(not ok and why:find("Only P1") and mate.profile.cash == 7, "only the owner spends")
		local seen = room.Room.face(mate)
		assert(seen.cash == 1000 and seen.own == 7 and seen.unlocked == host.profile.unlocked and seen.stars == mate.profile.stars, "a guest sees the owner's salon, keeping their own records")
		mow(room, mate, 1)
		run(8) -- (faster is a script)
		local result = room.request(mate, "finish", 1)
		assert(result and host.profile.cash == 1000 + result.cash and room.Room.face(mate).cash == host.profile.cash, "the guest's work fills the owner's till")
		local last
		for _, m in mate.got do
			last = if m[1] == "profile" then m[2] else last
		end
		assert(last.cash == host.profile.cash and last.own == mate.profile.cash, "and the guest is told")
		room.quit(host)
		assert(room.Room.face(mate) == mate.profile, "the owner gone, what is left is your own")
	end)
	check("server/Shift: two unlocks to choose from: the owner picks, what is passed over stays, the pace and what needs what hold", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 5
		room.start()
		local host, mate = room.join(1, { starter = true, brush = true, pimples = true, cooler = true, mohawk = true }), room.join(2, { starter = true, strips = true })
		host.profile.cash, mate.profile.cash = 1000, 1000
		local s = room.Room.of(host)
		s.shopping[host], s.shift.nextAt = true, math.huge -- an evening
		local function refused(p, id, why)
			local cash = p.profile.cash
			local ok, line = room.request(p, "buy", id)
			assert(not ok and string.find(line, why) and p.profile.cash == cash, id .. ": " .. tostring(line))
		end
		refused(host, "strips", "Unlock Pore Care first")
		refused(host, "makeup", "later truck")
		refused(mate, "kitchen", "Only P1")
		assert(room.request(host, "buy", "pores"), "the second of the two")
		assert(not host.profile.unlocked.kitchen and host.profile.early.pores and host.profile.cash == 905, "for its own price")
		assert(table.find(room.look(mate).unlocks, "pores") and room.Room.face(mate).early == host.profile.early, "the guest works with it and sees the same truck")
		assert(Config.supplies(room.Room.face(mate))[1].item.id == "kitchen" and Config.supplies(room.Room.face(mate))[2].item.id == "strips", "the other one stays, the next slides in")
		run(3)
		assert(room.request(host, "buy", "strips"), "day 5 brings a fourth and a fifth evening's worth")
		run(3)
		refused(host, "kitchen", "before the close of day 5")
		refused(host, "wash", "before the close of day 5")
		host.profile.day = 6
		assert(room.request(host, "buy", "kitchen") and host.profile.early == nil, "back in step")
		refused(host, "wash", "before the close of day 6")
		assert(host.profile.fresh[1] == "pores" and host.profile.fresh[3] == "kitchen", "customers ask for them in the order they were bought")
		room.quit(host)
		assert(room.Room.face(mate).early == nil and not mate.profile.unlocked.pores and mate.profile.unlocked.strips and mate.profile.cash == 1000, "the guest's own salon is as it was")
	end)
	check("server/Save: what was bought out of order comes back so, junk and old saves carry none", function()
		local function load(data)
			cloud, down = { u_7 = data }, false
			local C = newServer()
			local p, got = join(C)
			run(5)
			return got.profile, C, p
		end
		local prof, C, p = load({ kit = 2, cash = 5, served = 9, day = 5, unlocked = { starter = true, brush = true, pores = true }, early = { pores = true, makeup = true, nope = true, brush = "x" }, tasted = true })
		assert(prof.early.pores and next(prof.early, next(prof.early)) == nil and prof.tasted == true, "only what is owned")
		spawn(C.save, p, prof, true)
		run(5)
		assert(cloud.u_7.early.pores and load(cloud.u_7).early.pores, "there and back")
		prof = load({ kit = 2, cash = 5, served = 9, day = 9, unlocked = { starter = true, clippers = true }, early = 7, tasted = "yes" })
		assert(prof.early == nil and prof.tasted == nil and prof.unlocked.clippers, "an old save loses nothing")
		assert(Config.supplies(prof)[1].item.id == "brush" and Config.supplies(prof)[1].stock and Config.supplies(prof)[2].item.id == "pimples", "and has its gaps to choose from")
	end)
	setfenv(assert(loadstring(SURPRISE_TESTS, "=surprises")), setmetatable({ CFrame = CF, Vector3 = V3, Vector2 = V2, Color3 = C3, typeof = typeofShim }, { __index = _G }))({
		check = check, newRoom = newRoom, seated = seated, count = count, loaded = loaded, sleepers = sleepers, run = run,
		client = CLIENT_SURPRISES_SOURCE, callers = CLIENT_CALLERS_SOURCE, sandwich = CLIENT_SANDWICH_SOURCE, phone = CLIENT_PHONECALL_SOURCE, gum = CLIENT_GUM_SOURCE, property = CLIENT_PROPERTY_SOURCE, store = function()
			cloud, down = {}, false
			return newServer()
		end,
	})
	do -- Shared.Taste: a late tool lent to one customer of day 2
		local OPS = { maskbrush = function()
			return { t = "paint", layer = "mask", amt = 0.1 }
		end, toothbrush = function(c)
			return { t = "brush", tooth = c.state.toothIds[1], amt = 0.3 }
		end, lipstick = function()
			return { t = "makeup", kind = "lips", color = 2, amt = 0.1 }
		end, cream = function()
			return { t = "paint", layer = "cream", amt = 0.1 }
		end }
		local function dayTwo(setup, saves)
			table.clear(sleepers)
			local room = newRoom(nil, nil, saves)
			room.day = 2
			room.start()
			return room, setup and setup(room)
		end
		check("server/Shift: a late tool on loan is for play: no share, no pay, no timer, no lost score, multiplayer too", function()
			local room = dayTwo()
			local host, mate = room.join(1), room.join(2)
			run(12)
			local s = room.Room.of(host)
			local c = s.chairs[1]
			local lent = c.order.lent
			assert(OPS[lent] and seated(host, 1).order.lent == lent and seated(mate, 1).order.lent == lent, "both are told")
			assert(not host.profile.tasted, "not before they try it")
			local late = room.join(3)
			assert(seated(late, 1).order.lent == lent, "a latecomer too")
			run(30)
			assert(c.drained == 0, "nobody hurries them")
			local before = Orders.score(c.state, c.order, 0)
			local n = count(host, 1)
			room.op(mate, 1, OPS[lent](c))
			assert(count(host, 1) == n + 1, "the others see it")
			assert(not next(c.work) and not next(c.helpers) and not c.workAt and not c.touchedAt, "playing is no work")
			assert(host.profile.tasted and not mate.profile.tasted, "the owner's turn; a guest keeps their own")
			for id, op in OPS do
				if id ~= lent then
					room.op(host, 1, op(c))
				end
			end
			room.op(host, 1, { t = "gem", tooth = c.state.toothIds[1] })
			assert(count(host, 1) == n + 1 and next(c.state.gems) == nil, "and nothing else is lent")
			for id in host.profile.unlocked do
				assert(id == "starter", "nothing is owned")
			end
			assert(#room.look(host).unlocks == 1)
			local after = Orders.score(c.state, c.order, 0)
			assert(after.total == before.total and after.cash == before.cash and #after.steps == #before.steps and after.tip == before.tip, "nothing is scored or paid for it")
			run(20)
			assert(c.drained == 0 and not room.request(mate, "finish", 1), "no share, no bell")
			room.op(host, 1, { t = "cut", cells = { 1, 2 }, len = 0 })
			run(20)
			assert(c.drained > 2 and c.drained < 4, "the timer runs on for a moment after real work: " .. c.drained)
			mow(room, host, 1)
			run(5)
			local cash = mate.profile.cash
			local result = room.request(host, "finish", 1)
			assert(result and result.stars and not c.helpers[mate] and mate.profile.cash == cash, "the player gets no pay for playing")
			run(25)
			c = s.chairs[1]
			assert(c and not c.order.lent, "one customer, once")
			run(10)
			n = count(host, 1)
			for _, op in OPS do
				room.op(host, 1, op(c))
			end
			assert(count(host, 1) == n, "the tool is back on the shelf")
		end)
		check("server/Shift: nothing is lent on another day, in Compete, or of what the salon has; multiplayer goes by the owner", function()
			for day = 1, 4 do
				table.clear(sleepers)
				local room = newRoom()
				room.day = day
				room.start()
				local p = room.join(1)
				run(12)
				assert((room.Room.of(p).chairs[1].order.lent ~= nil) == (day >= 2 and day <= loaded["shared/Taste"].LAST), "day " .. day)
			end
			-- Day 1's second customer (last of the shift) previews the clay mask, skipping Tilly.
			do
				table.clear(sleepers)
				local room = newRoom()
				room.day = 1
				room.start()
				local p = room.alone(1, nil, nil, nil, nil, 0)
				run(12)
				local s = room.Room.of(p)
				assert(s.chairs[1].order.tutorial and not s.chairs[1].order.lent, "Tilly gets no loan")
				mow(room, p, 1)
				run(5)
				assert(room.request(p, "finish", 1), "finish Tilly")
				run(25)
				assert(s.chairs[1] and s.chairs[1].order.lent == "maskbrush", "day 1 customer 2 lends clay mask")
			end
			local room = dayTwo()
			local host = room.join(1, { starter = true, teeth = true, makeup = true })
			local mate = room.join(2, { starter = true, mask = true, clay = true })
			mate.profile.tasted = true
			run(12)
			local got = room.Room.of(host).chairs[1].order.lent
			assert(got == "cream" or got == "maskbrush", "the owner has no cream or mask, whatever the guest has at home")
			room = dayTwo()
			host, mate = room.join(1), room.join(2)
			assert(room.lobby(host, "mode", "compete"))
			run(60)
			local s = room.Room.of(host)
			assert(s.mode == "compete", "test setup")
			for _, c in s.chairs do
				assert(not c.order.lent, "a duel is about the score")
			end
			assert(not host.profile.tasted)
		end)
		check("server/Shift: a job done badly twice in a row is counted for whoever worked, never in Compete, and the lesson clears it", function()
			for _, mode in { "coop", "compete" } do
				local room = dayTwo()
				local host, mate = room.join(1), room.join(2)
				if mode == "compete" then
					assert(room.lobby(host, "mode", "compete"))
				end
				run(60)
				local s = room.Room.of(host)
				local chair = if mode == "compete" then s.seat[host] else 1
				s.chairs[chair].order.services = { { kind = "haircut", style = "trim", label = "Trim" } }
				host.profile.poor = { haircut = 1 }
				room.op(host, chair, { t = "cut", cells = { 1, 2, 3 }, len = 0.9 })
				run(60)
				assert(room.request(host, "finish", chair))
				assert(host.profile.poor.haircut == (if mode == "compete" then 1 else 2), mode .. ": " .. tostring(host.profile.poor.haircut))
				assert(not mate.profile.poor, "whoever did nothing has nothing to learn")
				if mode == "coop" then
					assert(not room.request(host, "relearnt", 5) and not room.request(host, "relearnt", "wash"))
					assert(room.request(host, "relearnt", "haircut") and not host.profile.poor.haircut and not room.request(host, "relearnt", "haircut"), "once")
				end
			end
		end)
		check("server/Shift: a purchase goes before the loan, and multiplayer owner gone or no memory leaves the turn unused", function()
			local room = dayTwo()
			local host = room.join(1, { starter = true, brush = true, pimples = true })
			host.profile.fresh = { "brush", "pimples" }
			run(12)
			local s = room.Room.of(host)
			assert(s.shift.size == 2 and s.chairs[1].fresh and not s.chairs[1].order.lent, "first what they bought")
			mow(room, host, 1)
			run(10)
			assert(room.request(host, "finish", 1))
			run(25)
			local c = s.chairs[1]
			assert(c.surprise.def.id == "property" and not c.fresh and not c.order.lent and host.profile.fresh[1] == "pimples", "the last one has the day's surprise, the other purchase waits")
			room = dayTwo()
			local mate
			host, mate = room.join(1), room.join(2)
			run(12)
			s = room.Room.of(host)
			local visit = s.chairs[1].visit
			assert(s.chairs[1].order.lent)
			room.quit(host)
			run(1)
			assert(not (s.chairs[1] and not s.chairs[1].done and s.chairs[1].visit == visit), "the loan leaves with the owner's customer")
			assert(not host.profile.tasted and not mate.profile.tasted, "nobody's turn is used up")
			room = dayTwo()
			host, mate = room.join(1), room.join(2)
			run(12)
			s = room.Room.of(host)
			visit = s.chairs[1].visit
			assert(not room.request(host, "stuck", 1) and room.request(mate, "stuck", 1), "no phone here can show them")
			run(15)
			assert(s.chairs[1].visit ~= visit and s.shift.spawned == s.shift.size and s.chairs[1].surprise and not s.chairs[1].order.lent and not host.profile.tasted, "the last one has the surprise, the turn is unused")
		end)
		check("server/Rewind + Continue: a loan is still there after turning back time and after rejoining", function()
			local room = dayTwo()
			local host, mate = room.join(1), room.join(2)
			host.owned = { timeStone = true }
			run(12)
			local c = room.Room.of(host).chairs[1]
			c.order.lent = "toothbrush"
			local tooth = c.state.toothIds[1]
			c.state.teeth[tooth], c.past = 1, nil
			run(12)
			room.op(mate, 1, { t = "brush", tooth = tooth, amt = 0.4 })
			assert(c.state.teeth[tooth] < 1, "test setup")
			run(5)
			assert(room.request(host, "rewind", 1) and c.state.teeth[tooth] == 1 and c.order.lent == "toothbrush" and host.profile.tasted, "dirty again, still lent")
			run(10)
			room.op(mate, 1, { t = "brush", tooth = tooth, amt = 0.4 })
			assert(c.state.teeth[tooth] < 1, "and brushed again")

			cloud, down = { u_7 = { kit = 2, day = 2, served = 5, unlocked = { starter = true }, off = {} } }, false
			local function rejoin()
				table.clear(sleepers)
				local store = newServer()
				local again = newRoom(nil, nil, store)
				again.start()
				return again, again.alone(7, nil, true)
			end
			local p
			room, p = rejoin()
			assert(room.request(p, "off", {}) and room.request(p, "play"))
			run(12)
			c = room.Room.of(p).chairs[1]
			local lent, seed = c.order.lent, c.seed
			assert(lent, "test setup")
			room.request(p, "seated", c.visit)
			run(3)
			room.op(p, 1, OPS[lent](c))
			assert(room.profiles[p].tasted)
			room.quit(p)
			run(3)
			assert(cloud.u_7.tasted == true and cloud.u_7.resume.chair.order.lent == lent, "saved with the customer")
			assert(not cloud.u_7.unlocked.teeth and not cloud.u_7.unlocked.makeup and not cloud.u_7.unlocked.mask, "never as owned")
			room, p = rejoin()
			assert(room.request(p, "play"))
			run(12)
			c = room.Room.of(p).chairs[1]
			assert(c.seed == seed and c.order.lent == lent, "the same customer, the same loan")
			room.request(p, "seated", c.visit)
			local n = count(p, 1)
			room.op(p, 1, OPS[lent](c))
			assert(count(p, 1) >= n and c.drained == 0 and not c.workAt)
		end)
	end
	check("server/Shift: no customer ever costs a stylist money, alone, in co-op and in Compete", function()
		for _, mode in { "shop", "coop", "compete" } do
			for _, loss in { 0, 1e6 } do -- 0 = the real rules at their worst; else something in the chair (a bonus, an event, a surprise) that took money
				table.clear(sleepers)
				local room = newRoom()
				room.start()
				local host = room.join(1)
				local crew = if mode == "shop" then { host } else { host, room.join(2) }
				if mode == "compete" then
					room.lobby(host, "mode", "compete")
				end
				run(25)
				for _, p in crew do
					p.profile.cash = 500
				end
				room.reactions.onFinish = function(_, _, result)
					result.cash -= loss
					result.tip -= loss
				end
				local s = room.Room.of(host)
				assert(s.mode == mode, "test setup: " .. s.mode)
				for i, p in crew do
					local chair = if mode == "compete" then s.seat[p] else 1
					mow(room, p, chair, if mode == "coop" and i == 1 then crew[2] else nil)
					for _, c in s.chairs do
						c.state.slaps, c.state.penalty, c.drained = 99, 99, 1e6
					end
					run(10)
					if s.chairs[chair] and not s.chairs[chair].done then
						assert(room.request(p, "finish", chair), "finished")
					end
				end
				for _, p in crew do
					local card
					for _, m in p.got do
						card = if m[1] == "result" then m[3] else card
					end
					assert(card and card.cash >= 0 and card.tip >= 0, mode .. ": the receipt")
					assert(p.profile.cash >= 500 and s.tally[p] == nil or s.tally[p].cash >= 0, mode .. ": the till")
					assert(p.profile.cash >= 500, mode .. ": their money")
				end
			end
		end
	end)
	check("server/Shift: whoever has to go before the bell pays for the work so far", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local host, mate = room.join(1), room.join(2, { starter = true, pores = true })
		run(10)
		-- wants something only the partner can do
		room.Room.of(host).chairs[1].order.services = { { kind = "haircut", style = "trim", label = "Trim" }, { kind = "pores", label = "Pore Cleaning" } }
		mow(room, host, 1)
		run(8) -- (faster is a script)
		local cash, seed = host.profile.cash, seated(host, 1).seed
		room.quit(mate)
		local c = seated(host, 1)
		assert(c and #c.order.services == 1 and c.order.services[1].kind == "haircut", "nobody goes: the pores come off the order (Shift.dropImpossible)")
		assert(host.profile.cash == cash and room.request(host, "finish", 1) and host.profile.cash > cash and host.profile.served == 6, "the haircut is paid at the bell")
		run(20)
		assert(seated(host, 1) and seated(host, 1).seed ~= seed, "and the next one comes")
		-- a device that cannot draw them any more
		mow(room, host, 1)
		run(8)
		cash = host.profile.cash
		assert(room.request(host, "stuck", 1) and host.profile.cash > cash, "sent off, paid")
		local paid = host.profile.cash - cash
		assert(count(host, "toast", "$" .. paid .. " for the work so far") == 1 and count(host, "toast", "had to go") == 1 and count(host, "result") == 1, "told so")
		assert(host.profile.served == 6 and host.profile.life.earned >= paid, "no stars for half a job")
		-- closing the salon with somebody in the chair
		run(12)
		mow(room, host, 1)
		run(8)
		cash = host.profile.cash
		room.quit(host)
		assert(host.profile.cash > cash, "nobody forgets to pay on the way out")
	end)
	check("server/Shift: shutdown pays both stylists for unfinished work before closing either profile", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		run(10)
		mow(room, a, 1, b) -- (co-op: both on the one customer)
		run(10)
		local c = room.Room.of(a).chairs[1]
		local result = Orders.score(c.state, c.order, c.drained)
		room.shutdown()
		assert(a.profile.cash == result.cash - result.tip and b.profile.cash == 0, "one till, the owner's, paid once")
	end)
	check("server/Shift: work counts for whoever did it while they watch another salon, and the owner's till takes it", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate, star = room.join(1), room.join(2), room.alone(3)
		run(10)
		mow(room, mate, 1)
		run(8)
		assert(room.lobby(mate, "watch", room.Room.of(star).id))
		local a, b = host.profile.cash, mate.profile.cash
		local result = room.request(host, "finish", 1)
		assert(result and result.cash > 0, "whoever is left may ring")
		assert(mate.profile.cash == b and mate.profile.served == 6 and count(mate, "result") == 0, "their customer, and nothing about it on their screen")
		assert(host.profile.cash == a + result.cash and host.profile.served == 5, "the money is the salon's")
	end)
	check("server/Shift: a phone's failures beside a partner who serves do not empty the salon", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 7 -- (six customers)
		room.start()
		local phone, phone2, partner = room.join(1), room.join(2), room.join(3)
		run(10)
		assert(seated(partner, 1), "a customer for the three")
		for _, p in { phone, phone2 } do
			assert(room.request(p, "stuck", 1) == false, "the partner still sees them")
			run(0.5)
		end
		room.op(partner, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
		assert(room.request(partner, "finish", 1), "the partner serves them")
		room.quit(partner)
		for try = 1, 2 do
			run(15)
			assert(seated(phone, 1), "the phones get customers of their own to try " .. try)
			assert(room.request(phone, "stuck", 1) == false, "the other phone may still manage")
			assert(room.request(phone2, "stuck", 1) == true, "sent off")
		end
		run(30)
		assert(not seated(phone, 1), "two failures in a row for everyone: nobody new")
		for _, p in { phone, phone2 } do
			assert(count(p, "toast", "out of memory") >= 4, "and every phone keeps being told why")
			local logged = 0
			for _, e in room.funnels do
				logged += if e[1] == "OutOfMemory" and e.uid == p.UserId then 1 else 0
			end
			assert(logged == 1, "logged once per phone")
		end
		room.join(4)
		run(10)
		assert(seated(phone, 1), "somebody who can work: open again")
	end)
	check("server/Shift: two phones stuck on one customer are both stuck; work clears it", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		run(10)
		local cut = { t = "cut", cells = { 1, 2, 3 }, len = 0.05 }
		local ok, why = room.request(a, "stuck", 1)
		assert(ok == false and string.find(why, "partner", 1, true), "told why nothing happens")
		room.op(a, 1, cut)
		assert(room.request(b, "stuck", 1) == false, "a has worked since: not stuck any more")
		assert(room.request(a, "stuck", 1) == true, "now nobody sees them")
		run(10)
		assert(seated(a, 1), "the next one")
		room.op(a, 1, cut)
		assert(room.request(b, "stuck", 1) == false, "a works on them: that customer stays")
	end)
	check("server/Shift: every tooth under the toothbrush gets clean, scrubbing stays capped", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1, { starter = true, teeth = true })
		run(10)
		local teeth, ids = room.Room.of(p).chairs[1].state.teeth, {}
		for n in teeth do
			teeth[n] = 1
			table.insert(ids, n)
		end
		assert(#ids >= 8, "a mouth full")
		local function rub(amt)
			for i = 1, 8 do
				room.op(p, 1, { t = "brush", tooth = ids[i], amt = amt })
			end
		end
		for _ = 1, 20 do -- 3 s of the client's flushes
			rub(0.04)
			run(0.15)
		end
		for i = 1, 8 do
			assert(math.abs(teeth[ids[i]] - 0.2) < 1e-6, "a stroke was dropped")
			teeth[ids[i]] = 1
		end
		run(2)
		rub(0.5)
		rub(0.5)
		local left = 0
		for i = 1, 8 do
			left += teeth[ids[i]]
		end
		assert(left == 4, "4 teeth's worth at once is the limit")
	end)
	check("server/Shift: a brow is only cut and filled by shapes made in advance, the pencil needs the unlock, all of it syncs", function()
		local BrowCut = loaded["shared/BrowCut"]
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1, { starter = true, brows = true }), room.join(2)
		run(10)
		local whole = seated(host, 1).state.brow
		local n = #whole
		local function brow(p) -- as someone who joins now gets it
			return room.request(p, "sync").chairs[1].state.brow
		end
		room.op(mate, 1, { t = "brow", cells = { 1, 2, 3 }, to = 0 })
		room.op(mate, 1, { t = "brow", side = 3, to = 0 })
		room.op(host, 1, { t = "brow", side = 1, to = 1 })
		room.op(host, 1, { t = "brow", side = 1, slit = 3, to = 0 })
		assert(n == 320 and brow(host) == whole, "bad brow ops are thrown away, cells of their own and slits nobody ordered too")
		local function after(...) -- {to, side}: what the shapes alone make of it
			local cells = BrowCut.full()
			for _, op in { ... } do
				for _, c in BrowCut.preset(nil, op[1], op[2]) do
					cells[c] = if BrowCut.takes(cells[c], op[1]) then op[1] else cells[c]
				end
			end
			return BrowCut.encode(cells)
		end
		room.op(mate, 1, { t = "brow", side = 1, to = 0, cells = { 1, 2, 3 } })
		room.op(mate, 1, { t = "brow", side = 2, to = 0 })
		room.op(host, 1, { t = "brow", side = 1, to = 2 })
		local late = room.join(3)
		run(1)
		assert(brow(late) ~= whole and brow(late) == after({ 0, 1 }, { 0, 2 }, { 2, 1 }), "whoever joins late sees the cut")
		local locked = newRoom()
		locked.start()
		local starter = locked.join(4)
		run(10)
		local function said()
			local n = 0
			for _, m in starter.got do
				n += if m[1] == "say" and m[2] == 1 and table.find(Orders.LINES.brow, m[3]) then 1 else 0
			end
			return n
		end
		locked.op(starter, 1, { t = "brow", side = 1, to = 0 })
		locked.op(starter, 1, { t = "brow", side = 2, to = 0 })
		locked.op(starter, 1, { t = "brow", side = 1, to = 2 })
		assert(locked.request(locked.join(5), "sync").chairs[1].state.brow == after({ 0, 1 }, { 0, 2 }), "the starter clippers shave, but the pencil has to be bought")
		assert(said() == 1, "they notice, once per slip")
	end)
	check("server/Shift: the pore field syncs, bad vac ops are thrown away", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1, { starter = true, pores = true }), room.join(2)
		host.profile.fresh = { "pores" } -- guarantee the service before the shift can close
		run(10)
		local chair = 1
		local function pores(p)
			return room.request(p, "sync").chairs[chair].state.pores
		end
		local whole = seated(host, chair).state.pores
		assert(#whole >= 4 and whole == string.rep("4", #whole), "all plugged, four deep")
		for _, amt in { 0, #whole + 1, 1.5, 0 / 0, "all" } do
			room.op(host, chair, { t = "vac", amt = amt, left = 3 })
		end
		for _, left in { -1, 4, 0.5, 0 / 0, "3" } do
			room.op(host, chair, { t = "vac", amt = 1, left = left })
		end
		room.op(host, chair, { t = "vac", cells = { 1 }, left = 3 })
		assert(pores(host) == whole, "bad vac ops are thrown away")
		room.op(mate, chair, { t = "vac", amt = 2, left = 3, cells = { 1, 3 } })
		local late = room.join(3)
		run(1)
		local plugs = {}
		for i = 1, #whole do
			plugs[i] = 4
		end
		for _, i in State.pulled({ pores = plugs }, { amt = 2, left = 3 }) do
			plugs[i] = 3
		end
		assert(pores(late) == table.concat(plugs), "whoever joins late sees the same pores, and which ones is not up to the sender")
	end)
	check("server/Shift: a nose strip needs its unlock and time to set, a partner may finish it, latecomers see it half off", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1, { starter = true, pores = true }), room.join(2)
		host.profile.fresh = { "pores" }
		run(10)
		local chair = 1
		local function now(p)
			return room.request(p, "sync").chairs[chair].state
		end
		room.op(host, chair, { t = "strip" })
		assert(not now(host).strip, "not without the unlock")
		host.profile.unlocked.strips = true
		room.op(host, chair, { t = "tug", side = 1, p = 0.5 })
		room.op(host, chair, { t = "strip" })
		assert(now(mate).strip and now(mate).strip.p == 0, "stuck on, for everybody")
		room.op(host, chair, { t = "tug", side = 1, p = 1 })
		assert(now(mate).strip, "still damp")
		run(State.STRIP.set)
		for _, bad in { { side = 0, p = 0.5 }, { side = 1, p = 0 / 0 }, { side = 1, p = -1 }, { side = 1 }, { p = 0.5 }, { side = "1", p = 0.5 }, { side = 1, p = "x" } } do
			bad.t = "tug"
			room.op(host, chair, bad)
		end
		assert(now(mate).strip.p == 0, "bad tugs are thrown away")
		room.op(host, chair, { t = "tug", side = 1, p = 0.5 })
		local late = room.join(3)
		run(1)
		local half = now(late)
		assert(half.strip.p == 0.5 and half.strip.side == 1 and string.find(half.pores, "0") and string.find(half.pores, "4"), "half off for whoever joins")
		room.op(mate, chair, { t = "tug", side = 1, p = 7 })
		local off = now(late)
		assert(not off.strip and select(2, string.gsub(off.pores, "0", "")) > select(2, string.gsub(half.pores, "0", "")), "a partner takes it off, and more came out")
	end)
	check("server/Shift: rubbing by nothing is no help", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1, { starter = true, teeth = true, massage = true }), room.join(2)
		run(10)
		local tooth = next(seated(host, 1).state.teeth)
		for _, amt in { 0, -1, 1e-6 } do
			room.op(mate, 1, { t = "massage", amt = amt })
			room.op(mate, 1, { t = "brush", tooth = tooth, amt = amt })
		end
		room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
		assert(not room.request(mate, "finish", 1), "no work, no bell")
		assert(room.request(host, "finish", 1))
		assert(host.profile.served == 6 and mate.profile.served == 5, "nothing done must not count as served")
		run(30) -- (the next one walks in)
		room.op(host, 1, { t = "massage", amt = 0.05 })
		room.op(mate, 1, { t = "massage", amt = 0.05 })
		assert(room.request(host, "finish", 1))
		assert(host.profile.served == 7 and mate.profile.served == 6, "a real rub does")
	end)
	check("server/Shift: repeated cells and sweep spots count only once toward a fair share", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		local cells = {}
		for i = 1, 40 do
			cells[i] = i
		end
		room.op(host, 1, { t = "cut", cells = cells, len = 0.05 })
		room.op(mate, 1, { t = "cut", cells = table.create(40, 50), len = 0.05 })
		local c = room.Room.of(host).chairs[1]
		local fallen = State.fallen(c.state)
		for i, amount in fallen do
			if amount > 0 then
				room.op(mate, 1, { t = "sweep", spots = table.create(15, i), upto = table.create(15, amount) })
				break
			end
		end
		assert((c.work[mate] or 0) <= 2 and not room.request(mate, "finish", 1), "one snip and one spot cannot ring")
	end)
	check("server/Shift: a drive-by snip earns only the share, each card shows its own pay, a partner leaving keeps the day", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		local function last(p, kind)
			for i = #p.got, 1, -1 do
				if p.got[i][1] == kind then
					return p.got[i]
				end
			end
			return nil
		end
		local size, cells = last(host, "shift")[2].size, {}
		for i = 1, 40 do
			cells[i] = i
		end
		room.op(host, 1, { t = "cut", cells = cells, len = 0.05 })
		room.op(mate, 1, { t = "cut", cells = { 50 }, len = 0.05 })
		run(60)
		local cash = mate.profile.cash
		assert(room.request(host, "finish", 1))
		assert(mate.profile.served == 5 and host.profile.served == 6, "one snip is no help")
		local mine, theirs = last(host, "result")[3], last(mate, "result")[3]
		assert(theirs.cash == mate.profile.cash - cash and theirs.cash == math.floor(mine.cash * Config.SHIFT.coopShare + 0.5), "each card shows its own pay")
		room.quit(mate)
		run(1)
		assert(size == 3 and room.Room.of(host).shift.size == size, "co-op: one customer at a time, the same day whoever leaves")
	end)
	check("server/Shift: hair is swept as far as it has fallen, a mask needs the tub, a torn one may go on again", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		run(10)
		local function state(p)
			return State.restore(Orders.stubHead(), room.request(p, "sync").chairs[1].state)
		end
		local spots = {}
		for s in state(host).swept do
			spots[s] = s
		end
		local cells = {}
		for c in state(host).scalp do
			cells[c] = c
		end
		room.op(host, 1, { t = "cut", cells = table.move(cells, 1, 100, 1, {}), len = 0.05 })
		run(2)
		local fallen, bad = State.fallen(state(host)), table.create(#spots, 0 / 0)
		for _, op in { { spots = { 0 }, upto = { 1 } }, { spots = { #spots + 1 }, upto = { 1 } }, { spots = spots, upto = bad }, { spots = {}, upto = {} }, { spots = spots } } do
			op.t = "sweep"
			room.op(host, 1, op)
		end
		local fell, loose = State.litter(state(host))
		assert(fell > 1 and loose == fell, "bad sweeps are thrown away")
		room.op(mate, 1, { t = "sweep", spots = spots, upto = table.create(#spots, 1e6) })
		assert(select(2, State.litter(state(mate))) == 0, "all of it swept")
		room.op(host, 1, { t = "cut", cells = table.move(cells, 101, 200, 1, {}), len = 0.05 })
		run(2)
		assert(select(2, State.litter(state(room.join(3)))) > 1, "but nobody sweeps ahead of the cut")
		local paint = { t = "paint", layer = "mask", amt = 0.4, cells = { 1, 2, 3 }, at = { 0, 1 } }
		room.op(host, 1, paint)
		assert(state(host).mask == 0, "no mask without the tub")
		host.profile.unlocked.clay = true -- the tub is the owner's: a guest's own would not count
		room.join(4)
		run(1)
		for _, amt in { 0, -1, 0 / 0, "1", false, 1e-9 } do -- (1e-9: would keep a mask wet for ever)
			room.op(host, 1, { t = "paint", layer = "mask", amt = amt })
		end
		room.op(host, 1, { t = "paint", layer = "mask", cells = { 1, 2, 3 } })
		assert(state(host).mask == 0, "cells alone paint nothing")
		table.clear(mate.got)
		room.op(host, 1, paint)
		local heard = 0
		for _, m in mate.got do
			if m.from == "Op" then
				heard += 1
				assert(m[2].t == "paint" and m[2].amt == 0.4 and not m[2].cells and not m[2].at, "nobody hears where it was rubbed")
			end
		end
		assert(heard == 1 and state(host).mask == 0.4 and state(mate).mask == 0.4, "the same for everybody")
		room.op(host, 1, { t = "peel", q = 1 }) -- still wet: the server calls it torn
		assert(state(host).peeled == 0.5, "peeled too soon")
		room.op(host, 1, { t = "paint", layer = "mask", amt = 0.1, again = true })
		local again = state(host)
		assert(again.peeled == false and again.mask == 0.1, "a new coat")
	end)
	check("server/Shift: nobody comes for a service that anyone here has switched off", function()
		local function all()
			local u = { starter = true }
			for _, item in Config.UNLOCKS do
				u[item.id] = true
			end
			return u
		end
		local function wants(info, kind)
			for _, s in if info then info.order.services else {} do
				if s.kind == kind then
					return true
				end
			end
			return false
		end
		-- a salon with everything: what the first two customers want, by who is here
		local function salon(offs, unlocked)
			table.clear(sleepers)
			local room, who = newRoom(), {}
			room.start()
			for i, off in offs do
				who[i] = room.join(i, unlocked or all(), nil, off)
			end
			run(8)
			return room, who
		end
		local seen = {}
		for _ = 1, 40 do
			local _, who = salon({ {} })
			for _, kind in { "pores", "pimples" } do
				seen[kind] = seen[kind] or wants(seated(who[1], 1), kind)
			end
			_, who = salon({ {}, { pores = true } })
			assert(seated(who[1], 1) and not wants(seated(who[1], 1), "pores"), "a partner's switch counts")
			seen.partner = seen.partner or wants(seated(who[1], 1), "pimples")
			_, who = salon({ {}, false })
			local c = seated(who[1], 1)
			assert(c and not wants(c, "pores") and not wants(c, "pimples"), "nothing until everybody has been asked")
		end
		assert(seen.pores and seen.pimples and seen.partner, "and only what is switched off is missing")

		-- a salon whose first customer asks for that service, with something else or on its own
		local function find(kind, alone: boolean, offs)
			for _ = 1, 400 do
				local room, who = salon(offs, if alone then { starter = true, [kind] = true } else nil) -- nothing else to ask for: not a rare order
				local c = seated(who[1], 1)
				if wants(c, kind) and (#c.order.services == 1) == alone then
					return room, who, c
				end
			end
			error("nobody wants " .. kind)
		end
		local room, who, c = find("pores", false, { {}, {} })
		local host, mate = who[1], who[2]
		assert(not room.request(host, "off", "pores") and not room.request(host, "tracksOff", 1), "a set, or nothing")
		local seed, n, price = c.seed, #c.order.services, c.order.price
		assert(room.request(host, "off", { pores = true, cash = true, pimples = 1 }), "switched off")
		assert(host.profile.off.pores and not host.profile.off.pimples and not host.profile.off.cash, "only the services, only true")
		for _, p in { host, mate } do
			c = seated(p, 1)
			assert(c.seed == seed and #c.order.services == n - 1 and not wants(c, "pores") and c.order.price < price and c.state.pores == "", "the same customer, without it, for both")
		end
		assert(room.request(host, "tracksOff", { music_towel = true, junk = true }) and host.profile.tracksOff.music_towel and not host.profile.tracksOff.junk, "music")
		run(5)
		assert(seated(host, 1).seed == seed, "still in the chair")

		-- nothing else on the order, nothing done: a trim instead
		room, who, c = find("pimples", true, { {} })
		host, seed = who[1], c.seed
		assert(room.request(host, "off", { pimples = true }))
		c = seated(host, 1)
		assert(c.seed == seed and c.order.services[1].style == "trim" and #c.state.pimples == 0 and count(host, "result") == 0, "a trim instead")
		-- every day is as long as ever, and everybody pays
		local size, served = nil, 0
		for _, m in host.got do
			size = if m[1] == "shift" then m[2].size else size
		end
		for _ = 1, 400 do
			if host.profile.day == 2 then
				break -- the day is over
			end
			c = seated(host, 1)
			assert(not wants(c, "pimples"), "still coming for it")
			if c then
				room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
				run(60)
				served += if room.request(host, "finish", 1) then 1 else 0
			end
			run(5)
		end
		assert(served == size, "the day is as long as ever: " .. served .. " of " .. tostring(size))

		-- nothing else on the order, some of it done: paid for that, and gone like any other
		room, who, c = find("pimples", true, { {} })
		host = who[1]
		run(8)
		room.op(host, 1, { t = "pop", i = 1, q = 1 })
		run(5)
		assert(host.profile.cash == 0 and room.request(host, "off", { pimples = true }))
		assert(count(host, "result") == 1 and host.profile.cash > 0 and host.profile.served == 6, "paid for the work done: " .. host.profile.cash)
		run(20)
		assert(seated(host, 1).seed ~= c.seed and not wants(seated(host, 1), "pimples"), "then somebody else")
	end)
	check("server/Shift: an early customer who only wants pimples popped is served, paid and gone like any other, by day 3 in every mode", function()
		local kit = { starter = true, brush = true, pimples = true }
		table.clear(sleepers)
		local room = newRoom()
		room.day = 2
		room.start()
		local host = room.alone(1, table.clone(kit), true)
		host.profile.fresh = { "pimples" }
		assert(room.request(host, "play"))
		run(12)
		local c = seated(host, 1)
		assert(c.order.guide == "pimples" and #c.order.services == 1 and c.order.services[1].kind == "pimples" and c.order.price >= 10, "the first visit after the purchase")
		for i in c.state.pimples do
			room.op(host, 1, { t = "pop", i = i, q = 1 })
			run(1)
		end
		run(5)
		local result = room.request(host, "finish", 1)
		assert(result and #result.steps == 1 and result.stars == 5 and result.tip > 0 and not result.unpaid, "five stars and a tip without a snip")
		assert(host.profile.cash >= result.cash and result.cash >= 20 and #host.profile.fresh == 0 and host.profile.served == 6, "paid, counted, lesson over")
		run(12)
		assert(seated(host, 1).seed ~= c.seed, "the next one")

		for _, mode in { "coop", "compete" } do -- pimples last in line, two customers left on day 3 (the last is the VIP's)
			table.clear(sleepers)
			room = newRoom()
			room.day = 3
			room.start()
			local a, b = room.alone(1, table.clone(kit), true), room.join(2, table.clone(kit), true)
			a.profile.fresh = { "brush", "pimples" }
			assert(room.lobby(a, "mode", mode))
			run(8)
			local s = room.Room.of(a)
			assert(s.shift.open and s.mode == mode)
			s.shift.size = 2
			for i in s.chairs do -- whoever sat down before the test was set up
				s.chairs[i] = nil
			end
			s.shift.spawned = 0
			room.request(a, "play")
			room.request(b, "play")
			run(15)
			local last = seated(a, 1)
			assert(last and #last.order.services == 1 and last.order.services[1].kind == "pimples", mode .. ": one quick visit by day 3")
			if mode == "compete" then
				assert(#seated(b, 2).order.services == 1 and seated(b, 2).seed == last.seed, "the same for both")
			end
		end
	end)
	check("server/Shift: a first customer is out of the chair in under three minutes, however little a new player does", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = room.alone(1, nil, true, nil, false, 0)
		run(20) -- the join, and the one question
		assert(room.request(host, "off", {}) and room.request(host, "play"), "asked and playing")
		local c, secs, early = seated(host, 1), 20, 0
		assert(c and c.order.tutorial, "Tilly is first in line")
		while host.profile.served == 0 and secs < 300 do
			run(2)
			secs += 2
			room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 }) -- hardly anything
			early += if room.request(host, "finish", 1) then 0 else 1
		end
		print("  a new player who hardly cuts: first customer done after " .. secs .. " s, the join and the question included")
		assert(early > 10, "the bell waits for a real haircut first")
		assert(secs + 6 < 180, "too long: " .. secs)
	end)
	check("server/Shift: leaving during the final reveal keeps the completed day and bonus once", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1)
		run(10)
		local s = room.Room.of(p)
		s.shift.spawned = s.shift.size -- last customer, already hit today's goal
		s.tally[p].cash = 1000
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1))
		local cash, bonus = p.profile.cash, math.floor(s.tally[p].cash * Config.SHIFT.bonus)
		assert(s.tally[p].summary.bonus == bonus and p.profile.day == 2, "the solo bell settled the day immediately")
		room.quit(p)
		run(10)
		assert(p.profile.day == 2 and p.profile.cash == cash, "exit must not pay the solo bonus twice")
		assert(p.acc and p.acc.bought["1"] == Config.dailyBonus(1), "the last bell earns the daily even during the reveal")
	end)
	check("server/Shift: multiplayer exit after the last bell pays the leaver and remaining worker exactly once", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p, mate, other = room.join(1), room.join(2), room.join(3)
		assert(room.lobby(p, "mode", "coop"))
		run(12)
		local s = room.Room.of(p)
		s.shift.spawned = s.shift.size
		s.tally[p].cash = 1000 -- (one till, the owner's)
		mow(room, p, 1, mate)
		run(10)
		assert(room.request(p, "finish", 1) and not room.request(mate, "finish", 1))
		local cash, bonus = p.profile.cash, math.floor(s.tally[p].cash * Config.SHIFT.bonus)
		local crew = if s.shared.goal.met then Config.dailyBonus(1) else 0 -- two worked on a good cut: that bell is the crew goal's too
		local kept = mate.profile.cash + Config.dailyBonus(1) + crew -- the till and its bonus leave with their owner
		room.quit(p)
		run(10)
		assert(p.profile.day == 2 and p.profile.cash == cash + bonus and p.acc.bought["1"] == Config.dailyBonus(1) + crew)
		assert(mate.profile.day == 2 and mate.profile.cash == kept and mate.acc.bought["1"] == Config.dailyBonus(1) + crew)
		assert(not other.acc and not s.shift.open, "a spectator cannot earn a daily")
		local card = s.tally[mate].summary
		assert(card.cash >= 1000 and card.bonus == bonus and card.hit, "the closing card tells of the owner's till")
		room.quit(mate)
		run(1)
		assert(mate.profile.day == 2 and mate.profile.cash == kept, "no second payment on exit")
	end)
	check("server/Shift: a day closes, sells tomorrow's kit, and opens when everybody is ready", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local function last(p, kind)
			for i = #p.got, 1, -1 do
				if p.got[i][1] == kind then
					return p.got[i][2], i
				end
			end
			return nil
		end
		local trim = { t = "cut", cells = {}, len = 0.4 }
		for cell = 1, 100 do
			trim.cells[cell] = cell
		end
		local function serve(p, chair) -- whoever sits there, badly but honestly
			for _ = 1, 60 do
				if seated(p, chair) then
					break
				end
				run(1)
			end
			run(6)
			room.op(p, chair, trim)
			run(60)
			assert(room.request(p, "finish", chair), "served")
			run(10)
		end
		local function work(p) -- on everybody who comes, until the day closes: nobody leaves by themselves
			local _, was = last(p, "summary")
			for _ = 1, 60 do
				for chair = 1, #Config.CHAIRS do
					if seated(p, chair) then
						room.op(p, chair, trim)
						for i = 1, #seated(p, chair).state.pimples do -- (a trim alone is "no pay" once pimples are on the order)
							room.op(p, chair, { t = "pop", i = i, q = 1 })
							run(1)
						end
						run(10)
						room.request(p, "finish", chair)
					end
				end
				run(5)
				if select(2, last(p, "summary")) ~= was then
					return
				end
			end
			error("the day never closes")
		end
		local host = room.join(1)
		host.profile.cash = 500
		run(5)
		local info = last(host, "shift")
		assert(info.n == 1 and info.size == 2 and info.done == 0 and info.cash == 0 and info.open, "day 1 has two customers")
		for _, id in { "pimples", "wash", "wood", "cotton", "plant", "sweep" } do
			assert(not room.request(host, "buy", id) and host.profile.cash == 500, "nothing is sold during the day: " .. id)
		end
		assert(room.request(host, "distance", 0.8) and host.profile.distance == 0.8, "how far back they stand is kept")
		for _, bad in { -0.1, 1.1, 0 / 0, "1" } do
			assert(not room.request(host, "distance", bad) and host.profile.distance == 0.8, "a distance that is none")
		end
		run(2) -- (a client gets 6 requests a second)
		assert(room.request(host, "voices", false) and host.profile.voices == false, "voices off is kept")
		assert(not room.request(host, "voices", 1) and host.profile.voices == false, "only on or off")
		serve(host, 1)
		assert(last(host, "today").done == 1 and last(host, "today").cash == host.profile.cash - 500, "one down")
		assert(not last(host, "summary"), "not closed yet")
		serve(host, 1)
		local sum = last(host, "summary")
		assert(sum and sum.n == 1 and #sum.visits == 2 and host.profile.day == 2, "closed: on to day 2")
		run(1)
		assert(count(host, "toast", "First shift today") == 1, "the day's bonus")
		run(120)
		assert(not seated(host, 1), "nobody comes while you shop")
		run(1)
		assert(not room.request(host, "buy", "mohawk"), "the first kit first")
		assert(room.request(host, "buy", "brush") and host.profile.unlocked.brush, "tonight's kit")
		assert(not room.request(host, "buy", "mohawk") and not host.profile.unlocked.mohawk, "pimples or the cooler, not what comes after them")
		run(3) -- (no more than so many requests at once)
		local cash = host.profile.cash
		assert(room.request(host, "buy", "mold") and room.request(host, "buy", "sweep") and not room.request(host, "buy", "sweep"), "repairs, once each")
		assert(host.profile.cash == cash - 63 and host.profile.repairs.mold and room.look(host).repairs.mold and room.look(host).repairs.sweep, "paid, saved and in the room")
		-- a partner far ahead joins at night: the salon stays on its owner's day
		local mate = room.join(2)
		mate.profile.day = 9
		run(5)
		assert(not seated(host, 1), "the shopper is waited for")
		assert(room.request(host, "nextShift"))
		run(1)
		assert(last(mate, "opening") == 45 and room.request(mate, "nextShift"), "the partner has a turn at the truck too")
		run(8)
		info = last(host, "shift")
		assert(info.n == 2 and seated(host, 1) and not seated(host, 2), "the owner's day, and co-op: one customer for both")
		run(1200)
		assert(last(host, "summary").n == 1, "twenty minutes of nobody working closes nothing")
		host.acc = nil -- (as if the host had not had today's bonus)
		work(mate)
		run(1)
		assert(count(mate, "toast", "First shift today") == 1 and count(host, "toast", "First shift today") == 1, "a bonus for whoever worked, and for the owner whose salon it was")
		sum = last(host, "summary")
		assert(sum.n == 2 and sum.served == 0 and #sum.visits == 0, "the partner served them all")
		room.quit(mate)
		assert(host.profile.day == 3, "their salon moved on, whoever did the serving")
		-- co-op closing: the first one ready starts the clock for the other
		mate = room.join(3)
		run(2)
		assert(room.request(host, "nextShift") and room.request(mate, "nextShift"))
		run(5)
		work(host)
		assert(last(host, "summary").n == 3 and host.profile.day == 4 and (mate.profile.day or 1) == 1, "a guest who did nothing moves nowhere")
		local before = select(2, last(host, "shift"))
		assert(room.request(host, "nextShift"))
		run(5)
		assert(last(mate, "opening") == 45 and select(2, last(host, "shift")) == before, "the partner is still shopping")
		run(45)
		assert(select(2, last(host, "shift")) > before, "but not forever")
		room.quit(host)
		room.quit(mate)
		run(5)
		local new = room.join(4)
		run(8)
		assert(last(new, "shift").n == 1 and last(new, "shift").size == 2 and last(new, "shift").done == 0, "an empty salon starts over with whoever comes")
	end)
	check("server/Cards: a clay mask credits only new pops and rewinds them with the face", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1, { starter = true, pimples = true, clay = true })
		p.profile.timeStone = true
		run(10)
		local c = room.Room.of(p).chairs[1]
		c.state = State.new(Orders.stubHead(), { services = { { kind = "pimples" } } }, 42)
		assert(#c.state.pimples >= 3)
		room.op(p, 1, { t = "pop", i = 1, q = 1 })
		room.op(p, 1, { t = "paint", layer = "mask", amt = 1 })
		run(12)
		assert(p.profile.life.pops == 1)
		room.op(p, 1, { t = "peel", q = 1 })
		room.op(p, 1, { t = "peel", q = 1 })
		assert(p.profile.life.pops == #c.state.pimples, "no missed or double-counted pops")
		assert(room.request(p, "rewind", 1) and p.profile.life.pops == 1, "only the direct pop stays")
	end)
	check("server/Cards: the work is counted, cards can be shown around, badges go out once", function()
		table.clear(sleepers)
		local room = newRoom()
		local badges, awards = {}, room.awards
		for i, b in Config.BADGES do
			badges[i] = table.clone(b)
			badges[i].badge = ""
		end
		room.config.BADGES = badges
		room.start()
		local host, mate = room.join(1), room.join(2)
		host.DisplayName = "Host"
		run(10)
		room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
		room.op(host, 1, { t = "slap", at = V3.new(0, 1, 0), v = V3.new(1, 0, 0) })
		for _ = 1, 2 do -- the first slap of a session travels as a free bump, once
			room.op(mate, 1, { t = "bump", at = V3.new(0, 1, 0), v = V3.new(1, 0, 0), free = true })
		end
		room.op(mate, 1, { t = "bump", at = V3.new(0, 1, 0), v = V3.new(1, 0, 0) })
		assert(mate.profile.life.slaps == 1, "one free slap a session, nudges do not count: " .. mate.profile.life.slaps)
		run(20)
		assert(#awards == 0, "badges without an id are skipped")
		badges[1].badge, badges[2].badge = 501, "502" -- the second one they have already
		badges[3].badge, badges[4].badge = 503, 504 -- an error and a false return
		host.profile.life.fives, host.profile.day = 1, 8
		run(30)
		host.profile.life.slaps = 24
		room.op(host, 1, { t = "slap", at = V3.new(0, 1, 0), v = V3.new(1, 0, 0) })
		assert(room.request(host, "finish", 1))
		run(60)
		table.sort(awards)
		assert(table.concat(awards, " ") == "1:501 1:503 1:503 1:503 1:504 1:504 1:504 2:501", "once each, failures capped: " .. table.concat(awards, " "))
		local card = room.card(mate, "get", 1)
		local s = card.stats
		assert(card.name == "Host" and s.served == 6 and s.slaps == 25 and s.hairs == 3 and s.time > 60, "what they did")
		assert(s.earned == host.profile.cash and s.best > 0, "bad work pays nothing, and that is what it says")
		assert(not room.card(mate, "get", 9) and not room.card(mate, "get", "x") and not room.card(mate, "nope"), "nobody else")
		local ok = room.card(host, "show")
		assert(ok and mate.got[#mate.got][1].userId == 1 and not room.card(host, "show"), "shown, not spammed")
	end)
	check("server/Cards: every milestone awards live and backfill from the saved slot", function()
		cloud, down = {}, false
		for _, rejoin in { false, true } do
			table.clear(sleepers)
			local room = newRoom(nil, nil, newServer())
			local expected = {}
			room.config.BADGES = {}
			for i, b in Config.BADGES do
				local copy = table.clone(b)
				if copy.badge == "" then copy.badge = tostring(600 + i) end
				room.config.BADGES[i] = copy
				table.insert(expected, "7:" .. copy.badge)
			end
			room.start()
			local p = room.alone(7, nil, rejoin) -- backfill even at the title screen
			if not rejoin then
				run(10)
				assert(#room.awards == 1, "a new salon: only for joining")
				local prof = p.profile
				prof.served, prof.day = 100, 8
				prof.life.fives, prof.life.slaps, prof.life.pops, prof.life.earned = 1, 25, 100, 10000
				prof.life.best = 100
				prof.life.fly, prof.life.wig, prof.life.nap = 21, 19, 27 -- (all three medals of each After Hours game)
				prof.meta.book.reg_gertrude = 2
				prof.life.team, prof.life.place, prof.pets = 5, 3, { biscuit = true }
				prof.life.drinks, prof.life.tips, prof.surprises = 25, 500, { phone = true, gum = true, property = true }
				for _, u in Config.UNLOCKS do prof.unlocked[u.id] = true end
				run(14)
				assert(#room.awards == #expected - 1, "the Grand Spa counts before franchising")
				prof.cash = Config.FRANCHISE.fee
				assert(room.request(p, "franchise"))
			end
			run(20)
			table.sort(expected) -- (live, the franchise comes last)
			table.sort(room.awards)
			assert(#expected == (if Config.AFTER.nap then 32 else 29) and table.concat(room.awards, " ") == table.concat(expected, " "), "one award per stamp: " .. table.concat(room.awards, " "))
			room.quit(p)
			run(5) -- the second server loads the first server's final save, with no badges owned
		end
	end)
	check("server/Shift: chairs and capes are bought in order, and the salon uses its owner's", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local host = room.join(1) -- (the clock stands still until all is bought: then the day opens and the truck is gone)
		assert(room.look(host).chair == "stool" and room.look(host).cape == "towel", "starting gear")
		assert(not room.request(host, "buy", "wood") and host.profile.cash == 0, "needs the cash")
		host.profile.cash = 1000
		for _, id in { "salon", "stool", "towel", "silk", "nope" } do
			assert(not room.request(host, "buy", id), id .. " is not for sale yet")
		end
		assert(host.profile.cash == 1000, "a refusal costs nothing")
		local ok, line = room.request(host, "buy", "wood")
		assert(ok and string.find(line, "10%% PATIENCE") and room.request(host, "buy", "cotton"), "bought, and told what it does")
		assert(host.profile.cash == 1000 - 110 - 70 and host.profile.chair == "wood" and host.profile.cape == "cotton", "paid and owned")
		run(10)
		local c = seated(host, 1)
		assert(math.abs(c.order.patience - 126.5) < 1e-6, "a haircut customer waits 10% longer: " .. c.order.patience)
		local groups, scalp = {}, State.new(Orders.stubHead(), c.order, c.seed)
		for cell, v in scalp.scalp do -- a decent cut, one stroke per clipper guard
			local want, best = Orders.hairTarget(c.order.services[1].style, scalp.head.positions[v], scalp.head.normals[v]), 1
			for i, len in Config.GUARDS do
				best = if math.abs(len - want) < math.abs(Config.GUARDS[best] - want) then i else best
			end
			groups[best] = groups[best] or {}
			table.insert(groups[best], cell)
		end
		for i, cells in groups do
			for k = 1, #cells, 20 do
				room.op(host, 1, { t = "cut", cells = table.move(cells, k, math.min(k + 19, #cells), 1, {}), len = Config.GUARDS[i] })
				run(0.5)
			end
		end
		run(5)
		local cash, life = host.profile.cash, table.clone(host.profile.life)
		local result = room.request(host, "finish", 1)
		cash = host.profile.cash - cash
		assert(cash > 0 and host.profile.life.earned == life.earned + cash and host.profile.life.tips == life.tips + result.tip, "the card counts every dollar")
		assert(result and result.stars >= Orders.TIP_STARS and result.decorTip == 1 and result.tip > 1, "the cape makes a tip bigger")
		run(10)
		for _ = 1, 20 do
			if seated(host, 1) then
				break
			end
			run(1)
		end
		run(6)
		room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
		run(20)
		result = room.request(host, "finish", 1)
		assert(result and result.stars < Orders.TIP_STARS and result.tip == 0 and not result.decorTip, "poor work: no tip, cape or not")
		for _ = 1, 30 do -- the third and last of the day
			if not seated(host, 1) then
				run(1)
			end
		end
		run(6)
		room.op(host, 1, { t = "cut", cells = { 1, 2, 3 }, len = 0.05 })
		run(20)
		assert(not room.request(host, "buy", "salon") and room.request(host, "finish", 1), "not before closing time")
		run(10)
		assert(not room.request(host, "buy", "wood"), "once")
		local mate = room.join(2)
		mate.profile.chair = "throne"
		mate.profile.cash = 1000
		run(1)
		assert(not room.request(mate, "buy", "cotton") and mate.profile.cash == 1000, "only the owner spends on the salon")
		ok = room.request(host, "buy", "salon")
		assert(ok and host.profile.chair == "salon" and room.look(host).chair == "salon", "a guest's throne stays theirs")
		room.quit(mate)
		assert(room.look(host).chair == "salon")
	end)

	-- Several salons on one server.
	local CUT = { t = "cut", cells = { 1, 2, 3 }, len = 0.05 }
	local function from(p, name, start) -- how many messages of that remote this client got since `start`
		local n = 0
		for i = start or 1, #p.got do
			n += if p.got[i].from == name then 1 else 0
		end
		return n
	end
	local function latest(p, kind, what) -- the last Shop message of that kind
		for i = #p.got, 1, -1 do
			if p.got[i][1] == kind and (what == nil or p.got[i][2] == what) then
				return p.got[i]
			end
		end
		return nil
	end
	local function hair(c) -- of a customer as a client was sent them
		return table.concat(c.state.hair, " ")
	end
	local function serve(room, p, chair) -- a customer nobody rushed; returns the result
		room.op(p, chair, CUT)
		run(60)
		return room.request(p, "finish", chair)
	end
	check("server/Cards: only the owner pins their own locked stamps", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		run(12)
		local edition = room.card(a, "get", 1).edition
		local function pin(id, on)
			return room.card(a, "pin", { id = id, edition = edition, on = on })
		end
		assert(edition and not pin("walk_in", true) and not pin("unknown", true) and not pin({}, true))
		assert(pin("pop_star", true) and pin("pop_star", true) and a.profile.pin == "pop_star", "asking twice is no toggle")
		run(3)
		assert(pin("hand_slipped", false) and a.profile.pin == "pop_star", "only the pinned stamp comes off")
		assert(pin("pop_star", false) and not a.profile.pin and pin("pop_star", true))
		run(3)
		local public = room.card(b, "get", 1)
		assert(not public.pin and not public.edition and not public.stats.pin)
		assert(not room.card(b, "pin", { id = "pop_star", edition = edition, on = true }) and not b.profile.pin)
		a.profile.life.pops = 100
		assert(not pin("pop_star", true) and not room.card(a, "get", 1).pin, "earned since the card opened")
	end)
	check("server/Cards: a pin earned before leaving mid-day survives until closing, never on the saved truck", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7)
		assert(room.request(p, "off", {}))
		run(12)
		assert(room.card(p, "pin", { edition = room.card(p, "get", 7).edition, id = "pop_star", on = true }))
		p.profile.life.pops = 100
		room.quit(p)
		run(3)
		table.clear(sleepers)
		room = newRoom(nil, nil, newServer())
		room.start()
		p = room.alone(7)
		run(12)
		assert(not room.card(p, "get", 7).pin, "earned stamps are no longer selectable")
		room.Room.of(p).shift.size = 1
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1))
		local pin = latest(p, "summary")[2].pin
		assert(pin.id == "pop_star" and pin.earned and not p.profile.pin and not p.profile.truck.pin)
		room.quit(p)
		run(3)
		assert(not cloud.u_7.pin and not cloud.u_7.truck.pin)
		cloud = {}
	end)
	check("server/Cards: personal closing pins in co-op, late join, spectating and Compete", function()
		for _, mode in { "coop", "compete" } do
			table.clear(sleepers)
			local room = newRoom()
			room.start()
			local a = room.join(1)
			local function pin(p, id)
				return room.card(p, "pin", { edition = room.card(p, "get", p.UserId).edition, id = id, on = true })
			end
			assert(pin(a, "pop_star"))
			a.profile.life.pops = 37
			if mode == "coop" then run(10) end
			local b, fan = room.join(2), room.alone(3)
			if mode == "compete" then assert(room.lobby(a, "mode", mode)) end
			run(12)
			local s = room.Room.of(a)
			s.shift.size = 1
			assert(room.lobby(fan, "watch", s.id) and pin(fan, "week_one"))
			assert(pin(b, "first_slap"))
			b.profile.life.slaps = 1
			if mode == "compete" then room.op(b, 2, CUT) end
			assert(serve(room, a, 1))
			if mode == "compete" then assert(room.request(b, "finish", 2)) end
			run(60)
			local pa, pb = latest(a, "summary")[2].pin, latest(b, "summary")[2].pin
			assert(pa.id == "pop_star" and pa.have == 37 and not pa.earned and a.profile.pin == pa.id)
			assert(pb.id == "first_slap" and pb.earned and not pb.have and not b.profile.pin)
			local again = room.request(b, "sync").summary.pin
				assert(again and again.id == "first_slap" and again.earned, "the same closing card says it again")
			assert(not latest(fan, "summary") and fan.profile.pin == "week_one", "watchers keep their own pin")
			assert(pin(a, "salon_pet") and room.request(a, "sync").summary.pin.have == nil, "one-off goals use instructions")
			local Stylist = loaded["shared/Stylist"]
			assert(not Stylist.progress({ place = 2 }, Stylist.badge("number_one")), "places are not a counter")
		end
	end)
	check("server/Shift: only earned Stamps, live placement, guests, watchers and stale rooms", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p, mate, fan = room.join(1), room.join(2), room.alone(3)
		local s = room.Room.of(p)
		assert(room.lobby(p, "mode", "coop"))
		run(12)
		local customer = s.chairs[1]
		local before = customer.order.patience
		local roll = { action = "open", free = true, revision = 0 }
		p.profile.cash = 100000
		assert(not room.request(p, "furnish", { action = "open", box = "ribbon", revision = 0 }, s.id) and p.profile.cash == 100000, "nothing sold before Roblox has answered")
		assert(not room.request(p, "furnish", roll, s.id))
		assert(not room.request(p, "furnish", "roll", s.id))
		local book = room.Meta.memory(p.profile)
		book.daily.goals, book.weekly.goals = { { k = "serve", n = 1, c = 0, r = 10 } }, {}
		s.shift.spawned = s.shift.size
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1))
		run(10)
		assert(p.profile.stamps == 3 and not mate.profile.stamps, "served, goal, closing; no free ride")
		local cash = p.profile.cash
		assert(not room.request(p, "furnish", roll, s.id + 10))
		local ok, id = room.request(p, "furnish", roll, s.id)
		assert(ok and p.profile.stamps == 0 and p.profile.furniture[id] == 1 and p.profile.cash == cash)
		local F = loaded["shared/Furnishings"]
		local a, b = unpack(F.mounts[F.byId[id].mount])
		local place = { action = "place", id = id, to = a.key, turn = 0, revision = 1 }
		assert(room.request(p, "furnish", place, s.id))
		assert(customer.order.patience == before and latest(mate, "room", "furniture")[3].mood == F.byId[id].mood)
		assert(room.lobby(fan, "watch", s.id))
		assert(latest(fan, "enter")[2].shared.furniture.places[a.key].uid == p.UserId)
		fan.profile.stamps = 3
		assert(not room.request(fan, "furnish", roll, s.id) and fan.profile.stamps == 3)
		local move = { action = "place", id = id, from = a.key, to = b.key, turn = 1, revision = 0 }
		assert(not room.request(mate, "furnish", move, s.id))
		move.revision = 2
		assert(room.request(p, "furnish", move, s.id))
		assert(latest(fan, "room", "furniture")[3].places[b.key].turn == 1)
		room.quit(p)
		assert(s.shared.furniture.count == 0 and p.profile.placed[b.key].turn == 1)
	end)
	check("server/Gifts: boxes are sold only where Roblox allows it; everybody earns free ones", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		for _, case in { { false, 1, true }, { true, 2, false }, { nil, 3, false } } do -- restricted?, who, may buy
			local p = room.alone(20 + case[2])
			p.policy = case[1]
			run(12)
			assert(p.asked == (case[1] ~= nil), "asked again until there is an answer")
			local s = room.Room.of(p)
			p.profile.cash = 95
			local box = { action = "open", box = "ribbon", revision = 0 }
			assert((room.request(p, "furnish", box, s.id) == true) == case[3] and p.profile.cash == (if case[3] then 5 else 95), "sold or not")
			assert(not room.request(p, "furnish", box, s.id), "the same press twice")
			local book = room.Meta.memory(p.profile)
			book.daily.goals, book.weekly.goals = { { k = "serve", n = 1, c = 0, r = 10 } }, {}
			s.shift.spawned = s.shift.size
			mow(room, p, 1)
			run(10)
			assert(room.request(p, "finish", 1))
			run(10)
			assert(p.profile.stamps == 3, "stamps: " .. tostring(p.profile.stamps))
			room.quit(p)
		end
		-- The Pet Box asks the same question, saves at once, and the host's pet is out for everybody.
		local Pets, price = loaded["shared/Pets"], loaded["shared/Pets"].BOX.price
		for _, case in { { false, 1, true }, { true, 2, false }, { nil, 3, false } } do
			local p = room.alone(24 + case[2])
			p.policy = case[1]
			run(12)
			local s = room.Room.of(p)
			p.profile.cash = price + 5
			local ok, id = room.request(p, "furnish", { action = "open", box = "pet", revision = 0 }, s.id)
			assert((ok == true) == case[3] and p.profile.cash == (if case[3] then 5 else price + 5) and (ok ~= true or p.profile.pets[id]), "a pet sold or not")
			p.profile.pets = { miso = true }
			local before = p.profile.buildRevision or 0
			assert(not room.request(p, "furnish", { action = "pet", id = "gala", revision = before }, s.id) and s.shared.pet == nil)
			assert(room.request(p, "furnish", { action = "pet", id = "miso", revision = before }, s.id) and s.shared.pet == "miso", "theirs comes out all the same")
			local fan = room.alone(27 + case[2])
			run(12)
			assert(room.lobby(fan, "watch", s.id) and latest(fan, "enter")[2].shared.pet == "miso", "guests see it")
			assert(room.request(p, "furnish", { action = "pet", revision = before + 1 }, s.id) and s.shared.pet == nil and latest(fan, "room", "pet")[3] == nil)
			room.quit(p)
			room.quit(fan)
		end
		assert(#Pets.items == 10)
		-- The visual test's loaded dice: in Studio only.
		local F = loaded["shared/Furnishings"]
		local p = room.alone(31)
		p.policy = false
		run(12)
		for tier = 1, 5 do
			p.giftTier, room.trips.studio = tier, true
			p.profile.cash = 90
			local ok, id = room.request(p, "furnish", { action = "open", box = "ribbon", revision = p.profile.buildRevision or 0 }, room.Room.of(p).id)
			assert(ok and F.byId[id].tier == tier and p.profile.cash == 0, "GiftTier " .. tier)
		end
		room.trips.studio = nil
		local plain = 0
		for _ = 1, 20 do
			p.profile.cash = 90
			local _, id = room.request(p, "furnish", { action = "open", box = "ribbon", revision = p.profile.buildRevision }, room.Room.of(p).id)
			plain += if F.byId[id].tier < 5 then 1 else 0
			run(1)
		end
		assert(plain > 0, "loaded dice in a real server")
	end)
	check("shared/CustomerState: a rewound state is the same table, as it was then", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1)
		run(12)
		local state = room.Room.of(p).chairs[1].state
		local before = State.snapshot(state)
		local long = state.hair[1]
		assert(State.apply(state, CUT) and state.hair[1] < long, "test setup")
		state.since = true -- (whatever came up since)
		State.rewind(state, before)
		assert(state.hair[1] == long and state.since == nil and state.hair ~= before.hair and #state.scalp > 0, "all of it, and nothing shared with the snapshot")
	end)
	check("server/Rewind: stale keys and pass replies cannot rewind another visit or act while watching", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.alone(2)
		a.owned = { timeStone = true }
		run(20)
		local s = room.Room.of(a)
		local visit = seated(a, 1).visit
		assert(not room.request(a, "rewind", 1, visit + 1), "wrong customer")
		local done
		a.passDelay = { timeStone = 1 }
		spawn(function() done = room.request(a, "rewind", 1, visit) end)
		assert(room.lobby(a, "watch", room.Room.of(b).id))
		run(2)
		assert(done == false and s.stoneAt == 0, "the answer came back after going away")
		assert(room.lobby(a, "watch"))
		a.passDelay = nil
		assert(room.request(a, "rewind", 1))
		assert(not room.request(a, "stuck", 1) and not s.chairs[1].done, "the show holds a device failure too")
	end)
	check("server/Shift: a delayed Time Stone purchase cannot charge another save", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1)
		p.profile.cash, p.passDelay = 20000, { timeStone = 1 }
		local bought
		spawn(function() bought = room.request(p, "buy", "timestone") end)
		assert(room.lobby(p, "slot", 2))
		run(2)
		assert(bought == false and not p.profile.timeStone and p.saves[1].cash == 20000 and p.profile.cash == 0)
	end)
	check("server/Boombox: a late sound lookup cannot follow a watcher, replace a newer song or undo Stop", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b, other = room.join(1), room.join(2), room.alone(3)
		a.owned, b.owned = { boombox = true }, { boombox = true }
		local s = room.Room.of(a)
		run(12)
		local stream = s.stream[a]
		room.soundDelay[1837849285] = 1
		local function later() spawn(room.request, a, "song", "1837849285") end
		later()
		assert(room.lobby(a, "watch", room.Room.of(other).id))
		run(2)
		assert(not s.shared.song, "no playback while watching")
		assert(room.lobby(a, "watch"))
		assert(not room.request(a, "song", "123456", stream), "previous stream")
		later()
		assert(room.request(b, "song", "123456"))
		run(2)
		assert(s.shared.song.uid == 2, "newer choice wins")
		later()
		assert(room.request(b, "song", nil))
		run(2)
		assert(not s.shared.song, "Stop wins even against a slow lookup")
	end)
	check("server/Lobby: an outage keeps only the current paid slot open and a stale check cannot switch saves", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1)
		p.more = true
		assert(room.lobby(p, "slot", 8) and p.slot == 8)
		p.more = nil
		assert(not room.lobby(p, "slot", 6) and p.slot == 8, "a saved slot is not a pass")
		assert(room.lobby(p, "slots").onlyCurrent == true)
		assert(room.lobby(p, "slot", 12) and p.slot == 12, "co-op slots do not ask about the pass")
		local seen = room.lobby(p, "slots")
		assert(seen.at == 12 and #seen.list == 4 and #seen.coop == 4 and seen.coop[4] and seen.coop[1] == false and not seen.onlyCurrent)
		assert(not room.lobby(p, "slot", 8) and not room.lobby(p, "delete", 8) and p.slot == 12, "and open no paid one")
		p.more, p.slotsDelay = true, 1
		local late
		spawn(function() late = room.invokeLobby(p, "slot", 5) end)
		-- An immediate switch can overtake the pass service.
		p.slotsDelay = nil
		assert(room.lobby(p, "slot", 2))
		run(2)
		assert(not late and p.slot == 2)
	end)
	check("server/Rewind: ten seconds of one customer go back, and nothing that was paid does", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		a.owned = { timeStone = true }
		run(12)
		local s = room.Room.of(a)
		local c = s.chairs[1]
		run(4)
		room.op(b, 1, CUT) -- this stays
		run(12)
		local kept, drained, hairs, cash = hair(c), c.drained, b.profile.life.hairs, a.profile.cash
		room.op(b, 1, { t = "cut", cells = { 10, 11, 12, 13 }, len = 0 })
		run(9)
		assert(hair(c) ~= kept and b.profile.life.hairs == hairs + 4 and c.work[b] == 7, "test setup")
		assert(not room.request(b, "rewind", 1) and not room.request(a, "rewind", 9) and not room.request(a, "rewind", "1") and not room.request(a, "rewind", 3), "not without the stone, and only a customer")
		assert(room.request(a, "rewind", 1), "back")
		assert(hair(c) == kept and c.work[b] == 3 and c.drained < drained + 0.5 and b.profile.life.hairs == hairs, "the customer, the share of the work and the card")
		assert(a.profile.cash == cash, "not the till")
		for _, p in { a, b } do
			local m = latest(p, "rewind")
			assert(m and m[2] == 1 and hair(m[3]) == kept and m[5] == 1, "everybody here sees it, and who did it")
		end
		room.op(b, 1, CUT)
		drained = c.drained
		run(Config.TIME_STONE.show - 0.05)
		assert(hair(c) == kept and c.drained == drained and not room.request(b, "finish", 1), "time stands still until every screen is done")
		run(0.1)
		room.op(b, 1, { t = "cut", cells = { 10 }, len = 0 })
		assert(hair(c) ~= kept, "a new cut must land immediately after the flash")
		run(10)
		assert(c.drained > drained and not room.request(a, "rewind", 1), "then it goes on, and the stone rests")
		run(60)
		assert(room.request(b, "finish", 1) and not room.request(a, "rewind", 1), "nobody comes back from the bell")
		assert(room.lobby(a, "mode", "compete"))
		s.mode = "compete"
		local ok, why = room.request(a, "rewind", 2)
		assert(not ok and string.find(why, "Compete"), "not in Compete")
	end)
	check("server/Shift: the Time Stone costs more than anything else, is paid once, and a pass owner cannot pay for it", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local p = room.join(1)
		for _, list in { Config.UNLOCKS, Config.DECOR, Config.GEAR.chair, Config.GEAR.cape, loaded["shared/Repairs"].LIST } do
			for _, item in list do
				assert(item.price < Config.TIME_STONE.price, item.id)
			end
		end
		run(12) -- the day is open: it is ordered from the catalogue
		p.profile.cash = 9999
		assert(not room.request(p, "buy", "timestone") and p.profile.cash == 9999, "a dollar short")
		p.profile.cash = 25000
		for _, says in { true, "?" } do
			p.owned = { timeStone = says }
			assert(not room.request(p, "buy", "timestone") and p.profile.cash == 25000, "they have it, or may have it")
		end
		p.owned = nil
		assert(room.request(p, "buy", "timestone") and p.profile.cash == 15000 and p.profile.timeStone == true, "bought")
		run(2)
		assert(not room.request(p, "buy", "timestone") and p.profile.cash == 15000, "once")
		assert(room.request(p, "rewind", 1), "and it works without the pass")
	end)
	do -- After Hours: rounds between two days
		local Rules, Stylist = loaded["shared/AfterHours"], loaded["shared/Stylist"]
		local function salon(n, mode) -- n stylists in a new salon, day 1 open
			table.clear(sleepers)
			local room, crew = newRoom(), {}
			room.start()
			for i = 1, n do
				crew[i] = room.join(i)
				if i == 1 and mode then
					assert(room.lobby(crew[1], "mode", mode))
				end
			end
			run(12)
			return room, room.Room.of(crew[1]), crew
		end
		local function close(room, s, crew) -- the day is worked to its end
			s.shift.size = 1
			for _ = 1, 20 do
				for chair in s.chairs do
					room.op(crew[1], chair, CUT)
					if crew[chair] then
						room.op(crew[chair], chair, CUT)
					end
				end
				run(60)
				for _, p in crew do
					for chair in table.clone(s.chairs) do
						room.request(p, "finish", chair)
					end
				end
				run(10)
				if not s.shift.open then
					return
				end
			end
			error("the day never closes")
		end
		local function evening(room, s, crew) -- the next day, worked to its end
			run(3)
			for _, p in crew do
				assert(room.request(p, "nextShift"))
			end
			run(8)
			close(room, s, crew)
		end
		local function begin(room, p, own, game) -- {id, seed, game}, + go = when it starts, plan, mine = the round as their screen counts it
			p.profile.afterFree = if own then p.profile.afterFree else 1 -- (own = with the play they have, and the game whose turn it is; else one on the house, of `game` or Fly Swat)
			if not own then
				p.profile.afterLast = Rules.ORDER[table.find(Rules.ORDER, game or "fly") - 1]
			end
			local r = assert(room.after(p, "start"))
			r.go, r.plan = clock + Rules.LEAD, Rules.plan(r.game, r.seed, nil, r.easy)
			r.mine = Rules.round(r.game, r.plan)
			return r
		end
		local function hit(room, p, r, i, wrong) -- an aimed slap or catch, at its time; wrong = beside it
			local e = r.plan[i]
			local at = Rules.SPOTS[e.spot]
			local t = if at then math.max(e.t + 0.2, r.mine.last + Rules.COOL) else e.t
			run(math.max(0, r.go + t - clock))
			local x, y = (if at then at[1] else math.clamp(e.x, -1, 1) - Rules.GAP) + (if wrong then 0.6 else 0), if at then at[2] - (if wrong then 0.6 else 0) else nil
			room.afterHit(p, r.id, t, x, y)
			return select(2, Rules.act(r.mine, t, x, y)) or 0
		end
		local function play(room, p, r, upTo) -- all of it, well; the points of it
			for i, e in r.plan do
				if e.t > (upTo or 99) then
					break
				end
				hit(room, p, r, i)
			end
			return Rules.total(r.mine, Rules.SECS)
		end
		local function scores(p) -- what this client's score board says: "id:score id:score"
			local m, out = latest(p, "room", "after"), {}
			for _, e in m and m[3] or {} do
				table.insert(out, e.id .. ":" .. e.score)
			end
			return table.concat(out, " ")
		end
		check("server/AfterHours: only between days, one's own best kept, stamps once, and it pays nothing", function()
			local room, s, crew = salon(1)
			local p = crew[1]
			local no, why = room.after(p, "start")
			assert(not no and string.find(why, "when the day is done"), "the day is open")
			close(room, s, crew)
			local cash = p.profile.cash
			assert(room.card(p, "pin", { edition = room.card(p, "get", p.UserId).edition, id = "buzz_kill", on = true }))
			local r = begin(room, p)
			assert(r.game == "fly", "day 1")
			local had = p.profile.stamps or 0
			local sum = play(room, p, r)
			run(1)
			local got = room.after(p, "finish", r.id)
			assert(got.stamp and latest(p, "profile")[2].stamps == had + 1, "a won round gives a gift box stamp, and their screen knows")
			assert(got.score == sum and got.best == sum and got.was == 0 and p.profile.life.fly == sum, "added up by the server")
			assert(room.after(p, "finish", r.id).score == sum and not room.after(p, "finish", r.id + 1), "asked twice; not theirs")
			assert(p.profile.stamps == had + 1, "one a round")
			local pin = room.request(p, "sync").summary.pin
			assert(not p.profile.pin and pin.id == "buzz_kill" and pin.earned, "a pinned stamp won here is on tonight's card")
			for _, b in Config.BADGES do
				if b.stat == "fly" then
					assert(Stylist.has(Stylist.stats(p.profile), b), b.id)
				end
			end
			run(5)
			r = begin(room, p) -- again, and worse
			local less = play(room, p, r, 6)
			assert(p.profile.life.fly == sum, "nothing changes before it is over")
			run(30)
			got = room.after(p, "finish", r.id)
			assert(got.score == less and got.best == sum and got.was == sum and p.profile.life.fly == sum, "the best stays")
			had, p.profile.afterFree, p.profile.plays = p.profile.stamps, 0, 1
			r = begin(room, p, true)
			assert(r.game == "wig" and play(room, p, r) >= Rules.medals("wig")[1])
			run(1)
			assert(not room.after(p, "finish", r.id).stamp and p.profile.stamps == had, "a bought play is no way to a random gift")
			assert(p.profile.cash == cash and not s.shift.open, "free, pays nothing, opens nothing")
			run(30)
			assert(room.request(p, "nextShift"))
			run(5)
			assert(s.shift.open and s.shift.n == 2 and not room.after(p, "start"))
		end)
		check("server/AfterHours: a day about one of the games deals that one, and its golden fly pays once a real day", function()
			local room, s, crew = salon(1)
			local p = crew[1]
			close(room, s, crew)
			p.profile.plays = 9
			for event, game in { wigpocalypse = "wig", flies = "fly", elbows = "turns" } do
				s.shared.event = event
				for i = 1, 3 do
					local last = p.profile.afterLast
					local r = begin(room, p, true)
					assert(r.game == (if game == "turns" then Rules.gameFor({ afterLast = last }) else game) and r.golden == (if event == "flies" then true else nil), event)
					run(30)
				end
			end
			s.shared.event = "flies"
			local before = epoch
			for _, case in { "missed", "first", "again", "tomorrow" } do -- (each with a play of its own)
				local swat, paid = case ~= "missed", case == "first" or case == "tomorrow"
				epoch = before + (if case == "tomorrow" then 86400 else 0)
				local cash, r = p.profile.cash, begin(room, p)
				assert(r.game == "fly" and r.golden)
				r.plan = Rules.plan(r.game, r.seed, r.golden)
				r.mine = Rules.round(r.game, r.plan)
				for i, e in r.plan do
					if swat and e.golden then
						assert(hit(room, p, r, i) == 3)
					end
				end
				run(r.go + 60 - clock)
				local got, pay = room.after(p, "finish", r.id), Config.dailyBonus(Config.tierFor(p.profile.unlocked))
				run(1)
				assert(got.gold == (if paid then pay else nil) and p.profile.cash == cash + (if paid then pay else 0), case)
			end
			epoch = before
		end)
		check("server/AfterHours: one free play every other day for each player, then only bought ones; none for leaving, watching or closing twice", function()
			local saved = {}
			local room, s, crew = nil, nil, nil
			do
				table.clear(sleepers)
				room, crew = newRoom(), {}
				room.start()
				crew[1], crew[2] = room.join(1), room.join(2)
				run(12)
				s = room.Room.of(crew[1])
			end
			local every = Config.AFTER.every
			Config.AFTER.every = 2 -- the rule with a day between two plays, whatever the game is set to now
			local host, mate = crew[1], crew[2]
			local function turn(n) -- the nth game of somebody new
				return Rules.ORDER[(n - 1) % #Rules.ORDER + 1]
			end
			local function no(p)
				run(3)
				local r, why = room.after(p, "start")
				assert(not r and string.find(why, "No minigame play left"), tostring(why))
			end
			close(room, s, crew)
			assert(begin(room, host, true).game == turn(1))
			assert(host.profile.afterFree == 0 and host.profile.afterWait == Config.AFTER.every, "spent as the round is dealt")
			no(host)
			assert(room.Room.of(host) == s and latest(host, "profile")[2].afterFree == 0, "and their screen knows")
			evening(room, s, crew)
			no(host) -- day 2
			host.profile.plays = 1 -- a bought one
			assert(begin(room, host, true).game == turn(2) and host.profile.plays == 0, "a bought one: the other game")
			no(host)
			evening(room, s, crew)
			assert(begin(room, host, true).game == turn(3), "day 3: free again, and round again")
			no(host)
			assert(mate.profile.afterFree == 2, "the other one's plays wait for them")
			assert(begin(room, mate, true).game == turn(1) and begin(room, mate, true).game == turn(2), "by turns in one evening, each player their own")
			no(mate)
			-- a day on which nobody was served is no day
			local wait = host.profile.afterWait
			s.shift.open, s.tally = true, {}
			room.quit(mate)
			run(3)
			assert(host.profile.afterWait == wait)
			-- the doors open in a moment: the play is not thrown away
			host.profile.afterFree = 1
			s.shift.open, s.tally[host] = false, { cash = 0, served = 1, stars = 5, visits = {}, summary = {} }
			s.shift.nextAt = room.Room.now(s) + Rules.SECS
			run(1)
			local r, why = room.after(host, "start")
			assert(not r and string.find(why, "about to start") and host.profile.afterFree == 1, tostring(why))
			Config.AFTER.every = every
		end)
		check("server/AfterHours: slaps count aimed, in their time, in their round, and not faster than hands go", function()
			local room, s, crew = salon(2)
			local p, mate = crew[1], crew[2]
			close(room, s, crew)
			local r = begin(room, p)
			local e = r.plan[1]
			local at = Rules.SPOTS[e.spot]
			local function board() -- the score as the server has it
				run(0.6)
				return tonumber(string.match(scores(p), "1:(%d+)"))
			end
			room.afterHit(p, r.id, e.t, at[1], at[2]) -- before GO, for later
			room.afterHit(p, r.id, 1) -- (what it was before: a number in the plan)
			run(r.go + e.t + 0.2 - clock)
			for _, junk in { 0 / 0, math.huge, 1e300, "1", {}, true } do
				room.afterHit(p, r.id, junk, at[1], at[2])
				room.afterHit(p, r.id, e.t, junk, at[2])
				run(0.02)
			end
			assert(board() == 0 and room.after(p, "finish", 0 / 0) == nil and room.after(p, "win") == nil and room.after(p, nil) == nil)
			run(2)
			r = begin(room, p)
			local pts = hit(room, p, r, 1)
			at = Rules.SPOTS[r.plan[1].spot]
			room.afterHit(mate, r.id, r.mine.last, at[1], at[2]) -- (somebody else's round)
			room.afterHit(p, r.id, r.mine.last, 0, 0) -- (the same moment again)
			room.afterHit(p, r.id, r.mine.last + 0.1, 0, 0) -- (no hand does that)
			assert(pts == r.plan[1].pts and board() == pts, "once: " .. scores(p))
			hit(room, p, r, 3, true)
			assert(board() == math.max(0, pts - 1), "a slap on the skin costs a point")
			local old = r
			r = begin(room, p) -- a new round ends the old one
			run(r.go + 3 - clock)
			hit(room, p, old, 5)
			assert(board() == 0)
			run(40)
			hit(room, p, r, #r.plan)
			assert(room.after(p, "finish", r.id).score == 0 and p.profile.life.fly == 0, "too late")
			local dealt = 0
			for _ = 1, 50 do
				mate.profile.afterFree = 1
				dealt += if room.after(mate, "start") then 1 else 0
			end
			assert(dealt == 6, "no more rounds than somebody could ask for: " .. dealt)
		end)
		check("server/AfterHours: scripts that do not play get no stamp in either game", function()
			local deal = Rules.plan
			Rules.plan = function(kind) return deal(kind, 11) end -- (one round for all: Shared.AfterHours.selfTest has the odds)
			local ok, why = xpcall(function() for _, game in { "fly", "wig" } do
				local room, s, crew = salon(1)
				local p = crew[1]
				close(room, s, crew)
				local bronze = Rules.medals(game)[1]
				local rng = RandomShim.new(5)
				local scripts = {
					function(r, t) -- everything there is, as fast as it goes, all over the place
						for _ = 1, 4 do
							room.afterHit(p, r.id, t + rng:NextNumber(-0.3, 0.3), rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.7))
						end
					end,
					function(r, t) -- numbers of the plan, in their time
						for i, e in r.plan do
							if math.abs(e.t - t) < 0.1 then
								room.afterHit(p, r.id, i)
								room.afterHit(p, r.id, i, i, i)
							end
						end
					end,
					function(r, t) -- one place, at a hand's pace
						room.afterHit(p, r.id, t, 0, 0)
					end,
					function(r, t) -- spot after spot
						local spot = Rules.SPOTS[math.floor(t / 0.2) % #Rules.SPOTS + 1]
						room.afterHit(p, r.id, t, spot[1], spot[2])
					end,
					function(r, t) -- the heads everywhere at once
						for x = -1, 1, 0.5 do
							room.afterHit(p, r.id, t + x * 0.01, x, 0)
						end
					end,
				}
				for n, script in scripts do
					run(3)
					local r = begin(room, p, false, game)
					local had = p.profile.stamps
					assert(r.game == game)
					run(r.go - clock)
					for t = 0, Rules.SECS, 0.2 do
						run(math.max(0, r.go + t - clock))
						script(r, t)
					end
					run(1)
					local got = room.after(p, "finish", r.id)
					assert(got.score < bronze and p.profile.life[game] < bronze, `{game}: script {n} got {got.score}`)
					assert(not got.stamp and p.profile.stamps == had, "a lost round gives no gift box stamp")
				end
			end end, debug.traceback)
			Rules.plan = deal
			assert(ok, why)
		end)
		if Config.AFTER.nap then
			local Nap = loaded["shared/NapRaid"]
			-- Plays a round of it up to second `till`: pulls the thing that is out soonest, lets go at the warning (careful) or never; `late` =
			-- seconds each message is on its way. What their screen counted is in r.mine.
			local function raid(room, p, r, till, careful, late)
				local mail = {}
				local function act(x, y)
					local t = clock - r.go
					Rules.act(r.mine, t, x, y)
					table.insert(mail, { clock + (late or 0), t, x, y })
				end
				while clock - r.go < till + (late or 0) do
					local t = clock - r.go
					while mail[1] and mail[1][1] <= clock do
						local m = table.remove(mail, 1)
						room.afterHit(p, r.id, m[2], m[3], m[4])
					end
					if t >= 0 and t < math.min(till, Nap.SECS) and not r.mine.over then
						Nap.run(r.mine, t)
						local hold = r.mine.hold
						local asleep = Nap.asleep(r.plan, t) == "sleep"
						if hold and careful and (not asleep or select(2, Nap.look(r.mine, hold.slot, t)) > Nap.LOUD - 0.1) then
							act(hold.slot, 0)
						elseif not hold and not r.mine.over and t >= r.mine.free and (asleep or not careful) then
							local best = nil
							for i, slot in r.mine.slots do
								if (not careful or select(2, Nap.look(r.mine, i, t)) < 0.1) and (not best or slot.n < r.mine.slots[best].n) then
									best = i
								end
							end
							if best then
								act(best, 1)
							end
						end
					end
					run(0.05)
				end
			end
			check("server/AfterHours, Nap Raid: a play wins the medals and the stamp once; after it, it is free and never pays a stamp", function()
				local room, s, crew = salon(1)
				local p = crew[1]
				assert(not room.after(p, "start", "again"), "the day is open")
				close(room, s, crew)
				local r = begin(room, p, true)
				assert(r.game == "nap" and r.easy and not r.free and p.profile.afterFree == 0, "the first evening's first game, slow at first")
				local had = p.profile.stamps or 0
				raid(room, p, r, Nap.SECS + 1, true)
				local sum = Nap.total(r.mine, Nap.SECS)
				local got = room.after(p, "finish", r.id)
				assert(got.score == sum and sum >= Rules.medals("nap")[1] and got.stamp and p.profile.stamps == had + 1 and p.profile.life.nap == sum, `a careful round: {got.score} of {sum}`)
				local said = room.funnels[#room.funnels]
				assert(said[1] == "NapRaid" and said[2] == sum and said[3].CustomField01 == "End - Time" and said[3].CustomField02 == "Round - 1", "the analytics")
				local turn, best = Rules.gameFor(p.profile), sum
				for i = 2, 4 do
					run(2)
					r = assert(room.after(p, "start", "again"))
					assert(r.free and r.game == "nap" and not r.easy and p.profile.afterFree == 0 and Rules.gameFor(p.profile) == turn, "it takes no play and nobody's turn")
					r.go, r.plan = clock + Rules.LEAD, Rules.plan("nap", r.seed)
					r.mine = Rules.round("nap", r.plan)
					raid(room, p, r, 14, true)
					room.afterHit(p, r.id, 14, 0) -- on tiptoe
					run(0.1)
					got = room.after(p, "finish", r.id)
					best = math.max(best, r.mine.score)
					assert(got.score == r.mine.score and got.best == best and p.profile.life.nap == best and not got.stamp and p.profile.stamps == had + 1, "the best counts, no stamp")
					said = room.funnels[#room.funnels]
					assert(said[3].CustomField01 == "End - Tiptoed" and said[3].CustomField02 == "Round - " .. i)
				end
				run(2)
				local no, why = room.after(p, "start")
				assert(not no and string.find(why, "No minigame play left"), "the others still take a play")
				local config = Config.AFTER
				config.again = false -- (the one line that ends it)
				run(2)
				no, why = room.after(p, "start", "again")
				config.again = true
				assert(not no and string.find(why, "No minigame play left"), "switched off")
			end)
			check("server/AfterHours, Nap Raid: who never lets go wakes them and loses half; junk and old rounds count for nothing", function()
				local room, s, crew = salon(1)
				local p = crew[1]
				close(room, s, crew)
				local r = begin(room, p, false, "nap")
				run(r.go - clock)
				for _, junk in { 0 / 0, math.huge, -1, 4, 1.5, "1", {}, true } do
					room.afterHit(p, r.id, 0.01, junk, 1)
					room.afterHit(p, r.id, junk, 1, junk)
					room.afterHit(p, r.id, 0.01, 1, junk)
					run(0.06)
				end
				r = begin(room, p, false, "nap")
				raid(room, p, r, 30, false)
				assert(r.mine.over == "woke" and r.mine.stirs == Nap.STIRS)
				local got = room.after(p, "finish", r.id)
				assert(got.score == math.ceil(r.mine.score / 2), "half of it falls")
				assert(room.funnels[#room.funnels][3].CustomField01 == "End - Woke")
				room.afterHit(p, r.id, 31, 1, 1)
				run(3)
				r = begin(room, p, false, "nap")
				raid(room, p, r, 5, true)
				room.after(p, "finish", r.id) -- LEAVE in the middle: what is out is out
				assert(room.funnels[#room.funnels][3].CustomField01 == "End - Left" and p.profile.life.nap >= r.mine.score)
			end)
			check("server/AfterHours, Nap Raid: letting go is worth what it was, however slow the message; only not for ever", function()
				local room, s, crew = salon(1)
				local p = crew[1]
				close(room, s, crew)
				local r = begin(room, p, false, "nap")
				raid(room, p, r, Nap.SECS, true, Rules.LATE - 0.3)
				assert(room.after(p, "finish", r.id).score == Nap.total(r.mine, Nap.SECS), "a slow line")
				run(3)
				r = begin(room, p, false, "nap")
				run(r.go + 0.5 - clock)
				room.afterHit(p, r.id, 0.5, 1, 1)
				local eye
				for _, e in r.plan.looks do
					eye = eye or not e.fake and e
				end
				run(r.go + eye.t + Nap.GRACE + Rules.LATE + 1 - clock)
				room.afterHit(p, r.id, eye.t - 0.1, 1, 0) -- "I let go in time", long after
				run(0.6)
				local score = room.after(p, "finish", r.id).score
				assert(Nap.act(r.mine, 0.5, 1, 1))
				assert(score == Nap.total(r.mine, clock - r.go), "too late to say so")
			end)
		end
		check("server/AfterHours: four side by side in co-op and Compete; everybody sees the scores; the next day waits for nobody", function()
			for _, mode in { "coop", "compete" } do
				local room, s, crew = salon(if mode == "coop" then 4 else 2, mode)
				close(room, s, crew)
				local before, rounds = if s.shared.duel then table.clone(s.shared.duel) else nil, {}
				for i, p in crew do
					rounds[i] = begin(room, p)
					for j = 1, i - 1 do
						assert(rounds[j].id ~= rounds[i].id, "each their own")
					end
				end
				hit(room, crew[1], rounds[1], 1)
				run(1)
				for _, p in crew do
					assert(string.find(scores(p), "1:" .. rounds[1].plan[1].pts, 1, true) and string.find(scores(p), "2:0", 1, true), mode .. " board: " .. scores(p))
				end
				if before then
					for k, v in before do
						assert(s.shared.duel[k] == v or type(v) == "table", "the contest is not touched")
					end
				end
				-- the others are ready: one player's round holds nobody up
				run(3)
				for i = 2, #crew do
					assert(room.request(crew[i], "nextShift"))
				end
				assert(room.request(crew[1], "nextShift"))
				run(3)
				assert(s.shift.open and s.shift.n == 2, "open at once")
				hit(room, crew[1], rounds[1], 5)
				run(1)
				assert(scores(crew[1]) == "" and scores(crew[2]) == "", "no board during the day")
				local got = room.after(crew[1], "finish", rounds[1].id)
				assert(got.score == rounds[1].plan[1].pts and crew[1].profile.life.fly == got.score, "what was hit counts, nothing after the bell")
			end
		end)
		check("server/AfterHours: a round still being played does not stretch the wait for the next day", function()
			local room, s, crew = salon(2)
			close(room, s, crew)
			assert(room.request(crew[1], "nextShift"))
			run(1)
			local wait, at = latest(crew[2], "opening")[2], clock
			run(wait - Rules.LEAD - Rules.SECS - 1)
			local r = begin(room, crew[2]) -- just before the doors open
			assert(r and not s.shift.open)
			run(at + wait + 1 - clock)
			assert(s.shift.open, "opened on time")
			hit(room, crew[2], r, 6)
			assert(room.after(crew[2], "finish", r.id).score == 0)
			-- asked for the next day, then played: the partner's asking does not cut the round, and the day opens right after it
			close(room, s, crew)
			run(3)
			assert(room.request(crew[1], "nextShift"))
			begin(room, crew[1])
			run(2)
			r = begin(room, crew[1]) -- left without "finish", and once more
			assert(room.request(crew[2], "nextShift"))
			run(3)
			assert(not s.shift.open and s.shopping[crew[1]], "the round goes on")
			assert(room.after(crew[1], "finish", r.id) and not s.shopping[crew[1]])
			run(3)
			assert(s.shift.open, "nobody has to ask twice")
		end)
		check("server/AfterHours: somebody joins, leaves, the host leaves, or watches in the middle of a round", function()
			local room, s, crew = salon(3)
			close(room, s, crew)
			local host, mate, third = crew[1], crew[2], crew[3]
			local a, b, c = begin(room, host), begin(room, mate), begin(room, third)
			assert(play(room, third, c, 4) > 0)
			room.quit(third) -- a lost connection
			assert(Stylist.life(third.profile).fly == 0, "a round they did not finish")
			run(1)
			assert(not string.find(scores(host), "3:", 1, true) and string.find(scores(host), "2:0", 1, true), scores(host))
			local new = room.join(4)
			run(2)
			assert(not room.after(new, "start"), "their own plays, and none yet")
			assert(room.Room.of(new) == s and begin(room, new) and not s.shift.open, "a card and a round like everybody, and they open nothing")
			local fan = room.alone(5)
			run(3)
			assert(room.lobby(fan, "watch", s.id) and not room.after(fan, "start"), "spectators watch")
			hit(room, fan, table.clone(b), 9)
			assert(room.after(fan, "finish", b.id) == nil and Stylist.life(fan.profile).fly == 0)
			room.quit(host)
			run(1)
			assert(room.Room.of(mate) == s and not s.shift.open)
			b.mine = Rules.round(b.game, b.plan)
			local i = 1
			while b.go + b.plan[i].t < clock do
				i += 1
			end
			hit(room, mate, b, i)
			assert(room.after(mate, "finish", b.id).score == b.plan[i].pts and mate.profile.life.fly == b.plan[i].pts, "whoever stays plays on")
			assert(room.after(host, "finish", a.id) == nil, "gone")
		end)
		check("server/AfterHours: another save slot, or watching another salon, cuts the round", function()
			local room, s, crew = salon(1)
			local p = crew[1]
			close(room, s, crew)
			local r = begin(room, p)
			play(room, p, r, 3)
			local first = p.profile
			assert(room.lobby(p, "slot", 2) and p.profile ~= first)
			hit(room, p, r, 5)
			run(2)
			hit(room, p, r, 7)
			assert(Stylist.life(first).fly == 0 and Stylist.life(p.profile).fly == 0 and not room.after(p, "finish", r.id), "neither save gets it")
			assert(not room.after(p, "start"), "the other salon's day is not over")
			-- away on a visit: no rounds, and none left running
			local other
			room, s, crew = salon(1)
			p, other = crew[1], room.alone(2)
			close(room, s, crew)
			run(3)
			r = begin(room, p)
			assert(room.lobby(p, "watch", room.Room.of(other).id), "off to watch")
			hit(room, p, r, 5)
			run(1)
			assert(p.profile.life.fly == 0 and not room.after(p, "start"), "not from another salon's window")
		end)
		check("server/AfterHours: the owner's CLOSE DAY tries it out in the test salon, and saves nothing of it", function()
			table.clear(sleepers)
			cloud, down = {}, false
			local room = newRoom(nil, nil, newServer())
			room.start()
			local p = room.alone(7)
			local function dev(kind)
				run(0.6)
				return room.request(p, "dev", kind, room.Room.of(p).stream[p])
			end
			assert(room.request(p, "off", {}))
			run(10)
			assert(not dev("close"), "never in a real salon")
			assert(dev("start"))
			run(8)
			local s = room.Room.of(p)
			assert(s.shift.open and dev("close") and not s.shift.open and not next(s.chairs) and latest(p, "summary"), "closed, with its card")
			assert(not dev("close"), "it is already")
			p.profile = room.profiles[p] -- (the test slot's: `begin` hands out a play there)
			local r = begin(room, p)
			local sum = play(room, p, r)
			assert(room.after(p, "finish", r.id).score == sum and room.profiles[p].life[r.game] == sum)
			run(1)
			assert(not room.after(p, "start"), "a test salon's plays run out like any other")
			for _ = 1, Config.AFTER.every do
				assert(dev("tomorrow") and s.shift.open and dev("close"), "and the other game, when it is its turn")
			end
			run(1)
			p.profile.afterFree = 1 -- (nobody worked that day: no play for it)
			assert(begin(room, p, true).game ~= r.game)
			local left
			run(1)
			spawn(function() left = room.request(p, "dev", "exit", s.stream[p]) end)
			run(3)
			assert(left and not room.profiles[p].demo and Stylist.life(room.profiles[p]).fly == 0 and Stylist.life(room.profiles[p]).wig == 0, "the real slot has none of it")
			room.quit(p)
			run(3)
			cloud = {}
		end)
	end
	check("server/Boombox: owners play real sounds for the whole salon, and take them along when they go", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		b.owned = { boombox = true }
		run(5)
		local s = room.Room.of(a)
		assert(not room.request(a, "song", "1837849285") and not s.shared.song, "not without the pass")
		for _, junk in { "", "abc", "12", 1837849285, {}, "1234567", "404404", string.rep("9", 40), string.rep("x", 300) .. "1837849285" } do
			run(3)
			assert(not room.request(b, "song", junk) and not s.shared.song, "not a sound: " .. tostring(junk))
		end
		run(3)
		assert(room.request(b, "song", " rbxassetid://1837849285 "), "a sound")
		local song = latest(a, "room", "song")[3]
		assert(song.id == 1837849285 and song.name == "Song 1837849285" and song.by == "P2" and song.uid == 2, "the whole salon hears it")
		run(3)
		assert(room.request(b, "song", nil) and not s.shared.song, "off")
		run(3)
		room.request(b, "song", "1837849285")
		room.quit(b)
		run(1)
		assert(not s.shared.song and latest(a, "room", "song")[3] == nil, "gone with its owner")
	end)
	local function reply(room, host, guest, yes, ask)
		local card = ask or latest(host, "lobby", "ask")[3]
		return room.lobby(host, "answer", { id = guest.UserId, yes = yes, ticket = card.ticket })
	end
	check("server/Rewind: returning on slot 8 cannot inherit another save's work, even from a mark", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		a.owned, b.more = { timeStone = true }, true
		run(12)
		local c = room.Room.of(a).chairs[1]
		room.op(a, 1, { t = "cut", cells = { 10, 11, 12 }, len = 0 })
		room.op(b, 1, CUT)
		run(12)
		assert(c.work[b] and c.past.marks[1].work[b], "both have already worked")
		assert(room.lobby(b, "slot", 8) and b.slot == 8)
		assert(room.lobby(b, "join", room.lobby(a, "code").text) and reply(room, a, b, true))
		assert(not c.helpers[b] and not c.work[b] and not room.request(b, "finish", 1), "old work bought a bell on slot 8")
		assert(room.request(a, "rewind", 1) and c.work[a] and not c.work[b], "undo must keep only the remaining partner's work")
		run(4)
		assert(not room.request(b, "finish", 1) and room.request(a, "finish", 1))
		assert(b.profile.served == 5 and a.profile.served == 6, "credit belongs to the worker")
	end)
	check("client/Lobby: entering Compete for the first time starts at your station", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		room.lobby(a, "mode", "compete")
		run(12)
		local lobby = room.client(b)
		lobby.enter(room.request(b, "sync"))
		assert(select(2, lobby.station()) == 2, "a new stylist cannot do a lesson on the rival's customer")
		lobby.set("mode", "coop")
		assert(lobby.station() == 1 and select(2, lobby.station()) == 1, "co-op: everybody on chair 1")
		lobby.set("mode", "shop")
		assert(lobby.station() == 1, "alone after a duel, still with its number: back to chair 1, where the customers come")
	end)
	check("client/Lobby: simultaneous colours agree with the server without doubling additive work", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1, { starter = true, makeup = true }), room.join(2)
		room.lobby(a, "mode", "coop")
		run(12)
		local c = seated(b, 1)
		local view = State.restore(Orders.stubHead(), c.state)
		local lobby = room.client(b)
		local blue = { t = "makeup", kind = "lips", amt = 0.6, color = 2 }
		local red = { t = "makeup", kind = "lips", amt = 0.6, color = 3, now = { { 7, 1 } } }
		State.apply(view, { t = "makeup", kind = "lips", amt = 0.6, color = 3 }) -- b saw their own colour before either echo came back
		room.op(a, 1, blue)
		room.op(b, 1, red)
		assert(from(b, "Op") == 2)
		for _, m in b.got do
			if m.from == "Op" and lobby.acceptOp(c, m[2], m[3], m[4], m[5]) then
				State.apply(view, m[2])
			end
		end
		local theirs = room.Room.of(a).chairs[1].state.makeup.lips
		assert(theirs[3] == 0.6 and math.abs(theirs[2] - 0.4) < 1e-6 and view.makeup.lips[3] == theirs[3] and view.makeup.lips[2] == theirs[2], "the last colour goes over the other on both screens")
		assert(not theirs[7], "a client does not get to say what is on them")
		assert(not lobby.acceptOp(c, blue, b.UserId, c.seq + 9, c.visit), "one colour only adds up: not twice")
		assert(not lobby.acceptOp(c, { t = "massage" }, b.UserId, c.seq + 1, c.visit), "no second rub")
		assert(not lobby.acceptOp(c, red, a.UserId, c.seq, c.visit), "snapshot covers this one")
		assert(not lobby.acceptOp(c, red, a.UserId, c.seq + 1, -1), "different visit")
	end)
	check("client/Lobby: a partner watching another salon leaves no hands behind", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b, star = room.join(1), room.join(2), room.alone(3)
		run(12)
		local lobby = room.client(a)
		lobby.enter(room.request(a, "sync"))
		local old = lobby.stream(b.UserId)
		assert(old and room.lobby(b, "watch", room.Room.of(star).id))
		lobby.set("crew", latest(a, "room", "crew")[3])
		assert(not lobby.stream(b.UserId) and #lobby.crew() == 2, "still on the team, gloves gone")
		assert(room.lobby(b, "watch"))
		lobby.set("crew", latest(a, "room", "crew")[3])
		assert(lobby.stream(b.UserId) and lobby.stream(b.UserId) ~= old, "stale packets cannot put the old grip back")
		room.hands(b, nil, old)
		assert(from(a, "Hands") == 0)
		room.hands(b)
		assert(from(a, "Hands") == 1 and a.got[#a.got][3] == lobby.stream(b.UserId))
	end)
	check("server/Lobby: a late answer cannot accept a new knock by the same player", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.alone(1), room.alone(2)
		local code = room.lobby(a, "code").text
		assert(room.lobby(b, "join", code))
		local first = latest(a, "lobby", "ask")[3]
		assert(room.lobby(b, "cancel") and room.lobby(b, "join", code))
		assert(not reply(room, a, b, true, first) and room.Room.of(a) ~= room.Room.of(b), "the old accept is late")
		assert(reply(room, a, b, true) and room.Room.of(a) == room.Room.of(b), "the new one works")
	end)
	check("client/Lobby: watching hides a knock and going home brings it back", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b, star = room.alone(1), room.alone(2), room.alone(3)
		local lobby = room.client(a)
		lobby.enter(room.request(a, "sync"))
		assert(room.lobby(b, "join", room.lobby(a, "code").text))
		local card = latest(a, "lobby", "ask")[3]
		table.insert(lobby.guests, card)
		assert(lobby.atDoor() == card and room.lobby(a, "watch", room.Room.of(star).id))
		lobby.enter(latest(a, "enter")[2])
		assert(not lobby.atDoor() and room.lobby(a, "watch"))
		lobby.enter(latest(a, "enter")[2])
		assert(lobby.atDoor() == card and reply(room, a, b, true, card))
		assert(latest(b, "lobby", "answer")[4], "the guest gets the reason or welcome")
	end)
	check("server/Lobby: no fourth chair during a pending switch out of Compete", function()
		table.clear(sleepers)
		-- Compete and Co-op both hold four now; the rule (the current stations must fit everyone too) is kept with a smaller Compete
		local compete = loaded["shared/Modes"].BY_ID.compete
		local was = compete.max
		compete.max = 3
		local room = newRoom()
		room.start()
		local a = room.join(1)
		room.join(2)
		room.join(3)
		local late = room.alone(4)
		local code = room.lobby(a, "code").text
		assert(room.lobby(a, "mode", "compete"))
		run(12)
		room.op(a, 1, CUT)
		assert(room.lobby(a, "mode", "coop"))
		local joined = room.lobby(late, "join", code)
		compete.max = was
		assert(not joined, "the current stations must fit everyone too")
	end)
	check("server/Lobby: running out of code attempts never takes another host's code", function()
		table.clear(sleepers)
		table.clear(codes)
		local A, B = newRoom("A"), newRoom("B")
		A.start()
		B.start()
		local text = A.lobby(A.alone(1), "code").text
		local b, Codes = B.alone(2), loaded["shared/Codes"]
		local make = Codes.make
		Codes.make = function() return text end
		local clash = B.lobby(b, "code")
		Codes.make = make
		assert(not clash, "no code was free")
		B.quit(b)
		run(2)
		assert(codes[text].value.job == "A", "the rightful host still owns it")
	end)
	check("server/Lobby: late launch data cannot override a typed code", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b, c = room.alone(1), room.alone(2), room.alone(3)
		local old = room.lobby(a, "code").text
		assert(room.lobby(b, "join", room.lobby(c, "code").text))
		b.GetJoinData = function() return { LaunchData = old } end
		run(3)
		assert(not latest(a, "lobby", "ask") and reply(room, c, b, true), "their choice stands")
	end)
	check("server/Lobby: the door closes at the deadline, even between sweeps", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.alone(1), room.alone(2)
		assert(room.lobby(b, "join", room.lobby(a, "code").text))
		run(60.1)
		assert(not reply(room, a, b, true) and room.Room.of(a) ~= room.Room.of(b))
	end)
	check("server/Lobby: cancelling during a lookup or a retry prevents a late teleport", function()
		table.clear(sleepers)
		table.clear(codes)
		local A, B = newRoom("A"), newRoom("B")
		A.start()
		B.start()
		local code = A.lobby(A.alone(1), "code").text
		local b = B.alone(2, nil, nil, { LaunchData = code })
		run(0.9) -- A's code took 0.2 s. B's first sweep is looking it up.
		B.lobby(b, "cancel")
		run(1)
		assert(#B.trips == 0, "the lookup came back after cancel")
		assert(B.lobby(b, "join", code) and #B.trips == 1)
		B.TeleportService.TeleportInitFailed.fire(b, "busy", "")
		B.lobby(b, "cancel")
		run(6)
		assert(#B.trips == 1, "no retry after cancel")
	end)
	check("server/Shift: a helper's co-op work is no day of their own after a switch to Compete and back", function()
		for _, duel in { false, true } do
			table.clear(sleepers)
			local room = newRoom()
			room.day = 6
			room.start()
			local a, b = room.join(1), room.join(2)
			run(12)
			local s = room.Room.of(a)
			mow(room, b, 1)
			run(20)
			assert(room.request(b, "finish", 1), "test setup: the guest served one")
			run(12)
			local mark = { chair = {} }
			b.profile.resume = mark
			assert(s.mode == "coop" and s.tally[b].served == 1 and b.profile.day == 6, "test setup")
			assert(room.lobby(a, "mode", "compete"))
			run(12)
			assert(s.mode == "compete")
			if duel then
				assert(serve(room, a, 1) and serve(room, b, 2))
				room.lobby(a, "ready", latest(a, "duel")[2].ticket)
				room.lobby(b, "ready", latest(b, "duel")[2].ticket)
			end
			assert(room.lobby(a, "mode", "coop"))
			run(12)
			assert(s.mode == "coop" and s.shift.open)
			if duel then
				assert(b.profile.day == 7 and not b.profile.resume, "a duel of their own is a day")
			else
				assert(b.profile.day == 6 and b.profile.resume == mark and not b.acc and s.tally[b].served == 1, "nothing settled")
				-- and a day that ends in Compete before their first duel is not theirs either
				assert(room.lobby(a, "mode", "compete"))
				run(12)
				s.shift.spawned = s.shift.size
				room.quit(b)
				assert(b.profile.day == 6 and b.profile.resume == mark, "left in Compete without a duel")
			end
		end
	end)
	check("server/Shift: joining a closed salon gives its card and a turn at the truck, and no money", function()
		for _, mode in { "coop", "compete" } do
			table.clear(sleepers)
			local room = newRoom()
			room.day = 1
			room.start()
			local a, mate = room.join(1), room.join(3)
			if mode == "compete" then assert(room.lobby(a, "mode", mode)) end
			run(12)
			local s = room.Room.of(a)
			s.shift.size = 1
			if mode == "compete" then room.op(mate, 2, CUT) end
			assert(serve(room, a, 1))
			if mode == "compete" then assert(room.request(mate, "finish", 2)) end
			run(60)
			assert(not s.shift.open and s.shopping[a], "test setup")
			room.quit(mate)
			local b = room.alone(2)
			local cash, day, own = b.profile.cash, b.profile.day, { n = 4 }
			b.profile.truck = own
			room.Shift.move(b, s)
			local card, host = latest(b, "enter")[2].summary, s.tally[a].summary
			assert(card and card.n == host.n and card.served == 0 and card.target == host.target and card.cash == (if mode == "coop" then host.cash else 0), "the card")
			run(30)
			assert(not s.shift.open and room.request(b, "nextShift") and latest(b, "opening") and latest(a, "opening"), "their press starts the countdown")
			run(latest(b, "opening")[2] + 2)
			assert(s.shift.open and b.profile.cash == cash and b.profile.day == day and b.profile.truck == own, "open, nothing paid, their own evening kept")
		end
	end)
	check("server/Shift: multiplayer late strokes, bells and device failures belong to one visit", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.alone(1), room.alone(2)
		run(12)
		local old = seated(b, 1).visit
		assert(room.lobby(b, "join", room.lobby(a, "code").text) and reply(room, a, b, true))
		local whole = hair(seated(a, 1))
		room.op(b, 1, CUT, old)
		assert(hair(room.request(a, "sync").chairs[1]) == whole, "a cut in the guest's salon reached the host")
		room.op(b, 1, CUT)
		room.op(a, 1, CUT)
		assert(from(a, "Op") == 1, "the same cut on the same cells changes them only once")
		run(10)
		assert(not room.request(b, "finish", 1, old), "the old bell cannot end this visit")
		assert(room.request(a, "stuck", 1) == false, "the host's device fails (the owner leaving would send them off)")
		assert(not room.request(b, "stuck", 1, old), "the old device failure cannot send this one away")
		assert(room.request(b, "finish", 1) and not room.request(b, "finish", 1), "the real bell works once")
	end)
	check("server/Shift: multiplayer mode change keeps a started duel together", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		assert(room.lobby(a, "mode", "compete"))
		run(12)
		local s = room.Room.of(a)
		room.op(a, 1, CUT)
		assert(room.lobby(a, "mode", "coop"))
		run(10)
		assert(seated(b, 2) and s.mode == "compete", "the other stylist still has their copy")
		assert(room.request(a, "finish", 1) and serve(room, b, 2))
		assert(#latest(b, "duel")[2].rows == 2, "both cuts were compared")
		run(45)
		assert(s.mode == "coop" and seated(a, 1) and not seated(b, 2), "then one customer again")
	end)
	check("server/Shift: multiplayer changing mode after the first reveal does not erase a round", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		assert(room.lobby(a, "mode", "compete"))
		run(12)
		assert(serve(room, a, 1))
		run(8)
		assert(not seated(a, 1) and room.lobby(a, "mode", "coop"))
		run(2)
		assert(room.Room.of(a).shift.spawned == 1 and seated(b, 2), "a finished cut still counts")
	end)
	check("server/Shift: multiplayer a late rival does not wait forever on a solo round", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a = room.join(1)
		assert(room.lobby(a, "mode", "compete"))
		run(12)
		local b = room.join(2)
		local first = seated(a, 1)
		run(first.order.patience * 1.5 + 35)
		assert(seated(b, 2) and seated(b, 2).seed == seated(a, 1).seed, "a fair start for both after last call")
	end)
	check("server/Shift: multiplayer ready belongs to one scorecard and stops waiting on a leaver", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		room.lobby(a, "mode", "compete")
		run(12)
		room.op(b, 2, CUT)
		assert(serve(room, a, 1) and room.request(b, "finish", 2))
		run(9)
		local ticket = latest(a, "duel")[2].ticket
		assert(room.lobby(b, "ready", ticket))
		assert(not room.lobby(a, "ready", -1), "a late reply is not for these scores")
		run(2)
		assert(not seated(b, 2), "the host is still reading")
		room.quit(a)
		run(5)
		assert(seated(b, 1) and room.Room.of(b).mode == "shop", "no longer waiting for the old host: alone, their own salon again")
	end)
	check("server/Shift: multiplayer forced home from watching gets the same closing time as Back to Mine", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b, star = room.join(1), room.join(2), room.alone(3)
		room.lobby(a, "mode", "coop")
		run(12)
		local own = room.Room.of(a)
		own.shift.size = 1
		assert(room.lobby(b, "watch", room.Room.of(star).id))
		assert(serve(room, a, 1))
		run(8)
		assert(not latest(b, "summary"), "closing news waits while away")
		room.quit(star)
		assert(latest(b, "enter")[2].summary and room.Room.seen(b) == own)
		room.request(a, "nextShift")
		run(1)
		assert(not own.shift.open, "the truck waits for both readers")
		room.request(b, "nextShift")
		run(1)
		assert(own.shift.open, "both have read it")
	end)
	check("server/Continue: a solo day waits in the save while its stylist helps a friend", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, true, newServer())
		room.start()
		local p, host = room.alone(7), room.alone(8)
		room.profiles[p].served, room.profiles[p].day = 6, 3
		assert(room.lobby(p, "slot", 2) and room.lobby(p, "slot", 1) and room.request(host, "skipTutorial"))
		run(12)
		assert(room.request(p, "seated", seated(p, 1).visit))
		mow(room, p, 1)
		run(10)
		assert(room.request(p, "finish", 1).cash > 0 and room.request(p, "nextCustomer", seated(p, 1).visit))
		room.request(p, "seated", seated(p, 1).visit)
		run(5)
		mow(room, p, 1)
		local seed, cash = seated(p, 1).seed, room.profiles[p].cash
		local function visitFriend()
			run(5)
			assert(room.lobby(p, "join", room.lobby(host, "code").text))
			assert(reply(room, host, p, true))
			run(3)
			assert(room.profiles[p].cash == cash and room.profiles[p].resume.chair.seed == seed, "nothing paid early, the day waits")
		end
		visitFriend()
		assert(room.lobby(p, "leave"))
		local s = room.Room.of(p)
		assert(s.chairs[1].seed == seed and s.chairs[1].work[p] and s.shift.n == 3 and s.tally[p].served == 1 and not room.profiles[p].resume, "the same day, where it was")
		-- leaving the game from the friend's salon keeps it as well
		visitFriend()
		room.quit(p)
		run(3)
		assert(cloud.u_7.resume.chair.seed == seed and cloud.u_7.cash == cash, "saved with the slot")
		-- the friend goes: the salon and its new day are theirs, the old one is over
		p = room.alone(7)
		run(12)
		visitFriend()
		room.quit(host)
		run(12)
		assert(room.Room.of(p).shift.n == 3 and not room.profiles[p].resume, "their own day, once")
	end)
	check("server/Shift: nobody is left waiting without a way on or a reason", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, guest, viewer = room.join(1), room.join(2), room.alone(3)
		run(12)
		local s = room.Room.of(host)
		room.lobby(viewer, "watch", s.id)
		mow(room, host, 1)
		run(10)
		assert(not room.request(guest, "finish", 1), "whoever worked rings")
		run(25)
		assert(room.request(guest, "finish", 1), "unless they are gone")
		run(25)
		s.shift.spawned = s.shift.size
		serve(room, host, 1)
		run(8)
		assert(not s.shift.open and room.request(guest, "nextShift") and latest(guest, "opening")[2] == 90, "a guest starts the longer clock")
		assert(room.request(host, "nextShift"))
		run(2)
		assert(s.shift.open)
		room.quit(host)
		assert(count(guest, "toast", "This is your salon now") == 1 and count(viewer, "toast", "'s salon now") == 1, "who has the salon now")
		room.quit(guest)
		assert(count(viewer, "toast", "That salon has closed") == 1, "why they are home")
	end)
	check("server/Room: salons side by side share nothing", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.alone(1), room.alone(2)
		run(10)
		assert(room.Room.of(a) ~= room.Room.of(b) and seated(a, 1) and seated(b, 1) and not seated(a, 2), "a salon each, for one")
		local whole, got = hair(seated(b, 1)), #b.got + 1
		room.op(a, 1, CUT)
		room.hands(a)
		assert(from(a, "Op") == 1 and from(b, "Op", got) == 0 and from(b, "Hands", got) == 0, "ops and hands stay in")
		assert(hair(room.request(b, "sync").chairs[1]) == whole and hair(room.request(a, "sync").chairs[1]) ~= whole, "nobody touched b's customer")
		a.profile.cash = 1000
		run(60)
		assert(room.request(a, "finish", 1), "a is done")
		run(12)
		assert(a.profile.served == 6 and b.profile.served == 5 and count(b, "result") == 0 and count(b, "customer") == 1, "and b still at it")
		assert(not room.request(a, "buy", "wood") and room.look(b).chair == "stool", "b's day has nothing to do with it")
		got = #b.got + 1
		room.quit(a)
		run(5)
		for i = got, #b.got do
			assert(b.got[i][1] == "mood" or b.got[i][1] == "say", "b hears nothing of it: " .. b.got[i][1])
		end
	end)
	check("server/Shift: only well-formed hand packets reach other people", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		local packet = room.hands(a)
		assert(from(b, "Hands") == 1, "a normal glove")
		room.hands(a, buffer.create(2))
		room.hands(a, buffer.create(1000))
		buffer.writef32(packet, 4, 0 / 0)
		room.hands(a, packet)
		buffer.writef32(packet, 4, 0)
		buffer.writeu8(packet, 2, 2)
		room.hands(a, packet)
		assert(from(b, "Hands") == 1, "drop invalid packets before fan-out")
	end)
	check("server/Lobby: an expired request cannot be accepted between sweeps", function()
		table.clear(sleepers)
		table.clear(codes)
		local room = newRoom()
		room.start()
		local host, guest = room.alone(1), room.alone(2)
		assert(room.lobby(guest, "join", room.lobby(host, "code").text))
		run(60.1)
		assert(not reply(room, host, guest, true) and room.Room.of(guest) ~= room.Room.of(host), "the invitation timed out")
	end)
	check("server/Lobby: exhausting code candidates leaves the existing code with its owner", function()
		table.clear(sleepers)
		table.clear(codes)
		local room = newRoom()
		room.start()
		local host, other = room.alone(1), room.alone(2)
		local text = room.lobby(host, "code").text
		local Codes = loaded["shared/Codes"]
		local make = Codes.make
		Codes.make = function() return text end
		local duplicate = room.lobby(other, "code")
		Codes.make = make
		run(2)
		assert(not duplicate and codes[text] and codes[text].value.host == host.DisplayName, "no second owner or deletion")
	end)
	check("server/Room: viewer snapshots survive a move and do not keep departed players", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local R = room.Room
		local host, guest, a, b = room.join(1), room.join(2), room.alone(3), room.alone(4)
		local s = R.of(host)
		R.look(a, s)
		R.look(b, s)
		R.look(b, s)
		local viewers = R.viewers(s)
		assert(#viewers == 4 and R.viewers(s) == viewers and table.isfrozen(viewers))
		s.reading[guest] = true
		room.quit(guest)
		assert(not s.reading[guest] and #viewers == 4 and #R.viewers(s) == 3)
		room.quit(host)
		assert(#R.viewers(s) == 0 and R.seen(a) == R.of(a) and R.seen(b) == R.of(b), "both watchers return home")
	end)
	check("server/Lobby: a code, a knock, and the host decides", function()
		table.clear(sleepers)
		table.clear(codes)
		local room = newRoom()
		room.start()
		local host, guest, other = room.alone(1), room.alone(2), room.alone(3)
		run(5)
		local s = room.Room.of(host)
		local code = room.lobby(host, "code")
		assert(#code.text == 6 and code.left > 1700 and code.anywhere and codes[code.text].value.job == "here", "a code, known to every server")
		assert(room.lobby(host, "code").text == code.text, "it stays the same")
		assert(not room.lobby(guest, "join", "nope") and not room.lobby(guest, "join", { 1 }) and not room.lobby(guest, "join"), "no code at all")
		local ok, text, how = room.lobby(guest, "join", " " .. string.lower(code.text) .. " ")
		assert(ok and how == "asked" and latest(host, "lobby", "ask")[3].id == 2 and room.Room.of(guest) ~= s, "at the door: " .. tostring(text))
		assert(not room.lobby(other, "answer", { id = 2, yes = true }) and not room.lobby(guest, "answer", { id = 2, yes = true }) and not room.lobby(host, "answer", { id = 3, yes = true }), "only the host, only who knocked")
		assert(reply(room, host, guest, false) and latest(guest, "lobby", "answer")[3] == false and latest(guest, "lobby", "answer")[5] == code.text and room.Room.of(guest) ~= s, "turned away")
		assert(not room.lobby(guest, "join", code.text), "not again at once")
		run(31)
		room.lobby(guest, "join", code.text)
		assert(room.lobby(guest, "cancel") and latest(host, "lobby", "asked")[3] == 2 and not reply(room, host, guest, true), "thought better of it")
		room.lobby(guest, "join", code.text)
		run(62)
		assert(latest(guest, "lobby", "answer")[3] == false and not reply(room, host, guest, true), "nobody came to the door")
		room.lobby(guest, "join", code.text)
		assert(reply(room, host, guest, true) and room.Room.of(guest) == s and latest(guest, "enter")[2].id == s.id, "in")
		assert(not latest(guest, "enter")[2].watch and #latest(host, "room", "crew")[3] == 2 and s.playing[guest], "one of the crew, straight to work")
		run(12)
		assert(s.mode == "coop" and seated(guest, 1) and not seated(guest, 2) and seated(host, 1).seed == seated(guest, 1).seed, "a guest makes it Co-op: one customer, the same for both")
		assert(not room.lobby(guest, "code") and not room.lobby(guest, "mode", "coop"), "the host's business")
		-- a new code: the old one is dead here and everywhere
		local new = room.lobby(host, "code", true)
		run(1)
		assert(new.text ~= code.text and not room.lobby(other, "join", code.text) and not codes[code.text] and codes[new.text], "the old one stops working")
		-- the host leaves while somebody waits: the guest is host now, with a code of their own
		run(10)
		assert(room.lobby(other, "join", new.text))
		room.quit(host)
		run(2)
		assert(s.host == guest and latest(other, "lobby", "answer")[3] == false and not codes[new.text], "host left")
		assert(not room.lobby(other, "join", new.text), "and the code with them")
		new = room.lobby(guest, "code")
		run(30 * 60 + 5)
		assert(not room.lobby(other, "join", new.text) and room.lobby(guest, "code").text ~= new.text, "a code does not last for ever")
	end)
	check("server/Lobby: the host kicks a guest, who needs a new invitation to come back", function()
		table.clear(sleepers)
		table.clear(codes)
		local room = newRoom()
		room.start()
		local host, guest, other, stranger = room.join(1), room.join(2), room.join(3), room.alone(4)
		run(12)
		local s, code = room.Room.of(host), room.lobby(host, "code")
		assert(seated(guest, 1), "in the middle of a customer")
		local cash = room.profiles[guest].cash
		for _, bad in { 1, 4, 99, "2", {}, 0 / 0 } do
			assert(not room.lobby(host, "kick", bad), "not themselves, nobody from elsewhere, no nonsense")
		end
		run(5)
		assert(not room.lobby(host, "kick") and not room.lobby(guest, "kick", 3) and not room.lobby(guest, "kick", 1) and not room.lobby(stranger, "kick", 2) and #s.crew == 3, "only the host")
		assert(room.lobby(host, "kick", 2), "out")
		local own = room.Room.of(guest)
		assert(own ~= s and own.host == guest and own.playing[guest] and latest(guest, "enter")[2].id == own.id and not latest(guest, "enter")[2].watch, "at work in a salon of their own")
		assert(string.find(latest(guest, "lobby", "answer")[4], "removed you") and room.profiles[guest].cash >= cash, "told why, with their money")
		assert(#s.crew == 2 and s.host == host and s.chairs[1] and not s.chairs[1].done and seated(other, 1), "the others work on")
		assert(not room.lobby(host, "kick", 2), "gone already")
		run(1)
		assert(not room.lobby(guest, "join", code.text) and not codes[code.text] and room.Room.of(guest) == own, "the old invitation is dead")
		local new = room.lobby(host, "code")
		assert(new.text ~= code.text and room.lobby(guest, "join", new.text) and room.Room.of(guest) == own, "a new one gets them to the door")
		assert(reply(room, host, guest, true) and room.Room.of(guest) == s, "and the host opens it")
		-- in Compete their chair goes with them and the others finish the round
		assert(room.lobby(host, "modeNow", "compete"))
		run(12)
		local seat = s.seat[guest]
		assert(s.mode == "compete" and s.chairs[seat], "a chair each")
		assert(room.lobby(host, "kick", 2) and (not s.chairs[seat] or s.chairs[seat].done) and s.chairs[s.seat[host]], "only their own customer leaves")
		run(12)
		assert(seated(guest, 1), "and they have customers of their own")
	end)
	check("server/Lobby: a full salon takes nobody, and leaving it opens one of your own", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, late = room.join(1), nil
		local code = room.lobby(host, "code")
		local crew = { host, room.join(2), room.join(3) }
		late = room.alone(9)
		assert(room.lobby(late, "join", code.text), "one place left")
		crew[4] = room.join(4)
		local ok, text = reply(room, host, late, true)
		assert(not ok and string.find(text, "full") and latest(late, "lobby", "answer")[3] == false, "taken meanwhile")
		assert(not room.lobby(late, "join", code.text), "full")
		ok = room.lobby(host, "mode", "compete")
		assert(ok, "four stations, four people")
		assert(room.lobby(crew[4], "leave") and room.Room.of(crew[4]) ~= room.Room.of(host) and latest(crew[4], "enter")[2].id == room.Room.of(crew[4]).id, "a salon of their own")
		run(12)
		assert(seated(crew[4], 1), "with customers")
		assert(room.lobby(late, "join", code.text), "and room for one again")
	end)
	check("server/Lobby: a friend from another server is sent over, knocks there, and is not sent around", function()
		table.clear(sleepers)
		table.clear(codes)
		local A, B = newRoom("A"), newRoom("B")
		A.start()
		B.start()
		local host, far = A.alone(1), B.alone(2)
		run(5)
		local code = A.lobby(host, "code").text
		local ok, _, how = B.lobby(far, "join", code)
		local trip = B.trips[1]
		assert(ok and how == "trip" and trip.player == far and trip.place == 1 and trip.options.ServerInstanceId == "A" and trip.options.data.code == code, "to that very server")
		B.TeleportService.TeleportInitFailed.fire(far, "busy", "")
		run(10)
		assert(#B.trips == 2, "Roblox was busy: once more")
		B.TeleportService.TeleportInitFailed.fire(far, "full", "")
		assert(latest(far, "lobby", "answer")[3] == false and string.find(latest(far, "lobby", "answer")[4], "full"), "told why")
		B.quit(far)
		local friend = A.alone(2, nil, true, { TeleportData = { code = code } })
		local invited = A.alone(3, nil, true, { LaunchData = string.lower(code) })
		run(5)
		assert(not latest(host, "lobby", "ask"), "nobody knocks before they have punched in")
		A.request(friend, "play")
		A.request(invited, "play")
		run(3)
		assert(count(host, "lobby") == 2 and latest(friend, "lobby", "knock") and latest(invited, "lobby", "knock"), "both at the door")
		for i, junk in { { TeleportData = "x" }, { TeleportData = { code = {} } }, { TeleportData = { code = string.rep("A", 1e5) } }, { LaunchData = "hello" }, { LaunchData = 5 } } do
			local p = A.alone(10 + i, nil, nil, junk)
			run(3)
			assert(not latest(p, "lobby") and A.Room.of(p).host == p, "junk leads nowhere")
		end
		local dead = A.lobby(host, "code", true).text
		codes[dead].value.job = "C" -- as a server that has closed since
		A.quit(host)
		local lost = A.alone(20, nil, nil, { TeleportData = { code = dead } })
		run(5)
		assert(#A.trips == 0 and latest(lost, "toast"), "no second trip for one ticket")
		-- without a memory store the code still works on this server
		codesDown = true
		local alone = A.alone(30)
		run(5)
		local c = A.lobby(alone, "code")
		assert(c.text and not c.anywhere and A.lobby(lost, "join", c.text), "here at least")
		assert(not A.lobby(lost, "join", dead), "and the others cannot be looked up")
		codesDown = false
	end)
	check("server/Lobby: unrelated teleport data does not block a later typed invitation", function()
		table.clear(sleepers)
		table.clear(codes)
		local A, B = newRoom("A"), newRoom("B")
		A.start()
		B.start()
		local host = A.alone(1)
		local guest = B.alone(2, nil, false, { TeleportData = {} })
		local code = A.lobby(host, "code").text
		local ok, _, how = B.lobby(guest, "join", code)
		assert(ok and how == "trip" and #B.trips == 1, "the player's own request is a new trip")
	end)
	check("server/Shift: co-op is one customer for everybody, and an even share rings the bell", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local crew = { room.join(1), room.join(2), room.join(3), room.join(4) }
		run(12)
		local s = room.Room.of(crew[1])
		assert(s.mode == "coop" and latest(crew[1], "room", "mode")[3] == "coop" and latest(crew[4], "enter")[2].shared.mode == "coop" and seated(crew[4], 1) and not seated(crew[4], 2), "a guest makes it Co-op: one customer")
		assert(not room.lobby(crew[1], "mode", "golf") and not room.lobby(crew[2], "mode", "coop"), "only the host picks, only what there is")
		run(20) -- (seated)
		assert(s.shift.chairs == 1, "and a day for one line")
		local available = {} -- a bald patch is no work, and the stub scalp may be shorter than 330 cells
		for i, length in s.chairs[1].state.hair do
			if length > 0.05 then
				table.insert(available, i)
			end
		end
		local unit = math.min(10, #available // 33)
		assert(unit > 0, "enough hair to divide")
		local shares = { 20 * unit, 6 * unit, 4 * unit, 3 * unit } -- an eighth of the work is a share when four are here
		local at = 0
		for i, p in crew do
			local cells = {}
			for k = 1, shares[i] do
				cells[k] = available[at + k]
			end
			at += shares[i]
			room.op(p, 1, { t = "cut", cells = cells, len = 0.05 })
			assert(s.chairs[1].work[p] == shares[i], "each share was actually cut")
		end
		run(20)
		assert(not room.request(crew[4], "finish", 1), "less than that is not")
		run(40)
		assert(room.request(crew[2], "finish", 1), "whoever did a share may ring")
		assert(crew[1].profile.served == 6 and crew[2].profile.served == 6 and crew[4].profile.served == 5, "and is paid as a helper")
	end)
	-- the crew goal of a shared day (server/CrewGoal): the real Shift, with the grade of each cut decided here
	local grade = 4
	local function crewCheck(label, f)
		check("server/CrewGoal: " .. label, function()
			table.clear(sleepers)
			local score, day0 = Orders.score, epoch
			grade, epoch = 4, 100 * 86400 -- (on day 0 every daily reward would count as paid)
			Orders.score = function(...)
				local r = score(...)
				r.stars = grade
				return r
			end
			local ok, err = xpcall(f, debug.traceback)
			Orders.score, epoch = score, day0
			assert(ok, err)
		end)
	end
	local function goalOf(p)
		local m = latest(p, "room", "goal")
		return m and m[3]
	end
	local function toasts(p, text: string): number
		local n = 0
		for _, m in p.got do
			n += if m[1] == "toast" and string.find(m[2], text, 1, true) then 1 else 0
		end
		return n
	end
	local PAID, DONE = "Crew goal done: +$20", "Crew goal done!"
	local function work(room, crew) -- on the next customer, in equal parts
		local s = room.Room.of(crew[1])
		for _ = 1, 90 do
			if seated(crew[1], 1) and s.chairs[1] and not s.chairs[1].done and room.Room.now(s) > s.chairs[1].arriveAt + 1 then
				break
			end
			run(1)
		end
		local c, cells = s.chairs[1], {}
		for i, length in c.state.hair do
			if length > 0.05 then
				table.insert(cells, i)
			end
		end
		for i, p in crew do
			room.op(p, 1, { t = "cut", cells = table.move(cells, (i - 1) * 8 + 1, i * 8, 1, {}), len = 0.05 })
			assert(c.work[p] == 8, "everybody cut their part")
			run(1)
		end
		run(40)
		return c
	end
	local function tend(room, crew, stars: number?)
		local c = work(room, crew)
		grade = stars or 4
		assert(room.request(crew[1], "finish", 1), "served")
		run(8)
		return c
	end
	local function crewRoom(day: number, n: number)
		local room, crew = newRoom(), {}
		room.day = day
		room.start()
		for i = 1, n do
			crew[i] = room.join(i)
		end
		run(3)
		return room, crew, room.Room.of(crew[1])
	end
	crewCheck("2, 3 and 4 stylists each keep the reward, once a day, and it is on the closing card", function()
		for n = 2, 4 do
			local room, crew, s = crewRoom(6, n) -- five customers
			local g = goalOf(crew[n])
			assert(g.need == 3 and g.done == 0 and not g.met and toasts(crew[1], "Crew goal today: 4+ stars x3. Help with one of them for +$20!") == 1, "everybody hears of it")
			tend(room, crew)
			assert(goalOf(crew[n]).done == 1 and #goalOf(crew[n]).by == n, "one customer, everybody's work")
			tend(room, { crew[1] }, 3)
			assert(goalOf(crew[1]).done == 1, "three stars do not count")
			tend(room, { crew[1] })
			tend(room, { crew[1] }, 5)
			for _, p in crew do
				assert(goalOf(p).met and toasts(p, PAID) == 1 and p.acc.crewDay > 0, "paid as soon as it is done")
				assert(toasts(p, "own salon's till") == (if p == crew[1] then 0 else 1), "a guest is told where it went")
			end
			assert(crew[2].profile.claimed == 20, "their own money, not the owner's till")
			tend(room, { crew[1] })
			run(5)
			local card = latest(crew[2], "summary")[2].crew
			assert(card.done == 3 and card.need == 3 and card.met and card.helped and card.cash == 20, "on the card")
			for _, p in crew do
				room.request(p, "nextShift")
			end
			run(10)
			assert(s.shift.open and goalOf(crew[2]).done == 0 and toasts(crew[2], "Crew goal today: 4+ stars x3.") == 2 and toasts(crew[2], "for +$20!") == 1, "a new day, no second promise")
			for _ = 1, 3 do
				tend(room, crew)
			end
			assert(toasts(crew[2], PAID) == 1 and toasts(crew[2], DONE) == 1 and crew[2].acc.bought["1"] >= 20, "done again, paid once")
			local bought = crew[2].acc.bought["1"]
			run(30)
			assert(crew[2].acc.bought["1"] == bought, "and nothing late")
		end
	end)
	crewCheck("an idle second account earns nobody anything, and one who joins in late still gets theirs", function()
		local room, crew = crewRoom(6, 3)
		local a, b, idle = crew[1], crew[2], crew[3]
		for _ = 1, 3 do
			tend(room, { a })
		end
		assert(goalOf(a).done == 3 and not goalOf(a).met and toasts(a, "Crew goal done") == 0, "solo work beside an idle friend")
		local c = work(room, { a })
		room.op(b, 1, { t = "cut", cells = { 200 }, len = 0.05 }) -- a snip in passing
		c.helpers[idle] = "held" -- held the head, and rings
		assert(room.request(a, "finish", 1))
		run(8)
		assert(#goalOf(a).by == 1 and not goalOf(a).met, "a snip or a held head is no share")
		tend(room, { a, b })
		assert(goalOf(a).met and toasts(a, PAID) == 1 and toasts(b, PAID) == 1, "two who worked")
		run(5)
		assert(toasts(idle, "Crew goal done") == 0 and not idle.acc or idle.acc.crewDay == 0, "nothing for looking on")
		local card = latest(idle, "summary")[2].crew
		assert(card.met and not card.helped and not card.cash, "and the card says so")
	end)
	crewCheck("joining mid-day gets a goal that still fits, or none", function()
		local room = newRoom()
		room.day = 6
		room.start()
		local a, b, c = room.alone(1), room.alone(2), room.alone(3)
		local s = room.Room.of(a)
		for _ = 1, 3 do
			tend(room, { a })
		end
		assert(not latest(a, "room", "goal") and toasts(a, "rew goal") == 0, "alone there is none")
		local function visit(p)
			assert(room.lobby(p, "join", room.lobby(a, "code").text) and reply(room, a, p, true))
			run(3)
		end
		visit(b)
		assert(goalOf(b).need == 1 and goalOf(b).done == 0, "two to come: one of them, and what was served alone is not counted")
		tend(room, { a, b })
		assert(goalOf(b).met and b.profile.claimed == 20)
		visit(c)
		assert(toasts(c, "Crew goal today") == 1 and goalOf(c).need == 1, "a third may still earn theirs")
		tend(room, { c })
		assert(toasts(c, PAID) == 1 and toasts(b, PAID) == 1, "and does")
		assert(not latest(a, "summary") or latest(a, "summary")[2].crew, "closing card")
		-- the last customer already gone: nothing to do together today
		local late, crew, s2 = crewRoom(1, 1)
		tend(late, { crew[1] })
		tend(late, { crew[1] })
		local d = late.join(2)
		run(2)
		assert(not s2.shared.goal and toasts(d, "Crew goal today") == 0, "nobody left to serve")
	end)
	crewCheck("a friend who disconnects costs nobody anything, and is paid when they are back", function()
		local room, crew, s = crewRoom(6, 2)
		local a, b = crew[1], crew[2]
		tend(room, { a })
		work(room, { a, b })
		room.quit(b)
		run(2)
		assert(#s.crew == 1 and s.mode == "shop" and room.request(a, "finish", 1), "alone at the bell")
		run(8)
		assert(goalOf(a).done == 2 and #goalOf(a).by == 2, "what they did on that customer counts, and the goal stays")
		tend(room, { a })
		assert(goalOf(a).met and toasts(a, PAID) == 1, "finished alone")
		assert(room.trips.gone[2].bought["1"] == 20 and room.trips.gone[2].crewDay > 0, "and whoever is gone is paid in their account")
		b = room.join(2)
		run(3)
		assert(toasts(b, PAID) == 0 and not b.acc, "once")
		-- the very first customer: until its bell nobody knows yet that two worked on it
		for _, stars in { 4, 3 } do
			room, crew, s = crewRoom(6, 2)
			a = crew[1]
			work(room, crew)
			room.quit(crew[2])
			run(2)
			assert(goalOf(a) and goalOf(a).done == 0, "still on: their work is in the chair")
			grade = stars
			assert(room.request(a, "finish", 1))
			run(8)
			if stars == 4 then
				assert(goalOf(a).done == 1 and #goalOf(a).by == 2, "it counts for both")
				tend(room, { a })
				tend(room, { a })
				assert(goalOf(a).met and toasts(a, PAID) == 1 and room.trips.gone[2].bought["1"] == 20, "and so do the next ones")
			else
				assert(goalOf(a) == nil, "a bad cut: nobody is left to be the second one")
			end
		end
		-- gone before they did anything: no goal for one, the day goes on, and coming back brings it back
		room, crew, s = crewRoom(6, 2)
		a = crew[1]
		tend(room, { a })
		room.quit(crew[2])
		run(2)
		assert(goalOf(a) == nil and s.shared.goal == nil and s.shift.open, "not a goal nobody can reach")
		tend(room, { a })
		assert(s.crewGoal.done == 1, "alone does not count")
		b = room.join(2)
		run(2)
		assert(goalOf(a).done == 1 and goalOf(a).need == 3, "where it was")
		-- left for a salon of their own, still on this server
		tend(room, { a, b })
		assert(room.lobby(b, "leave"))
		tend(room, { a })
		assert(toasts(a, PAID) == 1 and toasts(b, PAID) == 1 and toasts(b, "own salon's till") == 0, "paid at home")
	end)
	crewCheck("the host leaving takes nothing from the others", function()
		for n = 2, 3 do
			local room, crew, s = crewRoom(6, n)
			tend(room, crew)
			tend(room, { crew[1] })
			work(room, crew)
			room.quit(crew[1])
			run(12)
			assert(s.host == crew[2] and s.shift.open and s.shift.spawned == 1, "the next owner's own day")
			assert(goalOf(crew[2]).done == 2 and goalOf(crew[2]).need == 3 and #goalOf(crew[2]).by == n, "with what they had done")
			tend(room, { crew[2] })
			for i = 2, n do
				assert(toasts(crew[i], PAID) == 1, "done")
			end
			run(1)
			assert(room.trips.gone[1].bought["1"] == 20, "the host who helped too")
			for _ = 2, 5 do
				tend(room, { crew[2] })
			end
			for i = 2, n do
				room.request(crew[i], "nextShift")
			end
			run(10)
			assert(s.shift.open and (n == 2) == (s.shared.goal == nil) and (n == 2 or s.shared.goal.done == 0), "carried over once")
		end
	end)
	crewCheck("off in Compete, back with Co-op; who watches sees it and earns nothing", function()
		local room, crew, s = crewRoom(6, 2)
		local a, b, fan = crew[1], crew[2], room.alone(9)
		tend(room, { a, b })
		assert(room.lobby(fan, "watch", s.id))
		assert(latest(fan, "enter")[2].shared.goal.done == 1, "in the picture")
		assert(room.lobby(a, "mode", "compete"))
		room.lobby(a, "modeNow", "compete")
		run(14)
		assert(s.mode == "compete" and s.shared.goal == nil and goalOf(b) == nil and goalOf(fan) == nil, "rivals")
		for i, p in crew do
			room.op(p, i, CUT)
		end
		run(40)
		for i, p in crew do
			assert(room.request(p, "finish", i))
		end
		run(3)
		assert(s.crewGoal.done == 1, "a duel is not help")
		for _, p in crew do
			room.lobby(p, "ready", latest(p, "duel")[2].ticket)
		end
		room.lobby(a, "mode", "coop")
		room.lobby(a, "modeNow", "coop")
		run(14)
		assert(s.mode == "coop" and goalOf(b).done == 1 and goalOf(b).need >= 2, "together again, where it was")
		while not goalOf(a).met do
			tend(room, { a, b })
		end
		assert(toasts(a, PAID) == 1 and toasts(b, PAID) == 1 and toasts(fan, "rew goal") == 0, "paid the two")
	end)
	crewCheck("a continued solo day, other slots, an outage and a test salon", function()
		cloud, down = {}, false
		local server = newServer()
		local room = newRoom(nil, true, server)
		room.start()
		local function seat(uid)
			local p = room.alone(uid)
			room.profiles[p].served, room.profiles[p].day = 6, 6
			return p
		end
		local function visit(p, host)
			run(5)
			assert(room.lobby(p, "join", room.lobby(host, "code").text) and reply(room, host, p, true))
			run(3)
		end
		local function solo(p) -- (a solo customer waits for the cover to go)
			assert(room.request(p, "seated", seated(p, 1).visit))
			tend(room, { p })
		end
		local a = seat(7)
		assert(room.lobby(a, "slot", 2) and room.lobby(a, "slot", 1))
		run(12)
		solo(a)
		room.quit(a)
		run(5)
		a = room.alone(7)
		local b, s = seat(8), room.Room.of(a)
		run(5)
		assert(s.tally[a].served == 1 and s.shift.n == 6 and not s.crewGoal, "their day goes on, alone")
		visit(b, a)
		assert(s.shared.goal.need == 2 and s.shared.goal.done == 0, "four to come: two")
		tend(room, { a, b })
		down = true -- the store is gone just as they get there
		tend(room, { a, b })
		assert(s.shared.goal.met and toasts(a, PAID) == 0, "nothing said before it is booked")
		down = false
		room.quit(b)
		run(60)
		assert(cloud.a_8.crewDay > 0 and cloud.a_8.bought["1"] == 20, "booked on the way out")
		b = room.alone(8)
		assert(room.profiles[b].claimed == 20 and room.profiles[b].cash >= 20, "and in the till")
		-- another slot the same day
		assert(room.lobby(b, "slot", 2))
		run(3)
		room.profiles[b].served, room.profiles[b].day = 6, 6
		visit(b, a)
		while s.shift.open and goalOf(b) and #goalOf(b).by < 2 do
			tend(room, { a, b })
		end
		run(5)
		assert(cloud.a_8.bought["2"] == nil and toasts(b, PAID) == 0, "one account, one reward")
		-- helped with slot 2, gone before the goal is reached and through an outage: paid there, on whatever server they load it
		table.clear(sleepers) -- (that server is gone, and its store with it)
		cloud = {}
		local other = newRoom(nil, true, newServer())
		other.start()
		room = other
		a, b = seat(7), seat(8)
		assert(room.lobby(a, "slot", 2) and room.lobby(a, "slot", 1)) -- (day 6 from the start)
		assert(room.lobby(b, "slot", 2))
		run(3)
		room.profiles[b].served, room.profiles[b].day = 6, 6
		visit(b, a)
		tend(room, { a, b })
		room.quit(b)
		run(10)
		assert(cloud.a_8.crewDay == 0 and not cloud.a_8.bought["2"], "not reached yet")
		while goalOf(a).done < goalOf(a).need - 1 do
			tend(room, { a })
		end
		down = true
		tend(room, { a })
		assert(goalOf(a).met)
		down = false
		run(60)
		assert(cloud.a_8.crewDay > 0 and cloud.a_8.bought["2"] == 20 and not cloud.a_8.bought["1"], "in their account, once the store is back")
		b = room.alone(8)
		assert(room.profiles[b].claimed == 20 and room.profiles[b].cash >= 20, "in the till of that save")
		-- a test salon's money is not real
		local fake, crew = crewRoom(1, 2)
		crew[2].profile.demo = true
		tend(fake, crew)
		assert(toasts(crew[1], PAID) == 1 and toasts(crew[2], PAID) == 0 and not crew[2].acc, "never booked for a demo profile")
	end)
	-- the Daily VIP (server/Vip): the real Shift, and only in these rooms (elsewhere a day may turn at any moment)
	local VDAY = 20000
	local function vipCheck(label, f)
		check("server/Vip: " .. label, function()
			table.clear(sleepers)
			local before = epoch
			epoch = VDAY * 86400 - math.floor(clock)
			local score = Orders.score
			Orders.score = function(...) -- (a few cells cut are worth nothing)
				local r = score(...)
				r.stars, r.cash, r.tip = 4, 25, 5
				return r
			end
			local ok, err = xpcall(f, debug.traceback)
			epoch, Orders.score = before, score
			assert(ok, err)
		end)
	end
	local function vipRoom(day: number, n: number, off)
		local room, crew = newRoom(), {}
		room.day, room.vip = day, true
		room.start()
		for i = 1, n do
			crew[i] = room.join(i, nil, nil, off)
		end
		run(3)
		return room, crew, room.Room.of(crew[1])
	end
	local function treat(room, crew) -- like work, once they really sit
		local s = room.Room.of(crew[1])
		for _ = 1, 90 do
			local c = s.chairs[1]
			if c and not c.done and not c.waiting and room.Room.now(s) > c.arriveAt then
				break
			end
			run(1)
		end
		return work(room, crew)
	end
	local function paidFor(p, chair: number?) -- the double pay on the last receipt (Compete: they hear of every chair)
		local m = latest(p, "result", chair)
		return m[3].vip, m[3]
	end
	vipCheck("1 to 4 stylists are paid double, once, each into their own till", function()
		for n = 1, 4 do
			local room, crew, s = vipRoom(6, n)
			local c = treat(room, crew)
			assert(c.order.vip == VDAY and c.seed == loaded["shared/Vip"].seed(VDAY) and not c.order.lent and not c.order.regular, "the first of the day is the VIP")
			local before = {}
			for i, p in crew do
				assert(seated(p, 1).seed == c.seed and seated(p, 1).order.vip == VDAY, "the same VIP for everybody")
				before[i] = p.profile.cash
			end
			assert(room.request(crew[n], "finish", 1))
			run(8)
			for i, p in crew do
				local extra, card = paidFor(p)
				assert(extra and extra > 0 and extra == card.cash, "the same again")
				assert((card.vipAway == true) == (i > 1) and toasts(p, "paid you double: +$" .. extra .. " into your own") == (if i > 1 then 1 else 0), "a guest is told where it went")
				assert(p.profile.cash - before[i] >= (if i == 1 then card.cash else 0) + extra and (i == 1 or p.profile.cash - before[i] == extra), "in the till")
				assert(p.acc.vipDay == VDAY and s.tally[p].cash <= card.cash, "booked, and no part of the day's takings")
			end
			assert(not treat(room, crew).order.vip, "one a day")
		end
	end)
	vipCheck("ringing the bell for a partner who left is no work, nor is a snip or looking on", function()
		local function case(cells: number, rewound: boolean?)
			local room, crew, s = vipRoom(6, 2)
			local a, b = crew[1], crew[2]
			a.owned = { timeStone = true }
			run(9)
			local c = s.chairs[1]
			assert(c.order.vip)
			if cells > 0 then
				local list = {}
				for i, length in c.state.hair do
					if length > 0.05 and #list < cells then
						table.insert(list, i)
					end
				end
				room.op(a, 1, { t = "cut", cells = list, len = 0.05 })
			end
			mow(room, b, 1)
			run(12)
			room.quit(b)
			run(2)
			assert(c.work.gone > 0 and not c.work[b], "what the leaver did")
			if rewound then
				assert(room.request(a, "rewind", 1) and c.work.gone > 0, "still theirs after a rewind")
				run(4)
			end
			assert(room.request(a, "finish", 1).cash > 0, "alone at the bell")
			run(8)
			return paidFor(a), a, c
		end
		local extra, a = case(0)
		assert(not extra and not a.acc and a.profile.served == 6, "the ordinary pay only")
		assert(not (case(0, true)) and not (case(1)), "nor for one snip")
		assert(case(200), "a real share is")
		local room, crew = vipRoom(6, 3)
		treat(room, { crew[1] })
		assert(room.request(crew[1], "finish", 1))
		run(8)
		assert(paidFor(crew[1]) and not paidFor(crew[2]) and not paidFor(crew[3]) and not crew[2].acc, "idle friends")
	end)
	vipCheck("Compete: the same VIP before everybody, each paid once, the ranking as without", function()
		local room, crew, s = vipRoom(6, 3)
		assert(room.lobby(crew[1], "mode", "compete"))
		room.lobby(crew[1], "modeNow", "compete")
		run(14)
		assert(s.mode == "compete")
		for i = 1, 3 do
			assert(s.chairs[i].order.vip == VDAY and s.chairs[i].seed == s.chairs[1].seed, "one VIP, three chairs")
		end
		run(14)
		mow(room, crew[1], 1)
		mow(room, crew[2], 2)
		run(30)
		for i = 1, 3 do
			room.request(crew[i], "finish", i)
		end
		run(10)
		for i = 1, 2 do
			local extra, card = paidFor(crew[i], i)
			assert(extra == card.cash and not card.vipAway and crew[i].acc.vipDay == VDAY, "paid once, in their own till")
		end
		assert(not paidFor(crew[3], 3) and not crew[3].acc, "who did nothing gets nothing")
		for _, row in latest(crew[1], "duel")[2].rows do
			assert(row.vip == nil and (row.total or 0) <= 100, "the score knows nothing of it")
		end
		for _, p in crew do
			room.lobby(p, "ready", latest(p, "duel")[2].ticket)
		end
		run(20)
		assert(s.chairs[1] and not s.chairs[1].done and not s.chairs[1].order.vip, "the next round is an ordinary one")
	end)
	vipCheck("none on a first day, in a lesson or instead of a purchase; switched-off services stay off", function()
		local room, crew, s = vipRoom(1, 1)
		run(9)
		assert(s.shift.n == 1 and s.chairs[1] and not s.chairs[1].order.vip, "a new salon's first day")
		room = newRoom()
		room.day, room.vip = 6, true
		room.start()
		local p = room.alone(1, nil, nil, nil, nil, 0)
		run(9)
		s = room.Room.of(p)
		assert(s.chairs[1].order.tutorial and not s.chairs[1].order.vip, "Tilly first")
		room, crew, s = vipRoom(6, 2, { haircut = true, pimples = true })
		run(9)
		for _, job in s.chairs[1].order.services do
			assert(job.kind ~= "pimples", "switched off")
		end
		assert(s.chairs[1].order.vip == VDAY)
	end)
	vipCheck("certain on salon day 3, never before, one that day, with a haircut and after what was bought", function()
		-- brush, pimples and more in line; paid = the account had its VIP today already (another slot)
		for _, paid in { false, true } do
			for _, line in { {}, { "brush" }, { "cooler", "mohawk", "brush", "pimples" } } do
				table.clear(sleepers)
				local room = newRoom()
				room.day, room.vip = 2, true
				room.start()
				local p = room.alone(1, { starter = true, brush = true, pimples = true, cooler = true, mohawk = true }, true)
				p.profile.day, p.profile.fresh = 3, table.clone(line)
				p.acc = loaded["shared/Slots"].clean({ vipDay = if paid then VDAY else 0 })
				assert(room.request(p, "play"))
				local s, vips, quick = room.Room.of(p), {}, 0
				for n = 1, 3 do
					local c = treat(room, { p })
					assert(s.shift.n == 3 and s.shift.spawned == n, "customer " .. n .. " of day 3")
					local cut = false
					for _, job in c.order.services do
						cut = cut or job.kind == "haircut"
					end
					if c.order.vip then
						table.insert(vips, n)
						assert(cut and not c.fresh and not c.order.guide, "a VIP comes for a haircut, not for a lesson")
					elseif not cut then
						quick += 1
					end
					for i in c.state.pimples do
						room.op(p, 1, { t = "pop", i = i, q = 1 })
						run(1)
					end
					run(12)
					assert(room.request(p, "finish", 1), "served")
					run(8)
					room.request(p, "nextCustomer", c.visit)
				end
				assert(#vips == 1, "one VIP on day 3, got " .. #vips)
				assert(#line < 4 or vips[1] == 3 and quick >= 1, "after the pimples")
				assert((p.acc.vipDay == VDAY) and (paidFor(p) ~= nil) == (not paid and vips[1] == 3), "double pay stays once a real day")
			end
		end
		local room, crew, s = vipRoom(2, 1)
		assert(s.shift.n == 2 and s.chairs[1] and not s.chairs[1].order.vip, "not on day 2")
	end)
	vipCheck("late to the visit, or only watching: the same person in the chair", function()
		local room, crew, s = vipRoom(6, 1)
		run(12)
		assert(room.request(crew[1], "seated", seated(crew[1], 1).visit))
		run(5)
		local fan = room.alone(9)
		assert(room.lobby(fan, "watch", s.id))
		local seen = latest(fan, "enter")[2].chairs[1]
		assert(seen.seed == s.chairs[1].seed and seen.order.vip == VDAY and seen.walk > 3, "seated long ago: the hat is off already")
		local late = room.join(2)
		run(2)
		assert(seated(late, 1).order.vip == VDAY)
		treat(room, { crew[1], late })
		assert(room.request(crew[1], "finish", 1))
		run(8)
		assert(paidFor(late) and paidFor(crew[1]) and not fan.acc, "the late one worked too; a spectator is not paid")
	end)
	vipCheck("somebody leaves in the middle, also the host", function()
		local room, crew, s = vipRoom(6, 3)
		local c = treat(room, crew)
		room.quit(crew[3])
		room.quit(crew[1])
		run(12)
		assert(s.host == crew[2] and s.chairs[1] ~= c and s.chairs[1].order.vip == VDAY, "a new owner's day: nobody was served yet, so the VIP comes again")
		treat(room, { crew[2] })
		assert(room.request(crew[2], "finish", 1))
		run(8)
		assert(paidFor(crew[2]) and crew[2].acc.vipDay == VDAY and not crew[1].acc and not crew[3].acc)
	end)
	vipCheck("a continued visit, a rejoin, another slot, an outage and the next day", function()
		cloud, down = {}, false
		local room = newRoom(nil, true, newServer())
		room.vip = true
		room.start()
		local p = room.alone(7)
		room.profiles[p].served, room.profiles[p].day = 6, 6
		assert(room.lobby(p, "slot", 2) and room.lobby(p, "slot", 1))
		run(12)
		assert(room.request(p, "seated", seated(p, 1).visit))
		local c = treat(room, { p })
		assert(c.order.vip == VDAY)
		room.quit(p)
		run(5)
		p = room.alone(7)
		run(5)
		assert(seated(p, 1).continued and seated(p, 1).order.vip == VDAY and seated(p, 1).seed == c.seed and room.Room.of(p).chairs[1].work[p] == 8, "still the VIP, half done")
		assert(room.request(p, "seated", seated(p, 1).visit))
		run(30)
		local before = room.profiles[p].cash
		down = true
		local result = room.request(p, "finish", 1)
		assert(result.cash > 0)
		run(3)
		assert(room.profiles[p].cash < before + 2 * result.cash, "not booked yet")
		down = false
		run(60)
		local extra = paidFor(p)
		assert(extra and cloud.a_7.vipDay == VDAY, "booked when the store is back")
		room.quit(p)
		run(5)
		p = room.alone(7)
		run(5)
		assert(room.profiles[p].cash >= before + result.cash + extra and room.profiles[p].cash < before + result.cash + 2 * extra, "once")
		assert(room.lobby(p, "slot", 2))
		room.profiles[p].served, room.profiles[p].day = 6, 6
		assert(room.lobby(p, "slot", 1) and room.lobby(p, "slot", 2))
		run(12)
		assert(not seated(p, 1).order.vip, "another slot, the same account")
		room.quit(p)
		run(5)
		epoch += 86400
		p = room.alone(7)
		run(5)
		assert(seated(p, 1).continued and not seated(p, 1).order.vip, "first the one they had in the chair")
		assert(room.request(p, "seated", seated(p, 1).visit))
		treat(room, { p })
		assert(room.request(p, "finish", 1) and room.request(p, "nextCustomer", seated(p, 1).visit))
		run(12)
		assert(seated(p, 1).order.vip == VDAY + 1, "and tomorrow somebody else")
	end)
	do -- the day's event (Shared.SalonEvents, server/Shift.setEvent)
		local Events, Rules = loaded["shared/SalonEvents"], loaded["shared/Vip"]
		-- n stylists on their salon day `day`, with today's event `id`. opts: {unlocked, off, real = the real Reactions, vip, prepare(profile)}
		local function eventRoom(id: string, day: number, n: number, opts)
			opts = opts or {}
			table.clear(sleepers)
			local room, crew = newRoom(nil, opts.real), {}
			room.day, room.vip, room.trips.event, room.trips.prepare, room.trips.record = day, opts.vip, id, opts.prepare, opts.record
			room.start()
			for i = 1, n do
				crew[i] = room.join(i, opts.unlocked and table.clone(opts.unlocked), nil, opts.off)
			end
			run(3)
			return room, crew, room.Room.of(crew[1])
		end
		local function serveNext(room, crew) -- the next customer, done and paid: who it was, and the card
			local c = treat(room, crew)
			assert(room.request(crew[1], "finish", 1))
			run(8)
			return c, latest(crew[1], "result", 1)[3]
		end
		local ALL = { starter = true, clay = true, mask = true, teeth = true }
		local function grudges(prof)
			prof.tasted = true
			prof.meta = prof.meta or {}
			prof.meta.grudges = { { name = "Sour Sue" }, { name = "Mad Max" } }
		end
		vipCheck("event: only from day 4, only when there is something in it, the same for everybody", function()
			for _, e in Events.LIST do
				local _, _, s = eventRoom(e.id, 3, 2, { unlocked = ALL, vip = true, real = true, prepare = grudges })
				assert(s.shift.open and s.shared.event == nil, e.id .. " on day 3")
				local room, crew
				room, crew, s = eventRoom(e.id, 4, 2, { unlocked = ALL, vip = true, real = true, prepare = grudges })
				assert(s.shared.event == e.id, e.id .. " on day 4")
				for _, p in crew do
					assert(room.request(p, "sync").shared.event == e.id, "everybody is told")
				end
			end
			for id, opts in { disguise = {}, disco = {}, revenge = { real = true }, onebrain = {}, guacamole = { unlocked = { starter = true, pores = true, clay = true }, off = { pores = true } },
				achoo = { real = true, prepare = function(prof) prof.served = 0 end } } do
				local _, _, s = eventRoom(id, 5, 1, opts)
				assert(s.shift.open and s.shared.event == nil, id .. ": nothing in it for them")
			end
		end)
		vipCheck("event: everybody with a grudge comes back, once each", function()
			local room, crew, s = eventRoom("revenge", 8, 1, { real = true, prepare = grudges })
			local seen, n = {}, 0
			for _ = 1, s.shift.size do
				local c = serveNext(room, crew)
				if c.order.grudge then
					assert(not seen[c.order.name] and not c.order.guide, "once")
					seen[c.order.name] = true
					n += 1
				else
					assert(n == 2 or c.order.services[1].kind ~= "haircut" or c.order.guide, "they come first")
				end
			end
			assert(seen["Sour Sue"] and seen["Mad Max"] and n == 2)
		end)
		vipCheck("event: the great achoo needs half the tickling", function()
			local function sneezes(id: string): boolean
				local room, crew, s = eventRoom(id, 5, 1, { real = true, prepare = function(prof) prof.tasted = true end })
				for _ = 1, 90 do
					local c = s.chairs[1]
					if c and not c.done and c.react and not c.order.guide then
						if c.react.tickle == 0 and c.primed then
							return true
						end
						c.react.tickle, c.primed = 0.6 * loaded["shared/ReactionRules"].SNEEZE.tickle, true
					end
					run(1)
				end
				return false
			end
			assert(sneezes("achoo") and not sneezes("elbows"))
		end)
		-- Nose Plugs: the receipt puts them in (server/Purchases, below), the client's word never does.
		local function plugRoom(event, n, saved)
			local PLUGS, records = Config.PLUGS, {}
			local room, crew, s = eventRoom(event, 5, n, { real = true, record = function(p) return records[p] end, prepare = function(prof) prof.tasted = true end })
			room.plugsStart()
			for _, p in crew do
				p.adsSeen = {}
			end
			run(2)
			return room, crew, s, records, PLUGS
		end
		local function sneezed(room, s): boolean -- a minute and a half of tickled noses
			local primed = {}
			for _ = 1, 90 do
				local c = s.chairs[1]
				if c and not c.done and not c.waiting and c.react and c.react.tickle and not c.order.guide then
					if primed[c] and c.react.tickle == 0 then
						return true
					end
					c.react.tickle, primed[c] = 1e6, true
				end
				run(1)
			end
			return false
		end
		vipCheck("server/NosePlugs: nobody sneezes in that salon while they hold, on The Great Achoo too, and then they do again", function()
			local room, crew, s, records, PLUGS = plugRoom("achoo", 2)
			assert(s.shared.event == "achoo" and not s.shared.plugs, "an ordinary achoo day")
			records[crew[2]] = loaded["shared/Slots"].clean({ plugs = epoch + math.floor(clock) + 100 })
			run(2)
			assert(s.shared.plugs == records[crew[2]].plugs and count(crew[1], "toast", "no sneezing for 2 min") == 1, "one of them has plugs: they work for all, and all are told")
			assert(room.request(crew[1], "sync").shared.plugs == s.shared.plugs, "who comes later hears it too")
			assert(not room.reactions.fits(s, loaded["shared/SalonEvents"].byId("achoo")), "the next day is no achoo day")
			assert(not sneezed(room, s), "not one")
			run(15)
			assert(s.shared.plugs == nil and count(crew[1], "toast", "Sneezes are back") == 1, "worn off")
			assert(sneezed(room, s), "and sneezes are back")
			assert(#crew[1].adsSeen == 0 and PLUGS.plugs == 1800, "half an hour")
		end)
		vipCheck("server/NosePlugs: a sneeze that was already coming fizzles out", function()
			local _, crew, s, records = plugRoom("elbows", 1)
			for _ = 1, 60 do
				local c = s.chairs[1]
				if c and c.react and c.react.active and c.react.active.k == "sneeze" then break end
				if c and c.react then c.react.tickle = 1e6 end
				run(0.3)
			end
			assert(s.chairs[1].react.active.k == "sneeze", "test setup")
			records[crew[1]] = loaded["shared/Slots"].clean({ plugs = epoch + math.floor(clock) + 100 })
			local before = 0
			for _, m in crew[1].got do before += if m[1] == "react" and m[3].k == "achoo" then 1 else 0 end
			run(5)
			for _, m in crew[1].got do before -= if m[1] == "react" and m[3].k == "achoo" then 1 else 0 end
			assert(before == 0)
		end)
		vipCheck("server/NosePlugs: no product, no ad; not allowed ads, no ad; a finished ad alone puts nothing in; a test slot needs none", function()
			local room, crew, s, _, PLUGS = plugRoom("elbows", 1)
			local p, was = crew[1], PLUGS.product
			assert(PLUGS.ads == false, "ads are switched off")
			local ok, why = xpcall(function()
				PLUGS.product = 0
				local r = room.plugs(p)
				run(3)
				assert(r.ran == false and #p.adsSeen == 0 and not s.shared.plugs, "live, before the product is made")
				PLUGS.product, p.ads = 515151, true
				r = room.plugs(p)
				run(3)
				assert(r.ran == false and #p.adsSeen == 0, "switched off, no ad for anybody")
				PLUGS.ads, p.policy, p.ads = true, false, nil
				r = room.plugs(p)
				run(3)
				assert(r.ran == false and #p.adsSeen == 0, "Roblox says no ads for them")
				p.ads, p.adEnds = true, "closed"
				r = room.plugs(p)
				local twice = room.plugs(p)
				run(3)
				assert(twice.ran == false and r.ran == false and #p.adsSeen == 1 and p.adsSeen[1] == 515151, "one ad at a time; shut before its end")
				p.adEnds = "seen"
				r = room.plugs(p)
				run(3)
				assert(r.ran == true and #p.adsSeen == 2 and not s.shared.plugs, "the receipt pays, not the ad's answer")
				p.profile.demo, p.profile.testSlot = true, 1
				r = room.plugs(p)
				run(1)
				assert(r.ran == true and #p.adsSeen == 2 and s.shared.plugs == epoch + math.floor(clock) - 1 + 1800 or s.shared.plugs, "a test slot: at once")
				r = room.plugs(p)
				assert(r.ran == false, "none on top of those that hold")
			end, debug.traceback)
			PLUGS.product, PLUGS.ads = was, false
			assert(ok, why)
		end)
		vipCheck("event: the billionaire looks like anybody, pays double, and says who it was", function()
			local room, crew, s = eventRoom("disguise", 6, 2, { vip = true })
			local c, card = serveNext(room, crew)
			local who = Rules.traits(Rules.seed(VDAY, true))
			assert(c.order.vip == VDAY and c.seed == Rules.seed(VDAY, true) and not who.vip and who.glasses, "no hat")
			assert(c.order.disguise and c.order.name ~= c.order.disguise and not Rules.entrance(c), "no fanfare")
			assert(card.line == "Surprise! It was me, " .. c.order.disguise .. "!" and card.vip == card.cash and crew[1].acc.vipDay == VDAY and s.shift.open)
		end)
		vipCheck("event: the mask day has them all ask for one, or lends a clay mask once", function()
			for want, unlocked in { mask = ALL, pores = { starter = true, pores = true, clay = true } } do
				local room, crew, s = eventRoom("guacamole", 8, 1, { unlocked = unlocked, prepare = function(prof) prof.tasted = true end })
				for _ = 1, s.shift.size do
					local order, has = serveNext(room, crew).order, false
					for _, job in order.services do
						has = has or job.kind == want
					end
					assert(has or order.services[1].kind ~= "haircut", want)
				end
			end
			local room, crew, s = eventRoom("guacamole", 4, 1, { prepare = function(prof) prof.tasted = true end })
			local lent = 0
			for _ = 1, s.shift.size do
				local order = serveNext(room, crew).order
				if order.lent then
					assert(order.lent == "maskbrush" and order.services[1].kind == "haircut" and not order.guide)
					lent += 1
				end
			end
			assert(lent == 1, "once")
		end)
		vipCheck("event: tooth gems double the tip, and co-op tips are a fifth higher", function()
			local score = Orders.score
			Orders.score = function(...) -- (and a few cells cut get no tip; vipCheck puts the real one back)
				local r = score(...)
				r.tipShare = 1
				return r
			end
			for _, gem in { true, false } do
				local room, crew, s = eventRoom("disco", 5, 1, { unlocked = ALL })
				local c = treat(room, crew)
				local before = crew[1].profile.cash
				c.state.gems = if gem then { [1] = 1 } else {}
				run(200) -- (a long order done in less is too rushed for any pay)
				assert(room.request(crew[1], "finish", 1))
				run(8)
				local card = latest(crew[1], "result", 1)[3]
				assert(card.tip > 0 and (card.eventTip or 0) == (if gem then card.tip / 2 else 0), "double")
				assert(crew[1].profile.cash - before == card.cash and s.shared.event == "disco", "and paid")
			end
			local room, crew, s = eventRoom("onebrain", 5, 1)
			assert(s.shared.event == nil, "alone")
			local b = room.join(2)
			run(1)
			assert(s.shared.event == "onebrain" and room.request(b, "sync").shared.event == "onebrain", "and then not")
			local _, card = serveNext(room, { crew[1], b })
			assert(card.event == "onebrain" and card.eventTip >= 1 and card.eventTip < card.tip, "a fifth")
		end)
		vipCheck("event: a day carried on keeps the one it opened with", function()
			cloud, down = {}, false
			local room = newRoom(nil, nil, newServer())
			room.trips.event = "elbows"
			room.start()
			local p = room.alone(7)
			room.profiles[p].served, room.profiles[p].day = 6, 6
			assert(room.lobby(p, "slot", 2) and room.lobby(p, "slot", 1))
			run(12)
			assert(room.Room.of(p).shared.event == "elbows" and room.request(p, "seated", seated(p, 1).visit))
			treat(room, { p })
			room.quit(p)
			run(5)
			room.trips.event = "wigpocalypse"
			p = room.alone(7)
			run(5)
			assert(seated(p, 1).continued and room.Room.of(p).shared.event == "elbows")
		end)
	end
	vipCheck("the owner's test salon can ask for one, and none of it is real", function()
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7)
		local function dev(kind)
			run(0.6)
			return room.request(p, "dev", kind, room.Room.of(p).stream[p])
		end
		assert(not dev("vip"), "not in a real salon")
		assert(dev("start") and dev("vip"))
		local s, test = room.Room.of(p), room.profiles[p]
		assert(s.chairs[1].order.vip == VDAY and dev("vip") and s.chairs[1].order.vip == VDAY + 1, "the next look")
		run(12)
		mow(room, p, 1)
		run(30)
		local before = test.cash
		local result = room.request(p, "finish", 1)
		run(8)
		assert(paidFor(p) == result.cash and test.cash >= before + 2 * result.cash, "shown as it would be")
		run(30)
		assert(cloud.a_7.vipDay == 0 and not cloud.a_7.bought["1"], "and never booked")
	end)
	check("server/OwnerTools: one key for each new thing, by the features' own rules, and none of it leaves the test salon", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7)
		local function dev(kind)
			run(0.6)
			return room.request(p, "dev", kind, room.Room.of(p).stream[p])
		end
		p.profile.cash, p.profile.day = 317, 6
		assert(room.request(p, "off", {}))
		run(10)
		assert(dev("start") and not room.daily(p, "get"), "no card until it is asked for")
		run(3)
		local test, s = room.profiles[p], room.Room.of(p)
		local function sat()
			local c = s.chairs[1]
			room.request(p, "seated", c.visit)
			run(2)
			return c
		end
		for id, guide in { ["kit:pores"] = "pores", ["kit:strips"] = "strips", ["kit:handtrim"] = "handtrim", ["kit:clippers"] = "clippers"} do
			assert(dev(id), id)
			assert(s.chairs[1].order.guide == guide and test.unlocked[string.sub(id, 5)], id .. ": " .. tostring(s.chairs[1].order.guide))
		end
		assert(dev("kit:spray") and s.chairs[1].order.guide == "spray" and s.chairs[1].order.services[1].kind == "haircut", "the spray lesson, on a haircut")
		assert(dev("maskDry"))
		local c = sat()
		assert(c.state.mask == 1 and room.Room.now(s) - c.maskAt > State.MASK_SET, "ready to peel")
		assert(dev("maskWet"))
		assert(s.chairs[1].state.mask == 0)
		c = sat()
		assert(c.state.mask == 1 and room.Room.now(s) - c.maskAt < State.MASK_SET, "still drying")
		assert(dev("cream") and s.chairs[1].order.services[1].kind == "moisturize" and not s.chairs[1].order.services[2])
		-- the VIP pays double, into the test till only
		assert(dev("vipPay"))
		local cash = test.cash
		sat()
		local result = latest(p, "result")[3]
		assert(result.stars == 5 and result.vip == result.cash and test.cash >= cash + 2 * result.cash, `2x: {result.stars} stars, {result.cash} + {result.vip}, till {cash} to {test.cash}`)
		run(30)
		assert(dev("crewNear") and s.shared.goal.done == 2 and not s.shared.goal.met)
		assert(dev("crewDone") and s.shared.goal.met and toasts(p, "Crew goal done!") == 1)
		-- the punch card and the doorstep
		assert(dev("dailyReset"))
		local v = room.daily(p, "get")
		assert(v.punched == 0 and not v.done and v.streak == 0)
		assert(dev("dailyNext") and room.daily(p, "get").punched == 1 and room.daily(p, "get").streak == 1)
		assert(dev("dailyFull") and dev("dailyNext"))
		v = room.daily(p, "get")
		assert(v.punched == 7 and v.streak == 7 and next(test.meta.owned), "the seventh hole's piece")
		run(8)
		assert(dev("present") and room.daily(p, "get").from)
		local _, gift = room.daily(p, "open")
		assert(gift and select(2, room.daily(p, "open")) == nil, "once")
		-- staff
		assert(dev("staffOut") and p:GetAttribute("Staff") == false and room.staffRequest(p, "open") == "error")
		assert(dev("staffIn") and p:GetAttribute("StaffGift") == "wrapped")
		cash = test.cash
		assert(room.staffRequest(p, "open") == "opened" and room.staffRequest(p, "open") == "error" and test.cash == cash + 150, "one present")
		-- card, gloves
		assert(dev("card") and room.card(p, "get", 7).style and dev("gloves") and p.simulated.matchingGloves)
		assert(string.find(p:GetAttribute("MetaEquip"), "^pair_"))
		assert(dev("pin") and room.card(p, "get", 7).pin)
		-- closing time
		assert(dev("closing") and not s.shift.open and latest(p, "summary")[2].pin, "with the pinned stamp")
		assert(dev("truckFirst") and not test.truckSeen and not s.shift.open and dev("truckAgain") and test.truckSeen and not s.shift.open)
		assert(dev("choices") and #Config.offers(test) == 2 and test.day > Config.saleDay(test) and test.cash >= 5000)
		for _, game in { "fly", "wig" } do
			assert(dev(game))
			run(2)
			assert(room.after(p, "start").game == game, game)
		end
		-- the salon
		local day = test.day
		assert(dev("month").day == day + 30 and s.shift.open)
		assert(dev("top") and room.look(p).tier == 4 and room.look(p).chair == "throne")
		assert(dev("pet") and s.shared.pet == "biscuit" and dev("pet") and s.shared.pet == "miso")
		assert(dev("drip") and room.look(p).tier == 1 and not next(test.repairs))
		run(30)
		local left
		spawn(function() left = room.request(p, "dev", "exit", s.stream[p]) end)
		run(3)
		local real, acc = room.profiles[p], cloud.a_7
		assert(left and not real.demo and real.cash == 317 and real.day == 6 and not real.pet and not real.card and not p:GetAttribute("Staff"))
		assert(not next(acc.bought) and acc.vipDay == 0 and acc.crewDay == 0 and acc.paidDay == 0 and acc.daily.n == 0 and acc.daily.gift == 0 and not acc.staffGift)
		assert(#room.awards == 0 and not cloud["a_-1"], "no badge, nobody else's account")
		cloud = {}
	end)
	check("server/Lobby: a code from a private server goes there, or says politely why not", function()
		table.clear(sleepers)
		table.clear(codes)
		local A, B = newRoom("vipA"), newRoom("B")
		A.start()
		B.start()
		local host, far = A.alone(1), B.alone(2)
		run(5)
		local code = A.lobby(host, "code").text
		local ok, _, how = B.lobby(far, "join", code)
		local options = B.trips[1].options
		assert(ok and how == "trip" and options.VipServerId == "vipA" and options.ServerInstanceId == nil and options.data.code == code, "one address, the private one")
		B.TeleportService.TeleportInitFailed.fire(far, "private", "")
		assert(string.find(latest(far, "lobby", "answer")[4], "private server you can't enter"), "not on the list")
		local lost = B.alone(3, nil, nil, { TeleportData = { code = code } }) -- Roblox put them on a public server instead
		run(5)
		assert(#B.trips == 1 and toasts(lost, "private server you can't enter") == 1, "told the real reason, and not sent round again")
		local friend = A.alone(4, nil, nil, { TeleportData = { code = code } })
		run(3)
		assert(latest(host, "lobby", "ask") and latest(friend, "lobby", "knock"), "let in: at the door")
		local again = newRoom("vipA2") -- the same private server, started anew
		again.start()
		local back = again.alone(5)
		local yes, text = again.lobby(back, "join", code)
		assert(not yes and #again.trips == 0 and string.find(text, "Nobody has that code"), "an old code leads nowhere, not round in a circle")
	end)
	check("server/Shift: a host who will not wait sends the worked-on customer off too", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local a, b = room.join(1), room.join(2)
		run(12)
		room.op(a, 1, CUT)
		local ok, waits, hurry = room.lobby(a, "mode", "compete")
		assert(ok and waits and hurry, "it waits, and may be hurried")
		assert(room.lobby(a, "modeNow", "compete"))
		run(20)
		assert(room.Room.of(a).mode == "compete" and seated(a, 1) and seated(b, 2), "a station each, at once")
	end)
	check("server/Shift: compete seats the same customer for each, counts only their own work, and names a winner", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local a, b = room.join(1), room.join(2)
		assert(room.lobby(a, "mode", "compete"))
		run(12)
		local s = room.Room.of(a)
		local one, two = seated(a, 1), seated(a, 2)
		assert(s.mode == "compete" and one and two and not seated(a, 3), "a station each")
		assert(one.seed == two.seed and one.order.name == two.order.name and #one.order.services == #two.order.services and one.order ~= two.order, "the same person with the same order")
		assert(hair(one) == hair(two) and one.state.pores == two.state.pores and #one.state.pimples == #two.state.pimples, "looking the same")
		assert(s.shift.spawned == 1, "and one customer of the day")
		run(8)
		room.op(b, 1, CUT)
		assert(hair(room.request(a, "sync").chairs[1]) == hair(one), "hands off")
		assert(not room.request(b, "finish", 1) and not room.request(b, "stuck", 1), "that is not yours")
		local cells = {} -- a buzzes an ear-to-ear strip, b does the least
		for i = 1, 100 do
			cells[i] = i
		end
		room.op(a, 1, { t = "cut", cells = cells, len = 0.05 })
		assert(from(b, "Op") >= 1, "you see each other work")
		local mine = serve(room, b, 2)
		assert(mine and not latest(b, "duel") and count(b, "toast", "scores come") == 1, "b waits for a")
		run(10)
		assert(not seated(b, 2), "nobody new until both are done")
		local theirs = room.request(a, "finish", 1)
		assert(theirs, "a is done")
		local duel = latest(b, "duel")[2]
		assert(#duel.rows == 2 and latest(a, "duel")[2].winner == duel.winner, "both see the same card")
		local best = if theirs.total > mine.total + 1 then 1 elseif mine.total > theirs.total + 1 then 2 else duel.winner
		assert(duel.winner == best and duel.rows[1].id == best and duel.rows[1].total >= duel.rows[2].total, "the better cut wins")
		assert(a.profile.served == 6 and b.profile.served == 6, "each served their own")
		run(9)
		assert(room.lobby(a, "ready", duel.ticket) and not seated(a, 1), "a has read it")
		run(3)
		assert(not seated(a, 1), "b has not")
		room.lobby(b, "ready", duel.ticket)
		run(3)
		assert(seated(a, 1) and seated(b, 2) and seated(a, 1).seed == seated(b, 2).seed and s.shift.spawned == 2, "the next round")
		-- somebody leaves in the middle of one: the other has won it, and the day goes on
		run(12)
		assert(serve(room, a, 1), "a is done")
		room.quit(b)
		run(1)
		duel = latest(a, "duel")[2]
		assert(duel.winner == 1 and duel.rows[2].out == "left", "who leaves loses")
		run(50)
		assert(seated(a, 1) and not seated(a, 2), "alone again, one customer")
	end)
	check("server/Reactions: squirms stay in their salon, and in compete they come to everybody at once", function()
		table.clear(sleepers)
		local room = newRoom(nil, true)
		room.start()
		local a, b, other = room.join(1), room.join(2), nil
		room.lobby(a, "mode", "compete")
		other = room.alone(3)
		run(90)
		local at, clean = { {}, {} }, 0
		for i, m in a.got do
			if m[1] == "react" and m[3].k == "squirm" then
				table.insert(at[m[2]], i)
			end
		end
		assert(#at[1] >= 2 and #at[1] == #at[2], "both customers squirm: " .. #at[1] .. " and " .. #at[2])
		for i, first in at[1] do
			assert(math.abs(first - at[2][i]) <= 4, "at the same moment")
		end
		for _, m in other.got do
			clean += if m[1] == "react" and m[2] ~= 1 then 1 else 0
		end
		assert(clean == 0 and latest(other, "react", 1), "next door has its own")
		local c, squirm = nil, nil
		for _ = 1, 600 do
			c = room.Room.of(other).chairs[1]
			squirm = c and c.react and c.react.active
			if squirm and squirm.k == "squirm" and room.Room.now(c.salon) < squirm.startAt then
				break
			end
			run(0.1)
		end
		local function hold()
			room.op(other, 1, { t = "react", k = "held", id = squirm.id })
			return c.helpers[other]
		end
		run(squirm.startAt - room.Room.now(c.salon) + 0.2)
		assert(c.react.active == squirm and not hold(), "nobody has held on that long yet")
		run(1)
		assert(c.react.active == squirm and hold() == "held", "now they have")
		room.lobby(other, "watch", room.Room.of(a).id)
		local got = #other.got
		run(120)
		assert(latest(b, "react") and from(other, "Shop", got + 1) > 0, "and goes on for whoever watches")
	end)
	check("server/Shift: compete, nobody waits for ever: not on a customer left sitting, not on somebody still reading", function()
		table.clear(sleepers)
		local room = newRoom()
		room.day = 3 -- (three customers)
		room.start()
		local a, b = room.join(1), room.join(2)
		room.lobby(a, "mode", "compete")
		run(20)
		local function round(started) -- a works, b leaves theirs sitting; returns the scores and when they came
			assert(seated(a, 1) and seated(b, 2), "a station each")
			local empty = 1.5 * seated(b, 2).order.patience
			local t0, old = clock, latest(a, "duel")
			if started then
				mow(room, b, 2)
			end
			assert(serve(room, a, 1))
			while latest(a, "duel") == old do
				assert(clock - t0 < 600, "a waits for ever")
				run(5)
			end
			assert(clock - t0 > empty and clock - t0 < empty + 40, "b has the whole timer, and a last call")
			return latest(a, "duel")[2]
		end
		local duel = round(false)
		assert(duel.winner == 1 and duel.rows[2].id == 2 and duel.rows[2].out == "never started" and b.profile.served == 5, "nothing done, nothing won")
		assert(count(b, "toast", "The bell rings in") == 1, "b was told")
		run(48)
		duel = round(true)
		local row = duel.rows[if duel.rows[1].id == 2 then 1 else 2]
		assert(row.out == nil and row.total > 0 and b.profile.served == 6, "started: the cut counts as it is")
		run(48)
		assert(seated(a, 1) and seated(b, 2), "on to the next after a while")
		assert(room.lobby(a, "mode", "coop"))
		run(6)
		assert(room.Room.of(a).mode == "coop" and room.Room.of(a).shift.spawned == 2 + 1, "nobody had started: they make room, and the day still has them to come")
	end)
	check("server/Shift: whoever watches sees everything, touches nothing, and their own salon waits", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local star, fan, title = room.alone(1), room.alone(2), room.alone(3, nil, true)
		run(12)
		local list = room.lobby(fan, "salons")
		assert(#list == 1 and list[1].host == "P1" and list[1].people == 1 and list[1].tier == 1, "those at work, not your own and not those on the title")
		assert(not room.lobby(title, "watch", list[1].id) and not room.lobby(fan, "watch", 999) and not room.lobby(fan, "watch", "x"), "no such show")
		assert(not room.lobby(fan, "watch", room.Room.of(title).id), "nobody watches a salon still on its title")
		room.op(star, 1, CUT)
		run(2)
		local own = room.request(fan, "sync").chairs[1]
		assert(room.lobby(fan, "watch", list[1].id))
		local seen = latest(fan, "enter")[2]
		assert(seen.watch and seen.id == list[1].id and seen.chairs[1].seed == seated(star, 1).seed and hair(seen.chairs[1]) ~= hair(seated(star, 1)) and seen.seq >= 1, "all of it, as it is now")
		assert(not seen.shift and not seen.summary, "but not the books")
		assert(#(seen.shared.inShop or {}) == 0)
		room.marker(star, "inShop", true)
		assert(table.concat(latest(fan, "room", "inShop")[3], ",") == tostring(star.UserId), "their shop is open")
		assert(room.lobby(fan, "watch") and room.lobby(fan, "watch", list[1].id) and latest(fan, "enter")[2].shared.inShop[1] == star.UserId, "also for whoever comes later")
		room.marker(star, "inShop", "junk")
		assert(#latest(fan, "room", "inShop")[3] == 0, "only true opens it")
		for i = 1, 41 do
			room.marker(star, "inShop", i % 2 == 1)
		end
		run(5)
		room.marker(star, "inShop", false)
		assert(from(fan, "Shop", 1) < 60 and #latest(fan, "room", "inShop")[3] == 0, "a flood is cut short")
		local Spectate, seat = loaded["shared/Spectate"], loaded["shared/Config"].CHAIRS[1].Position
		local cam = Spectate.encode(1, seat + V3.new(0, 4, -3), V3.new(0, 0, 1))
		assert(table.concat(latest(star, "room", "spectators")[3], ",") == tostring(fan.UserId), "the stylist's eye counts one")
		got = #star.got + 1
		local fanGot = #fan.got + 1
		room.spectate(fan, cam)
		room.spectate(fan, Spectate.encode(1, seat + V3.new(99, 0, 0), V3.new(0, 0, 1)))
		room.spectate(fan, "junk")
		assert(from(star, "Look", got) == 1 and from(fan, "Look", fanGot) == 0, "a spectator's head goes to the stylists, checked")
		for _ = 1, 40 do
			room.spectate(fan, cam)
		end
		assert(from(star, "Look", got) < 25, "and not faster than the rate")
		got = #star.got + 1
		room.spectate(star, cam)
		assert(from(fan, "Look", fanGot) == 0, "a stylist is nobody's spectator")
		local got = #fan.got + 1
		room.op(star, 1, { t = "cut", cells = { 9, 10 }, len = 0.05 })
		room.hands(star)
		assert(from(fan, "Op", got) == 1 and from(fan, "Hands", got) == 1, "live")
		got = #star.got + 1
		room.op(fan, 1, CUT)
		room.hands(fan)
		assert(from(star, "Op", got) == 0 and from(star, "Hands", got) == 0 and not room.request(fan, "finish", 1) and not room.request(fan, "buy", "wood"), "look, do not touch")
		assert(#room.lobby(star, "salons") == 0, "the watcher's own salon has the lights off")
		run(300)
		got = #fan.got + 1
		assert(room.lobby(fan, "watch"))
		local back = latest(fan, "enter")[2]
		assert(not back.watch and back.chairs[1].seed == own.seed and math.abs(back.chairs[1].patience - own.patience) < 0.02, "nobody lost patience meanwhile")
		assert(#latest(star, "room", "spectators")[3] == 0, "home again: the eye goes")
		assert(#(back.shared.spectators or {}) == 0, "and nobody watches the one who came back")
		room.op(star, 1, { t = "cut", cells = { 11, 12 }, len = 0.05 })
		room.hands(star)
		assert(from(fan, "Op", got) == 0 and from(fan, "Hands", got) == 0, "and nothing more is sent")
		room.lobby(fan, "watch", room.Room.of(star).id)
		room.quit(star)
		assert(not latest(fan, "enter")[2].watch, "the show is over: home")
		run(5)
		assert(seated(fan, 1).seed == own.seed, "to the customer they left")
	end)
	check("server/Shift: another slot is another salon; guests keep the old one", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host, mate = room.join(1), room.join(2)
		host.profile.cash = 300
		run(12)
		local s = room.Room.of(host)
		local slots = room.lobby(host, "slots")
		assert(slots.at == 1 and #slots.list == 4 and slots.list[1].cash == 300 and slots.list[2] == false, "four of them")
		for _, bad in { 0, 5, 8, 13, 1.5, "2", {} } do
			assert(not room.lobby(host, "slot", bad), "no such slot")
		end
		assert(room.lobby(host, "slot", 2) and host.slot == 2, "over to the other one")
		local new = latest(host, "enter")[2]
		assert(new.slot == 2 and new.profile.cash == 0 and new.id ~= s.id and room.Room.of(host).playing[host], "a new till, still at work")
		assert(s.host == mate and s.present[mate] and not s.gone, "the guest runs the old one")
		run(12)
		assert(seated(host, 1) and seated(mate, 1), "both are busy")
		assert(room.lobby(host, "slot", 1) and host.profile.cash == 300, "and back")
		for _, bad in { 0, 5, 1.5, "2", {} } do
			assert(not room.lobby(host, "delete", bad), "not one that is not theirs")
		end
		assert(room.lobby(host, "delete", 2) and host.deleted == 2, "any other one goes to the store")
		run(10)
		assert(room.lobby(host, "slot", 9) and latest(host, "enter")[2].slot == 9, "a co-op slot is a salon like the others")
		assert(room.lobby(host, "delete", 10) and host.deleted == 10)
		run(30)
		assert(room.lobby(host, "delete", 9) and host.deleted == 9 and latest(host, "enter")[2].slot == 9 and room.Room.of(host).playing[host], "the open one is wiped and opened again")
	end)
	check("server/Shift: a new save says so (the opening film), a save somebody played and a rejoin do not", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7)
		local function told()
			local n = 0
			for _, m in p.got do n += if m[1] == "newSalon" then 1 else 0 end
			p.got = {}
			return n
		end
		run(5)
		assert(told() == 0, "a join: the title is up already")
		room.profiles[p].served = 3
		assert(room.lobby(p, "slot", 2) and told() == 1, "START on an empty slot")
		run(20)
		assert(room.lobby(p, "slot", 1) and room.profiles[p].served == 3 and told() == 0, "OPEN on a played one")
		run(20)
		assert(room.lobby(p, "delete", 1) and room.profiles[p].served == 0 and told() == 1, "DELETE on the open one, and /reset")
		run(20)
		room.profiles[p].served = 1
		room.quit(p)
		run(5)
		p = room.alone(7)
		run(5)
		assert(room.profiles[p].served == 1 and told() == 0, "a rejoin")
		room.group.owner = 7
		assert(room.request(p, "dev", "film", room.Room.of(p).stream[p]))
		assert(room.profiles[p].testSlot == 1 and room.profiles[p].served == 0 and cloud.u_7.served == 1, "the owner's film runs in a blank test slot")
	end)
	check("server/Shift: deleting the salon you are in starts it over, keeps what the account owns and is never undone", function()
		table.clear(sleepers)
		cloud, down = {}, false
		local net = {}
		local store = newServer(net)
		local room = newRoom(nil, nil, store)
		room.start()
		local host, mate = room.alone(7), room.alone(8)
		run(5)
		local function buy(p, id, cash) -- a receipt: booked, then into the till
			local booked
			spawn(function() booked = store.purchase(p, id, cash, store.slotOf(p), "starter") end)
			run(2)
			assert(booked)
			store.claim(p, room.profiles[p])
		end
		buy(host, "r7", 500)
		local old = room.profiles[host]
		old.day, old.cash, old.unlocked.wash = 9, 77, true
		spawn(store.save, host, old)
		run(2)
		assert(cloud.u_7.day == 9 and cloud.u_7.cash == 77)
		spawn(store.purchase, host, "late", 250, 1) -- bought, not in the till yet
		run(2)

		-- the host, with a guest in
		room.lobby(mate, "join", room.lobby(host, "code").text)
		assert(reply(room, host, mate, true))
		run(2)
		local shared = room.Room.of(host)
		assert(shared == room.Room.of(mate) and #shared.crew == 2)
		assert(room.lobby(host, "delete", 1))
		local new = room.profiles[host]
		assert(new ~= old and new.day == 1 and not new.unlocked.wash and new.cash == 750, "a new salon with all the bought cash: " .. new.cash)
		assert(room.Room.of(host) ~= shared and shared.host == mate and room.Room.of(mate) == shared, "the guest keeps the room")
		assert(cloud.a_7.receipts and table.find(cloud.a_7.receipts, "r7") and table.find(cloud.a_7.receipts, "late") and cloud.a_7.passes.starter, "receipts and passes stay")

		-- whatever still holds the old profile
		local wrote
		old.cash = 9999
		spawn(function() wrote = store.save(host, old) end)
		spawn(store.save, host, old, true)
		run(5)
		assert(wrote == false and cloud.u_7.cash ~= 9999 and cloud.u_7.day ~= 9, "the old salon never comes back")
		new.cash = 760
		spawn(store.save, host, new)
		run(3)
		assert(cloud.u_7.cash == 760, "and the new one still saves")

		-- a guest deletes their own salon, not the one they work in
		room.lobby(host, "join", room.lobby(mate, "code").text)
		assert(reply(room, mate, host, true))
		run(2)
		assert(room.Room.of(host) == shared)
		local mates = room.profiles[mate]
		mates.cash = 33
		assert(room.lobby(host, "delete", 1))
		assert(room.Room.of(host) ~= shared and room.profiles[host].cash == 750 and room.profiles[mate] == mates and mates.cash == 33, "only theirs")

		-- the save is wiped, the account does not answer: still a new salon, and it says so
		local account = store.slots(host)
		room.profiles[host].day = 5
		local real, answered, why = cloud, nil, nil
		cloud = setmetatable({}, { __index = real, __newindex = function(_, k, v)
			real[k] = v
			if k == "u_7" and v.day == 1 then net.down = true end
		end })
		spawn(function() answered, why = room.invokeLobby(host, "delete", 1) end)
		run(12)
		assert(answered == nil, "waiting for the store")
		cloud, net.down = real, false
		run(40)
		assert(answered == true and room.profiles[host].day == 1 and account, tostring(why))

		-- somebody else's lock on it: nothing is deleted, and they are back in the salon they had
		room.profiles[host].day = 6
		local base = cloud
		cloud = setmetatable({}, { __index = base, __newindex = function(_, k, v)
			base[k] = v
			if k == "u_7" and not v.lock and v.day == 6 then
				v.lock, v.lockAt = "another", math.floor(clock) -- it took the slot the moment it was let go
			end
		end })
		answered = nil
		spawn(function() answered = room.invokeLobby(host, "delete", 1) end)
		run(20)
		cloud = base
		cloud.u_7.lock, cloud.u_7.lockAt = nil, nil
		run(20)
		assert(answered == false and room.profiles[host].day == 6 and room.Room.of(host), "a failed delete keeps the salon")
	end)
	check("server/Shift: a deleted open slot is listed empty, through saves and rejoins, until it is played in", function()
		for _, title in { true, false } do -- deleted from the title, or from the pause menu
			table.clear(sleepers)
			cloud, down = {}, false
			local store = newServer()
			local room = newRoom(nil, nil, store)
			room.start()
			local p = room.alone(7, nil, title)
			assert(room.lobby(p, "slot", 3))
			local prof = room.profiles[p]
			prof.day, prof.cash = 4, 127
			run(5)
			spawn(store.purchase, p, "r", 20, 3)
			run(2)
			assert(room.lobby(p, "slots").list[3].day == 4)
			assert(room.lobby(p, "delete", 3))
			local function empty(why)
				local found = room.lobby(p, "slots")
				assert(found.at == 3 and found.list[3] == false, why)
			end
			empty("at once")
			assert(room.profiles[p].cash == 20, "what was bought is still in it")
			run(130) -- closed with X: autosaves come and go
			empty("after autosaves")
			assert(cloud.u_7_s3.emptied and not cloud.a_7.slots["3"], "stored as empty")
			assert(room.Room.of(p) and room.Room.of(p).shift, "in a working salon")
			room.quit(p)
			run(5)
			assert(not cloud.a_7.slots["3"] and not cloud.u_7_s3.lock, "leaving does not list it")

			store = newServer()
			room = newRoom(nil, nil, store)
			room.start()
			p = room.alone(7, nil, true)
			empty("after a rejoin")
			assert(room.lobby(p, "slot", 1) and room.lobby(p, "slots").list[3] == false, "from another save")
			if title then
				assert(room.lobby(p, "slot", 3)) -- START from there
			else
				assert(store.slots(p)["3"] == nil)
				room.quit(p)
				run(5)
				cloud.a_7.last = 3
				store = newServer()
				room = newRoom(nil, nil, store)
				room.start()
				p = room.alone(7, nil, true)
				empty("still")
				assert(room.request(p, "play")) -- START on the slot they are in, then PUNCH IN
				run(12)
				assert(seated(p, 1), "a customer comes")
			end
			assert(room.lobby(p, "slots").list[3].cash == 20, "played in: a save again")
			room.quit(p)
			run(5)
			assert(cloud.a_7.slots["3"] and not cloud.u_7_s3.emptied)
		end

		-- deleted while working: the first stroke in the new salon counts as playing
		table.clear(sleepers)
		cloud, down = {}, false
		local room = newRoom(nil, nil, newServer())
		room.start()
		local p = room.alone(7)
		run(12)
		assert(room.lobby(p, "delete", 1) and room.lobby(p, "slots").list[1] == false)
		run(12)
		assert(room.lobby(p, "slots").list[1] == false and seated(p, 1), "watching is not playing")
		room.op(p, 1, CUT)
		assert(room.lobby(p, "slots").list[1], "cutting is")
	end)
	check("server/Shift: the open paid slot can be deleted without the pass", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = room.join(1)
		host.more = true
		assert(room.lobby(host, "slot", 6) and host.slot == 6)
		run(10)
		host.more = nil
		assert(room.lobby(host, "delete", 6) and host.deleted == 6)
		run(10)
		assert(not room.lobby(host, "delete", 7), "only the open one")
	end)
	check("server/Shift: a guest let in while the host is still on the title gets to work", function()
		table.clear(sleepers)
		local room = newRoom()
		room.start()
		local host = room.alone(1, nil, true)
		local guest = room.alone(2)
		run(5)
		assert(seated(host, 1).queue, "waiting in line")
		room.lobby(guest, "join", room.lobby(host, "code").text)
		assert(reply(room, host, guest, true))
		assert(latest(host, "walk")[2] == 1 and seated(guest, 1).walk >= 0, "and in they come")
	end)
end

-- Economy pacing with everything that pays: orders, tips, day goals, goals, streaks, book pages, friend tips. Player model from
-- design/reviews/repeatable-r0.md ("average": cut 60 s, skin step 22 s, accuracy 76 +- 17, 13 s between customers), greedy
-- buying at closing time (the cheapest thing on the truck: next unlock, chair, cape, repair), 90 minutes of play per real day. Goals once paid $340 around one good visit and bought four unlocks in minutes.
if Config and MC and Orders then
	local lastUnlock = {} -- [player] = median minute of the last unlock without chairs and capes
	for _, withGear in { false, true, "repairs" } do -- "repairs" = chairs, capes and the shop's repairs
		local fixing = withGear == "repairs"
	for _, who in { { name = "average", cut = 60, skin = 22, acc = 76 }, { name = "great", cut = 35, skin = 14, acc = 92 }, { name = "clumsy", cut = 80, skin = 30, acc = 52 } } do
	if who.name == "clumsy" and withGear then
		continue -- money is short enough without them
	end
	check("economy: the unlock ladder lasts, " .. who.name .. " player" .. (if fixing then ", chairs, capes and repairs too" elseif withGear then ", chairs and capes too" else ""), function()
		local great = who.name == "great"
		local early = {}
		local MOOD = { chill = 1.1, ticklish = 1.0, sleepy = 0.9, chatty = 1.0, vip = 1.35 }
		local at, onDay, goalShare, waits, idles, hits, days = {}, {}, {}, {}, {}, 0, 0
		local RUNS = 15
		local fresh = {} -- [evening] = runs that brought something new home on it
		local zones = { green = 0, yellow = 0, red = 0 } -- customers served in each
		for run = 1, RUNS do
			local rng = RandomShim.new(run * 101)
			local cash, t, served, unlocked, day = 0, 0, 0, { starter = true }, 1000 + run
			local meta = MC.new()
			local nextU, shiftCash, inShift = 2, 0, 0
			local campaign = 1 -- profile.day
			local paidDay = 0 -- the last real day with a bonus
			local earned, goals = 0, 0
			local own = { chair = 1, cape = 1 }
			local repairs = {} -- bought ones
			local Repairs, Patience = loaded["shared/Repairs"], loaded["shared/Patience"]
			local lastBuy, longest, idle, longestIdle = 0, 0, 0, 0
			local function nextBuy() -- the cheapest thing on sale, or nil when everything is owned
				local best = Config.UNLOCKS[nextU]
				best = if best and Config.inStock(best, campaign) then best else nil
				for kind, i in if withGear then own else {} do
					local g = Config.GEAR[kind][i + 1]
					best = if g and (not best or g.price < best.price) then g else best
				end
				local r = if fixing then Repairs.open(Config.tierFor(unlocked), repairs)[1] else nil
				local kit = Config.UNLOCKS[nextU] -- a new job before a new floor, when there is money for it
				if kit and Config.inStock(kit, campaign) and cash >= kit.price then
					return best
				end
				return if r and (not best or r.price < best.price) then r else best
			end
			while (nextU <= #Config.UNLOCKS or nextBuy()) and t < 40 * 3600 do
				MC.refresh(meta, day + math.floor(t / 5400), unlocked) -- 90 minutes a day
				local order = Orders.generate(rng, unlocked, served == 0, nil, nil, Orders.cutShare(campaign))
				local acc = math.clamp(who.acc + (rng:NextNumber() - 0.5) * 35, 30, 100)
				acc = if order.tutorial then math.max(acc, Config.LESSON.cut) else acc -- Tilly does not leave before that
				local function rung(ladder)
					return table.find(Config.LADDERS[ladder], Config.bestOf(ladder, unlocked)) or 0
				end
				local from = t
				for _, s in order.services do -- better tools are faster; the third one of each ladder is what `who` was measured with
					if s.kind == "haircut" then
						t += who.cut * (({ 1.4, 1.2, 1, 0.85 })[rung("cut")] + ({ [0] = 0, 0.22, 0.14, 0.09, 0.06 })[rung("sweep")])
					elseif s.kind == "pores" or s.kind == "pimples" then
						t += who.skin * ({ [0] = 1.4, 1.4, 1.2, 1, 0.7 })[rung("skin")]
					else
						t += who.skin
					end
				end
				-- the timer runs for as long as the work took (Patience), and faster for a while if they get thirsty
				local waited = t - from + (if order.canThirst and rng:NextNumber() < 0.3 then 15 else 0)
				local left = if order.tutorial then 1 else Patience.left(waited, order.patience * Config.GEAR.chair[own.chair].patience * Repairs.patience(repairs))
				local zone = Patience.zone(left)
				zones[zone] += 1
				t += 13
				local total = 0.8 * acc + 0.2 * Patience.score(left) - 3
				local stars = if total >= 88 then 5 elseif total >= 72 then 4 elseif total >= 55 then 3 elseif total >= 35 then 2 else 1
				local pay = math.floor(order.price * acc / 100 + 0.5)
					+ (if stars >= Orders.TIP_STARS then math.floor((math.floor(order.price * (total / 100) ^ 2 * MOOD[order.personality]) + 2) * Patience.TIP[zone]) + math.ceil(Config.GEAR.cape[own.cape].tip * Patience.TIP[zone]) else 0)
				local steps = {}
				for i in order.services do
					steps[i] = { score = acc + (rng:NextNumber() - 0.5) * 20 }
				end
				-- the server's own bookkeeping (Meta.onFinish), so a goal nobody feeds shows up here too
				local stats, stamps = MC.visitStats(order, { slaps = 0 }, { stars = stars, cash = pay, steps = steps }, served == 2)
				stats.book = 0
				local isReg = served == 2 or (served > 2 and rng:NextNumber() < MC.REGULAR_CHANCE)
				if isReg then
					local reg = MC.pickRegular(rng, meta, served, {})
					if reg then
						local delta = MC.recordVisit(meta, reg, { stars = stars, slaps = 0, waited = zone == "red" })
						stats.regular, stats.hearts = 1, math.max(delta, 0)
						pay += MC.friendBonus(order.price, meta.regs[reg.id].hearts, reg)
						if MC.bookMark(meta, "reg_" .. reg.id, 1) then
							stats.book += 1
						end
					end
				end
				for _, st in stamps do
					if MC.bookMark(meta, st[1], st[2]) then
						stats.book += 1
					end
				end
				local extra = 0
				for _, d in MC.progress(meta, stats) do
					extra += d.goal.r
				end
				extra += MC.updateStreak(meta, day + math.floor(t / 5400))
				for _, r in MC.bookRewards(meta) do
					extra += r.cash
				end
				served += 1
				inShift += 1
				shiftCash += pay
				local closing = inShift == Config.daySize(campaign)
				if closing then
					days += 1
					if shiftCash >= Config.dayTarget(Config.tierFor(unlocked), campaign, 1) then
						hits += 1
						extra += math.floor(shiftCash * Config.SHIFT.bonus)
						goals -= math.floor(shiftCash * Config.SHIFT.bonus) -- the shift bonus is wages, not a goal
					end
					if day + math.floor(t / 5400) > paidDay then
						paidDay = day + math.floor(t / 5400)
						extra += Config.dailyBonus(Config.tierFor(unlocked))
						goals -= Config.dailyBonus(Config.tierFor(unlocked)) -- (wages too)
					end
					inShift, shiftCash = 0, 0
					campaign += 1
					t += 25 -- the closing card and the truck
				end
				cash += pay + extra
				earned += pay + extra
				goals += extra
				if served == 3 then
					table.insert(early, goals)
				end
				local u = if closing then nextBuy() else nil
				if closing and campaign <= 9 then -- the first nine evenings: how many in a row with nothing to buy
					idle = if u and cash >= u.price then 0 else idle + 1
					longestIdle = math.max(longestIdle, idle)
				end
				if closing and campaign <= 6 and u and cash >= u.price then
					fresh[campaign - 1] = (fresh[campaign - 1] or 0) + 1
				end
				while u and cash >= u.price do
					cash -= u.price
					if u.kind then
						own[u.kind] += 1
					elseif u.covered then
						repairs[u.id] = true
					else
						unlocked[u.id] = true
						nextU += 1
					end
					at[u.id] = at[u.id] or {}
					table.insert(at[u.id], t / 60)
					onDay[u.id] = onDay[u.id] or {}
					table.insert(onDay[u.id], campaign - 1)
					longest, lastBuy = math.max(longest, t / 60 - lastBuy), t / 60
					u = nextBuy()
				end
			end
			table.insert(waits, longest)
			table.insert(idles, longestIdle)
			table.insert(goalShare, goals / math.max(earned, 1))
		end
		local function median(list)
			table.sort(list)
			return list[math.ceil(#list / 2)] or math.huge
		end
		local line = {}
		for i = 2, #Config.UNLOCKS do
			local id = Config.UNLOCKS[i].id
			table.insert(line, string.format("%s %d (day %d)", id, math.floor(median(at[id] or {}) + 0.5), median(onDay[id] or {})))
		end
		if withGear then
			for _, kind in { "chair", "cape" } do
				for i = 2, #Config.GEAR[kind] do
					local id = Config.GEAR[kind][i].id
					table.insert(line, string.format("%s %d", id, math.floor(median(at[id] or {}) + 0.5)))
				end
			end
		end
		local share = median(goalShare)
		print("       median minutes: " .. table.concat(line, ", ") .. string.format(" | goals+book = %d%% of income | day goal reached %d%%", math.floor(share * 100 + 0.5), math.floor(hits / days * 100 + 0.5))
			.. string.format(" | timer green %d, yellow %d, red %d", zones.green, zones.yellow, zones.red))
		local function within(id, lo, hi)
			local m = median(at[id] or {})
			assert(m >= lo and m <= hi, string.format("%s unlocks at minute %.0f, want %d-%d", id, m, lo, hi))
		end
		-- the campaign: whoever plays, the first evening buys the first kit; then something new every day or two (clumsy: three)
		assert(median(onDay.brush) == 1, "nothing to buy after day 1")
		print("       something new on evenings 1-5, runs of " .. RUNS .. ": " .. table.concat(fresh, ", "))
		for evening = 1, 5 do
			assert((fresh[evening] or 0) > RUNS / 2, "nothing new on evening " .. evening)
		end
		assert(median(idles) <= (if who.name == "clumsy" then 2 else 1), "evenings in a row with nothing to buy: " .. median(idles))
		for i = 2, #Config.UNLOCKS do
			table.sort(onDay[Config.UNLOCKS[i].id])
			assert(onDay[Config.UNLOCKS[i].id][1] >= Config.UNLOCKS[i].day, Config.UNLOCKS[i].id .. " was sold before the truck had it")
		end
		local reached = hits / days
		if who.name == "clumsy" then
			within("pimples", 2, 9)
			within("pores", 20, 45)
			return
		end
		assert(if great then reached >= 0.85 else reached >= 0.6 and reached <= 0.93, "the day goal is reached on " .. reached)
		if great then -- skill is faster, but it must not empty the shop in one sitting
			within("pimples", 1, 6)
			within("mask", 45, 110)
			within("curtains", 80, 200)
		else
			within("pimples", 2, 7) -- the first purchase comes fast
			within("pores", 12, 27) -- first new building
			within("clippers", 50, 110)
			within("mask", 80, if withGear then 165 else 150)
			within("makeup", 125, if withGear then 270 else 245)
			within("curtains", 140, if withGear then 320 else 290) -- 26 evenings
		end
		if withGear then
			local slower = median(at.curtains) / lastUnlock[who.name]
			assert(slower >= 1 and slower <= 1.35, "chairs and capes move the last unlock by x" .. slower)
			within("throne", if great then 100 else 200, if great then 200 else 370) -- something is left to save for after the last unlock
			assert(median(waits) <= 60, "too long between purchases: " .. median(waits))
		else
			lastUnlock[who.name] = median(at.curtains)
		end
		assert(median(early) <= 60, "the first three customers complete goals worth $" .. median(early))
		assert(share < 0.25, "goals should season the pay, not replace it: " .. share)
	end)
	end
	end
end

-- client/Scenery over the real salon of client/World, on fake instances: every part a mesh stands in for is found and hidden,
-- whole rooms and whole decors only, the parts otherwise, nothing left behind.
if SCENERY_SOURCE and Config then
	local live = {} -- every mesh part in existence
	local INST = {}
	local function isA(inst, class)
		local c = rawget(inst, "ClassName")
		return c == class or (class == "BasePart" and (c == "Part" or c == "MeshPart"))
	end
	local function signal()
		local fns = {}
		return { Connect = function(_, f)
			table.insert(fns, f)
		end, fire = function(...)
			for _, f in fns do
				f(...)
			end
		end }
	end
	local function newInstance(class, parent)
		local inst = setmetatable({ ClassName = class, kids = {}, attrs = {}, p = { Name = class, LocalTransparencyModifier = 0, Transparency = 0, CFrame = CF.identity, Enabled = true },
			ChildAdded = signal(), ChildRemoved = signal(), DescendantAdded = signal(), attrChanged = {}, Changed = signal() }, INST)
		if parent then
			inst.Parent = parent
		end
		return inst
	end
	local methods = {
		IsA = isA,
		GetChildren = function(inst) return table.clone(inst.kids) end,
		GetDescendants = function(inst)
			local out = {}
			local function walk(at)
				for _, k in at.kids do
					table.insert(out, k)
					walk(k)
				end
			end
			walk(inst)
			return out
		end,
		FindFirstChild = function(inst, name)
			for _, k in inst.kids do
				if k.Name == name then
					return k
				end
			end
			return nil
		end,
		FindFirstChildOfClass = function(inst, class)
			for _, k in inst.kids do
				if k.ClassName == class then
					return k
				end
			end
			return nil
		end,
		Clear = function() end,
		Emit = function(inst, n) inst.p.emitted = (inst.p.emitted or 0) + n end,
		ClearAllChildren = function(inst)
			for _, k in table.clone(inst.kids) do
				k:Destroy()
			end
		end,
		Destroy = function(inst)
			inst.Parent = nil
			live[inst] = nil
			inst:ClearAllChildren()
		end,
		Clone = function(inst)
			local copy = newInstance(inst.ClassName)
			copy.p = table.clone(inst.p)
			copy.p.Parent = nil
			copy.attrs = table.clone(inst.attrs)
			live[copy] = live[inst]
			for _, k in inst.kids do
				local kid = k:Clone()
				kid.Parent = copy
				if inst.p.PrimaryPart == k then
					copy.PrimaryPart = kid
				end
			end
			return copy
		end,
		SetAttribute = function(inst, name, value)
			if inst.attrs[name] ~= value then
				inst.attrs[name] = value
				if inst.attrChanged[name] then
					inst.attrChanged[name].fire()
				end
			end
		end,
		GetAttribute = function(inst, name) return inst.attrs[name] end,
		GetAttributeChangedSignal = function(inst, name)
			inst.attrChanged[name] = inst.attrChanged[name] or signal()
			return inst.attrChanged[name]
		end,
		GetPivot = function(inst)
			local p = inst.PrimaryPart or inst
			return p.CFrame * (p.PivotOffset or CF.identity)
		end,
		PivotTo = function(inst, at)
			if inst.p.PivotOffset then
				inst.CFrame = at * inst.p.PivotOffset:Inverse()
			end
		end,
	}
	methods.WaitForChild = function(inst, name)
		return methods.FindFirstChild(inst, name) or error("WaitForChild " .. name .. " would hang")
	end
	INST.__index = function(inst, k)
		if k == "Position" then
			return inst.p.CFrame.Position
		end
		return methods[k] or rawget(inst, "p")[k]
	end
	INST.__newindex = function(inst, k, value)
		local old = inst.p.Parent
		inst.p[k] = value
		if k ~= "Parent" or old == value then
			return
		end
		if old then
			table.remove(old.kids, table.find(old.kids, inst))
			old.ChildRemoved.fire(inst)
		end
		if value then
			table.insert(value.kids, inst)
			value.ChildAdded.fire(inst)
			local up = value
			while up do
				up.DescendantAdded.fire(inst)
				for _, d in inst:GetDescendants() do
					up.DescendantAdded.fire(d)
				end
				up = up.p.Parent
			end
		end
	end

	local ENUM = setmetatable({}, { __index = function(_, kind)
		return setmetatable({}, { __index = function(_, item) return kind .. "." .. item end })
	end })
	local anything = { new = function(...) return { ... } end, fromScale = function() end }
	local workspaceFake, lighting = newInstance("Workspace"), newInstance("Lighting")
	local tween = { Create = function() return { Play = function() end, Completed = signal() } end }
	local function env(script, extra)
		return setmetatable({
			game = { GetService = function(_, name)
				return if name == "Workspace" then workspaceFake elseif name == "Lighting" then lighting elseif name == "TweenService" then tween
					else { Shared = extra.Shared, WaitForChild = function() return extra.Shared end }
			end },
			script = script, workspace = workspaceFake,
			require = function(m) return if getmetatable(m) == Node then requireShim(m) else m end,
			task = { spawn = function(f) f() end, wait = function() end, delay = function() end },
			warn = function() end,
			Instance = { new = newInstance }, CFrame = CF, Color3 = C3, Vector3 = V3, Vector2 = V2, Random = RandomShim, Enum = ENUM, typeof = typeofShim,
			ColorSequence = anything, NumberSequence = anything, NumberSequenceKeypoint = anything, NumberRange = anything, UDim2 = anything, TweenInfo = anything,
		}, { __index = _G })
	end
	local Repairs = loaded["shared/Repairs"]
	local wait = function(s, k) return s[k] end
	local seatBuilder = {}
	local siblings = { WaitForChild = wait, MeshBuilder = seatBuilder, Quality = { yieldSlice = function() end }, Ui = { money = tostring }, ToolModels = { dish = function() end } }
	local meshes = { WaitForChild = function(_, name)
		return SOURCES["shared/meshes/" .. name] and find("shared/meshes/" .. name)
	end }
	for _, m in { { "Kit", KIT_SOURCE }, { "ShopTiers", SHOPTIERS_SOURCE }, { "Decor", DECOR_SOURCE }, { "Seat", SEAT_SOURCE }, { "World", WORLD_SOURCE } } do
		local fn = assert(loadstring(string.gsub(m[2], "task%.spawn%(flickerLoop%)", "", 1), "=client/" .. m[1]))
		setfenv(fn, env({ Parent = siblings }, { Shared = { Config = Config, Chairs = loaded["shared/Chairs"], Repairs = Repairs, FxArt = loaded["shared/FxArt"], WaitForChild = wait, meshes = meshes, MeshData = MeshData } }))
		siblings[m[1]] = fn()
	end
	local World = siblings.World

	check("client/DecorView: Stamp motion, shared bakes, cancel, missing models and failed freezes", function()
		local F = loaded["shared/Furnishings"]
		local raw = { motion = { kind = "screen", piece = "show", slide = true, axis = { -1, 0, 0 }, pivot = { 0, 0, 0 }, speed = 1, amplitude = 0.2 } }
		local models = { FindFirstChild = wait, rabbit_block = raw, lunch_break = raw }
		local shared = { WaitForChild = wait, Furnishings = F, Pets = loaded["shared/Pets"], meshes = { FindFirstChild = wait, decor = models },
			MeshData = { decode = function() return { tags = { "body", "body", "body", "show", "show", "show" }, tris = { { 1, 2, 3 }, { 4, 5, 6 } } } end } }
		local builds, failed, disposed = 0, false, false
		local lives, poked = {}, nil
		local function living()
			local n = 0
			for _ in lives do n += 1 end
			return n
		end
		local baker = { build = function(_, opts)
			assert(opts.static and opts.rigid and #opts.tris == 1)
			builds += 1
			local part = newInstance("MeshPart")
			part.Name, live[part] = opts.name, 1
			local editable = if failed then { Destroy = function() disposed = true end } else nil
			return { part = part, mesh = editable, center = V3.zero }
		end }
		local modules = { WaitForChild = wait, MeshBuilder = baker, Quality = { yieldSlice = function() end },
			DecorLife = { sway = function(id) return id == "tall_grass" and { cut = 1 } end, stir = function() return false, 0, 0 end,
				add = function(row) lives[row] = true end, remove = function(row) lives[row] = nil end,
				update = function() end, poke = function(row) poked = row end } }
		local e = env({ Parent = modules }, { Shared = shared })
		e.task.defer = function(f) f() end
		e.os = { clock = function() return math.pi / 2 end }
		local view = setfenv(assert(loadstring(DECORVIEW_SOURCE, "=client/DecorView")), e)()
		local folder = e.workspace:WaitForChild("SalonFurniture")
		local tv = { id = "rabbit_block", turn = 0 }
		view.show({ places = { a1 = tv, a2 = tv } })
		assert(builds == 2 and #folder.kids == 2, "both copies use one template")
		local show = folder.kids[1]:WaitForChild("show")
		local start = show.Position
		view.update(0.1)
		assert(math.abs((show.Position - start).X + 0.2) < 1e-5)
		assert(living() == 2)
		view.poke("a1")
		assert(poked and poked.id == tv.id)
		view.poke(nil)
		view.preview({ id = tv.id, turn = 1, to = "b2", hide = "a1" })
		assert(builds == 2 and #folder.kids == 2)
		assert(living() == 1, "the piece in hand has no life")
		view.preview(nil)
		view.show({ places = { East1 = { id = "tall_grass", turn = 2 } } })
		assert(folder.kids[1]:WaitForChild("Box").Size == F.byId.tall_grass.size and not next(live))
		failed = true
		view.show({ places = { a1 = { id = "lunch_break", turn = 0 } } })
		assert(disposed and not next(live) and folder.kids[1]:FindFirstChild("Box"))
		view.show(nil)
		assert(#folder.kids == 0 and living() == 0)
		failed = false
		local pieces = assert(view.pieces("miso")) -- (no mesh in this test: the block that stands in for one)
		assert(#pieces == 1 and pieces[1].part.Name == "body" and pieces[1].part.Size == loaded["shared/Pets"].byId.miso.size and pieces[1].pivot)
		models.pets = { FindFirstChild = wait, miso = { pivots = { body = { 0, 1, 0 }, show = { 0, 2, 0 } } } }
		shared.meshes.pets = models.pets
		pieces = assert(view.pieces("miso"))
		assert(#pieces == 2 and pieces[1].pivot.Y + pieces[2].pivot.Y == 3, "a piece for each joint")
		for _, piece in pieces do
			piece.part:Destroy()
		end
		assert(not next(live))

		-- pictures: what is on screen first, then what was prepared; no design twice; a page seen before costs nothing
		local order, threads, busy, most = {}, {}, 0, 0
		local function row(id) return { id = id } end
		for _, id in { "swiss_cheese", "sun_hours", "your_move" } do models[id] = { id = id } end
		shared.MeshData.decode = function(d)
			table.insert(order, d.id)
			busy += 1
			most = math.max(most, busy)
			coroutine.yield()
			busy -= 1
			return { tags = { "body", "body", "body" }, tris = { { 1, 2, 3 } } }
		end
		e.task.defer = function(f) table.insert(threads, coroutine.create(f)) end
		e.task.wait = coroutine.yield
		local bake = baker.build
		baker.build = function(...) coroutine.yield() return bake(...) end -- (the engine's calls yield)
		e.pcall, e.table = pcall, setmetatable({ clone = function(t) return if t.id then t else table.clone(t) end }, { __index = table })
		local function settle()
			for _ = 1, 40 do
				for _, co in threads do
					if coroutine.status(co) == "suspended" then assert(coroutine.resume(co)) end
				end
			end
		end
		view.prepare({ row("your_move") })
		local frame = newInstance("ViewportFrame", folder)
		view.picture(frame, "swiss_cheese")
		view.picture(newInstance("ViewportFrame", folder), "sun_hours")
		assert(#threads == 2, "two workers, no more")
		settle()
		assert(table.concat(order, " ") == "swiss_cheese sun_hours your_move" and most == 1, table.concat(order, " "))
		assert(frame:FindFirstChild("body"))
		view.picture(newInstance("ViewportFrame", folder), "your_move")
		settle()
		assert(#order == 3, "kept")
		view.unpictured()
		assert(#folder.kids == 3)
		folder:Destroy()
	end)

	check("client/DecorLife: comes with its piece, stops out of sight, goes with it, answers a tap", function()
		local real = loaded["shared/Furnishings"]
		local extra = { trickle_down = { size = V3.new(2.2, 2.3, 1.7), category = "tanks" }, blossom_hour = { size = V3.new(4, 6, 3), category = "trees" } }
		local F = { byId = setmetatable({}, { __index = function(_, id) return real.byId[id] or extra[id] end }), offset = real.offset }
		local gui, bursts, sounds = { ReducedMotionEnabled = false }, 0, 0
		local quality = { tier = "high", get = function(name) return if name == "fx" then { count = 1 } else 1 end }
		local modules = { WaitForChild = wait, Quality = quality, Fx = { burst = function() bursts += 1 end }, Sfx = { play = function() sounds += 1 end } }
		local e = env({ Parent = modules }, {})
		local scene, shared = newInstance("Workspace"), { WaitForChild = wait, Furnishings = F }
		e.workspace, e.UDim = scene, { new = function() end }
		e.UDim2 = { fromScale = function(x, y) return { x, y } end }
		e.game = { GetService = function(_, name) return if name == "GuiService" then gui else { WaitForChild = function() return shared end } end }
		local life = setfenv(assert(loadstring(DECORLIFE_SOURCE, "=client/DecorLife")), e)()
		local folder = scene:WaitForChild("DecorLife")
		local function all(class)
			local out = {}
			for _, d in folder:GetDescendants() do
				if d.ClassName == class then table.insert(out, d) end
			end
			return out
		end
		local function shown(class)
			local n = 0
			for _, d in all(class) do
				n += if d.Enabled then 1 else 0
			end
			return n
		end
		local show = newInstance("MeshPart")
		local ahead = CF.new(0, 0, -12)
		local tv = { id = "rabbit_block", at = ahead, moving = show, piece = { motion = { kind = "screen", piece = "show", slide = true, speed = 1 } } }
		local water = { id = "trickle_down", at = ahead }
		local tree = { id = "blossom_hour", at = ahead, piece = { motion = life.sway("blossom_hour") } }
		local chair = { id = "missing_tooth", at = ahead }
		for _, row in { tv, water, tree, chair } do
			life.add(row)
		end
		life.add(water) -- twice is once
		assert(#folder.kids == 3, "a trophy has no life")
		assert(show.Transparency == 1 and shown("SurfaceGui") == 1, "the live picture covers the painted one")

		local camera = { CFrame = CF.identity, ViewportSize = V2.new(1600, 900), FieldOfView = 70 }
		scene.CurrentCamera = camera
		life.update(0.1)
		assert(shown("Beam") == 9 and shown("ParticleEmitter") == 3 and not life.stir(tree, 0.1))
		camera.CFrame = CF.Angles(0, math.pi, 0) -- turns its back
		local canvas = all("SurfaceGui")[1].kids[1]
		local still = canvas.kids[1].Position
		life.update(0.1)
		assert(shown("Beam") == 0 and shown("ParticleEmitter") == 0 and life.stir(tree, 0.1) and canvas.kids[1].Position == still)
		camera.CFrame = CF.identity
		life.update(0.1)
		assert(shown("Beam") == 9 and shown("ParticleEmitter") == 3 and all("Beam")[2].TextureSpeed > 0)

		-- taps
		assert(life.poke(water) and bursts == 1 and sounds == 1 and not life.poke(chair))
		assert(life.poke(tree))
		life.update(0.1)
		assert(math.abs(select(3, life.stir(tree, 0.1))) > 0.01, "a shake")
		for _ = 1, 20 do
			life.update(0.1)
		end
		assert(select(3, life.stir(tree, 0.1)) == 0, "it settles")
		local covered = 0
		for _ = 1, 6 do -- all channels, the painted one too, and round again
			assert(life.poke(tv))
			covered += if show.Transparency == 0 then 1 else 0
			assert(shown("SurfaceGui") == (if show.Transparency == 0 then 0 else 1))
			for _ = 1, 20 do
				life.update(0.1)
			end
		end
		assert(covered == 1)

		-- reduced motion: water stands, nothing flies, the channel still changes
		gui.ReducedMotionEnabled = true
		life.update(0.1)
		local flown = all("ParticleEmitter")[1].emitted
		assert(life.poke(water) and bursts == 1 and all("ParticleEmitter")[1].emitted == flown)
		assert(shown("ParticleEmitter") == 0 and all("Beam")[2].TextureSpeed == 0)
		gui.ReducedMotionEnabled = false

		-- a phone keeps the particles in the air under its cap
		quality.tier = "low"
		local many = {}
		for i = 1, 30 do
			many[i] = { id = "trickle_down", at = ahead }
			life.add(many[i])
		end
		life.update(0.1)
		local air = 0
		for _, d in all("ParticleEmitter") do
			air += if d.Enabled then d.Rate * 0.45 else 0
		end
		assert(air > 0 and air <= 24, "in the air: " .. air)
		for _, row in many do
			life.remove(row)
		end
		life.remove(tv)
		life.remove(water)
		life.remove(tree)
		life.remove(tree)
		assert(#folder.kids == 0 and not life.poke(tv))
		life.update(0.1)

		-- what sways: all above the soil, and what hangs past the pot on its side
		local at = { V3.new(0, 1, 0), V3.new(0, 2, 0), V3.new(0.1, 2, 0), V3.new(0.1, 3, 0), V3.new(-1, 0.2, 0), V3.new(-1.2, 0.1, 0), V3.new(-1, 0.4, 0) }
		local cascade = life.sway("leaning_in")
		assert(life.sways(cascade, at, { 2, 3, 4 }) and life.sways(cascade, at, { 5, 6, 7 }) and not life.sways(cascade, at, { 1, 2, 3 }))
		assert(not life.sways(life.sway("little_wave"), at, { 5, 6, 7 }) and life.sways(life.sway("split_ends"), at, { 1, 5, 6 }) and not life.sway("rabbit_block"))
	end)

	check("client/Counter: phone tier plates, direct aim and live pass quotes", function()
		local scene, player = newInstance("Workspace"), newInstance("Player")
		scene.CurrentCamera = { ViewportSize = V2.new(568, 320) }
		local kit, profile, jobs = { starter = true }, {}, {}
		local modules = { WaitForChild = wait, Tools = { entry = function(chair, id)
			if Config.rung(id, kit) == id and id ~= kit.hidden then
				local t = Config.TOOL_BY_ID[id]
				return { id = id, tool = t, locked = not Config.owns(t, kit), spot = Config.toolCFrame(chair, t) }
			end
		end } }
		local function widget(props)
			local o = newInstance("Frame")
			for k, v in props do o[k] = v end
			return o
		end
		local function noop() end
		modules.Ui = { C = {}, F = {}, frame = widget, text = widget, stroke = noop, corner = noop, glyph = noop, money = tostring }
		local e = env({ Parent = modules }, {})
		local cfg = table.clone(Config)
		cfg.PASSES = { timeStone = 87, off = 88, missing = 0 }
		local calls = 0
		local services = { GuiService = { ReducedMotionEnabled = false }, Players = { LocalPlayer = player }, ReplicatedStorage = { WaitForChild = wait, Shared = { WaitForChild = wait, Config = cfg } },
			MarketplaceService = { GetProductInfoAsync = function(_, id, kind)
				calls += 1
				assert(kind == "InfoType.GamePass")
				if calls == 1 then error("outage") end
				return { IsForSale = id == 87, PriceInRobux = 729 }
			end } }
		e.game, e.workspace = { GetService = function(_, name) return services[name] end }, scene
		e.task.defer = function(fn) table.insert(jobs, fn) end
		e.Instance.new = function(class)
			local obj = newInstance(class)
			if class == "Model" then
				rawset(obj, "PivotTo", function(m, at) m.PrimaryPart.CFrame = at end)
				rawset(obj, "GetPivot", function(m) return m.PrimaryPart.CFrame end)
			end
			return obj
		end
		modules.Kit = setfenv(assert(loadstring(KIT_SOURCE, "=Kit")), e)()
		local turned
		modules.ToolModels = {
			build = function(id)
				assert(id == "timestone")
				local model = e.Instance.new("Model")
				model.PrimaryPart = newInstance("MeshPart")
				model.PrimaryPart.Name, model.PrimaryPart.Parent = "gem", model
				return model
			end,
			move = function(model, part, amount)
				assert(part == "gem" and amount >= 0 and amount < 1)
				turned = model
			end,
		}
		local keys = setfenv(assert(loadstring(PASSKEYS_SOURCE, "=PassKeys")), e)()
		modules.PassKeys = keys
		local counter = setfenv(assert(loadstring(COUNTER_SOURCE, "=Counter")), e)()
		counter.show(1, "right", kit, profile, false)
		local rack = scene:FindFirstChild("Counter")
		assert(rack and not rack:FindFirstChild("TimeStone") and #jobs == 0)
		local function tag(id)
			local plate = rack:FindFirstChild("Tier_" .. id)
			return plate:FindFirstChild("SurfaceGui"):FindFirstChild("TextLabel").Text
		end
		assert(tag("suction") == "T4" and tag("cream") == "T1" and tag("foam") == "T1")
		local Orbit = loaded["shared/Orbit"]
		for _, view in { "left", "back", "right" } do
			counter.show(1, view, kit, profile, false)
			local yaw = Config.VIEW_YAW[view]
			for _, distance in { 0, Orbit.START, 1 } do
				local cam = Orbit.eye(Config.CHAIRS[1], 0, yaw) * CF.new(0, 0, Orbit.back(distance, yaw, 0))
				local function screenY(p)
					local v = cam:PointToObjectSpace(p)
					return 160 + 160 * v.Y / (v.Z * math.tan(math.rad(35)))
				end
				for _, t in Config.TOOLS do
					local entry = t.view == view and modules.Tools.entry(1, t.id)
					if not entry then continue end
					local plate = assert(rack:FindFirstChild("Tier_" .. entry.id))
					local dy = plate.CFrame.UpVector * (plate.Size.Y / 2)
					local lo, hi = screenY(plate.Position - dy), screenY(plate.Position + dy)
					local tool = screenY(entry.spot)
					assert(lo - hi >= 15 and (if t.slot > 6 then lo < tool else hi > tool), t.id .. " tiny or across its pad")
					assert(not plate.CanQuery and not plate.CanCollide)
				end
			end
		end
		counter.show(1, "right", kit, profile, true)
		local sign = rack:FindFirstChild("TimeStone").PrimaryPart
		local price = rack:FindFirstChild("TimeStone"):FindFirstChild("Plate"):FindFirstChild("SurfaceGui"):FindFirstChild("Price")
		local eye = Orbit.eye(Config.CHAIRS[1], 0, Config.VIEW_YAW.right).Position
		assert(counter.aim(eye, sign.Position - eye) and not counter.aim(eye, Config.toolCFrame(1, "foam").Position - eye))
		counter.show(1, "right", kit, profile, true)
		assert(turned and turned.Parent == rack:FindFirstChild("TimeStone"), "the stone does not turn")
		local cash = tostring(cfg.TIME_STONE.price)
		table.remove(jobs, 1)()
		assert(price.Text == cash and calls == 1)
		counter.show(1, "left", kit, profile, true)
		assert(not counter.aim(eye, sign.Position - eye) and tag("safetyscissors") == "T1")
		kit = { starter = true, kitchen = true, hidden = "strip" }
		counter.show(1, "left", kit, profile, true)
		assert(not rack:FindFirstChild("Tier_safetyscissors") and tag("scissors") == "T2")
		counter.show(2, "right", kit, profile, true)
		assert(not rack:FindFirstChild("Tier_strip"))
		local updates = 0
		local function redraw() updates += 1 end
		assert(not keys.price("timeStone", redraw) and not keys.price("timeStone", redraw) and #jobs == 1)
		table.remove(jobs, 1)()
		assert(price.Text == cash .. "  or  " .. utf8.char(0xE002) .. " 729" and updates == 1 and calls == 2)
		player:SetAttribute("TimeStone", true)
		assert(price.Text == "OWNED")
		player:SetAttribute("TimeStone", false)
		profile.timeStone = true
		counter.show(2, "right", kit, profile, true)
		assert(price.Text == "OWNED")
		counter.show(2, "front", kit, profile, true)
		assert(not rack.Parent and not keys.price("missing", redraw) and #jobs == 0)
		assert(not keys.price("off", redraw))
		table.remove(jobs, 1)()
		assert(not keys.price("off", redraw) and #jobs == 0 and updates == 1)
	end)

	local PROPS = requireShim(find("shared/meshes/PropData")).pieces
	local count, failAt, failTo, onBuild = 0, nil, nil, nil -- builds failAt..failTo fail (no failTo = every one from there on)
	local builder = { build = function(decoded, opts)
		local chair = opts.name == "Chair"
		if not chair then count += 1 end
		assert(opts.static and (opts.rigid or #decoded.bones > 0) and #opts.tris > 0)
		if onBuild and not chair then
			onBuild()
		end
		local lo, hi = V3.one * math.huge, -(V3.one * math.huge)
		for _, tri in opts.tris do
			for _, v in tri do
				lo, hi = lo:Min(decoded.positions[v]), hi:Max(decoded.positions[v])
			end
		end
		local part = newInstance("MeshPart")
		if not chair then live[part] = #opts.tris end -- Scenery's count excludes the separately cached seats
		part.Name, part.Size, part.PivotOffset = opts.name, hi - lo, CF.new(-((lo + hi) * 0.5))
		local bones = {}
		if not opts.rigid then
			for _, b in decoded.bones do
				local bone = newInstance("Bone")
				bone.Name, bone.Parent = b.name, bones[b.parent] or part
				bones[b.name] = bone
			end
		end
		return { part = part, mesh = if not chair and failAt and count >= failAt and count <= (failTo or math.huge) then newInstance("EditableMesh") else nil }
	end }
	seatBuilder.build = builder.build
	local shared = { MeshData = MeshData, Repairs = Repairs, meshes = meshes, Towels = loaded["shared/Towels"], WaitForChild = function(s, k) return s[k] end }
	local fn = assert(loadstring(SCENERY_SOURCE, "=client/Scenery"))
	setfenv(fn, env({ Parent = { MeshBuilder = builder, Quality = { yieldSlice = function() end }, WaitForChild = function(s, k) return s[k] end } }, { Shared = shared }))
	local salon = World.build()

	local function owned(tier) -- everything this tier sells
		local d = {}
		for _, item in Config.DECOR do
			d[item.id] = if item.tier <= tier then true else nil
		end
		return d
	end
	local function total()
		local n, tris = 0, 0
		for _, t in live do
			n, tris = n + 1, tris + t
		end
		return n, tris
	end
	local function expected(tier, decor, only: any?, repairs: any?) -- mesh parts of a finished salon
		local fixed = Repairs.fixed(tier, repairs)
		local n = #requireShim(find("shared/meshes/Shop" .. tier)).place
		for name, p in PROPS do
			if table.find(p.tiers, tier) and (not p.decor or decor[p.decor]) and (not only or only(name)) and not fixed[Repairs.PROPS[name] or ""] then
				n += #p.groups * #p.at
			end
		end
		return n
	end
	local function parts(name)
		local out = {}
		for _, inst in salon:GetDescendants() do
			if inst.Name == name and inst:IsA("BasePart") then
				table.insert(out, inst)
			end
		end
		return out
	end
	local function hidden(name): boolean -- all of them
		for _, part in parts(name) do
			if part.LocalTransparencyModifier ~= 1 then
				return false
			end
		end
		return true
	end

	check("client/MeshBuilder: a rigid mesh is centred on its part, a skinned one keeps its bind pose", function()
		local V, verts = V3.new, nil
		local em = setmetatable({ BatchAdd = function(_, kind, list)
			if kind == "Vertex" then
				verts = list
			end
			return table.create(#list, 1)
		end }, { __index = function() return function() return 1 end end })
		local same = function(k) return k end
		local fakes = {
			AssetService = {
				CreateEditableMesh = function() return em end,
				CreateEditableMeshAsync = function() return em end,
				CreateMeshPartAsync = function() return {} end,
				CreateDataModelContentAsync = function() return true, {} end,
			},
		}
		local fn = assert(loadstring(MESHBUILDER_SOURCE, "=client/MeshBuilder"))
		setfenv(fn, setmetatable({
			warn = function() end,
			game = { GetService = function(_, service) return fakes[service] end },
			Content = { fromObject = same },
			Enum = setmetatable({ MeshAttribute = setmetatable({}, { __index = function(_, k) return k end }) }, { __index = function() return setmetatable({}, { __index = function() return true end }) end }),
			Instance = { new = function() return {} end },
			Vector3 = V3, CFrame = CF, Color3 = C3,
		}, { __index = getfenv() }))
		local build, up = fn().build, V(0, 1, 0)
		local data = {
			positions = { V(-5, 0, 0), V(5, 0, 0), V(5, 4.2, 0) }, normals = { up, up, up }, uvs = { up, up, up }, colors = { up, up, up }, -- a wall that stands on the floor
			tris = { { 1, 2, 3 } }, tags = {}, bones = { { name = "Root", position = V(0, 0, 0) } },
			skin = { { ids = { 1 }, weights = { 1 } }, { ids = { 1 }, weights = { 1 } }, { ids = { 1 }, weights = { 1 } } },
		}
		local wall = build(data, { rigid = true, static = true })
		for i, p in data.positions do
			assert(((verts[i] + wall.center) - p).Magnitude < 1e-5, "the wall does not stand where it was modelled")
		end
		assert(math.abs(verts[1].Y + 2.1) < 1e-5 and math.abs(wall.part.PivotOffset.Position.Y + 2.1) < 1e-5)
		build(data, { static = true })
		assert((verts[1] - data.positions[1]).Magnitude < 1e-5, "a skinned mesh moved off its bones")
		local freed = 0
		em.Destroy = function() freed += 1 end
		fakes.AssetService.CreateEditableMeshAsync = function() error("memory budget") end
		assert(build(data, { rigid = true }) == nil and freed == 1, "no memory for the fixed-size copy: the growing mesh stayed")
	end)
	check("client/Scenery: every prop stands in for real parts, benches where the tools are", function()
		fn().init()
		for tier = 1, 4 do
			local decor = owned(tier)
			World.setShop(tier, decor, "throne")
			local n, tris = total()
			assert(n == expected(tier, decor), "tier " .. tier .. " shows " .. n .. " mesh parts, not " .. expected(tier, decor))
			local built, seen, seats = 0, 0, 0 -- World's parts, those still drawn, and the chairs among them
			for _, inst in salon:GetDescendants() do
				if inst:IsA("BasePart") then
					built += 1
					seen += if inst.LocalTransparencyModifier ~= 1 and (inst.Transparency or 0) < 1 then 1 else 0
					seats += if inst.Name == "Chair" then 1 else 0
				end
			end
			print(string.format("       tier %d with all its decor: %d mesh parts, %d triangles; %d of %d parts still drawn, %d of them the thrones", tier, n, tris, seen, built, seats))
			assert(seats == 2 * #Config.CHAIRS, "every throne should have one stand and one swivel")
			for name, p in PROPS do
				if not table.find(p.tiers, tier) or (p.decor and not decor[p.decor]) then
					continue
				end
				for i, at in p.at do
					local cf, found = CF.new(at[1], at[2], at[3]) * CF.fromEulerAnglesYXZ(math.rad(at[5] or 0), math.rad(at[4] or 0), math.rad(at[6] or 0)), p.new
					local s, view = at[7] or 1, string.match(name, "^Bench(%a+)_")
					if view then
						local bench = Config.benchCFrame(i, string.lower(view))
						assert((bench.Position - cf.Position).Magnitude < 1e-3 and (bench.LookVector - cf.LookVector).Magnitude < 1e-3, name .. " is not under the tools")
					end
					for _, inst in salon:GetDescendants() do
						if inst:IsA("BasePart") and table.find(p.hides, inst.Name) and inst.LocalTransparencyModifier == 1 then
							local off = cf:PointToObjectSpace(inst.Position) - v3(p.center[1], p.center[2], p.center[3]) * s
							found = found or (math.abs(off.X) <= p.size[1] * s / 2 + 0.35 and math.abs(off.Y) <= p.size[2] * s / 2 + 0.35 and math.abs(off.Z) <= p.size[3] * s / 2 + 0.35)
						end
					end
					assert(found, name .. " placement " .. i .. " covers no part: moved in World, ShopTiers or Decor?")
				end
			end
			assert(hidden("Wall") and hidden("Mirror") and hidden("BenchTop") and hidden("Desk") and hidden("Counter") and hidden("Bulb"), "tier " .. tier .. ": a replaced part still shows")
			for _, name in { "Chair", "Stand_barberscissors", "Puddle" } do
				assert(#parts(name) == 0 or not hidden(name), "hid " .. name .. ", which no mesh replaces")
			end
			for _, inst in salon:GetDescendants() do
				if inst.ClassName == "SurfaceGui" and inst.Parent.LocalTransparencyModifier == 1 then
					local keep = false
					for _, p in PROPS do
						local mine = if p.decor then inst.Parent.Parent.Name == p.decor else inst.Parent.Parent.Parent == salon
						keep = keep or (mine and table.find(p.tiers, tier) ~= nil and p.keepText ~= nil and table.find(p.keepText, inst.Parent.Name) ~= nil)
					end
					assert(inst.Enabled == keep, inst.Parent.Name .. ": lettering is " .. tostring(inst.Enabled))
				end
			end
			if tier == 4 then
				local seen = 0 -- the sign has a Plaque too
				for _, plaque in parts("Plaque") do
					if plaque.Parent.Name == "statue" then -- faces the room (-X), and the text is on its front
						seen += 1
						assert(plaque.CFrame.LookVector.X < -0.99 and plaque:FindFirstChildOfClass("SurfaceGui").Face == "NormalId.Front", "the statue's text faces the marble")
					end
				end
				assert(seen == 1, "the statue has its plaque")
			end
		end
	end)
	check("client/Scenery, client/World: every repair takes its own damage away, and an owner who leaves brings it back", function()
		local function count(id) -- damage parts and pieces still in the room
			local n = 0
			for _, inst in salon:GetDescendants() do
				n += if inst:IsA("BasePart") and Repairs.PARTS[inst.Name] == id and (inst.Transparency or 0) < 1 then 1 else 0
			end
			return n
		end
		local function drawn(want: (any) -> boolean): number -- shell pieces on screen of the place rows that want() picks
			local n, room = 0, workspaceFake:FindFirstChild("SalonScenery")
			for i, row in requireShim(find("shared/meshes/Shop1")).place do
				n += if want(row) and (room.kids[i].Transparency or 0) < 1 then 1 else 0
			end
			return n
		end
		World.setShop(1, {})
		for _, r in Repairs.LIST do
			local id = r.id
			local parts, before = count(id), total()
			local broken = drawn(function(row) return row.unless == id end)
			assert(drawn(function(row) return row.fix == id end) == 0, id .. " is done before it is paid for")
			for _, other in Repairs.LIST do -- nothing else may go with it
				other.n = count(other.id)
			end
			World.setShop(1, {}, nil, { [id] = true })
			assert(salon:GetAttribute("Fixed") == id and count(id) == 0, id .. " leaves its damage")
			for _, other in Repairs.LIST do
				assert(other == r or count(other.id) == other.n, id .. " takes damage of " .. other.id)
				other.n = nil
			end
			local after = total()
			assert(after == expected(1, {}, nil, { [id] = true }) and drawn(function(row) return row.unless == id end) == 0, id .. " leaves its meshes")
			World.setShop(1, {})
			assert(count(id) == parts and total() == before and drawn(function(row) return row.unless == id end) == broken, id .. " does not come back")
			assert(parts > 0 or broken > 0 or after < before or #Repairs.art(1, {}) > #Repairs.art(1, { [id] = true }) or r.outside, id .. " changes nothing")
		end
		local all = {}
		for _, r in Repairs.LIST do
			all[r.id] = true
		end
		World.setShop(1, {}, nil, all)
		assert(total() == expected(1, {}, nil, all), "a shop in order")
		World.setShop(2, {}, nil, {}) -- the renovation covers some, the leak stays
		assert(count("leak") > 0 and count("mirror") == 0 and string.find(salon:GetAttribute("Fixed"), "paint"), "tier 2 keeps the leak")
		World.setShop(3, {}, nil, {})
		assert(#Repairs.open(3, {}) == 0 and count("leak") == 0 and salon:GetAttribute("Busy") == nil, "tier 3 has nothing left to fix")
	end)
	check("shared/Orbit: the camera meets nothing in any salon, from anywhere, looking at anything", function()
		local Orbit, rng, hits = loaded["shared/Orbit"], RandomShim.new(5), {}
		for tier = 1, 4 do
			World.setShop(tier, owned(tier), "throne")
			for c, chair in Config.CHAIRS do
				local near = {}
				for _, inst in salon:GetDescendants() do
					if inst.ClassName == "Part" and (inst.Transparency or 0) < 1 and (inst.Position - chair.Position).Magnitude - inst.Size.Magnitude / 2 < 14 then
						local at = inst.Position
						table.insert(near, { part = inst, x = at.X, y = at.Y, z = at.Z, r2 = (inst.Size.Magnitude / 2 + 0.4) ^ 2 })
					end
				end
				assert(#near > 20, "the salon is there")
				for _ = 1, 1500 do
					local yaw, zoom = rng:NextInteger(0, 3) * math.pi / 2, if rng:NextNumber() < 0.5 then 0 else rng:NextNumber()
					local tilt = rng:NextNumber(Orbit.TILT_LO, Orbit.TILT_HI)
					local cam = Orbit.eye(chair, rng:NextNumber(-math.pi, math.pi), yaw, tilt) * CF.new(0, 0, Orbit.back(rng:NextNumber(), yaw, zoom))
					cam = Orbit.safe(chair, Orbit.zoom(cam, chair * v3(rng:NextNumber(-12, 12), rng:NextNumber(-6, 10), rng:NextNumber(-12, 12)), zoom)).Position
					local x, y, z = cam.X, cam.Y, cam.Z
					for _, n in near do
						if (n.x - x) ^ 2 + (n.y - y) ^ 2 + (n.z - z) ^ 2 > n.r2 then
							continue
						end
						local part = n.part
						local p, half = part.CFrame:PointToObjectSpace(cam), part.Size * 0.5
						if math.max(math.abs(p.X) - half.X, math.abs(p.Y) - half.Y, math.abs(p.Z) - half.Z) < 0.2 then
							local at, key = chair:PointToObjectSpace(cam), "tier " .. tier .. " chair " .. c .. " " .. part.Parent.Name .. "/" .. part.Name
							hits[key] = string.format("%s at %.1f %.1f %.1f", key, at.X, at.Y, at.Z)
						end
					end
				end
			end
		end
		local list = {}
		for _, line in hits do
			table.insert(list, line)
		end
		table.sort(list)
		assert(#list == 0, "the camera is inside " .. table.concat(list, "\n       "))
	end)
	check("client/World: a change to the shop makes a show, another salon is simply there", function()
		local heard = {}
		World.changed = function(kind, what)
			table.insert(heard, kind .. " " .. tostring(what))
		end
		World.setShop(2, { plant = true }, "wood", {}, true)
		assert(#heard == 0 and salon:GetAttribute("Tier") == 2, "another salon")
		World.setShop(2, { plant = true, luckycat = true }, "wood", {})
		World.setShop(3, { plant = true, luckycat = true }, "wood", {})
		assert(table.concat(heard, ", ") == "decor luckycat, renovate 3", "bought and renovated: " .. table.concat(heard, ", "))
		World.setShop(1, {}, "stool", {}, true)
		assert(#heard == 2 and salon:GetAttribute("Tier") == 1, "and back")
	end)
	check("client/Upgrade: whatever is bought is seen, squashed and swapped, and everything is back in its place after it", function()
		local clock, chair, busy, keys, shows, heard, stations = 0, 1, false, true, 0, {}, {}
		local rig, camera = CF.identity, newInstance("Camera")
		workspaceFake.CurrentCamera = camera
		workspaceFake.Raycast = function(_, from, way, params) -- against World's parts, as the real one would
			for _, inst in salon:GetDescendants() do
				if inst.ClassName == "Part" and inst.CanQuery ~= false then
					local up = inst
					while up and not table.find(params.FilterDescendantsInstances, up) do
						up = up.Parent
					end
					if not up then
						local at, d, half = inst.CFrame:PointToObjectSpace(from), inst.CFrame:VectorToObjectSpace(way), inst.Size * 0.5
						local enter, leave = -math.huge, math.huge
						for _, k in { "X", "Y", "Z" } do
							if math.abs(d[k]) > 1e-9 then
								local a, b = (-half[k] - at[k]) / d[k], (half[k] - at[k]) / d[k]
								enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
							elseif math.abs(at[k]) > half[k] then
								leave = -math.huge
							end
						end
						if enter > 0 and enter <= math.min(leave, 1) then
							return inst
						end
					end
				end
			end
			return nil
		end
		for i in Config.CHAIRS do
			stations[i] = {}
		end
		local function tools(l) -- the kitchen scissors are all this salon knows of
			for i, list in stations do
				for _, entry in list do
					entry.model:Destroy()
				end
				table.clear(list)
				local id = if table.find(l.unlocks, "kitchen") then "scissors" else "safetyscissors"
				local model = newInstance("Model", workspaceFake)
				local part = newInstance("Part", model)
				part.Size, part.CFrame = v3(0.3, 0.1, 1), Config.toolCFrame(i, id)
				list[id] = { id = id, model = model, locked = false }
			end
		end
		local modules = {
			Fx = { burst = function(kind) heard[kind] = (heard[kind] or 0) + 1 end }, Sfx = { player = function() end, play = function(name) heard[name] = 1 end },
			Input = { setEnabled = function(on) keys = on end }, Tools = { entry = function(i, id) return stations[i][id] end },
			Intro = { stage = function(state) shows += 1; state.gui = true end, unstage = function(state) state.gui = nil end },
			ToolDefs = { build = function() return newInstance("Model") end }, WaitForChild = wait,
		}
		local e = env({ Parent = modules }, { Shared = { Config = Config, Repairs = Repairs, Morph = loaded["shared/Morph"], WaitForChild = wait } })
		e.os, e.RaycastParams = { clock = function() return clock end }, { new = function() return {} end }
		e.Random = { new = function() return { NextUnitVector = function() return V3.xAxis end } end }
		e.warn = function(...) error(table.concat({ ... }, " ")) end
		local Upgrade = setfenv(assert(loadstring(UPGRADE_SOURCE, "=client/Upgrade")), e)()
		local shown -- the look that is up
		local function apply(l, instant)
			shown = l
			World.setShop(l.tier, l.decor, l.chair, l.repairs, instant)
			tools(l)
		end
		Upgrade.init({ chair = function() return chair end, free = function() return not busy end, stage = function() end, apply = apply })
		local function snapshot(): string
			local out = {}
			for _, inst in workspaceFake:GetDescendants() do
				if inst:IsA("BasePart") then
					local at, up, size = inst.CFrame.Position, inst.CFrame.UpVector, inst.Size
					table.insert(out, string.format("%s %.3f %.3f %.3f %.2f %.2f %.3f %.3f %.3f", inst.Name, at.X, at.Y, at.Z, up.X, up.Y, size.X, size.Y, size.Z))
				end
			end
			table.sort(out)
			return table.concat(out, "\n")
		end
		local function frame()
			clock += 1 / 20
			camera.CFrame, camera.FieldOfView = rig, 70
			Upgrade.update()
		end
		local function look(tier, chairId, decor, repairs, unlocks)
			return { tier = tier, chair = chairId, decor = decor or {}, repairs = repairs or {}, unlocks = unlocks or { "starter" } }
		end
		local blind = {}
		local function buy(id, before, after) -- plays all of it, true if there was a show
			rig = CF.new(Config.stylistCFrame(chair).Position + v3(0, 4.3, 0))
			apply(after, true)
			local want = snapshot()
			apply(before, true)
			local old, had, far = snapshot(), shows, 0
			Upgrade.ask(id)
			Upgrade.look(after, before)
			frame()
			if shows == had then
				assert(shown == after and not Upgrade.showing(), id .. " is not applied")
				Upgrade.done(id)
				return false
			end
			assert(not keys, "the hands are off")
			local changed, start = false, clock
			local pops = heard.upgrade or 0
			while Upgrade.showing() do
				frame()
				local elapsed = clock - start
				if elapsed < loaded["shared/Morph"].FLY + 0.2 then
					assert(pops == (heard.upgrade or 0), "popped before the camera settled")
				elseif elapsed >= 0.8 then
					assert(heard.upgrade == pops + 1, id .. " didn't pop promptly")
				end
				assert(elapsed < 1.35, id .. " took too long")
				far = math.max(far, (camera.CFrame.Position - rig.Position).Magnitude)
				changed = changed or snapshot() ~= old
			end
			if far < 0.5 then
				table.insert(blind, id .. " at chair " .. chair)
			end
			assert(changed and heard.upgrade and heard.ding and keys, id .. ": half a show")
			assert(shown == after and camera.CFrame == rig and Upgrade.done(id), id .. ": not back")
			assert(snapshot() == want, id .. " left something out of place")
			assert(not workspaceFake:FindFirstChild("UpgradeGlow"), id .. " still glows")
			return true
		end
		local seen = {}
		for i in Config.CHAIRS do
			chair = i
			for k = 2, #Config.GEAR.chair do
				assert(buy(Config.GEAR.chair[k].id, look(1, Config.GEAR.chair[k - 1].id), look(1, Config.GEAR.chair[k].id)))
			end
			for _, d in Config.DECOR do
				assert(buy(d.id, look(d.tier, "wood"), look(d.tier, "wood", { [d.id] = true })), d.id)
			end
			assert(buy("kitchen", look(1, "wood"), look(1, "wood", nil, nil, { "starter", "kitchen" })))
		end
		chair = 2
		for tier, id in { "pores", "mask", "makeup" } do
			assert(buy(id, look(tier, "wood", { plant = true }), look(tier + 1, "wood", { plant = true }, nil, { "starter", id })), id)
		end
		for _, r in Repairs.LIST do
			seen[r.id] = buy(r.id, look(1, "wood"), look(1, "wood", nil, { [r.id] = true }))
		end
		assert(seen.leak and seen.sweep and seen.windows and not seen.potholes, "repairs of what stands in the room, not of the street")
		assert(#blind == 0, "the camera found no place to see " .. table.concat(blind, ", "))
		assert(not buy("cotton", look(1, "wood"), look(1, "wood")), "a cape is seen on nobody")
		assert(not buy("mohawk", look(1, "wood"), look(1, "wood", nil, nil, { "starter", "mohawk" })), "nor is a haircut")

		busy = true
		assert(not buy("salon", look(1, "wood"), look(1, "salon")), "not under a customer")
		busy = false
		local a, b, c = look(1, "wood"), look(1, "salon"), look(1, "salon", { plant = true })
		local d = look(1, "salon", { plant = true, luckycat = true })
		local function start()
			apply(a, true)
			shows = 0
			Upgrade.ask("salon")
			Upgrade.ask("luckycat")
			Upgrade.look(b, a) -- mine, a partner's plant, mine again
			Upgrade.look(c, b)
			Upgrade.look(d, c)
			for _ = 1, 10 do
				frame()
			end
			assert(shows == 1 and shown == a, "the first is still white")
		end
		start()
		while Upgrade.showing() do
			frame()
		end
		assert(shows == 2 and shown == d and Upgrade.done("salon") and Upgrade.done("luckycat"), "one after the other")
		start()
		Upgrade.stop()
		frame()
		assert(shows == 1 and shown == d and keys and not Upgrade.showing(), "the day opens: everything is simply there")
		Upgrade.done("salon")
		Upgrade.done("luckycat")
		local want = shows
		Upgrade.look(a, d)
		assert(shown == a and shows == want, "what others bought or took along is applied at once")
		Upgrade.partner("salon") -- announced first: theirs is shown here too
		Upgrade.look(b, a)
		frame()
		assert(Upgrade.showing(), "no show for what a partner bought")
		while Upgrade.showing() do
			frame()
		end
		assert(shows == want + 1 and shown == b and keys, "and the screen comes back")
		for _, list in stations do
			for _, entry in list do
				entry.model:Destroy()
			end
		end
	end)
	check("client/Scenery: decor comes and goes, late parts, failures and overtaken builds", function()
		World.setShop(3, {})
		assert(total() == expected(3, {}), "bare tier 3")
		World.setShop(3, { plant = true, luckycat = true })
		assert(total() == expected(3, { plant = true, luckycat = true }) and hidden("Leaf") and hidden("CatHead"), "bought decor is swapped in")
		World.setShop(3, { plant = true }, "barber")
		assert(total() == expected(3, { plant = true }), "sold decor goes")
		local late = newInstance("Part")
		late.Name, late.CFrame = "BenchTop", Config.benchCFrame(2, "left")
		late.Parent = salon:FindFirstChild("Station2")
		assert(late.LocalTransparencyModifier == 1, "a part that arrived late still shows")

		count, failAt = 0, 9
		World.setShop(1, {})
		assert(total() == 0 and not hidden("Wall") and not hidden("BenchTop"), "a failed shell must leave the part room and no meshes")
		local shell = 0 -- meshes of the shell of tier 2, the props come after them
		count, failAt = 0, nil
		onBuild = function()
			shell += if salon.Parent and workspaceFake:FindFirstChild("SalonScenery") then 0 else 1
		end
		World.setShop(2, {})
		onBuild = nil
		World.setShop(1, {})
		count, failAt = 0, shell + 4 -- the second prop
		World.setShop(2, {})
		local n = total()
		assert(hidden("Wall") and n > expected(2, {}, function() return false end) and n < expected(2, {}), "the shell and the first prop stay")
		assert(not hidden("BenchTop") and not hidden("Desk"), "what has no mesh keeps its parts")
		failAt = nil
		World.setShop(2, { plant = true })
		assert(total() == expected(2, { plant = true }) and hidden("BenchTop") and hidden("Desk"), "the next decor tries again")
		for _, at in { 9, shell + 4 } do
			World.setShop(1, {})
			count, failAt, failTo = 0, at, at
			World.setShop(2, {})
			assert(total() == expected(2, {}) and hidden("BenchTop") and hidden("Desk"), "one failure in the shell or a prop is tried again")
			failAt, failTo = nil, nil
		end

		for _, at in { 3, 40 } do -- renovated again while the shell / the props are being built
			count = 0
			onBuild = function()
				if count == at then
					onBuild = nil
					World.setShop(1, {})
				end
			end
			World.setShop(4, owned(4))
			assert(total() == expected(1, {}), "an overtaken build left meshes behind: " .. total())
		end
	end)

	check("client/ToolModels: every tool in meshes and in plain parts, and they move alike", function()
		local catalogue = requireShim(find("shared/meshes/ToolData"))
		local TOOLS = catalogue.tools
		local limits = {
			safetyscissors = 640, kitchenscissors = 780, barberscissors = 780, proscissors = 780,
			hairbrush = 720, fan = 1080, leafblower = 1540, airblower = 1700,
			creamjar = 320, creamdollop = 180, maskspreader = 540, masktub = 180,
			tweezers = 640, skinvac = 280, vacwand = 1300 - 8 * 24,
			dish = 460, spray = 2500, foam = 1900, rinse = 1600, stripbox = 1600, nosestrip = 560, toothbrush = 1300, lipstick = 1000,
			blush = 950, shadow = 750, trimmer = 1350, browpencil = 960, cup = 1100, timestone = 2850,
		}
		local function load()
			local f = assert(loadstring(TOOLMODELS_SOURCE, "=client/ToolModels"))
			setfenv(f, env({ Parent = { MeshBuilder = builder, Quality = { yieldSlice = function() end }, WaitForChild = function(s, k) return s[k] end } }, { Shared = shared }))
			return f()
		end
		count, failAt = 0, nil
		local meshed = load()
		local plain = load()
		local covered = {}
		for id, t in TOOLS do
			for _, k in { "held", "bench" } do
				assert(t[k] == nil or TOOLS[t[k]], id .. "." .. k .. " is no tool")
			end
			local info = meshed.info(id)
			assert((info.grip == nil) == (table.find({ "creamjar", "masktub", "stripbox", "dish", "timestone" }, id) ~= nil), id .. " grip")
			assert(info.grip == nil or (t.pose and math.abs(info.grip.UpVector:Dot(info.grip.LookVector)) < 1e-3), id .. " grip is no frame")
			local n, tris = 0, 0
			for _, p in t.parts do
				for _, g in p.groups do
					n, tris = n + 1, tris + g[3] - g[2] + 1
				end
			end
			covered[t.set] = (covered[t.set] or 0) + tris
			assert(tris <= limits[id], id .. " has " .. tris .. " triangles")

			failAt = nil
			local a, aParts = meshed.build(id)
			count, failAt = 0, n -- the last mesh of the tool fails: all of it falls back
			local b, bParts = plain.build(id)
			assert(#a:GetChildren() == n + 1, id .. " mesh parts")
			assert(#b:GetChildren() == #t.fallback + 1, id .. " fallback parts, " .. #b:GetChildren())
			local at = CF.new(3, 4, 5) * CF.Angles(0.3, 1, -0.4)
			for name, p in t.parts do
				assert(aParts[name] and bParts[name], id .. "." .. name .. " is missing in the meshes or the fallback")
				if p.kind then
					for _, model in { a, b } do
						local part = model:FindFirstChild(name)
						local home = part:GetAttribute("Home")
						model.PrimaryPart.CFrame = at
						local M = if model == a then meshed else plain
						M.move(model, name, 0)
						local zero = if p.kind == "slide" then CF.new(V3.new(p.axis[1], p.axis[2], p.axis[3]) * p.range[1]) else CF.identity
						if p.kind == "slide" or p.range[1] == 0 then
							assert((part.CFrame.Position - (at * zero * home).Position).Magnitude < 1e-3, id .. "." .. name .. " at 0")
						end
						if p.range[2] - p.range[1] == 360 then
							M.move(model, name, 1)
							assert((part.CFrame.Position - (at * home).Position).Magnitude < 1e-3, id .. "." .. name .. " full turn")
						end
					end
				end
			end
		end
		failAt = nil
		for set, tris in covered do
			assert(tris == requireShim(find("shared/meshes/" .. set)).t, set .. " and the catalogue are from different builds")
		end
		local budget = { maskspreader = 220, vacwand = 120, hose = 24 }
		local dockTris = 0
		for id, range in catalogue.docks do
			local n = range[2] - range[1] + 1
			assert(n > 0 and n <= (budget[id] or 400), id .. " counter budget")
			dockTris += n
			if id == "hose" then continue end
			local pump = id == "vacwand"
			local model = meshed.build(if pump then "skinvac" else id)
			local entry = { model = model, id = if pump then "suction" else id, spot = CF.identity, restCF = CF.identity }
			local original = model:GetChildren()
			meshed.prepareDock(entry, id)
			assert(entry.dock and live[entry.dock] == n and entry.dock.Parent == model, id .. " never appeared on the counter")
			assert(#model:GetChildren() == (if pump then #original + 1 else 2), id .. " draws both meshes at once")
			local before = count
			for _ = 1, 2 do
				meshed.park(entry, false)
				for _, p in original do
					assert(p.Parent == model, id .. " lost " .. p.Name .. " on pickup")
				end
				assert(not entry.dock.Parent and count == before, id .. " pickup built another mesh")
				meshed.park(entry, true)
			end
			meshed.park(entry, false)
			entry.dock:Destroy()
			model:Destroy()
		end
		assert(dockTris == requireShim(find("shared/meshes/ToolDataDock")).t, "stale counter mesh")
		assert(live[meshed.hoseLink()] == 24, "missing frozen hose link")
		-- the prongs open outwards
		local m = plain.build("tweezers")
		local function tipX(amount): number
			plain.move(m, "prongA", amount)
			local x, z = 0, 0
			for _, part in m:GetChildren() do
				local p = part.CFrame.Position
				if part.Name == "prongA" and p.Z < z then
					x, z = p.X, p.Z
				end
			end
			return x
		end
		assert(tipX(0) > tipX(1) + 0.05 and tipX(1) > 0, "tweezers cross: " .. tipX(0) .. " " .. tipX(1))
	end)

	check("client/ToolDefs: tools and dishes fit their places on the benches", function()
		local siblings = { MeshBuilder = builder, Quality = { yieldSlice = function() end }, PoreStream = {}, WaitForChild = wait }
		local function load(source, name)
			siblings[name] = setfenv(assert(loadstring(source, "=client/" .. name)), env({ Parent = siblings }, { Shared = shared }))()
			return siblings[name]
		end
		shared.CustomerState = loaded["shared/CustomerState"]
		local ToolModels, ToolDefs = load(TOOLMODELS_SOURCE, "ToolModels"), load(TOOLDEFS_SOURCE, "ToolDefs")
		local catalogue = requireShim(find("shared/meshes/ToolData"))
		local function set(name) return MeshData.decode(requireShim(find("shared/meshes/" .. name))) end
		local function points(data, first, last, at, out, keep) -- all along the edges: the corners alone miss what a long flat face runs into
			for i = first, last do
				local t = data.tris[i]
				if not keep or keep(data.tags[t[1]]) then
					local a, b, c = data.positions[t[1]], data.positions[t[2]], data.positions[t[3]]
					for _, e in { { a, b }, { b, c }, { c, a } } do
						local n = math.ceil((e[2] - e[1]).Magnitude / 0.04)
						for k = 0, n - 1 do table.insert(out, at * e[1]:Lerp(e[2], k / n)) end
					end
				end
			end
			return out
		end
		local function model(id, at, out)
			local t = catalogue.tools[id]
			for _, p in t.parts do
				for _, g in p.groups do
					points(set(t.set), g[2], g[3], if p.kind then at * ToolModels.motion(p, p.rest) else at, out)
				end
			end
			return out
		end
		-- the top of the dish: how high at which distance from its middle
		local top, radius = {}, 0
		for _, p in model("dish", CF.identity, {}) do
			local r = V3.new(p.X, 0, p.Z).Magnitude
			radius = math.max(radius, r)
			if p.Y > 0.039 then table.insert(top, { r, p.Y }) end
		end
		local step, high = 0.01, {}
		for _, v in top do
			local k = math.floor(v[1] / step)
			high[k] = math.max(high[k] or 0, v[2])
		end
		local function dishTop(r, across) -- the lower of the samples either side: a hair kind, never strict
			r *= 2 * radius / across
			if r > radius then return 0 end
			local a, b = math.floor(r / step), math.floor(r / step) + 1
			while a > 0 and not high[a] do a -= 1 end
			while b < 48 and not high[b] do b += 1 end
			return math.min(high[a] or high[b], high[b] or high[a])
		end

		local bench, all, least = {}, {}, { rest = math.huge, riser = math.huge, post = math.huge, pair = math.huge, dish = math.huge }
		World.setShop(2, {})
		for _, t in Config.TOOLS do
			bench[t.view] = bench[t.view] or Config.benchCFrame(1, t.view)
			local spot = bench[t.view]:Inverse() * Config.toolCFrame(1, t)
			local def, looks = ToolDefs.def(t.id), {}
			def = def.bench or def
			local at = spot * def.rest
			if t.id == "towel" then
				local d = set("HotTowel")
				looks[1] = points(d, 1, #d.tris, at, {})
			else
				looks[1] = model(def.model, at, {})
			end
			local dock = catalogue.docks[if t.id == "suction" then "vacwand" else def.model or t.id]
			if dock then -- what lies there until it is taken
				looks[2] = {}
				if t.id == "suction" then
					for _, p in points(set("ToolDataDock"), dock[1], dock[2], CF.identity, {}) do
						table.insert(looks[2], spot * CF.new(0, 0.182, 0.545) * (p * 0.82))
					end
				else
					points(set("ToolDataDock"), dock[1], dock[2], at, looks[2])
				end
			end
			if t.id == "maskbrush" then
				looks[3] = model("masktub", spot * CF.new(0.225, 0.08, 0.16), {})
			end
			local across = if t.slot > 6 then 0.76 else 0.95
			for k, look in looks do
				local rest, wall, lo, hi = math.huge, math.huge, V3.new(1, 1, 1) * 9, V3.new(1, 1, 1) * -9
				for _, p in look do
					local q = spot:PointToObjectSpace(p)
					rest = math.min(rest, q.Y - dishTop(V3.new(q.X, 0, q.Z).Magnitude, across))
					lo, hi = V3.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z)), V3.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z))
					if t.view == "right" and t.slot <= 6 and p.Y < 0.7 then
						wall = math.min(wall, p.Z + 0.25)
					end
				end
				assert(rest > -0.004, t.id .. " sinks into its dish or the bench, " .. rest)
				assert(wall > 0.02, t.id .. " runs into the riser, " .. wall)
				least.rest, least.riser = math.min(least.rest, rest), math.min(least.riser, wall)
				table.insert(all, { id = t.id, view = t.view, slot = t.slot, points = look, lo = lo, hi = hi })
			end
			-- the dish, as World makes it
			local stand = salon:FindFirstChild("Station1"):FindFirstChild("Stand_" .. t.id)
			if stand then
				local half = stand.Size.Y / 2
				assert(stand.Size.Y <= across + 1e-6, t.id .. " has too wide a dish")
				local z = bench[t.view]:PointToObjectSpace(stand.Position).Z
				if t.slot > 6 then
					least.dish = math.min(least.dish, z - half + 1.05, -0.25 - z - half)
				elseif t.view == "right" then
					least.dish = math.min(least.dish, z - half + 0.25)
				end
			end
		end
		assert(least.dish > 0.01, "a dish hangs over the riser or runs into it")
		-- the posts of the price plates behind the back row, and of the Time Stone (Counter), as thin as they are
		for _, a in all do
			if a.view == "right" and a.slot > 6 then
				for _, p in a.points do
					for _, post in { { -2.75 + (a.slot - 7) * 1.1, -1.01, 0.03 }, { 0, -1.17, 0.03 }, { -0.55, -1.17, 0.03 } } do
						local d = math.max(math.abs(p.X - post[1]), math.abs(p.Z - post[2])) - post[3]
						assert(d > 0.01, a.id .. " runs through a post")
						least.post = math.min(least.post, d)
					end
				end
			end
		end
		for i, a in all do
			for k = i + 1, #all do
				local b = all[k]
				if a.view == b.view and a.slot ~= b.slot then
					local d = 0 -- between their boxes
					for _, axis in { "X", "Y", "Z" } do
						d = math.max(d, a.lo[axis] - b.hi[axis], b.lo[axis] - a.hi[axis])
					end
					if d < 0.05 then -- their boxes touch: the forms themselves then
						d = math.huge
						local function near(list, o)
							local out = {}
							for _, p in list do
								if p.X > o.lo.X - 0.1 and p.X < o.hi.X + 0.1 and p.Y > o.lo.Y - 0.1 and p.Y < o.hi.Y + 0.1 and p.Z > o.lo.Z - 0.1 and p.Z < o.hi.Z + 0.1 then
									table.insert(out, p)
								end
							end
							return out
						end
						local others = near(b.points, a)
						for _, p in near(a.points, b) do
							for _, q in others do d = math.min(d, (p - q).Magnitude) end
						end
					end
					assert(d > 0.02, a.id .. " touches " .. b.id .. ", " .. d)
					if d < least.pair then least.pair, least.who = d, a.id .. " and " .. b.id end
				end
			end
		end
		print(string.format("       studs to spare: tools over their dish %.3f, to the riser %.3f, to a post %.3f, between tools %.3f (%s), dishes to the riser %.3f",
			least.rest, least.riser, least.post, least.pair, least.who, least.dish))
	end)

	check("client/ToolDefs: every tool moves its parts while it is used, and lies still again after", function()
		local State = loaded["shared/CustomerState"]
		shared.CustomerState = State
		local siblings = { MeshBuilder = builder, Quality = { yieldSlice = function() end }, WaitForChild = function(s, k) return s[k] end }
		local function load(source, name)
			local f = assert(loadstring(source, "=client/" .. name))
			setfenv(f, env({ Parent = siblings }, { Shared = shared }))
			return f()
		end
		siblings.PoreStream = { dress = function() end }
		siblings.ToolModels = load(TOOLMODELS_SOURCE, "ToolModels")
		local ToolDefs = load(TOOLDEFS_SOURCE, "ToolDefs")
		local tools = {}
		for _, t in Config.TOOLS do
			table.insert(tools, { t.id, ToolDefs })
		end
		table.insert(tools, { "suction", ToolDefs, held = true }) -- the machine on the bench is another thing than its wand
		local at, DT = CF.new(3, 4, 5) * CF.Angles(0.3, 1, -0.4), 1 / 60
		local function apart(a, b): number
			return (a.Position - b.Position).Magnitude + (a.LookVector - b.LookVector).Magnitude + (a.UpVector - b.UpVector).Magnitude
		end
		for _, e in tools do
			local t, ToolDefs = Config.TOOL_BY_ID[e[1]], e[2]
			local def = ToolDefs.def(t.id)
			def = if def.bench and not e.held then def.bench else def
			assert(def and def.pose and def.grip and def.tip and def.gap and def.rest, t.id .. " is not finished")
			local filled
			local model, pieces = ToolDefs.build(t.id, e.held, function(m) filled = m end)
			assert(#model:GetChildren() > 1 and (def.model == nil or filled == model or siblings.ToolModels.ready(def.model)), t.id .. " has no parts")
			model.PrimaryPart.CFrame = at
			ToolDefs.rest(model)
			if t.id == "towel" then
				local cloth = assert(model:FindFirstChild("HotTowel"), "the hot towel has no skinned mesh")
				local lip = cloth:FindFirstChild("TowelRoot"):FindFirstChild("TowelL1")
				for _ = 1, 24 do
					model.PrimaryPart.CFrame += V3.new(0, 0.14, 0)
					ToolDefs.step(model, true, DT)
				end
				assert(apart(lip.Transform, CF.identity) > 0.1, "waving the towel did not move its lip")
				ToolDefs.rest(model)
				assert(apart(lip.Transform, CF.identity) < 1e-4, "the lip did not reset on dock")
				-- Also run the ordinary joint checks on the low-memory flap.
				siblings.ToolModels.towel = function() return nil end
				model = ToolDefs.build(t.id)
				model.PrimaryPart.CFrame = at
				ToolDefs.rest(model)
			end
			local parts, home, far = {}, {}, {}
			for name, joint in def.joints or {} do
				assert(def.play, t.id .. " has joints and no motion")
				local part = assert(model:FindFirstChild(name), t.id .. " has no part " .. name)
				parts[name], home[name], far[name] = part, part.CFrame, 0
				assert(apart(part.CFrame, at * siblings.ToolModels.motion(joint, joint.rest) * part:GetAttribute("Home")) < 1e-3, t.id .. "." .. name .. " is not at rest")
			end
			local function run(seconds: number, using: boolean): number
				local last = 0
				for _ = 1, seconds / DT do
					last = 0
					for name, part in parts do
						local before = part.CFrame
						home[name] = home[name] or before
						part.last = before
					end
					ToolDefs.step(model, using, DT)
					for name, part in parts do
						far[name] = math.max(far[name], apart(part.CFrame, home[name]))
						last = math.max(last, apart(part.CFrame, part.last))
					end
				end
				return last
			end
			run(2, true)
			for name, d in far do
				assert(d > 0.02, t.id .. "." .. name .. " does not move, " .. d)
			end
			local s = ToolDefs.state(model)
			local cut = State.CUT[t.id]
			assert(cut == nil or math.abs(s.bites - 2 * cut.beat) <= 1, t.id .. " bites " .. (s.bites or 0))
			if t.id == "airblower" then
				assert(s.blasts == 1, "one press, one blast, however long it is held")
				run(0.1, false)
				run(0.1, true)
				assert(s.blasts == 2, "and the next press fires again")
			end
			assert(run(6, false) < 1e-3 or def.idle, t.id .. " never lies still")
			if def.jaw then
				assert(s.phase == 0 and apart(parts[def.jaw].CFrame, home[def.jaw]) < 1e-3, t.id .. " does not come back to rest")
			end
			ToolDefs.rest(model)
			for name, part in parts do
				assert(apart(part.CFrame, home[name]) < 1e-3, t.id .. "." .. name .. " goes back on the bench as it was")
			end
		end
	end)
end

-- shared/Clippings on the real body: wherever and in whatever they sit, every spot finds cloth to lie on.
check("shared/Clippings: hair lands on every chair, body and cape", function()
	local MeshData, BodyPose, Chairs, Capes, Clippings = loaded["shared/MeshData"], loaded["shared/BodyPose"], loaded["shared/Chairs"], loaded["shared/Capes"], loaded["shared/Clippings"]
	local body, cape = MeshData.decode(requireShim(find("shared/meshes/BodyData"))), MeshData.decode(requireShim(find("shared/meshes/CapeData")))
	for _, c in { { "stool", "classic" }, { "stool", "classic", "towel" }, { "wood", "curvy", "cotton" }, { "salon", "broad", "striped" }, { "barber", "curvy", "silk" }, { "throne", "classic", "gold" } } do
		local b = BodyPose.shape(body, body.bones, c[2], "regular")
		local rig = BodyPose.new(b.bones, Chairs.get(c[1]), 1)
		for _ = 1, 60 do
			rig:step(1 / 30, CF.identity, "idle", nil, 0)
		end
		local layers = { { cloth = Clippings.cloth(b, false), moves = Clippings.moves(b.bones, rig.out) } }
		if c[3] then
			local over = BodyPose.shape(cape, body.bones, c[2], "regular", Capes.BY_ID[c[3]].shape)
			layers[2] = { cloth = Clippings.cloth(over, true), moves = Clippings.moves(over.bones, rig.out) }
		end
		local on = Clippings.snap(layers, function() end)
		for s, spot in Clippings.SPOTS do
			assert(on[s], table.concat(c, " ") .. ": spot " .. s .. " hangs in the air")
			local off = V2.new(on[s].p.X - spot[1], on[s].p.Z - spot[2]).Magnitude
			assert(off < 1, table.concat(c, " ") .. ": spot " .. s .. " is " .. off .. " away")
		end
	end
end)

-- client/Gait on a stand-in for CustomerView with the real body rig: in, into the chair and out again.
if GAIT_SOURCE and loaded["shared/Motion"] then
	local BodyPose, Chairs, MeshData = loaded["shared/BodyPose"], loaded["shared/Chairs"], loaded["shared/MeshData"]
	local clock, sounds, deferred = 100, {}, {}
	local shared = { Motion = loaded["shared/Motion"], WaitForChild = function(s, k) return s[k] end }
	shared.Net = { get = function() return { Op = { Parent = { GetAttribute = function() return "salon" end } } } end }
	local sfx = { play = function(name) sounds[name] = (sounds[name] or 0) + 1 end }
	local fn = assert(loadstring(GAIT_SOURCE, "=client/Gait"))
	setfenv(fn, setmetatable({
		game = { GetService = function() return { WaitForChild = function() return shared end } end },
		script = { Parent = { WaitForChild = function() return sfx end } }, require = function(m) return m end,
		os = { clock = function() return clock end }, task = { defer = function(f) table.insert(deferred, f) end },
		Vector3 = V3, CFrame = CF, Color3 = C3, Enum = { Material = {} },
		Instance = { new = function() return { Destroy = function(s) s.gone = true end } end },
	}, { __index = _G }))
	local Gait = fn()
	local mesh = MeshData.decode(find("shared/meshes/BodyData") and requireShim(find("shared/meshes/BodyData")))
	local bones = mesh.bones
	do -- the trousers are one closed shell: nothing fills them when somebody stands up
		local edges = {}
		for _, t in mesh.tris do
			if mesh.tags[t[1]] == "pants" then
				for k = 1, 3 do
					local a, b = t[k], t[k % 3 + 1]
					local key = math.min(a, b) * 1e5 + math.max(a, b)
					edges[key] = (edges[key] or 0) + 1
				end
			end
		end
		assert(next(edges), "no trousers")
		for _, n in edges do
			assert(n == 2, "hole in the trousers")
		end
	end
	local function customer()
		local view = { chair = 1, personality = "vip", spin = 0, spinV = 0, bones = { { tr = V3.zero }, { tr = V3.zero }, { tr = V3.zero } }, iChest = 1, iNeck = 2, iHead = 3, headC = V3.zero, cf = CF.new(), impulses = 0 }
		view.body = { rig = BodyPose.new(bones, Chairs.get("salon"), 1), setOut = function(b, bare) b.bare = bare end }
		function view._impulse() view.impulses += 1 end
		function view.headPosition() return V3.zero end
		function view.lookAt() end
		function view.express() end
		function view._frame(v)
			if v.motion then
				v.motion:step(v)
				v.spin = if v.motion then v.motion.spin else 0
			end
			local out = v.body.rig:step(1 / 60, CF.new(), "idle")
			assert(out.FootR.Position.X == out.FootR.Position.X, "a leg came undone")
		end
		return view
	end
	local function run(view, seconds)
		for _ = 1, seconds * 60 do
			clock += 1 / 60
			view:_frame()
		end
	end
	check("client/Gait: in line, in, seated, out", function()
		local M = shared.Motion
		local view = customer()
		Gait.wait(view, 1)
		run(view, 20)
		assert(view.motion.root and view.body.bare and view.motion.sits == "high_wood", "sitting outside, no cape")
		Gait.arrive(view, 0, 1)
		run(view, 3)
		assert(view.body.bare and view.motion.sits == "salon", "on the way")
		run(view, M.QUEUE - 2.9)
		assert(view.motion == nil and view.body.rig.free == nil and not view.body.bare, "sitting, cape on")
		assert(view.impulses == 1 and sounds.boing == 1 and sounds.drop > 8, "a plop and footsteps")
		local gone = 0
		Gait.leave(view, true, function() gone += 1 end)
		run(view, M.OUT + 1)
		assert(#deferred == 1 and view.body.bare and view.motion.root.Position.Z < -18, "out by the door, once")
		deferred[1]()
		local late = customer()
		Gait.arrive(late, M.IN - 0.2)
		assert(late.motion.landed == nil and late.motion.o.landed and late.impulses == 0, "a late joiner finds them in the chair")
		Gait.arrive(customer(), M.IN + 1)
		local hurried = customer() -- the VIP's entrance is skipped
		Gait.arrive(hurried, 0)
		run(hurried, 2)
		Gait.finish(hurried)
		assert(hurried.motion == nil and hurried.spin == 0 and hurried.body.rig.free == nil and not hurried.body.bare, "sitting at once, cape on")
		Gait.finish(hurried)
		local away = customer()
		Gait.wait(away, 2)
		Gait.leave(away, false, function() gone += 1 end)
		assert(gone == 2, "whoever never sat down is just gone")
	end)
end

check("client/Reactions: replacing customers releases old views and keeps the live reaction", function()
	local shared = { Net = { get = function() return {} end } }
	local player = { LocalPlayer = { UserId = 1 } }
	function shared:WaitForChild(name)
		return self[name] or loaded["shared/" .. name]
	end
	local fn = assert(loadstring(CLIENT_REACTIONS_SOURCE, "=client/Reactions"))
	setfenv(fn, setmetatable({
		game = { GetService = function(_, name)
			return if name == "Players" then player else { WaitForChild = function() return shared end }
		end },
		script = { Parent = { WaitForChild = function() return { init = function() end } end } },
		require = function(m) return m end,
	}, { __index = makeEnv(root) }))
	local reactions, views, seen = fn(), {}, setmetatable({}, { __mode = "k" })
	reactions.init(views)
	for _ = 1, 100 do
		views[1] = { state = {}, headPosition = function() return V3.zero end }
		reactions.frame(1 / 30, { chair = 1 })
		seen[views[1]] = true
	end
	local callback = assert(views[1].onTargets)
	collectgarbage("collect")
	collectgarbage("collect")
	reactions.frame(1 / 30, { chair = 1 })
	assert(views[1].onTargets == callback and seen[views[1]], "active customer lost their reaction")
	local count = 0
	for _ in seen do count += 1 end
	assert(count == 1, tostring(count - 1) .. " old customers still reachable")
end)

-- client/Grip and client/Hands on the real head and gloves: each hand takes hold everywhere, tilts, lets go, and a partner sees it.
if GRIP_SOURCE and loaded["shared/HeadGrip"] and MeshData then
	check("client/Grip: both hands hold the head, tilt it, let go, and a partner sees it", function()
		local G, Config = loaded["shared/HeadGrip"], loaded["shared/Config"]
		local clock = 100
		local eye = Config.CHAIRS[1] * Config.EYE
		local camera = { CFrame = eye, ViewportSize = V2.new(1600, 900), FieldOfView = 70 }
		local input = { pointer = V2.new(800, 450), haptic = function() end, inPlay = function() return true end }
		local players, instances = {}, {}
		local fakes = {
			CameraRig = { eyeCFrame = function() return eye end, turning = function() return false end, chair = function() return 1 end },
			Quality = { get = function() return "sim" end }, Input = input, Sfx = { play = function() end }, MeshBuilder = { build = function() return nil end },
		}
		local shared = find("shared")
		local function client(source, name)
			local fn = assert(loadstring(source, name))
			setfenv(fn, setmetatable({
				game = { GetService = function(_, name) return if name == "Players" then players else { WaitForChild = function() return shared end } end },
				script = { Parent = { WaitForChild = function(_, module) return fakes[module] end } },
				require = function(m) return if getmetatable(m) == Node then requireShim(m) else m end,
				workspace = { CurrentCamera = camera },
				Instance = { new = function(class)
					local inst = { Destroy = function(self) self.gone = true end, GetDescendants = function() return {} end }
					instances[class] = inst
					return inst
				end },
				Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, item) return item end }) end }),
				os = { clock = function() return clock end },
			}, { __index = makeEnv(root) }))
			return fn()
		end
		local Hands = client(HANDS_SOURCE, "=client/Hands")
		fakes.Hands = Hands
		local function swing(id: string?): number -- how far the elbow goes after the same quick wave
			Hands.event(id)
			local hand, most = Hands.new(false), 0
			for i = 1, 60 do
				hand.tp = V3.new(if i % 20 < 10 then -1 else 1, 0, -3)
				Hands.step(hand, 1 / 60, true)
				most = math.max(most, hand.sway.Magnitude)
			end
			Hands.event(nil)
			return most
		end
		local usual, floppy = swing(nil), swing("elbows")
		assert(usual > 0 and floppy > usual * 1.45 and floppy < usual * 1.55 and Hands.floppy == 1, "elbows: arms swing half as far again")
		local Grip = client(GRIP_SOURCE, "=client/Grip")
		-- Check the narrow brush on both real glove rigs. At the goal pose the centres
		-- of the fingers sit about a finger radius outside the shaft, on opposite sides.
		fakes.PoreStream = {}
		fakes.ToolModels = client(TOOLMODELS_SOURCE, "=client/ToolModels")
		local defs = client(TOOLDEFS_SOURCE, "=client/ToolDefs")
		local brush = defs.def("hairbrush")
		for _, left in { false, true } do
			local hand = Hands.new(left)
			-- Change tools on the same glove, as on the wash card. The point the
			-- player aims with must coincide with the rendered tip at rest.
			local function equip(id)
				local def = defs.def(id)
				hand.pose = def.pose
				Hands.attachTool(hand, nil, def.grip)
				local tip = Hands.workOffset(hand, nil, def.tip)
				hand.boneWorld = hand.rig.fk[hand.pose]
				assert((Hands.toolCFrame(hand) * def.tip - tip).Magnitude < 1e-4, id .. " aim misses the tip")
			end
			equip("foam")
			equip("rinse")
			equip("hairbrush")
			local cf = Hands.gripCFrame(hand)
			for _, name in { "Index2", "Index3", "Middle2", "Middle3", "Ring2", "Ring3", "Thumb2", "Thumb3" } do
				local p = cf:PointToObjectSpace(hand.boneWorld[name].Position)
				local radius = math.sqrt(p.X ^ 2 + p.Y ^ 2)
				assert(radius > 0.15 and radius < 0.25 and p.Z > -0.26 and p.Z < 0.38, name .. " misses the shaft")
				assert((p.X > 0) == (left == (string.sub(name, 1, 5) == "Thumb")), name .. " is on the wrong side")
			end
			local wire = Hands.encode(1, 1, 0, { { cf = cf, left = left, pose = hand.pose } })
			assert(Hands.decode(wire).hands[1].pose == brush.pose, "a partner sees the brush grip")
			hand.boneWorld = {}
			Hands.setTarget(hand, eye * CF.new(1, -1, -2), eye.Position)
			Hands.calm(hand)
			local hit = { pos = eye * v3(0, 0, -4), normal = -eye.LookVector }
			Hands.step(hand, 1/60, true, { hit = hit, v = eye.RightVector * 25 })
			assert((Hands.palmPosition(hand) - hit.pos).Magnitude < 0.03, "the palm lands before hitstop")
		end
		local fuss = {}
		Grip.init(function(_, kind)
			table.insert(fuss, kind)
		end)

		local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
		local P, bones, at = head.positions, {}, {}
		for i, b in head.bones do
			bones[i], at[b.name] = { pos = b.position, xr = V3.zero }, i
		end
		local view = {
			chair = 1, personality = "ticklish", spin = 0, state = { spin = 0, slaps = 0 }, order = { react = { served = 5 } }, cf = Config.CHAIRS[1],
			iNeck = at.Neck, iHead = at.Head, iJaw = at.Jaw, bones = bones, dom = {}, headC = v3(0, 3.05, -0.05),
			express = function() end, hairDepth = function() return 0 end, setHeld = function(self, tilt) self.heldTilt = tilt end,
		}
		function view._world(self, i) -- the head turns about the neck
			local t, neck = self.heldTilt or V3.zero, bones[at.Neck].pos
			return if i == at.Head or i == at.Jaw then self.cf * CF.new(neck) * CF.Angles(t.X, t.Y, t.Z) * CF.new(-neck) else self.cf
		end
		function view.headPosition(self) return self:_world(self.iHead) * self.headC end
		function view.raycast(self, from, dir)
			local world = self:_world(self.iHead)
			local o, d, best, hit = world:PointToObjectSpace(from), world:VectorToObjectSpace(dir.Unit), math.huge, nil
			for _, t in head.tris do
				local a, b, c = P[t[1]], P[t[2]], P[t[3]]
				local e1, e2 = b - a, c - a
				local h = d:Cross(e2)
				local det = e1:Dot(h)
				if det > 1e-9 then -- (front faces only)
					local s = o - a
					local u, q = s:Dot(h) / det, s:Cross(e1)
					local w, k = d:Dot(q) / det, e2:Dot(q) / det
					if u >= 0 and w >= 0 and u + w <= 1 and k > 0 and k < best then
						best, hit = k, { pos = world * (o + d * k), normal = world:VectorToWorldSpace(e1:Cross(e2).Unit), vertex = t[1], tag = head.tags[t[1]] }
					end
				end
			end
			return hit
		end
		local views, hands = { view }, { right = Hands.new(false), left = Hands.new(true) }
		local seatedView = function(chair) return views[chair] end
		local function run(seconds, list)
			for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
				clock += 1 / 60
				Grip.frame(1 / 60, list or hands, views, seatedView)
				for _, h in list or hands do
					if not h.initialized then
						Hands.setTarget(h, eye * CF.new(0, -1, -2), eye.Position)
					end
					Hands.step(h, 1 / 60, false)
				end
			end
		end
		-- how far a point is off the skin (+ = outside), by the nearest vertices
		local function off(p)
			local q, near, best = view:_world(view.iHead):PointToObjectSpace(p), nil, math.huge
			for v, a in P do
				local d = (a - q).Magnitude
				if d < best and head.tags[v] ~= "mouth" and not string.find(head.tags[v], "^t[oe]") then
					near, best = v, d
				end
			end
			return (q - P[near]):Dot(head.normals[near])
		end

		local spots = { crown = false, forehead = v3(0, 0.6, -1), cheek = v3(0.8, -0.2, -0.7), side = v3(-1, 0.2, 0), chin = v3(0, -0.85, -0.9), back = v3(0, 0.2, 1) }
		for name, h in hands do
			for spot, dir in spots do
				local hit = if dir then view:raycast(view:headPosition() + view.cf:VectorToWorldSpace(dir.Unit * 2.6), view.cf:VectorToWorldSpace(-dir)) else nil
				assert((hit ~= nil or not dir) and Grip.take(h, view, hit), spot .. ": nothing to hold")
				run(0.05)
				assert(view.heldTilt == nil, "the head is not held before the hand is there")
				run(0.05)
				assert(view.heldTilt and h.glue > 0.99, "a local glove takes hold within a tenth of a second")
				run(1)
				assert(view.heldTilt and h.glue == 1, spot .. ": the hand never arrived")
				local palm = off(Hands.palmPosition(h))
				assert(palm > -0.15 and palm < 0.2, `{name} hand on the {spot}: the palm is {palm} off the skin`)
				for _, tip in { "IndexTip", "MiddleTip", "ThumbTip" } do
					local d = off(Hands.attachment(h, tip))
					assert(d > -0.2 and d < 0.3, `{name} hand on the {spot}: {tip} is {d} off the skin`)
				end
				Grip.release(h)
				run(0.02)
				assert(view.heldTilt == nil and h.grip == nil, "let go")
			end
		end

		-- grab the chin, drag it to the side, take the finger off the button: it stays there, on the hand
		local h = hands.left
		local function chin()
			Grip.take(h, view, view:raycast(view:headPosition() + view.cf:VectorToWorldSpace(spots.chin * 2.5), view.cf:VectorToWorldSpace(-spots.chin)))
			run(1)
		end
		local function drag(pixels, seconds)
			local steps = seconds * 60
			for i = 1, steps do
				input.pointer = V2.new(800 + pixels * i / steps, 450)
				if h.grip and Grip.press(h, true, 1 / 60) == "drag" then
					Grip.steer(h, 1 / 60)
				end
				run(0.01)
			end
			Grip.press(h, false, 1 / 60)
		end
		chin()
		local before = Hands.palmPosition(h)
		drag(150, 0.6)
		local tilt = h.grip.tilt
		run(0.5)
		local moved = (Hands.palmPosition(h) - before):Dot(eye.RightVector)
		assert(moved > 0.2 and math.abs(tilt.Y) > math.abs(tilt.Z), `the chin dragged to the camera's right goes there: {moved}, {tilt}`)
		assert(#fuss == 0, "gently: no complaint")
		run(1)
		assert(h.grip.tilt == tilt and view.heldTilt == tilt, "the tilt stays when the button comes up")
		assert(math.abs(off(Hands.palmPosition(h))) < 0.2, "the hand rides the tilted head")

		-- what a partner gets
		local sent = Hands.encode(1, 1, 0.5, { { cf = h.target, pose = h.pose, left = true, hold = h.grip }, { cf = hands.right.target, pose = "rest_open", left = false } })
		-- A mesh build can yield across the next packet and a switch of salon.
		local build, builds = fakes.MeshBuilder.build, 0
		fakes.MeshBuilder.build = function()
			builds += 1
			if builds == 1 then
				coroutine.yield()
			end
		end
		local first = coroutine.create(Hands.receive)
		assert(coroutine.resume(first, 8, sent) and coroutine.status(first) == "suspended")
		Hands.receive(8, sent)
		Hands.removeRemote(8)
		assert(coroutine.resume(first))
		assert(#Hands.remoteList() == 0 and builds == 1, "one build, no ghost hands after leaving")
		fakes.MeshBuilder.build = build
		local mine = view.heldTilt
		Grip.release(h)
		run(0.02)
		Hands.receive(7, sent)
		Grip.frame(1 / 60, hands, views, seatedView)
		for _ = 1, 60 do
			clock += 1 / 60
			Grip.frame(1 / 60, hands, views, seatedView)
			Hands.updateRemotes(1 / 60)
		end
		assert(view.heldTilt and (view.heldTilt - mine).Magnitude < 0.03, "a partner sees the same tilt")
		for _, r in Hands.remoteList() do
			assert((r.grip ~= nil) == r.left, "in the same hand")
		end
		run(2)
		assert(view.heldTilt == nil, "a partner who went silent does not hold on for ever")

		-- the fringe: either hand takes it at the forehead and brings it up; the brows stay free; everything lets go of it
		assert(not Grip.fringe(h, view), "no hair, nothing to hold")
		local knot, hem = v3(0, 4.35, -0.35), v3(0, 3.75, -1.15)
		view.hair = { swing = { w = 0 }, press = function() end, fringe = function() return knot, v3(0, 0.95, -0.3).Unit, hem end, hold = function(self, on) self.swing.w = if on then math.min(1, self.swing.w + 0.05) else 0 end }
		for name, hand in hands do
			local function fist() return view:_world(view.iHead):PointToObjectSpace(Hands.gripCFrame(hand).Position) end
			assert(Grip.fringe(hand, view) and view.hair.swing.w == 0, "the hair waits for the hand")
			run(0.05)
			assert(view.hair.swing.w == 0, "still on the way")
			run(1.5)
			assert(view.hair.swing.w == 1 and view.heldTilt == V3.zero and (fist() - knot).Magnitude < 0.12, `{name} hand: the fist is {(fist() - knot).Magnitude} off the hair`)
			for _, b in { "Wrist", "Palm", "Index3", "Ring3", "Thumb3" } do
				local at = view:_world(view.iHead):PointToObjectSpace(hand.boneWorld[b].Position)
				assert(at.Y > 4, `{name} hand: {b} hangs over the brows at {at.Y}`)
			end
			local side = (hand.boneWorld.Wrist.Position - Hands.gripCFrame(hand).Position):Dot(eye.RightVector)
			assert(side * (if hand.left then -1 else 1) > 0.3, "the arm comes from its own side")
			view.state.spin = math.pi / 2
			run(0.02)
			view.state.spin = 0
			run(0.02)
			assert(hand.grip == nil and view.hair.swing.w == 0, "turning the chair lets go")
			Grip.fringe(hand, view)
			run(1)
			local wire = Hands.encode(1, 1, 0.5, { { cf = hand.target, pose = hand.pose, left = hand.left, hold = hand.grip }, { cf = eye, pose = "rest_open", left = not hand.left } })
			Grip.release(hand)
			run(0.02)
			assert(view.hair.swing.w == 0, "let go")
			local function partner(seconds)
				for _ = 1, seconds * 60 do
					clock += 1 / 60
					Grip.frame(1 / 60, hands, views, seatedView)
					Hands.updateRemotes(1 / 60)
				end
			end
			Hands.receive(7, wire)
			partner(1.5)
			assert(view.hair.swing.w == 1, "a partner sees it")
			for _, r in Hands.remoteList() do
				assert((r.grip ~= nil and r.grip.fringe == true) == (r.left == hand.left), "in the same hand")
			end
			Hands.removeRemote(7)
			partner(0.05)
			assert(view.hair.swing.w == 0, "a partner who leaves the game lets go too")
		end
		view.hair = nil

		-- limits: a slap, a yank, a pull far past the end, and a customer who has had enough. None of them takes the hand off
		chin()
		view.state.slaps += 1
		run(0.02)
		assert(h.grip and view.heldTilt, "a slap leaves the holding hand where it is")
		drag(260, 0.05)
		assert(fuss[1] == "yank", "a yank: they complain")
		Grip.release(h)
		table.clear(fuss)
		chin()
		drag(790, 1.5)
		assert(h.grip and select(2, G.limit(h.grip.tilt)) <= 1 + 1e-6, "pulled much too far: the neck stops, the hand stays")
		table.clear(fuss)
		chin()
		drag(330, 1)
		local _, far = G.limit(h.grip.tilt)
		assert(far <= 1 + 1e-6 and far > 0.9, "never past the limit: " .. far)
		run(G.FUSS.ticklish + G.WRIGGLE + 1)
		assert(h.grip and fuss[1] == "wriggle" and h.grip.tilt.Magnitude < 0.1, "ticklish and bent for long: warns, then sits up straight in the hand")
		Grip.release(h)
		assert(Grip.take(h, view, "chin") and h.grip.point.Y < -0.55 and h.grip.point.Z < -0.3, "the chin is found without pointing at it")
		run(1)
		view.personality = "chill"
		chin()
		run(30)
		assert(h.grip, "a calm one in a comfortable grip stays")
		views[1] = nil
		run(0.02)
		assert(h.grip == nil, "a customer who leaves is let go")

		-- Simulate a yielding MeshBuilder. A burst of packets still owns just two hands.
		local new, built, freed = Hands.new, 0, 0
		Hands.new = function(...)
			local hand = new(...)
			built += 1
			hand.mesh = { mesh = { Destroy = function() freed += 1 end } }
			coroutine.yield()
			return hand
		end
		local build = coroutine.wrap(Hands.receive)
		build(8, sent)
		local last = Hands.encode(2, 1, 0, { { cf = eye, left = true }, { cf = eye, left = false } })
		for _ = 1, 5 do
			coroutine.wrap(Hands.receive)(8, last)
		end
		build()
		Hands.updateRemotes(1 / 30)
		assert(built == 2 and #Hands.remoteList() == 0, "no duplicate or partial pairs")
		build()
		assert(#Hands.remoteList() == 2 and Hands.remoteList()[1].chair == 2, "latest packet wins")
		local late = coroutine.wrap(Hands.receive)
		late(9, sent)
		late()
		Hands.pruneRemotes(function(id) return id == 8 end)
		late()
		assert(freed == 2 and #Hands.remoteList() == 2, "discard both halves of a cancelled build")
		Hands.pruneRemotes()
		assert(freed == built and #Hands.remoteList() == 0, "changing salons frees every glove")
		Hands.new = new

		-- The default face works even without an avatar service. Fade the decal along with the head.
		Hands.receive(-1, sent, nil, 3)
		local smile = instances.Decal
		local face = smile.Parent
		local farSide = face.CFrame.Position * 2 - eye.Position
		Hands.updateRemotes(1/60, farSide)
		assert(smile.LocalTransparencyModifier > 0 and smile.LocalTransparencyModifier == face.LocalTransparencyModifier)
		local remote = Hands.remoteList()[1]
		assert(remote.seat == 3)
		for _ = 1, 15 do Hands.updateRemotes(1/60, Hands.palmPosition(remote)) end
		assert(remote.ghost > 0.6, "the obstructing glove fades")
		for _ = 1, 40 do Hands.updateRemotes(1/60) end
		assert(smile.LocalTransparencyModifier == 0 and remote.ghost == 0, "solid again")
		Hands.pruneRemotes()
		assert(face.gone, "the fallback leaves with its gloves")

		local function fake(class)
			return { Destroy = function(self) self.gone = true end, IsA = function(_, name) return class == name end }
		end
		local rig, real = fake("Model"), fake("BasePart")
		local controls, decal, joint = fake("FaceControls"), fake("Decal"), fake("AnimationConstraint")
		real.Size, real.Transparency = v3(1, 1, 1), 0
		function real:GetChildren() return { controls, decal, joint } end
		function rig:FindFirstChild(name) return if name == "Head" then real else nil end
		local hair, handle = fake("Accessory"), fake("BasePart") -- what is worn on the head comes with it
		local hat, crown = fake("Attachment"), fake("Attachment")
		hat.Name, crown.Name, hat.CFrame, crown.CFrame = "HairAttachment", "HairAttachment", CF.identity, CF.identity
		function hair:FindFirstChild(name) return if name == "Handle" then handle else nil end
		function handle:GetChildren() return { crown } end
		function real:FindFirstChild(name) return if name == hat.Name then hat else nil end
		function rig:GetChildren() return { hair } end
		function players:CreateHumanoidModelFromUserIdAsync()
			coroutine.yield()
			return rig
		end
		local loading = coroutine.wrap(Hands.receive)
		loading(22, sent)
		Hands.pruneRemotes()
		loading()
		assert(rig.gone and not real.Parent and #Hands.remoteList() == 0, "a late avatar cannot follow us to another salon")
		function players:CreateHumanoidModelFromUserIdAsync() return rig end
		Hands.receive(22, sent)
		assert(real.Parent and real.Anchored and real.CanQuery == false and joint.gone and not controls.gone and not decal.gone)
		assert(handle.Parent == real and handle.CanQuery == false and not handle.Anchored, "the hair stays on the head")
		Hands.pruneRemotes()
		assert(real.gone, "the real head leaves too")
	end)
end

check("client/HudData: a picture of every haircut, hairstyle, beard and pair of glasses a portrait can ask for", function()
	local Looks, Orders = requireShim(find("shared/Looks")), requireShim(find("shared/Orders"))
	local pictures = {}
	for _, source in HUDDATA_SOURCES do
		for name, d in assert(loadstring(source))() do
			pictures[name] = d
		end
	end
	local want = { skin_front = true, eyes_front = true, iris_front = true, lips_front = true, lids_front = true, brow_front = true }
	for style in Orders.STYLES do
		want["hair_" .. style .. "_front"] = true
	end
	for _, style in Looks.HAIR do
		want["own_" .. style .. "_front"] = true
	end
	for seed = 1, 400 do
		local t = Looks.get(seed)
		if t.beard then
			want["beard_" .. t.beard .. "_front"] = true
		end
		if t.glasses then
			want["glasses_" .. t.glasses.kind .. "_front"] = true
		end
	end
	for name in want do
		local d = assert(pictures[name], "not drawn: " .. name .. " (tools/hud/heads.py, pack.py)")
		assert(d.x and d.y and d.x + d.w <= 224 and d.y + d.h <= 224, name .. " reaches out of the portrait")
	end
end)
check("client/Music: a boombox's song plays instead of the salon's, unless it is switched off here or will not load", function()
	local Config, clock, loop = loaded["shared/Config"], 0, nil
	local audio = { Play = function() end, Stop = function(p) p.Asset = nil end }
	local modules = { Config = Config, Repairs = { decode = function() return {} end }, Net = { get = function() return { Shop = { OnClientEvent = { Connect = function() end } } } end }, Sfx = { loop = function() end, loopLevel = function() end, getMaster = function() return 1 end } }
	local place = { WaitForChild = function(p, name) return modules[name] or p end, GetAttribute = function() end, GetAttributeChangedSignal = function() return { Connect = function() end } end }
	local fn = assert(loadstring(MUSIC_SOURCE, "=client/Music"))
	setfenv(fn, setmetatable({
		game = { GetService = function() return place end },
		script = { Parent = place }, workspace = { WaitForChild = function() return place end, Salon = place },
		require = function(m) return m end,
		Instance = { new = function(class) return if class == "AudioPlayer" then audio else {} end },
		os = { clock = function() return clock end },
		task = { spawn = function(f) loop = coroutine.create(f); assert(coroutine.resume(loop)) end, wait = function() coroutine.yield() end },
	}, { __index = getfenv() }))
	local Music, failed = fn(), 0
	local music
	local function run(seconds: number)
		for _ = 1, seconds do
			clock += 1
			assert(coroutine.resume(music))
		end
	end
	local function plays(id): boolean
		return audio.Asset == "rbxassetid://" .. id
	end
	local function fail()
		failed += 1
	end
	Music.profile({ unlocked = { starter = true } })
	music = loop -- (the last thing `start` spawns)
	run(1)
	local dump, clean = Config.SFX.music_dump, Config.SFX.music_clean
	assert(plays(dump), "the salon's own")
	Music.song(123456, fail)
	run(5)
	audio.IsReady = true
	run(200)
	Music.setTier(2)
	assert(plays(123456) and failed == 0, "the song, on and on, whatever the shop turns into")
	Music.set({ boombox = false })
	run(1)
	assert(plays(clean), "switched off here: the music of the shop as it is now")
	Music.set({})
	run(1)
	assert(plays(123456), "and on again")
	Music.song(nil)
	run(1)
	assert(plays(clean), "taken off")
	audio.IsReady = false
	Music.song(654321, fail)
	run(10)
	assert(plays(654321) and failed == 0, "it gets time to load")
	run(10)
	assert(plays(clean) and failed == 1, "it does not: said once, and the salon's music again")
	audio.IsReady = true
	Music.song(111, fail)
	run(1)
	Music.pick("music_dump")
	run(1)
	assert(plays(dump), "a song's PLAY key beats the boombox")
end)
-- client/Gesture on the real gloves: every sign comes up beside the head and the glove goes back, a tool is tucked away, pokes land.
if GESTURE_SOURCE and loaded["shared/Gestures"] then
	check("client/Gesture: signs come up and go down, tools are tucked away, the finger pokes", function()
		local Gestures, Config = loaded["shared/Gestures"], loaded["shared/Config"]
		local clock, eye = 100, Config.CHAIRS[1] * Config.EYE
		local camera = { CFrame = eye * CF.new(0, 0, 1.6), ViewportSize = V2.new(1600, 900), FieldOfView = 70 }
		local told, poked, owns = {}, {}, true
		local ui = setmetatable({ C = {}, F = {} }, { __index = function() return function() return { Enabled = false } end end })
		local fakes = {
			CameraRig = { eyeCFrame = function() return eye end, turning = function() return false end, chair = function() return 1 end, back = function() return 1.6 end, view = function() return "front" end, revealing = function() return false end },
			Quality = { get = function() return "sim" end }, MeshBuilder = { build = function() return nil end }, Ui = ui,
			ToolDefs = { step = function() end },
			PassKeys = { has = function() return owns end, price = function() return 99 end, offered = function() end, buy = function(key) table.insert(told, key) end },
			Reactions = { sign = function(_, id) table.insert(told, id) end, poke = function(_, zone) table.insert(poked, zone) end },
		}
		local shared = find("shared")
		local function client(source, name)
			local fn = assert(loadstring(source, name))
			setfenv(fn, setmetatable({
				game = { GetService = function() return { WaitForChild = function() return shared end, LocalPlayer = { WaitForChild = function() end } } end },
				script = { Parent = { WaitForChild = function(_, module) return fakes[module] end } },
				require = function(m) return if getmetatable(m) == Node then requireShim(m) else m end,
				workspace = { CurrentCamera = camera },
				Instance = { new = function() return { Destroy = function() end } end },
				Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, item) return item end }) end }),
				os = { clock = function() return clock end },
				task = { delay = function() end },
			}, { __index = makeEnv(root) }))
			return fn()
		end
		local Hands = client(HANDS_SOURCE, "=client/Hands")
		fakes.Hands = Hands
		local Gesture = client(string.gsub(GESTURE_SOURCE, "local function draw%(%)", "Gesture.strike = strike\nlocal function draw()"), "=client/Gesture")
		assert(Hands.POSE_NAMES[14] == "grip_head", "the old poses keep their numbers on the net")
		local seat = Config.CHAIRS[1]
		local head = seat * V3.new(0, 3.05, -0.05)
		local view = { cf = seat, iHead = 1, lookAt = function() end, headPosition = function() return head end, _invOf = function() return seat:Inverse() end }
		local hands = { right = Hands.new(false), left = Hands.new(true) }
		Gesture.init({ hands = hands, active = function() return hands.right end, view = function() return view end, before = function() return true end })
		local rest = { right = eye * CF.new(0.6, -0.9, -2.6), left = eye * CF.new(-1.6, -1.7, -2) }
		Hands.setObstacle(head, 0.72)
		local function run(seconds, each)
			for _ = 1, seconds * 60 do
				clock += 1 / 60
				if hands.right.sign == nil then
					Hands.setTarget(hands.right, rest.right, eye.Position)
				elseif each then
					each()
				end
				Gesture.frame(1 / 60)
				for _, h in hands do
					Hands.step(h, 1 / 60, false)
					assert(h.vel.Magnitude < 20, "fast enough for a slap")
				end
			end
		end
		Hands.setTarget(hands.left, rest.left, eye.Position)
		run(1)
		local function tuck(h)
			local p = { LocalTransparencyModifier = 0, IsA = function() return true end }
			h.held, h.tool = {}, { GetDescendants = function() return { p } end, PivotTo = function() end, GetPivot = function() return h.cf end }
			return p
		end
		for _, g in Gestures.LIST do
			if g.aims then
				continue
			end
			table.clear(told)
			Gesture.strike(g.id)
			assert(hands.left.sign == g and (hands.right.sign ~= nil) == (g.both == true), g.id .. ": the free hand makes it, the heart takes both")
			run(1.2)
			local decoded = Hands.decode(Hands.encode(1, 1, 0, { { cf = hands.left.target, pose = hands.left.pose, left = true } }))
			assert(decoded.hands[1].pose == "sign_" .. g.id, "a partner sees it")
			for _, h in hands do
				if h.sign then
					assert((h.cf.Position - h.target.Position).Magnitude < 0.25, g.id .. " never comes up")
					assert((Hands.attachment(h, "IndexTip") - head).Magnitude > 1.1 and (Hands.palmPosition(h) - head).Magnitude > 1.1, g.id .. " touches the customer")
				end
			end
			assert(#told == 1 and told[1] == g.id, "the customer is told once")
			run(2)
			assert(not hands.left.sign and (hands.left.cf.Position - rest.left.Position).Magnitude < 0.1, g.id .. ": the glove goes back where it was")
		end

		hands.left.grip, hands.left.glue = {}, 0 -- it holds the head: the hand with the tool makes the sign
		local part = tuck(hands.right)
		Gesture.strike("peace")
		assert(hands.right.sign and not hands.left.sign, "a hand on the head stays there")
		Gesture.frame(1)
		assert(part.LocalTransparencyModifier > 0.9, "the tool is tucked away")
		Gesture.stop()
		assert(part.LocalTransparencyModifier == 0 and hands.right.held, "...and still in the hand after")
		hands.right.held, hands.right.tool, hands.left.grip = nil, nil, nil

		local dir = head + seat:VectorToWorldSpace(V3.new(0.4, -0.2, -0.8)) - camera.CFrame.Position
		local hit = { pos = head + seat:VectorToWorldSpace(V3.new(0.4, -0.2, -0.8)), normal = seat.LookVector, tag = "face" }
		local press = false
		local function aim()
			Gesture.aim(hands.right, view, hit, camera.CFrame.Position, dir, press, 1 / 60)
			press = false
		end
		Gesture.strike("point")
		run(1, aim)
		assert(#poked == 0 and (Hands.attachment(hands.right, "IndexTip") - hit.pos).Magnitude < 0.5, "the finger waits over the spot")
		press = true
		run(1, aim)
		assert(#poked == 1 and poked[1] == "cheek", "one press, one poke")
		hit.tag, press = "torso", true
		run(1, aim)
		assert(#poked == 1, "nowhere to poke there")
		run(Gestures.AIM_HOLD, aim)
		assert(not hands.right.sign, "after a while the finger goes down by itself")

		owns = false
		table.clear(told)
		Gesture.strike("heart")
		assert(told[1] == "handSigns" and not hands.left.sign and not hands.right.sign, "a paid sign offers the pass instead")
	end)
end

-- client/Fx and client/FxRewind (tools/art/fx_fakes.luau): every effect with uploaded images, with drawn ones, and with neither.
if FX_SOURCES then
	local T = { Vector3 = V3, Vector2 = V2, CFrame = CF, Color3 = C3 }
	local function world(opts)
		return setfenv(assert(loadstring(FX_SOURCES.fakes, "=fx_fakes")), getfenv())()(T, FX_SOURCES, opts)
	end
	local services = setfenv(assert(loadstring(SERVICE_SOURCES.tests, "=service_feedback")), makeEnv(root))
	services(SERVICE_SOURCES, check, loaded, world)
	check("client/Fx: every kind flies and lands, on emitters or drawn", function()
		local w = world({})
		for name, s in w.FxArt.SHEETS do
			local d = assert(w.FxData[name], "not packed: " .. name .. " (tools/art/vfx.py)")
			assert(d.size == s.grid * (s.px or 128) and d.colours == (s.colours or 64), name .. ": packed with other numbers, run tools/art/vfx.py pack")
		end
		assert(#FX_SOURCES.asked > 10, "the call sites were not found")
		for _, kind in FX_SOURCES.asked do
			assert(w.Fx.KINDS[kind], "no such effect: " .. kind)
		end
		for kind, layers in w.Fx.KINDS do
			w.Fx.burst(kind, V3.new(1, 2, 3))
			local up = w.sprites()
			assert(#up > 0 and #up <= 48, kind .. " shows nothing")
			for _, g in up do
				assert(g.Parent.WorldPosition == V3.new(1, 2, 3), "they start where they are told")
			end
			for _ = 1, 240 do
				w.step(1 / 60)
			end
			assert(#w.sprites() == 0 and w.steps.sprites == nil, kind .. " never ends")
			assert(#w.emitted == 0, "an emitter cannot show a drawn image")
			local _ = layers
		end
		local before = #w.all
		for _ = 1, 20 do
			w.Fx.burst("stars", V3.zero, 30, V3.new(0, -1, 0))
		end
		assert(#w.sprites() == 48 and #w.all - before < 3 * 48, "a full sky takes no more, and old billboards are used again")

		for _, opts in { { uploaded = true }, { poor = true }, { uploaded = true, lost = true, poor = true } } do
			w = world(opts)
			for kind in w.Fx.KINDS do
				table.clear(w.emitted)
				w.Fx.burst(kind, V3.zero, 10, V3.new(0, 0, 1), C3.fromRGB(200, 10, 10))
				assert(#w.emitted > 0 and #w.sprites() == 0, kind .. " emits nothing")
				for _, em in w.emitted do
					assert((em.e.Texture == "rbxassetid://1234") == (opts.poor ~= true), "wrong texture")
				end
			end
		end
		w = world({ uploaded = true, lost = true })
		w.Fx.burst("stars", V3.zero)
		assert(#w.sprites() > 0, "an image that does not come is drawn instead")
	end)
	check("client/FxRewind: bends the camera a little, ends by itself, leaves nothing behind", function()
		for _, opts in { {}, { calm = true }, { tier = "low" }, { poor = true } } do
			local w = world(opts)
			local home, bent = w.camera.CFrame, 0
			local count = #w.all
			w.FxRewind.play(Config.TIME_STONE.show)
			for i = 1, 24 do
				if i % 3 ~= 0 then -- CameraRig places it most frames; when it does not, nothing may add up
					w.camera.CFrame, w.camera.FieldOfView = home, 70
				end
				w.step(1 / 60)
				for k, v in { w.camera.CFrame:GetComponents() } do
					local off = math.abs(v - select(k, home:GetComponents()))
					bent = math.max(bent, off)
					assert(off < 0.15, "too far, or it adds up")
				end
				assert(math.abs(w.camera.FieldOfView - 70) < 32)
				for j = count + 1, #w.all do
					local tr = w.all[j].ImageTransparency
					assert(tr == nil or (tr >= -1e-6 and tr <= 1 + 1e-6), "transparency out of range")
				end
				if i == 12 and opts.calm == nil and opts.tier == nil then
					w.FxRewind.play(Config.TIME_STONE.show) -- again in the middle of it
				end
			end
			assert((bent > 0.03) == (opts.calm ~= true), "reduced motion keeps the camera still")
			for _ = 1, 30 do
				w.step(1 / 60)
			end
			assert(w.steps.FxRewind == nil and w.camera.CFrame == home and w.camera.FieldOfView == 70, "the camera is where it was")
			for i = count + 1, #w.all do
				local o = w.all[i]
				assert(o.gone or (o.Parent and o.Parent ~= w.camera), "left behind: " .. o.ClassName)
			end
		end
	end)
end

if NAP_SOURCES then
	NAP_SOURCES.head = requireShim(find("shared/meshes/HeadData"))
	setfenv(assert(loadstring(NAP_SOURCES.tests, "=nap_stage")), makeEnv(root))(NAP_SOURCES, check, loaded, V3, CF, RandomShim, makeEnv)
end

print(if failures == 0 then "selftest: all passed" else "selftest: " .. failures .. " failed")
if failures > 0 then
	error("selftest failed", 0)
end
