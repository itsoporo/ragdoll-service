"""How deep the seated and walking customer's body parts and cape sink into each other, measured on the posed game meshes.

    python tools/analysis/clip_check.py [seat | walk] [--quick] [--worst N]        (10 minutes; --quick: 5)

Plays every mood, fidget and jolt through the game's own Luau (BodyPose, Cloth, Motion) on every chair and several builds, skins the
real meshes and takes the exact depth of each vertex inside each closed shell (winding number, distance to the triangles). The quick
version of this that gates a commit is Cloth.selfTest. Needs numpy and numba.
"""
import os, sys, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "blender"))
import numpy as np, numba as nb
import luau_body

LUA = r"""
local BP, Chairs, Capes, MD, M, St = load("shared/BodyPose"), load("shared/Chairs"), load("shared/Capes"), load("shared/MeshData"), load("shared/Motion"), load("shared/Street")
local okCloth, Cloth = pcall(load, "shared/Cloth")
if not okCloth then Cloth = nil end
local bodyD, capeD = MD.decode(load("shared/meshes/BodyData")), MD.decode(load("shared/meshes/CapeData"))
local function mesh(d)
	local ids, names, rest = {}, {}, {}
	for i, s in d.skin do ids[i] = s.ids end
	local ws = {}
	for i, s in d.skin do ws[i] = s.weights end
	for i, b in d.bones do names[i], rest[i] = b.name, b.position end
	return { ids = ids, w = ws, names = names, rest = rest, tags = d.tags, tris = d.tris, P = d.positions }
end
local at = CF.new(V3.new(0, 0.6, 0.05))
local R = math.rad
-- the chest of the face's expression (CustomerView RIG_POSES), its spring and what Reactions adds
local CHEST = { idle = V3.new(2, 0, 0), happy = V3.new(-2, 0, 0), surprised = V3.new(8, 0, 0), slapL = V3.new(2, -8, -6), slapR = V3.new(2, 8, 6), knocked = V3.new(22, 0, 0), relaxed = V3.new(7, 0, 0) }
local seat = {
	{ "idle", { "idle", 9 } }, { "fidget late", { "idle", 9 }, seed = 40 }, { "turned", { "idle", 2 }, spin = 1.57 },
	{ "impatient", { "idle", 0.5 }, { "annoyed", 2.2 }, { "idle", 1.6 } }, { "impatient, turned", { "annoyed", 1.6 }, { "idle", 1 }, spin = 1.57 },
	{ "scolds", { "talk", 0.6 }, { "annoyed", 0.6 }, { "talk", 0.6 }, { "annoyed", 0.5 }, { "idle", 0.8 } },
	{ "surprised", { "surprised", 0.9 }, { "idle", 1.2 } }, { "wince, cross", { "wince", 0.5 }, { "annoyed", 1.2 }, { "idle", 0.8 } }, { "delighted", { "surprised", 0.3 }, { "happy", 1.6 }, { "idle", 1.2 } },
	{ "slapped left", { "slapL", 0.35, hit = V3.new(26, 0, 8) }, { "annoyed", 1.6 }, { "idle", 1 } }, { "slapped right", { "slapR", 0.35, hit = V3.new(-26, 0, 8) }, { "annoyed", 1.6 }, { "idle", 1 } },
	{ "knocked back", { "knocked", 0.8, hit = V3.new(0, 4, 30) }, { "idle", 1.4 } }, { "bumped", { "idle", 0.2 }, { "idle", 1.4, hit = V3.new(12, -4, 6) } }, { "plop", { "idle", 1.4, hit = V3.new(0, -7, 6) } },
	{ "drinks", { "drink", 1.4 }, { "happy", 1 }, { "idle", 1 } }, { "squirms", { "idle", 2.4, squirm = 0.2 } }, { "cross and squirms", { "annoyed", 2.4, squirm = 0.2 } },
}
local shapes = {}
local function sorted(t) local o = {} for k in t do table.insert(o, k) end table.sort(o) return o end
local function player(sil, build, chair, capeId, seed)
	local key = sil .. build
	if not shapes[key] then
		shapes[key] = BP.shape(bodyD, bodyD.bones, sil, build)
		local m = mesh(shapes[key])
		m.key, m.limb = key, BP.SILHOUETTES[sil].limb * BP.BUILDS[build].limb
		emit({ body = m })
	end
	local b, over = shapes[key], nil
	if capeId then
		local ck = key .. capeId
		if not shapes[ck] then
			local c = BP.shape(capeD, bodyD.bones, sil, build, Capes.BY_ID[capeId].shape)
			if Cloth then c = Cloth.rig(c) end
			shapes[ck] = c
			local m = mesh(c)
			m.key = ck
			emit({ cape = m })
		end
		over = shapes[ck]
	end
	local rig = BP.new(b.bones, Chairs.get(chair), seed, sil, build)
	local cloth = Cloth and over and Cloth.new(over.net)
	if cloth then rig.wrap = Cloth.WRAP end
	return b, over, rig, cloth
end
local x, v = V3.zero, V3.zero
local function step(rig, cloth, dt, goal, expr, cup, spin)
	for _ = 1, 2 do
		local k, c = (2 * math.pi * 1.8) ^ 2, 2 * 0.35 * 2 * math.pi * 1.8
		v += ((goal - x) * k - v * c) * (dt / 2)
		x += v * (dt / 2)
	end
	x = V3.new(math.clamp(x.X, -0.26, 0.44), math.clamp(x.Y, -0.44, 0.44), math.clamp(x.Z, -0.35, 0.35))
	local chest = at * CF.Angles(x.X, x.Y, x.Z) * at:Inverse()
	rig:step(dt, chest, expr, cup, spin)
	if cloth then cloth:step(dt, rig, chest) end
	return chest
end
local function out(b, over, rig, chest, label, t)
	local W = world(b.bones, rig.out, chest)
	local names, list = {}, {}
	for i, q in b.bones do list[i] = W[q.name] end
	local l2
	if over then
		local C = world(over.bones, rig.out, chest)
		l2 = {}
		for i, q in over.bones do l2[i] = C[q.name] end
	end
	emit({ label = label, t = t, W = list, C = l2 or false })
end
local function sit(sil, build, chair, capeId, only)
	for n, s in seat do
		if only and not string.find(s[1], only) then continue end
		local b, over, rig, cloth = player(sil, build, chair, capeId, s.seed or 3)
		x, v = V3.new(R(2), 0, 0), V3.zero
		for _ = 1, 40 do step(rig, cloth, 1 / 60, x, "idle", nil, s.spin) end
		emit({ use = sil .. build, cape = capeId and sil .. build .. capeId or false })
		local t = 0
		for i, beat in s do
			if type(beat) ~= "table" then continue end
			if beat.hit then
				rig:hit(beat.hit)
				v += V3.new(beat.hit.Z, 0, -beat.hit.X) * 0.08
			end
			local frames = math.ceil(beat[2] * 60)
			for f = 1, frames do
				t += 1 / 60
				local c = CHEST[beat[1]] or CHEST.idle
				local goal = V3.new(R(c.X + 1.5 * math.sin(t * 1.65)), R(c.Y), R(c.Z))
				if beat.squirm then goal += V3.new(0, beat.squirm * math.sin(t * 5.5), 0.08 * math.sin(t * 7)) end
				local chest = step(rig, cloth, 1 / 60, goal, beat[1], nil, s.spin)
				if f % (if frames > 200 then 15 else 6) == 0 then
					out(b, over, rig, chest, "seat|" .. chair .. "|" .. sil .. " " .. build .. "|" .. (capeId or "bare") .. "|" .. s[1], t)
				end
			end
		end
	end
end
local function walk(sil, build, plan, label, from, to)
	local b, over, rig = player(sil, build, plan.chair, nil, 3)
	local o = {}
	x, v = V3.zero, V3.zero
	emit({ use = sil .. build, cape = false })
	local i = 0
	for t = from, to, 1 / 60 do
		plan.sample(t, o)
		rig.free = o.free
		local sits = if plan.bench and t < (plan.up or math.huge) then plan.bench else plan.chair
		if rig.sits ~= sits then rig.sits = sits; rig:setChair(Chairs.get(sits)) end
		local chest = step(rig, nil, 1 / 60, o.chest + V3.new(R(2), 0, 0), o.face or "idle", nil, o.spin)
		i += 1
		if i > 30 and i % (if from == 0 then 12 else 6) == 0 then out(b, nil, rig, chest, label .. (o.act or (if o.root then "" else "landed")), t) end
	end
end
"""
SHAPES = [("classic", "regular"), ("broad", "round")] if "--quick" in sys.argv else [("classic", "regular"), ("broad", "round"), ("curvy", "slim"), ("curvy", "round")]
CHAIRS = [("stool", "towel"), ("wood", "cotton"), ("throne", "gold"), ("barber", "silk")] if "--quick" in sys.argv else [("stool", "towel"), ("wood", "cotton"), ("salon", "striped"), ("barber", "silk"), ("throne", "gold"), ("stool", "silk"), ("barber", "towel")]
STYLES = ["chatty", "ticklish", "chill", "sleepy", "vip", "angry"]


