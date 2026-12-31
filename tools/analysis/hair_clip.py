"""Where the hair goes through the face, ears, brows, glasses, cape and the Daily VIP's hat, on the game's own meshes at rest and
with the head tipped 20 degrees back or 10 forward.

    python tools/analysis/hair_clip.py [grid ...]        a grid = a hairGrid row, "112,20,3,12,5,3"; default: high, high's other chairs, mid, low

Every style on several heads, uncut, trimmed, faded and half cut. Prints, for each grid and thing, the share of the locks that go through
it, how deep the hair lies in it (95% of the points inside, and the worst), and for hats what comes out above the brim. Needs numpy, numba.
"""
import os, re, sys, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(os.path.dirname(HERE), "blender")]
import numpy as np, numba as nb
import render_faces as rf
from clip_check import depth

LUA = r"""
local Orders, Vip, BP, Capes, MeshData = requireShim(find("shared/Orders")), requireShim(find("shared/Vip")), requireShim(find("shared/BodyPose")), requireShim(find("shared/Capes")), requireShim(find("shared/MeshData"))
local VipWear = requireShim(find("client/VipWear"))
local function put(kind, name, pos, tris)
	print(kind .. "\t" .. name)
	print(vec(pos))
	print(faces(tris))
end
local bodyD, capeD = MeshData.decode(requireShim(find("shared/meshes/BodyData"))), MeshData.decode(requireShim(find("shared/meshes/CapeData")))
for _, id in { "towel", "cotton", "silk", "gold" } do
	local c = BP.shape(capeD, bodyD.bones, "classic", "regular", Capes.BY_ID[id].shape)
	put("cape", id, c.positions, c.tris)
end
local function moved(em, cf)
	local out = {}
	for i, p in em.attr.Vertex do out[i] = cf * p end
	return out
end
local rng = RandomShim.new(5)
local STYLES = { "classic", "long", "curly", "spiky", "horseshoe", "mullet", "rattail", "quiff", "bowl" }
local function person(name, seed, look, style, vip)
	local d = Variety.morph(head, seed, look, name)
	d.looks = table.clone(d.looks)
	if style then d.looks.hair = style end
	d.looks.beard, d.looks.earrings = nil, nil
	if not vip then d.looks.glasses = { kind = ({ "round", "square" })[seed % 2 + 1], color = C3.new(1, 1, 1) } end
	print("person\t" .. name .. "\t" .. d.looks.hair)
	print(vec(d.positions))
	print(faces(d.tris))
	print(table.concat(d.tags, " "))
	for _, b in d.bones do if b.name == "Head" then print(vec({ b.position })) end end
	local state = State.new(head, { name = name, look = look, services = {} }, seed)
	local first = true
	for _, cut in if vip then { "uncut", "trim", "lowfade" } else { "uncut", "trim", "lowfade", "half" } do
		for c, v in state.scalp do
			local p, n = head.positions[v], head.normals[v]
			state.hair[c] = if cut == "uncut" or (cut == "half" and p.X > 0) then 1 else Orders.hairTarget(if cut == "half" then "trim" else cut, p, n)
		end
		local hair = Hair.new(d, state, look, RandomShim.new(seed), true)
		hair.mesh.BatchSetValues = function() end
		local view = { seed = seed, decoded = d, order = { look = look, services = {} }, state = state, hair = hair, iHead = 1, boneIndex = {}, bones = {}, seat = CF.identity, _world = function() return CF.identity end }
		for i, b in d.bones do view.boneIndex[b.name], view.bones[i] = i, { insts = {} } end
		Accessories.update = function() end
		local extras = Accessories.new(view, vip)
		if first then
			first = false
			for _, pc in extras and extras.pieces or {} do
				if pc.kind ~= "hat" then put("thing", pc.kind, moved(rawget(pc.part, "em"), pc.offset), rawget(pc.part, "em").face.v) end
			end
		end
		local function locks(label)
			local at, live, tris = hair.pos, {}, {}
			for i, st in hair.strands do
				if st.run > 0 then
					for f = (i - 1) * (hair.S * 2 - 1) * (hair.M - 1) + 1, i * (hair.S * 2 - 1) * (hair.M - 1) do
						table.insert(tris, hair.mesh.face.v[hair.A * (hair.rows * 2 - 3) + f])
						table.insert(live, i)
					end
				end
			end
			put("hair", cut .. label, at, tris)
			print(table.concat(live, " "))
		end
		hair:tuck(nil)
		locks("")
		if vip then
			local w = extras.vip
			hair:tuck(w.brim)
			local em = rawget(w.hat.part, "em")
			put("hat", d.looks.vip.hat.kind, moved(em, w.on * w.hat.offset), em.face.v)
			print(vec({ w.on.Position, w.on * V3.yAxis - w.on.Position }))
			locks(", hat on")
		end
	end
end
for i, scale in { { 1, 1, 1 }, { 0.9, 1.08, 0.92 }, { 1.12, 0.94, 1.08 }, { 0.95, 0.95, 1.08 }, { 1.1, 1.08, 0.95 } } do
	for j, style in STYLES do
		person(({ "Hank ", "Granny ", "Priya ", "Boris ", "Yuki " })[i] .. j, 100 + 37 * i + 211 * j, { skin = C3.new(0.9, 0.7, 0.6), hair = C3.new(0.3, 0.2, 0.1), eyes = C3.new(0, 0, 0), shirt = C3.new(1, 0, 0), scale = V3.new(scale[1], scale[2], scale[3]) }, style)
	end
end
for day = 1, 35 do
	local order = { name = "", look = { scale = V3.new(rng:NextNumber(0.9, 1.12), rng:NextNumber(0.94, 1.08), rng:NextNumber(0.92, 1.08)) }, line = "", personality = "chill", price = 1, services = {} }
	Vip.dress(order, day, "")
	person(order.name, Vip.seed(day), order.look, nil, true)
end
"""

