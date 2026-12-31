"""The held tools of the upgrade ladders, modelled after design/png/art/tool_ladders_v2 (measurements, grips and moving parts: tool_design.py),
and the bench tools without one, their dishes and the Time Stone (bench_meshes.py, sheets design/art/bench_tools).

    blender -b --factory-startup -P tools/blender/build_tools.py
    ... build_tools.py -- pieces        only the bench forms at three times the detail, piece by piece, for the design sheets

Writes src/shared/meshes/ToolData<Set>.luau (one MeshData mesh per ladder) and ToolData.luau (the catalogue; its header is
the contract, src/client/ToolModels.luau the loader). Pictures: python tools/blender/render_ladders.py
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
import tool_design as td
from propkit import Geo, MATS, darker, lighter, rgb
from build_props import MESHES, num, quantise
import ladder_meshes as ladder_art
import bench_meshes as bench_art
from render_tools import moved, euler

COL = {k: rgb(*(int(h[i:i + 2], 16) for i in (1, 3, 5))) for k, (h, _, _) in td.PALETTE.items()}
MODELS = {}


class Tool:
    """One Geo per part; t.on("rotor") switches. Colours by palette id bring their material along."""

    def __init__(self, design=None):
        self.geo, self.now, self.design = {}, "body", design

    def on(self, part):
        self.now = part
        return self

    def piece(self, name):
        """bench_meshes names its pieces; each lands in the part tool_design.py gives it."""
        return self.on(name if self.design is None else td.part_of(self.design, name))

    def __getattr__(self, name):
        g = self.geo.setdefault(self.now, Geo())
        f = getattr(g, name)

        def call(*a, col="white", tone=0.0, **kw):
            if name == "lathe":                 # outside = right of the direction of travel: (dh, -dr). Geo guesses it from an area that is
                p = a[0]                        # wrong for open profiles; sliding the profile along the axis makes the guess come out.
                area = sum(q[0] * r[1] - r[0] * q[1] for q, r in zip(p, p[1:]))
                d = p[0][0] - p[-1][0]
                c = 0 if area > 1e-6 else (1e-3 - area) / d
                pos, turn = (list(a[1:4]) + [0, 0, 0])[:3], kw.pop("r", (0, 0, 0))
                with g.at(*pos, r=turn), g.at(0, -c, 0):
                    return call.go([(q[0], q[1] + c) for q in p], col=col, tone=tone, **kw)
            return call.go(*a, col=col, tone=tone, **kw)

        def go(*a, col, tone, **kw):
            c = COL[col]
            return f(*a, col=lighter(c, tone) if tone > 0 else darker(c, -tone), mat=td.PALETTE[col][1], **kw)
        call.go = go
        return f if name == "at" else call


def sculpt(id, design=None):
    t = Tool(design)
    bench_art.BUILD[id](t)
    return t


def pieces():
    """The bench forms for the design sheets: fine, whole, nothing hidden cut away and nothing baked."""
    out = os.path.join(mk.ROOT, "tools", "blender", "_out", "tools")
    os.makedirs(out, exist_ok=True)
    bench_art.DETAIL = 3
    for id in bench_art.BUILD:
        t = sculpt(id)
        assert set(t.geo) == set(td.TOOLS[id]["labels"]), (id, set(t.geo) ^ set(td.TOOLS[id]["labels"]))
        for name, g in t.geo.items():
            np.savez(os.path.join(out, "piece_%s_%s.npz" % (id, name)), **{k: np.concatenate(getattr(g, k)) for k in "PNCMT"})


def make(builder, low=False):
    t = Tool()
    builder(t, low)
    return finish(t)


def finish(t):
    meshes = {}
    for name, g in t.geo.items():
        if not g.P:
            continue
        g.P = [p * 4 for p in g.P]
        meshes[name] = m = g.finish(ao=.38, step=.06, levels=12 if t.design is None else 60)       # the ladders keep the steps they shipped with
        m["P"] /= 4
    return meshes


def dock_data(sets, bad):
    """One static draw per counter proxy. Apply the parking pose before joining the parts."""
    P, N, C, M, T, n, start = [], [], [], [], [], 0, 1
    docks = []
    for id, builder in ladder_art.DOCKS.items():
        t = td.TOOLS.get(id, {})
        points = []
        for name, mesh in make(builder, True).items():
            p, normal = mesh["P"], mesh["N"]
            if name != "body":
                j = t["parts"][name]
                amount = 1 if id.endswith("scissors") else j.get("rest", 0)
                q = moved(p, j, amount)
                normal, p = moved(p + normal, j, amount) - q, q
            points.append(p)
            P.append(p); N.append(normal); C.append(mesh["C"]); M.append(mesh["M"]); T.append(mesh["T"] + n)
            n += len(p)
        end = sum(len(f) for f in T)
        limit = {"maskspreader": 220, "vacwand": 120, "hose": 24}.get(id, 400)
        rest = t.get("rest", (0, 0, 0, 0, 0, 0))
        p = np.concatenate(points) @ euler(np.radians(rest[3:])).T + rest[:3]
        if id == "vacwand":
            p = p * .82 + [0,.117,.545]
        size = np.abs(p).max(0)
        print("dock %-14s %4d / %d tris, outer limits %.3f %.3f %.3f" % (id, end-start+1, limit, *size))
        if end-start+1 > limit or size[0] > .481 or size[2] > .941:
            bad.append("dock " + id)
        docks.append("\t\t%s = {%d, %d}," % (id, start, end))
        start = end + 1
    sets["Dock"] = tuple(map(np.concatenate, (P, N, C, M, T)))
    return "\n".join(docks)


# ------------------------------------------------------------------------------------------------- export
LIMIT = {"dish": 460, "spray": 2500, "foam": 1900, "rinse": 1600, "stripbox": 1600, "nosestrip": 560, "toothbrush": 1300, "lipstick": 1000, "blush": 950, "shadow": 750,
         "trimmer": 1350, "browpencil": 960, "cup": 1100, "timestone": 2850}
SETS = {"Sweep": "sweep", "Cut": "cut", "Skin": "skin", "Bench": "bench"}
HEADER = """-- GENERATED by tools/blender/build_tools.py. Do not edit. Catalogue of the upgrade-ladder tools, the other bench tools (ladder
-- "bench") and the Time Stone; geometry is in ToolData<Set>. Build and move them with client/ToolModels. Sheets: design/png/art/tool_ladders_v2,
-- design/art/bench_tools. docks[id] = first and last triangle in ToolDataDock.
--
-- Tool space, as in client/Tools: studs, origin in the fist, working end to -Z, +Y up. Angles in degrees.
-- tools[id] = {
--   set      module beside this one with the geometry (MeshData format 1); ladder, tier, name
--   pose     Hands pose; grip = {position xyz, look xyz, up xyz}: CFrame.lookAlong(position, look, up) in the hand's grip frame
--   tip      the working point: brush tufts, nozzle mouth, blade ends, suction cup; gap = suggested hover distance from the surface
--   rest     {x, y, z, rx, ry, rz}: CFrame on the bench spot; icon = direction from the model to its icon camera
--   held     (creamjar) id of the model that goes into the hand while this one stays on the bench
--   bench    (maskspreader) id of a model that stays on the bench beside this one
--   size, center   bounding box in the resting pose
--   parts[name] = { groups = {{material, first, last}, ...} triangle ranges of the set, one MeshPart each;
--            moving parts also: kind "turn" (degrees) | "slide" (studs), at = pivot, axis, range = {value at 0, value at 1},
--            rest = amount it is shown at }. "body" is what does not move. The geometry is stored at value 0 degrees / 0 studs.
--   fallback { {part, shape, size xyz, position xyz, rotation xyz (CFrame.Angles), hex, material}, ... }: plain Parts, same part names
-- }
-- Materials: matte, metal, glow (Neon), glass (see-through). Colours are baked per vertex, so leave the part white.
"""


def vec(a):
    return "{" + ", ".join(num(float(x)) for x in a) + "}"


def shown(t, part, P):
    m = t["parts"].get(part)
    return moved(P, m, m.get("rest", 0)) if m else P


def main():
    lines, bad, sets = [], [], {}
    for sname, ladder in SETS.items():
        P, N, C, M, T, nv, nt = [], [], [], [], [], 0, 0
        for id, t in td.TOOLS.items():
            if t["ladder"] != ladder:
                continue
            limit, size, builder = ladder_art.MODELS.get(id) or (LIMIT[id], None, bench_art.BUILD[id])
            MODELS[id] = make(builder) if id in ladder_art.MODELS else finish(sculpt(id, t))
            assert set(MODELS[id]) == {"body"} | set(t["parts"]), (id, set(MODELS[id]), set(t["parts"]))
            parts, count, box = [], 0, []
            for name, m in sorted(MODELS[id].items(), key=lambda kv: (kv[0] != "body", kv[0])):
                mats = m["M"][m["T"][:, 0]]
                groups = []
                for k in np.unique(mats):
                    w = np.where(mats == k)[0]
                    groups.append("{%s, %d, %d}" % (json.dumps(MATS[k]), nt + w[0] + 1, nt + w[-1] + 1))
                f = ["groups = {%s}" % ", ".join(groups)]
                if name in t["parts"]:
                    p = t["parts"][name]
                    f += ["kind = %s" % json.dumps(p["kind"]), "at = " + vec(p["at"]), "axis = " + vec(np.array(p["axis"]) / np.linalg.norm(p["axis"])), "range = " + vec(p["range"]), "rest = " + num(p.get("rest", 0))]
                parts.append("\t\t\t\t%s = { %s }," % (name, ", ".join(f)))
                box.append(shown(t, name, m["P"]))
                P.append(m["P"]); N.append(m["N"]); C.append(m["C"]); M.append(m["M"]); T.append(m["T"] + nv)
                nv, nt, count = nv + len(m["P"]), nt + len(m["T"]), count + len(m["T"])
            box = np.concatenate(box)
            lo, hi = box.min(0), box.max(0)
            draws = sum(len(np.unique(m["M"])) for m in MODELS[id].values())
            measured = np.ptp(np.concatenate([m["P"] for m in MODELS[id].values()]),0) if id.endswith("scissors") else hi-lo
            print("%-16s %4d / %d tris  %d MeshParts  size %s" % (id, count, limit, draws, np.round(measured, 3)))
            if count > limit or (size and max(abs(measured - size)) > .065):
                bad.append(id)
                print({k: len(m["T"]) for k, m in MODELS[id].items()})
            assert np.isfinite(np.concatenate([m["N"] for m in MODELS[id].values()])).all(), id
            f = ["set = %s" % json.dumps("ToolData" + sname), "ladder = %s" % json.dumps(ladder), "tier = %d" % t["tier"], "name = %s" % json.dumps(t["name"])]
            f += ["pose = %s" % json.dumps(t["pose"])] if t["pose"] else []
            f += ["grip = " + vec([x for v in t["grip"] for x in v])] if t["grip"] else []
            f += ["tip = " + vec(t["tip"]), "gap = " + num(t["gap"]), "rest = " + vec(t["rest"]), "icon = " + vec(t["icon"])]
            f += ["%s = %s" % (k, json.dumps(t[k])) for k in ("held", "bench") if t[k]]
            f += ["size = " + vec(hi - lo), "center = " + vec((lo + hi) / 2)]
            fb = ["{%s, %s, %s, %s, %s, %s, %s}" % (json.dumps(td.part_of(t, p["piece"])), json.dumps(p["shape"]), ", ".join(map(num, p["size"])), ", ".join(map(num, p["at"])),
                                                    ", ".join(num(math.degrees(a)) for a in p["r"]), json.dumps(td.PALETTE[p["col"]][0]), json.dumps(td.PALETTE[p["col"]][1])) for p in t["prims"]]
            lines.append("\t\t%s = {\n\t\t\t%s,\n\t\t\tparts = {\n%s\n\t\t\t},\n\t\t\tfallback = {\n\t\t\t\t%s,\n\t\t\t},\n\t\t}," % (id, ", ".join(f), "\n".join(parts), ",\n\t\t\t\t".join(", ".join(fb[i:i + 3]) for i in range(0, len(fb), 3))))
        P, N, C, M, T = map(np.concatenate, (P, N, C, M, T))
        sets[sname] = P, N, C, M, T
    docks = dock_data(sets, bad)
    assert not bad, bad
    for sname, (P, N, C, M, T) in sets.items():                # nothing is written unless every tool passed
        pal, idx, err = quantise(C, sname)
        size, chunks = mk.write_luau(MESHES, "ToolData" + sname, dict(
            positions=P, normals=N, uvs=np.zeros((len(P), 2)), color=idx, tag=M, skin_ids=np.zeros((len(P), 4), int), skin_w=np.tile([1.0, 0, 0, 0], (len(P), 1)),
            tris=T, bones=[("Root", None, (0, 0, 0))], tags=MATS, colors=pal), "build_tools.py")
        print("ToolData%s: %d verts, %d tris, %d colours (worst error %d/255), %d chars" % (sname, len(P), len(T), len(pal), err, sum(chunks)))
    with open(os.path.join(MESHES, "ToolData.luau"), "w", newline="\n", encoding="utf-8") as fh:
        fh.write(HEADER + "return {\n\tdocks = {\n" + docks + "\n\t},\n\ttools = {\n" + "\n".join(lines) + "\n\t},\n}\n")


if "pieces" in sys.argv:
    pieces()
else:
    main()