@nb.njit(fastmath=True, parallel=True, cache=True)
def depth(Q, A, B, C, lo, hi):
    """Depth of each point inside a closed triangle soup, 0 outside."""
    out = np.zeros(len(Q))
    for i in nb.prange(len(Q)):
        p = Q[i]
        if (p < lo).any() or (p > hi).any(): continue
        w, best, far = 0.0, 1e9, True
        for t in range(len(A)):                          # nowhere near a corner of it: outside, or this is no thin limb
            if (A[t, 0]-p[0])**2 + (A[t, 1]-p[1])**2 + (A[t, 2]-p[2])**2 < 0.36: far = False; break
        if far: continue
        for t in range(len(A)):
            ax, ay, az = A[t, 0] - p[0], A[t, 1] - p[1], A[t, 2] - p[2]
            bx, by, bz = B[t, 0] - p[0], B[t, 1] - p[1], B[t, 2] - p[2]
            cx, cy, cz = C[t, 0] - p[0], C[t, 1] - p[1], C[t, 2] - p[2]
            la, lb, lc = np.sqrt(ax*ax+ay*ay+az*az), np.sqrt(bx*bx+by*by+bz*bz), np.sqrt(cx*cx+cy*cy+cz*cz)
            det = ax*(by*cz-bz*cy) - ay*(bx*cz-bz*cx) + az*(bx*cy-by*cx)
            ab, bc, ca = ax*bx+ay*by+az*bz, bx*cx+by*cy+bz*cz, cx*ax+cy*ay+cz*az
            w += np.arctan2(det, la*lb*lc + ab*lc + bc*la + ca*lb)
        if abs(w) < np.pi: continue                      # |solid angle| / 4 pi < 1/2
        for t in range(len(A)):
            e0x, e0y, e0z = B[t,0]-A[t,0], B[t,1]-A[t,1], B[t,2]-A[t,2]
            e1x, e1y, e1z = C[t,0]-A[t,0], C[t,1]-A[t,1], C[t,2]-A[t,2]
            dx, dy, dz = A[t,0]-p[0], A[t,1]-p[1], A[t,2]-p[2]
            a, b, c = e0x*e0x+e0y*e0y+e0z*e0z, e0x*e1x+e0y*e1y+e0z*e1z, e1x*e1x+e1y*e1y+e1z*e1z
            d, e = e0x*dx+e0y*dy+e0z*dz, e1x*dx+e1y*dy+e1z*dz
            D = max(a*c-b*b, 1e-12)
            s, u = (b*e-c*d)/D, (b*d-a*e)/D
            if s >= 0 and u >= 0 and s+u <= 1:
                q = (dx+s*e0x+u*e1x)**2+(dy+s*e0y+u*e1y)**2+(dz+s*e0z+u*e1z)**2
            else:
                s = min(max(-d/max(a, 1e-12), 0), 1); q = (dx+s*e0x)**2+(dy+s*e0y)**2+(dz+s*e0z)**2
                u = min(max(-e/max(c, 1e-12), 0), 1); q = min(q, (dx+u*e1x)**2+(dy+u*e1y)**2+(dz+u*e1z)**2)
                fx, fy, fz = e1x-e0x, e1y-e0y, e1z-e0z; gx, gy, gz = dx+e0x, dy+e0y, dz+e0z
                s = min(max(-(fx*gx+fy*gy+fz*gz)/max(fx*fx+fy*fy+fz*fz, 1e-12), 0), 1); q = min(q, (gx+s*fx)**2+(gy+s*fy)**2+(gz+s*fz)**2)
            best = min(best, q)
        out[i] = np.sqrt(best)
    return out


