"""Everything the catalogue pictures borrow from the game, posed: heads, bodies in capes, gloves, chairs, decorations.

    python tools/art/cast.py        -> tools/art/_out/cast.pkl, read by draw.py inside Blender

Runs the game's own Luau through the shims of tools/blender (needs tools/analysis/bin/luau.exe, which check.ps1 downloads).
ART_TREE = another checkout to take the game from (default: this one).
"""
import glob, os, pickle, subprocess, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

HERE = os.path.dirname(os.path.abspath(__file__))
TREE = os.environ.get("ART_TREE", os.path.dirname(os.path.dirname(HERE)))
OUT = os.path.join(HERE, "_out")
sys.path[:0] = [os.path.join(TREE, "tools", "blender"), os.path.join(TREE, "design"), HERE]
import luau_body, render_body, render_faces, render_tools   # noqa: E402
import gen_sheets as g                        # noqa: E402
from people import PEOPLE, CAPES, HANDS       # noqa: E402

DECOR = ["DecorPlant_clean", "DecorLavaLamp1_cheap", "DecorLuckyCat_clean", "DecorArt1_black", "DecorArt5_black", "DecorArt3_black", "DecorNeon_all",
         "DecorClaw_all", "DecorJukebox_all", "DecorDisco_all", "DecorFountain_marble", "DecorPiano_luxury", "DecorStatue_luxury"]


def heads():
    read = lambda *p: open(os.path.join(TREE, *p), encoding="utf-8").read()
    paths = glob.glob(os.path.join(TREE, "src", "shared", "**", "*.luau"), recursive=True)
    paths += [os.path.join(TREE, "src", "client", n + ".luau") for n in ("Variety", "Skin", "Hair", "Accessories", "MeshBuilder", "Quality", "Sfx")]
    src = ['["%s"] = [====[%s]====],' % (os.path.relpath(p, os.path.join(TREE, "src")).replace("\\", "/")[:-5], read(p)) for p in paths]
    runner = os.path.join(OUT, "heads.gen.luau")
    with open(runner, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(["local SOURCES = {", *src, "}", read("tools", "analysis", "selftest.luau").split("-- Run ---")[0],
                           "local PEOPLE = " + render_faces.lua(PEOPLE), read("tools", "blender", "faces_dump.luau").split("for _, who in PEOPLE do")[0],
                           read(HERE, "cast.luau")]))
    r = subprocess.run([os.path.join(TREE, "tools", "analysis", "bin", "luau.exe"), "-O2", "--codegen", runner], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stderr[-2000:] + r.stdout[-500:])
    lines = iter(r.stdout.split("\n"))
    nums = lambda w, t=np.float32: np.array(next(lines).split(), t).reshape(-1, w)
    out = {}
    for line in lines:
        if not line.startswith("head\t"):
            continue
        h = dict(P=nums(3), N=nums(3), UV=nums(2), T=nums(3, int), tags=np.array(next(lines).split()),
                 tex=np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3), parts=[])
        out[line.split("\t")[1]] = h
        for line in lines:
            if line != "part":
                break
            h["parts"].append(dict(P=nums(3), N=nums(3), C=nums(3), T=nums(3, int)))
    for p in PEOPLE:
        out[p["id"]]["hair"] = [c / 255 for c in p["hair"]]
    return out


def bodies():
    """{cape id: {body, cape: {P N T C uv}}} and the parts of every chair and the cloth images."""
    rb = render_body
    out = {}
    for c, (sil, build, skin, shirt) in CAPES.items():
        rb.LOOK = {k: (skin, "#000000", shirt) for k in ("classic", "broad", "curvy")}
        rb.SHEETS = {"art": ("", 1, [(c, sil, build, "wood", c, "idle", None)])}
        M, chairs, cloth, s = rb.dump(["art"])
        def skinned(m, P, N):
            P, N = np.array(P), np.array(N)
            p2, n2 = np.zeros_like(P), np.zeros_like(P)
            for i, (ids, ws) in enumerate(zip(m["ids"], m["w"])):
                for b, w in zip(ids, ws):
                    name = m["names"][b - 1]
                    pos, x, y, z = (np.array(v) for v in s["W"][name])
                    R = np.stack([x, y, z], 1)
                    p2[i] += w * (R @ (P[i] - s["rest"][name]) + pos)
                    n2[i] += w * (R @ N[i])
            return p2, n2
        uv = np.array(M["body"]["uv"])
        P, N = skinned(M["body"], s["P"], s["N"])
        col = np.array(s["colors"])[np.floor(uv[:, 0] * 8).astype(int)] * np.array(M["body"]["shade"])[:, None]
        P2, N2 = skinned(M["cape"], s["cape"]["P"], s["cape"]["N"])
        out[c] = dict(body=dict(P=P, N=N, T=np.array(M["body"]["tris"]) - 1, C=col, tags=np.array(M["body"]["tags"])),
                      cape=dict(P=P2, N=N2, T=np.array(s["cape"]["T"]) - 1, UV=np.array(M["cape"]["uv"]), shade=np.array(M["cape"]["shade"])))
    cloth = {k: np.frombuffer(bytes.fromhex(v), np.uint8).reshape(128, 256, 3) for k, v in cloth.items()}
    return out, chairs, cloth