TIP = np.radians(20)


@nb.njit(fastmath=True, parallel=True, cache=True)
def through(P, D, A, B, C):    # which segments P -> P + D meet a triangle
    out = np.zeros(len(P), nb.boolean)
    E, F = B - A, C - A
    for i in nb.prange(len(P)):
        px, py, pz, dx, dy, dz = P[i, 0], P[i, 1], P[i, 2], D[i, 0], D[i, 1], D[i, 2]
        for t in range(len(A)):
            hx, hy, hz = dy*F[t, 2]-dz*F[t, 1], dz*F[t, 0]-dx*F[t, 2], dx*F[t, 1]-dy*F[t, 0]
            det = E[t, 0]*hx + E[t, 1]*hy + E[t, 2]*hz
            if abs(det) < 1e-12: continue
            sx, sy, sz = px-A[t, 0], py-A[t, 1], pz-A[t, 2]
            u = (sx*hx + sy*hy + sz*hz) / det
            if u < 0 or u > 1: continue
            qx, qy, qz = sy*E[t, 2]-sz*E[t, 1], sz*E[t, 0]-sx*E[t, 2], sx*E[t, 1]-sy*E[t, 0]
            v = (dx*qx + dy*qy + dz*qz) / det
            if v < 0 or u + v > 1: continue
            s = (F[t, 0]*qx + F[t, 1]*qy + F[t, 2]*qz) / det
            if 0 <= s <= 1: out[i] = True; break
    return out


def nums(line, w, t=float):
    return np.array(line.split(), t).reshape(-1, w)


def crossed(P, T, own, Q, U):    # the locks that go through a thing
    if not len(T) or not len(U): return np.array([], int)
    lo, hi = Q[U].min((0, 1)), Q[U].max((0, 1))
    a, b = np.concatenate([P[T[:, i]] for i in range(3)]), np.concatenate([P[T[:, (i + 1) % 3]] for i in range(3)])
    near = ((np.minimum(a, b) <= hi) & (np.maximum(a, b) >= lo)).all(1)
    who = np.tile(own, 3)[near]
    return np.unique(who[through(a[near], (b - a)[near], *(np.ascontiguousarray(Q[U[:, i]]) for i in range(3)))]) if near.any() else who


def inside(P, T, Q, U):
    pts = P[np.unique(T)]
    tri = [np.ascontiguousarray(Q[U[:, i]]) for i in range(3)]
    return pts, depth(pts, *tri, Q[U].min((0, 1)), Q[U].max((0, 1)))