class Mesh:
    def __init__(s, m):
        n = len(m["ids"]); s.ids, s.w = np.zeros((n, 4), int), np.zeros((n, 4))
        for i, (a, b) in enumerate(zip(m["ids"], m["w"])):
            s.ids[i, :len(a)] = np.array(a) - 1; s.w[i, :len(b)] = b
        s.w /= s.w.sum(1, keepdims=True)
        s.P, s.rest, s.T, s.tag, s.names = np.array(m["P"]), np.array(m["rest"]), np.array(m["tris"]) - 1, np.array(m["tags"]), np.array(m["names"])
        s.dom = s.names[s.ids[np.arange(n), s.w.argmax(1)]]

    def pose(s, W):
        W = np.array(W); R = np.transpose(W[:, 1:4], (0, 2, 1)); o = np.zeros_like(s.P)
        for k in range(4):
            i = s.ids[:, k]
            o += s.w[:, k, None] * (np.einsum("nij,nj->ni", R[i], s.P - s.rest[i]) + W[i, 0])
        return o


def split(b):
    """Vertices to test and closed shells to test them in."""
    q, sh = {}, {}
    side = lambda pat: np.array([n.rstrip("12RL") in pat for n in b.names])
    dom, T = b.dom, b.T
    lab = lambda names, s: np.isin(dom, [n + s for n in names])
    HAND = ["Hand"] + [f + k for f in ("Index", "Middle", "Ring", "Little", "Thumb") for k in "12"]
    skin, pants, shirt = b.tag == "skin", b.tag == "pants", b.tag == "shirt"
    for s in "RL":
        armv = skin & lab(HAND + ["LowerArm", "UpperArm"], s)
        sh["arm" + s] = T[armv[T].all(1)]
        q["hand" + s], q["forearm" + s] = np.where(skin & lab(HAND, s))[0], np.where(skin & lab(["LowerArm"], s))[0]
        q["shoe" + s] = np.where(lab(["Foot"], s) & np.isin(b.tag, ["shoe", "sole"]))[0]
        q["shin" + s] = np.where(pants & lab(["Shin"], s))[0]
    sh["legs"], sh["torso"] = T[pants[T].all(1)], T[shirt[T].all(1)]
    return q, sh