def hands():
    """The right glove in each pose; draw.py mirrors it for a left one."""
    d = luau_body.dump("""local d = load("shared/MeshData").decode(load("shared/meshes/HandData"))
local ids, ws, names = {}, {}, {}
for i, s in d.skin do ids[i], ws[i] = s.ids, s.weights end
for i, b in d.bones do names[i] = b.name end
emit({ P = d.positions, N = d.normals, T = d.tris, tags = d.tags, ids = ids, w = ws, names = names })""")[0]
    asset = g.RIG["assets"]["hand_R"]
    out = {}
    for name, pose in HANDS.items():
        W, bones = g.solve(asset, {**g.RIG["poses"]["hand"][pose]["bones"]} if isinstance(pose, str) else pose)
        P, N = np.array(d["P"]), np.array(d["N"])
        p2, n2 = np.zeros_like(P), np.zeros_like(P)
        for i, (ids, ws) in enumerate(zip(d["ids"], d["w"])):
            for b, w in zip(ids, ws):
                pos, R = np.array(W[d["names"][b - 1]][0]), np.array(W[d["names"][b - 1]][1])
                p2[i] += w * (R @ (P[i] - bones[d["names"][b - 1]]["head"]) + pos)
                n2[i] += w * (R @ N[i])
        out[name] = dict(P=p2, N=n2, T=np.array(d["T"]) - 1, tags=np.array(d["tags"]))
    return out


def decor():
    d = luau_body.dump("""local d = load("shared/MeshData").decode(load("shared/meshes/PropDataDecor"))
local pieces = load("shared/meshes/PropData").pieces
for _, id in string.split("%s", " ") do
	local P, N, C, T, M = {}, {}, {}, {}, {}
	for _, gr in pieces[id].groups do
		for f = gr[2], gr[3] do
			for k = 1, 3 do
				local v = d.tris[f][k]
				table.insert(P, d.positions[v]) table.insert(N, d.normals[v]) table.insert(C, d.colors[v]) table.insert(M, gr[1])
			end
			table.insert(T, { #P - 3, #P - 2, #P - 1 })
		end
	end
	emit({ id = id, P = P, N = N, C = C, T = T, M = M })
end""" % " ".join(DECOR))
    out = {}
    for p in d:
        out[p["id"]] = parted({k: np.array(p[k]) for k in "PNCTM"})
    return out


def parted(q):
    """Number the parts of a mesh: what hangs together and has one colour."""
    _, w = np.unique(np.round(np.c_[q["P"] * 200, q["C"] * 40], 0), axis=0, return_inverse=True)
    T = w.ravel()[q["T"]]
    ends = np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]]
    q["I"] = connected_components(coo_matrix((np.ones(len(ends[0])), ends), (w.max() + 1,) * 2), False)[1][w.ravel()]
    return q


def tools():
    """The modelled tools, turned the way the tool panel shows them (their `icon` direction): facing -Z like everything else."""
    rt, out = render_tools, {}
    rt.OUT = OUT
    for id, t in rt.shipped()[0].items():
        out[id] = (rt.posed(id, rt.rest(id)), t["icon"])
    out["clippers"] = (rt.clippers({}, {}, "guard4"), (.6, 1.5, .5))
    for id, (path, eye) in out.items():
        q = dict(np.load(path))
        q["M"] = np.array(rt.MATS)[q["M"]]
        r, u, f = rt.basis(np.array(eye, float))
        R = np.stack([-r, u, f])
        q["P"], q["N"] = (q["P"] - (q["P"].min(0) + q["P"].max(0)) / 2) @ R.T, q["N"] @ R.T
        out[id] = parted(q)
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    b, chairs, cloth = bodies()
    data = dict(heads=heads(), bodies=b, chairs=chairs, cloth=cloth, hands=hands(), decor=decor(), tools=tools())
    pickle.dump(data, open(os.path.join(OUT, "cast.pkl"), "wb"), 4)
    print("cast:", {k: list(v) for k, v in data.items()})