def measure(grid):
    script = "\nGRIDS.high = {%s}\n" % grid + LUA
    lines = iter(open(rf.dump([], script=script, name="hair_clip")).read().split("\n"))
    capes, got, deep, worst, seen = {}, collections.defaultdict(list), collections.defaultdict(list), {}, collections.defaultdict(list)

    def note(thing, cut, name, P, T, own, Q, U, closed=True):
        n = len(crossed(P, T, own, Q, U))
        got[thing, cut].append(n / max(1, len(np.unique(own))))
        if closed:
            _, d = inside(P, T, Q, U)
            deep[thing, cut].append(d[d > 0])
            if len(d) and d.max() > worst.get(thing, (0,))[0]: worst[thing] = (d.max(), name + ", " + cut)

    for line in lines:
        kind, *rest = line.split("\t")
        if kind == "cape":
            capes[rest[0]] = nums(next(lines), 3), nums(next(lines), 3, int)
        elif kind == "person":
            name, things = " ".join(rest), {}
            H, F, tags = nums(next(lines), 3), nums(next(lines), 3, int), np.array(next(lines).split())
            pivot = nums(next(lines), 3)[0]
            is_ = lambda *t: F[np.isin(tags[F], t).all(1)]
            skin = F[~np.isin(tags[F], ("scalp", "torso", "collar", "brow")).any(1)]
            scalp = np.flatnonzero(tags == "scalp")
            bare = np.setdiff1d(np.unique(skin), scalp)
        elif kind == "thing":
            things[rest[0]] = nums(next(lines), 3), nums(next(lines), 3, int)
        elif kind == "hat":
            hat = rest[0], nums(next(lines), 3), nums(next(lines), 3, int), nums(next(lines), 3)
        elif kind == "hair":
            cut = rest[0]
            P, T, own = nums(next(lines), 3), nums(next(lines), 3, int), np.array(next(lines).split(), int)
            if "hat on" in cut:
                kind, Q, U, (at, up) = hat
                note("hat " + kind, "on", name, P, T, own, Q, U, False)
                pts = P[np.unique(T)] - at
                high = pts @ up
                far = np.linalg.norm(pts - high[:, None] * up, axis=1)
                R = np.linalg.norm((Q - at) - ((Q - at) @ up)[:, None] * up, axis=1)
                wall = R[np.abs((Q - at) @ up) < 0.01].min() + 0.04
                out = high[(high > 0.1) & (far > wall + 0.06)]
                seen["hat " + kind].append((len(out), out.max() if len(out) else 0, name))
                continue
            for tag in ("ear", "brow"): note(tag, cut, name, P, T, own, H, is_(tag), False)
            # hair past the hairline that lies in the head: not the roots, they belong there
            pts, d = inside(P, T, H, F)
            past = np.array([np.min(((H[bare] - p) ** 2).sum(1)) < np.min(((H[scalp] - p) ** 2).sum(1)) for p in pts]) if len(pts) else np.array([], bool)
            deep["face", cut].append(d[past & (d > 0)])
            got["face", cut].append((past & (d > 0.03)).sum() / max(1, len(pts)))
            if len(d) and past.any() and d[past].max() > worst.get("face", (0,))[0]: worst["face"] = (d[past].max(), name + ", " + cut)
            for k, (Q, U) in things.items():
                if k == "glasses": U = U[(Q[U][:, :, 2] < -0.75).all(1)]    # the arms belong under the hair
                note(k, cut, name, P, T, own, Q, U, False)
            for k, (Q, U) in capes.items():
                note("cape " + k, cut, name, P, T, own, Q, U)
                for how, x in ("back", TIP), ("forward", -TIP / 2):    # the head tips on its neck (CustomerView's poses), the cape does not
                    c, v = np.cos(x), np.sin(x)
                    tipped = (P - pivot) @ np.array([[1, 0, 0], [0, c, v], [0, -v, c]]) + pivot
                    note("%s, %s" % (k, how), cut, name, tipped, T, own, Q, U)
    print("\ngrid", grid)
    for thing, cut in got:
        d = np.concatenate(deep[thing, cut]) if deep[thing, cut] else np.array([])
        print("  %-16s %-8s %5.1f%% %s%s" % (thing, cut, 100 * np.mean(got[thing, cut]), "of the points" if thing == "face" else "of the locks",
              ", depth 95%% %.3f worst %.3f" % (np.percentile(d, 95), d.max()) if len(d) else ""))
    for k, v in seen.items(): print("  %-16s out above the brim: %d of %d people, highest %.2f (%s)" % (k, sum(n > 0 for n, *_ in v), len(v), *max(v, key=lambda x: x[1])[1:]))
    for k, v in worst.items(): print("  worst %-16s %.3f  %s" % (k, *v))


if __name__ == "__main__":
    q = open(os.path.join(rf.ROOT, "src", "client", "Quality.luau"), encoding="utf-8").read()
    for g in sys.argv[1:] or re.findall(r"hair(?:Grid|Far) = \{ ([\d., ]+) \}", q):
        measure(g.replace(" ", ""))