PAIRS = [("hand" + a, x) for a in "RL" for x in ("legs", "torso", "arm" + "LR"["RL".index(a)])] + [("forearm" + a, x) for a in "RL" for x in ("legs", "torso", "arm" + "LR"["RL".index(a)])]
G = np.array([(1, 0, 0), (0, 1, 0), (0, 0, 1), (.5, .5, 0), (0, .5, .5), (.5, 0, .5)])       # corners and edge middles


def capsule_in(Q, a, b, ra, rb):
    ab = b - a; t = np.clip((Q - a) @ ab / (ab @ ab), 0, 1)
    return np.maximum(ra + (rb - ra) * t - np.linalg.norm(Q - a - t[:, None] * ab, axis=1), 0)


def main():
    what = [a for a in sys.argv[1:] if a in ("seat", "walk")] or ["seat", "walk"]
    top = int(sys.argv[sys.argv.index("--worst") + 1]) if "--worst" in sys.argv else 0
    lines = []
    if "seat" in what:
        for c, k in CHAIRS:
            for s, b in SHAPES:
                lines.append('sit("%s","%s","%s","%s")' % (s, b, c, k))
    if "walk" in what:
        for i, st in enumerate(STYLES):
            for c in ("stool", "salon", "barber", "throne", "wood"):
                s, b = SHAPES[(i + len(c)) % len(SHAPES)]
                lines.append('do local p = M.arrive(1,"%s","%s") walk("%s","%s",p,"arrive %s|%s|%s %s||",p.total-3.4,p.total) end' % (c, st, s, b, st, c, s, b))
                lines.append('do local p = M.leave(1,"%s","%s") walk("%s","%s",p,"leave %s|%s|%s %s||",0.5,3.6) end' % (c, st, s, b, st, c, s, b))
        for n in (1, 2, 3):
            for s, b in SHAPES[:3]:
                lines.append('walk("%s","%s",M.wait(%d),"line seat %d|high|%s %s||",0,90)' % (s, b, n, n, s, b))
    meshes, cur, over, worst = {}, None, None, collections.defaultdict(lambda: (0, "", 0)); area = collections.Counter(); frames = collections.Counter(); total = collections.Counter()
    from concurrent.futures import ThreadPoolExecutor
    head = LUA; n = 12
    with ThreadPoolExecutor(n) as ex:
        parts = ex.map(lambda k: luau_body.dump(head + "\n".join(lines[k::n])), range(n))
        for D in parts:
            for d in D:
                if "body" in d: m = Mesh(d["body"]); m.limb = d["body"]["limb"]; m.q, m.sh = split(m); meshes[d["body"]["key"]] = m; continue
                if "use" in d: cur, over = meshes[d["use"]], meshes.get(d["cape"]) if d["cape"] else None; continue
                if "P" in d.get("cape", {}) if isinstance(d.get("cape"), dict) else False:
                    m = Mesh(d["cape"]); meshes[d["cape"]["key"]] = m
                    at = np.einsum("bk,tkc->tbc", G, m.P[m.T]).reshape(-1, 3); _, m.one = np.unique(np.round(at, 3), axis=0, return_index=True); continue
                P = cur.pose(d["W"]); fam, chair, shape, cape, act = d["label"].split("|")
                soup = {k: (P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]) for k, T in cur.sh.items()}
                def note(pair, dep, a=0):
                    key = (fam.split()[0], pair, act)
                    total[key] += 1
                    if dep > 0.02: frames[key] += 1
                    area[key] = max(area[key], a)
                    if dep > worst[key][0]: worst[key] = (dep, "%s, %s, %s" % (chair, shape, cape), d["t"])
                box = {k: (np.min([x.min(0) for x in s], 0), np.max([x.max(0) for x in s], 0)) for k, s in soup.items()}
                for q, s in PAIRS:
                    dep = depth(P[cur.q[q]], *soup[s], *box[s]); note(q[:-1] + " in " + (s[:3] if s.startswith("arm") else s), dep.max())
                at = {n: np.array(w[0]) for n, w in zip(cur.names, d["W"])}
                for a, b in ("RL", "LR"):
                    legv = P[np.concatenate([cur.q["shoe" + a], cur.q["shin" + a]])]
                    note("shin and shoe in other leg", max(capsule_in(legv, at["Thigh" + b], at["Shin" + b], .37 * cur.limb, .30 * cur.limb).max(), capsule_in(legv, at["Shin" + b], at["Foot" + b], .28 * cur.limb, .20 * cur.limb).max()))
                if over is not None:
                    S = np.einsum("bk,tkc->tbc", G, over.pose(d["C"])[over.T]).reshape(-1, 3)[over.one]
                    for s in soup:
                        dep = depth(S, *soup[s], *box[s]); note("cape in " + (s[:3] if s.startswith("arm") else s), dep.max(), (dep > 0.02).mean() * 100)
    fams = {}
    for (fam, pair, act), (dep, where, t) in worst.items(): fams.setdefault((fam, pair), []).append((dep, act, where, t, frames[fam, pair, act] / total[fam, pair, act], area[fam, pair, act]))
    for k in sorted(fams):
        L = sorted(fams[k], reverse=True); f = sum(frames[k + (a,)] for _, a, *_ in L) / sum(total[k + (a,)] for _, a, *_ in L)
        print("%-7s %-28s worst %.3f  (%s, %s, %.2f s)  %4.1f%% of frames over 0.02%s" % (*k, L[0][0], L[0][1], L[0][2], L[0][3], 100 * f, "  up to %.1f%% of the cloth" % max(l[5] for l in L) if "cape" in k[1] else ""))
        for dep, act, where, t, f, a in L[:top]: print("          %.3f %-22s %-34s %.2f s  %3.0f%%  %.2f" % (dep, act, where, t, 100 * f, a))


if __name__ == "__main__":
    main()
