"""Numbers behind DESIGN.md, from the game's own Luau: python tools/blender/surprises/phonecall_check.py
The mesh decodes; the wrist reaches every pose (both ears, every build, three chairs); how far the hand trails the ear in a swing."""
import os, sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import phonecall_design as D
import luau_body

flat = lambda p: D.lua({k: v for k, v in p.items() if k != "face"})
S = """local BP, Chairs, MD = load("shared/BodyPose"), load("shared/Chairs"), load("shared/MeshData")
""" + D.LUA + """
local d = MD.decode(load("shared/meshes/PhoneCall"))
local count = {}
for _, t in d.tris do
	assert(d.tags[t[1]] == d.tags[t[2]] and d.tags[t[2]] == d.tags[t[3]], "a triangle across two pieces")
	count[d.tags[t[1]]] = (count[d.tags[t[1]]] or 0) + 1
end
emit({ v = #d.positions, t = #d.tris, pieces = count, bones = #d.bones })
local body = MD.decode(load("shared/meshes/BodyData"))
local POSES = { %s }
local function flip(p) -- the left ear
	local function r(a) return V3.new(a.X, -a.Y, -a.Z) end
	return { chest = r(p.chest), neck = r(p.neck), head = r(p.head), arm = p.arm }
end
local worst, where = 0, ""
for _, chair in { "stool", "salon", "throne" } do -- no armrests, armrests, the tallest
	for sil in BP.SILHOUETTES do
		for build in BP.BUILDS do
			local bones = BP.shape(body, body.bones, sil, build).bones
			for name, p in POSES do
				for _, side in { "R", "L" } do
					local q = if side == "L" then flip(p) else p
					local c, h = moves(q)
					local on = if p.arm.on == "head" then h else c
					local a = BP.arm(p.arm.at, p.arm.pole, p.arm.fingers, p.arm.palm, BP.GRIP[p.arm.grip])
					if side == "L" then a = BP.mirror(a) end
					local rig = BP.new(bones, Chairs.get(chair), 3, sil, build)
					local goal = on * a.at
					rig.free = { arms = { [side] = BP.arm(goal, on.Rotation * a.pole, on.Rotation * a.fingers, on.Rotation * a.palm, a.grip, "seat") } }
					local out = 0
					for i = 1, 45 do
						rig:step(1 / 60, c, "idle")
						if i > 40 then out = math.max(out, (rig.arms[side].W - goal).Magnitude) end
					end
					if out > worst then worst, where = out, table.concat({ name, side, chair, sil, build }, " ") end
				end
			end
		end
	end
end
emit({ worstReach = worst, where = where })
for name, p in POSES do -- where the hinge is when it is hit
	for _, side in { "R", "L" } do
		local q = if side == "L" then flip(p) else p
		local c, h = moves(q)
		local at = p.arm.hinge
		local w = (if p.arm.on == "head" then h else c) * (if side == "L" then V3.new(-at.X, at.Y, at.Z) else at)
		emit({ hinge = { w.X, w.Y, w.Z }, pose = name, side = side })
	end
end
-- a swing: clear -> swing in 0.35 s (Sine InOut), hold
for _, pin in { false, true } do
local rig, slip = BP.new(body.bones, Chairs.get("salon"), 3), 0
local from, to = POSES.clear, POSES.swing
for i = -120, 75 do
	local k = math.clamp(i / 60 / 0.35, 0, 1)
	k = 0.5 - 0.5 * math.cos(math.pi * k)
	local p = { chest = from.chest:Lerp(to.chest, k), neck = from.neck:Lerp(to.neck, k), head = from.head:Lerp(to.head, k), arm = to.arm }
	local c, h = moves(p)
	rig.free = { arms = (armOf(p)) }
	if pin then rig.arms.R.p, rig.arms.R.v = h * p.arm.at, V3.zero end -- the wrist rides the head, no spring
	rig:step(1 / 60, c, "idle")
	if i > -30 then slip = math.max(slip, (rig.arms.R.W - h * p.arm.at).Magnitude) end
end
emit({ slip = slip, pinned = pin })
end
"""
if "swing" in sys.argv:                                  # only the last test, seconds instead of minutes
    S = S.replace("for _, chair in { \"stool\", \"salon\", \"throne\" } do", "for _, chair in {} do")
rows = luau_body.dump(S.replace("%s", ", ".join("%s = %s" % (n, flat(p)) for n, p in D.POSES.items())), {"PhoneCall", "BodyData"})
for r in rows:
    if "hinge" in r:                                     # the arc misses the head, the shoulders and the side benches (Orbit's BENCH_X, BENCH_END)
        p0, near, low = r["hinge"], 9, 9
        if D.POSES[r["pose"]]["lid"] is None:
            continue
        for i in range(4, 181):
            x, y, z = D.flight(p0, i / 100)
            near = min(near, (x * x + (y - 2.9) ** 2 + z * z) ** .5)
            if y < 1.6: low = min(low, (x * x + z * z) ** .5)
            assert not (abs(x) > 3.4 and z < 1 and y < 1.7), ("bench", r, i)
            assert abs(x) < 8 and z < 7, ("wall", r, i)
        print("arc", r["pose"], r["side"], "hinge", [round(v, 2) for v in p0], "nearest to the head's middle %.2f, to the body's axis below 1.6: %.2f" % (near, low), "ends", [round(v, 2) for v in (x, y, z)])
        start = (p0[0] ** 2 + (p0[1] - 2.9) ** 2 + p0[2] ** 2) ** .5
        assert near > min(start, 1.5) - .05 and low > 1.7, (r, start)
        continue
    print(r)
    assert r.get("worstReach", 0) < .35
