#!/usr/bin/env python3
"""Render the design sheets from rig.json (orthographic projection of the rig + blockout volumes).

    python design/gen_sheets.py        -> design/01_palette.svg ... 04_keyposes.svg, design/index.html

Every joint dot is the projected rig.json head position (posed by forward kinematics with the same
R = Rx*Ry*Rz convention the runtime uses), so the drawings cannot drift from the rig.
"""
import copy, json, math, os
from html import escape

HERE = os.path.dirname(os.path.abspath(__file__))
RIG = json.load(open(os.path.join(HERE, "rig.json"), encoding="utf-8"))
COL = {c["id"]: c for c in RIG["palette"]}
INK = COL["outline"]["hex"]
FONT = "font-family:'Segoe UI',Arial,sans-serif"
DRIVER_COL = {"IK": "#1E88E5", "spring": "#F57C00", "pose": "#8E24AA", "rigid": "#616161"}
BG = "#FAF8F4"

# ------------------------------------------------------------------ math
def add(a, b): return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
def sub(a, b): return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
def mul(a, s): return [a[0] * s, a[1] * s, a[2] * s]
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
def norm(a):
    l = math.sqrt(dot(a, a)); return [a[0] / l, a[1] / l, a[2] / l] if l > 1e-9 else [0, 0, 0]
def mm(A, B): return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def mv(A, v): return [dot(A[0], v), dot(A[1], v), dot(A[2], v)]
def tr(A): return [[A[j][i] for j in range(3)] for i in range(3)]
I3 = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
def rx(a): c, s = math.cos(a), math.sin(a); return [[1, 0, 0], [0, c, -s], [0, s, c]]
def ry(a): c, s = math.cos(a), math.sin(a); return [[c, 0, s], [0, 1, 0], [-s, 0, c]]
def rz(a): c, s = math.cos(a), math.sin(a); return [[c, -s, 0], [s, c, 0], [0, 0, 1]]
def euler(e):  # degrees, R = Rx*Ry*Rz (Roblox CFrame.Angles)
    r = [math.radians(x) for x in e]; return mm(mm(rx(r[0]), ry(r[1])), rz(r[2]))
def axis_rot(axis, ang):
    return {"x": rx, "y": ry, "z": rz}[axis](math.radians(ang))
AXV = {"x": [1, 0, 0], "y": [0, 1, 0], "z": [0, 0, 1]}

# ------------------------------------------------------------------ rig helpers
def mirror_asset(a):
    """Right->left hand using meta.mirror_rule."""
    m = copy.deepcopy(a)
    mp = lambda p: [-p[0], p[1], p[2]]
    for b in m["bones"]:
        b["head"], b["tail"] = mp(b["head"]), mp(b["tail"])
        l = b["limits"]; l["y"], l["z"] = [-l["y"][1], -l["y"][0]], [-l["z"][1], -l["z"][0]]
    for p in m["parts"]:
        if "center" in p: p["center"] = mp(p["center"])
        if "rot" in p: p["rot"] = [p["rot"][0], -p["rot"][1], -p["rot"][2]]
    return m
def mirror_pose(bones):
    return {k: {kk: ([v[0], -v[1], -v[2]] if kk == "rot" else [-v[0], v[1], v[2]]) for kk, v in d.items()} for k, d in bones.items()}

def solve(asset, pose=None, explode=None):
    """Forward kinematics. Returns {bone: (world_head, world_rot, explode_offset)}."""
    pose = pose or {}
    bones = {b["name"]: b for b in asset["bones"]}
    W = {}
    for b in asset["bones"]:
        pb = pose.get(b["name"], {})
        Rl = euler(pb.get("rot", [0, 0, 0])); off = pb.get("pos", [0, 0, 0])
        e = (explode or {}).get(b["name"], [0, 0, 0])
        if b["parent"] is None:
            W[b["name"]] = (add(b["head"], off), Rl, e)
        else:
            pp, pR, pe = W[b["parent"]]
            loc = add(sub(b["head"], bones[b["parent"]]["head"]), off)
            W[b["name"]] = (add(pp, mv(pR, loc)), mm(pR, Rl), add(pe, e))
    return W, bones

def to_world(W, bones, bone, p, use_explode=True):
    pos, R, e = W[bone]
    w = add(pos, mv(R, sub(p, bones[bone]["head"])))
    return add(w, e) if use_explode else w

def basis_from_dir(y):
    ref = [0, 1, 0] if abs(y[1]) < 0.95 else [0, 0, 1]
    x = norm(cross(y, ref)); z = cross(x, y)
    return [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]

def part_world(p, W, bones):
    """World ellipsoid (center, M) where ellipsoid = {c + M u, |u|<=1}."""
    b = bones[p["bone"]]; R = W[p["bone"]][1]
    if p["type"] == "ellipsoid":
        c = to_world(W, bones, p["bone"], p["center"])
        M = mm(mm(R, euler(p.get("rot", [0, 0, 0]))), [[p["radii"][0], 0, 0], [0, p["radii"][1], 0], [0, 0, p["radii"][2]]])
        return c, M
    if p["type"] == "segment":
        h, t = b["head"], b["tail"]; v = sub(t, h); L = math.sqrt(dot(v, v)); d = norm(v)
        ph, pt = p["pad"]; half = L / 2 + (ph + pt) / 2
        c_rest = add(h, mul(d, L / 2 + (pt - ph) / 2))
        Rs = basis_from_dir(d)
        M = mm(mm(R, Rs), [[p["radius"][0], 0, 0], [0, half, 0], [0, 0, p["radius"][1]]])
        return to_world(W, bones, p["bone"], c_rest), M
    raise ValueError(p["type"])

# ------------------------------------------------------------------ camera / projection
class Cam:
    def __init__(self, yaw, pitch, scale, ox, oy):
        a, e = math.radians(yaw), math.radians(pitch)
        df = [math.sin(a), 0, -math.cos(a)]; u0 = [0, 1, 0]
        self.r = [-math.cos(a), 0, -math.sin(a)]
        self.d = add(mul(df, math.cos(e)), mul(u0, math.sin(e)))   # points toward the camera
        self.u = sub(mul(u0, math.cos(e)), mul(df, math.sin(e)))
        self.s, self.ox, self.oy = scale, ox, oy
    def p(self, w): return (self.ox + self.s * dot(w, self.r), self.oy - self.s * dot(w, self.u))
    def depth(self, w): return dot(w, self.d)
    def ellipse(self, c, M):
        A = mm(M, tr(M)); r, u = self.r, self.u
        a, b, cc = dot(r, mv(A, r)), dot(r, mv(A, u)), dot(u, mv(A, u))
        m = (a + cc) / 2; q = math.sqrt(max(((a - cc) / 2) ** 2 + b * b, 0))
        l1, l2 = m + q, max(m - q, 1e-9)
        ang = 0.5 * math.atan2(2 * b, a - cc)
        x, y = self.p(c)
        return x, y, math.sqrt(l1) * self.s, math.sqrt(l2) * self.s, -math.degrees(ang)

def f(v): return f"{v:.1f}"
def ell_svg(e, fill, stroke=None, sw=0, opacity=None):
    x, y, a, b, ang = e
    st = f' stroke="{stroke}" stroke-width="{f(sw)}"' if stroke else ""
    op = f' fill-opacity="{opacity}"' if opacity is not None else ""
    return f'<ellipse cx="{f(x)}" cy="{f(y)}" rx="{f(a)}" ry="{f(b)}" transform="rotate({f(ang)} {f(x)} {f(y)})" fill="{fill}"{st}{op}/>'

_uid = [0]
def uid(p): _uid[0] += 1; return f"{p}{_uid[0]}"

def render(asset, pose, cam, extra_parts=(), explode=None, exploded=False, depth_shade=None):
    """Painter's-ordered SVG of all blockout volumes. Merged groups share one outline."""
    W, bones = solve(asset, pose, explode)
    sw = max(1.0, 0.03 * cam.s)
    groups = {}
    gdef = dict(asset.get("draw_groups", {})); gdef.setdefault("prop", {})
    for p in list(asset["parts"]) + list(extra_parts):
        groups.setdefault(p["group"], []).append(p)
    items = {}
    for g, parts in groups.items():
        mem = []
        for p in parts:
            if p["type"] == "mouth":
                mem.append((p, None, None)); continue
            c, M = part_world(p, W, bones)
            mem.append((p, c, M))
        ds = [cam.depth(c) for _, c, _ in mem if c is not None]
        if not ds:
            ds = [cam.depth(to_world(W, bones, mem[0][0]["points"][1], bones[mem[0][0]["points"][1]]["head"]))]
        items[g] = {"mem": mem, "key": sum(ds) / len(ds) + gdef.get(g, {}).get("bias", 0), "def": gdef.get(g, {})}
    tops = sorted([g for g in items if not items[g]["def"].get("host")], key=lambda g: items[g]["key"])
    out = []
    if depth_shade is None: depth_shade = asset.get("side") is not None  # hands: darken far fingers so overlaps read
    kmin, kmax = (items[tops[0]]["key"], items[tops[-1]]["key"]) if tops else (0, 1)
    def fill(hexs, g):
        if not depth_shade or kmax - kmin < 1e-6 or g == "prop": return hexs
        k = 0.8 + 0.2 * (items[g]["key"] - kmin) / (kmax - kmin)
        return "#" + "".join(f"{round(int(hexs[i:i + 2], 16) * k):02X}" for i in (1, 3, 5))
    def facing(g):
        d = items[g]["def"]
        if "normal" not in d: return True
        n = mv(W[d["bone"]][1], norm(d["normal"]))
        return dot(n, cam.d) >= d.get("facing_min", 0.2)
    def emit(g):
        it = items[g]; mem = sorted(it["mem"], key=lambda m: m[0].get("order", 0))
        if it["def"].get("merge"):
            mem = sorted(it["mem"], key=lambda m: cam.depth(m[1]))
            es = [(m[0], cam.ellipse(m[1], m[2])) for m in mem]
            for p, e in es:
                if p.get("outline", True): out.append(ell_svg(e, INK, INK, 2 * sw))
            for p, e in es: out.append(ell_svg(e, fill(COL[p["color"]]["hex"], g)))
            return
        mouth = next((m for m in mem if m[0]["type"] == "mouth"), None)
        if mouth and not exploded:
            p = mouth[0]
            A, U, B, Lw = [cam.p(to_world(W, bones, n, bones[n]["head"])) for n in p["points"]]
            mid = ((A[0] + B[0]) / 2, (A[1] + B[1]) / 2)
            cu = (2 * U[0] - mid[0], 2 * U[1] - mid[1]); cl = (2 * Lw[0] - mid[0], 2 * Lw[1] - mid[1])
            d = f"M{f(A[0])},{f(A[1])} Q{f(cu[0])},{f(cu[1])} {f(B[0])},{f(B[1])} Q{f(cl[0])},{f(cl[1])} {f(A[0])},{f(A[1])} Z"
            cid = uid("mouth")
            out.append(f'<clipPath id="{cid}"><path d="{d}"/></clipPath>')
            out.append(f'<path d="{d}" fill="{COL["mouth"]["hex"]}"/>')
            out.append(f'<g clip-path="url(#{cid})">')
            for m in mem:
                if m[0].get("clip") == "mouth":
                    out.append(ell_svg(cam.ellipse(m[1], m[2]), COL[m[0]["color"]]["hex"], INK, sw * 0.6))
            out.append("</g>")
            out.append(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{f(0.055 * cam.s + sw)}" stroke-linejoin="round" stroke-linecap="round"/>')
            out.append(f'<path d="{d}" fill="none" stroke="{COL[p["lip_color"]]["hex"]}" stroke-width="{f(0.055 * cam.s - sw * 0.5)}" stroke-linejoin="round" stroke-linecap="round"/>')
            return
        ells = {p["id"]: cam.ellipse(c, M) for p, c, M in mem if c is not None}
        for p, c, M in mem:
            if p["type"] == "mouth": continue
            s = ell_svg(ells[p["id"]], COL[p["color"]]["hex"], INK if p.get("outline", True) else None, sw, p.get("opacity"))
            if p.get("clip_to") and not exploded:  # e.g. eyelid: only visible (and outlined) where it covers the eyeball
                cid = uid("clip")
                out.append(f'<clipPath id="{cid}">{ell_svg(ells[p["clip_to"]], "#000")}</clipPath><g clip-path="url(#{cid})">{s}</g>')
            else:
                out.append(s)
        for p, c, M in mem:
            if p.get("restroke"): out.append(ell_svg(ells[p["id"]], "none", INK, sw))
    for g in tops:
        hosted = [h for h in items if items[h]["def"].get("host") == g]
        before = sorted([h for h in hosted if not facing(h)], key=lambda h: items[h]["key"])
        after = sorted([h for h in hosted if facing(h)], key=lambda h: items[h]["key"])
        for h in before: emit(h)
        emit(g)
        for h in after: emit(h)
    return "\n".join(out), W, bones

def joint_dots(asset, W, bones, cam, r=3.0, explode=True):
    o = []
    for b in asset["bones"]:
        x, y = cam.p(to_world(W, bones, b["name"], b["head"], explode))
        o.append(f'<circle cx="{f(x)}" cy="{f(y)}" r="{r}" fill="{DRIVER_COL[b["driver"]]}" stroke="white" stroke-width="1"/>')
    return "\n".join(o)

def text(x, y, s, size=14, weight="normal", anchor="start", fill="#222", extra=""):
    return f'<text x="{f(x)}" y="{f(y)}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{fill}" style="{FONT}" {extra}>{escape(s)}</text>'

def svg_doc(w, h, body, title):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
            f'<rect width="{w}" height="{h}" fill="{BG}"/>\n{text(24, 40, title, 26, "bold")}\n{body}\n</svg>\n')

def legend_drivers(x, y):
    o = []
    for i, (k, c) in enumerate(DRIVER_COL.items()):
        o.append(f'<circle cx="{x + i * 110}" cy="{y - 5}" r="6" fill="{c}" stroke="white"/>')
        o.append(text(x + 12 + i * 110, y, k, 14))
    return "\n".join(o)

CUST = RIG["assets"]["customer"]
HAND = RIG["assets"]["hand_R"]
HAND_L = mirror_asset(HAND)
CP = RIG["poses"]["customer"]; HP = RIG["poses"]["hand"]

# props drawn only on the key-pose sheet; offsets are in Palm rest space relative to the Grip attachment
GRIP = next(a for a in HAND["attachments"] if a["name"] == "Grip")["pos"]
def prop(id, color, off, radii, rot=(0, 0, 0), order=0, opacity=None):
    p = {"id": id, "type": "ellipsoid", "group": "prop", "color": color, "bone": "Palm", "center": add(GRIP, off), "radii": radii, "rot": list(rot), "order": order}
    if opacity is not None: p["opacity"] = opacity
    return p
PROPS = {
    "grip_clippers": [prop("ClipperBody", "tool", [0.05, 0.02, 0.02], [0.5, 0.11, 0.12]), prop("ClipperHead", "steel", [-0.52, 0.02, 0.02], [0.1, 0.15, 0.13], order=1)],
    "grip_scissors": [prop("BladeA", "steel", [-0.12, 0.12, -0.62], [0.035, 0.025, 0.42], (0, 6, 0)), prop("BladeB", "steel", [-0.08, 0.1, -0.62], [0.035, 0.025, 0.42], (0, -6, 0), 1),
                      prop("LoopThumb", "cuff", [-0.32, 0.02, -0.08], [0.1, 0.05, 0.1], order=2), prop("LoopRing", "cuff", [0.18, 0.06, -0.02], [0.1, 0.05, 0.1], order=3)],
    "grip_suction_wand": [prop("WandBody", "tool", [-0.16, 0.12, -0.42], [0.06, 0.06, 0.48], (24, 0, 0)), prop("WandCup", "glass", [-0.16, -0.08, -0.88], [0.12, 0.07, 0.12], (24, 0, 0), 1, 0.6)],
    "hold_glass": [prop("Glass", "glass", [0.0, -0.06, 0.02], [0.4, 0.22, 0.22], order=0, opacity=0.55)],
}

# ------------------------------------------------------------------ 01 palette
def sheet_palette():
    W_, H_ = 1200, 1100
    o = [text(24, 64, "Color IDs are carried into rig.json parts and the Blender materials. Right column = grayscale value check (L*).", 14, fill="#555")]
    def lstar(hexs):
        c = [int(hexs[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
        Y = 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
        return 116 * (Y ** (1 / 3) if Y > 0.008856 else 7.787 * Y + 16 / 116) - 16
    cw, ch = 360, 64
    for i, c in enumerate(RIG["palette"]):
        col, row = i // 14, i % 14
        x, y = 24 + col * (cw + 20), 90 + row * (ch + 6)
        L = lstar(c["hex"]); g = round(255 * ((L + 16) / 116) ** 3) if L > 8 else round(255 * L / 903.3)
        g = max(0, min(255, g)); gh = f"#{g:02X}{g:02X}{g:02X}"
        o.append(f'<rect x="{x}" y="{y}" width="64" height="{ch}" rx="8" fill="{c["hex"]}" stroke="{INK}" stroke-width="1.5"/>')
        o.append(f'<rect x="{x + 70}" y="{y}" width="22" height="{ch}" rx="4" fill="{gh}" stroke="#999"/>')
        o.append(text(x + 100, y + 18, f'{c["id"]}  {c["hex"]}', 15, "bold"))
        o.append(text(x + 100, y + 36, f'{c["finish"]}  ·  L* {L:.0f}', 13, fill="#555"))
        o.append(text(x + 100, y + 54, c["parts"][:50], 13, fill="#555"))
    # focal check: customer + glove on backdrop, color and grayscale
    px, py = 790, 90
    o.append(text(px, py + 4, "Focal check on salon backdrop", 16, "bold"))
    for k, gray in enumerate([False, True]):
        x0, y0 = px, py + 20 + k * 470
        body = []
        body.append(f'<rect x="{x0}" y="{y0}" width="380" height="440" rx="10" fill="{COL["backdrop"]["hex"]}"/>')
        cam = Cam(20, 4, 92, x0 + 190, y0 + 452)
        s, _, _ = render(CUST, CP["neutral_idle"]["bones"], cam)
        body.append(s)
        ch_ = Cam(165, 55, 120, x0 + 300, y0 + 300)
        s2, _, _ = render(HAND, HP["hover"]["bones"], ch_)
        body.append(s2)
        clip = uid("pc")
        flt = ' filter="url(#gray)"' if gray else ""
        o.append(f'<clipPath id="{clip}"><rect x="{x0}" y="{y0}" width="380" height="440" rx="10"/></clipPath>')
        o.append(f'<g clip-path="url(#{clip})"{flt}>' + "\n".join(body) + "</g>")
        o.append(text(x0 + 8, y0 + 430 - 0, "grayscale" if gray else "color", 14, "bold", fill="white"))
    o.insert(0, '<defs><filter id="gray"><feColorMatrix type="saturate" values="0"/></filter></defs>')
    o.append(text(24, 1086, "Dominant: cape teal. Supporting: skin + hair. Focal accents: face features (dark pupils, lips) for the customer, lilac glove + coral cuff for the player.", 14, fill="#333"))
    return svg_doc(W_, H_, "\n".join(o), "01 · Palette — Salon customer + ragdoll glove")

# ------------------------------------------------------------------ 02 turnaround
def sheet_turnaround():
    W_, H_ = 1200, 1080
    o = [legend_drivers(760, 40), text(24, 64, "Orthographic views from rig.json rest pose. Dots = bone heads (joint centers), colored by driver.", 14, fill="#555")]
    # customer row
    sc = 50; top = 90; gy = top + 4.6 * sc + 10
    views = [("Front", 0), ("3/4 Right", 45), ("Right side", 90), ("Back", 180), ("Left side", -90), ("3/4 Left", -45)]
    cw = 190; x0 = 70
    marks = [(0, "Root / chair mount 0.00"), (1.78, "chin 1.78"), (2.48, "mouth 2.48"), (3.0, "eyes 3.00"), (4.0, "skull top 4.00"), (4.24, "hair top 4.24")]
    for h, lab in marks:
        y = gy - h * sc
        o.append(f'<line x1="{x0 - 10}" y1="{f(y)}" x2="{x0 + cw * 6}" y2="{f(y)}" stroke="{"#333" if h == 0 else "#bbb"}" stroke-width="{2 if h == 0 else 1}" stroke-dasharray="{"" if h == 0 else "5 4"}"/>')
        o.append(text(x0 - 14, y + 4, lab.split(" ")[-1], 12, anchor="end", fill="#777"))
    for i, (name, yaw) in enumerate(views):
        cx = x0 + cw * i + cw / 2
        cam = Cam(yaw, 0, sc, cx, gy)
        s, W, bones = render(CUST, {}, cam)
        o.append(s); o.append(joint_dots(CUST, W, bones, cam, 2.0))
        o.append(f'<path d="M{cx - 8},{gy} h16 M{cx},{gy - 8} v16" stroke="#000" stroke-width="1.5"/>')
        o.append(text(cx, gy + 26, name, 15, "bold", "middle"))
    o.append(text(24, gy + 52, f"CUSTOMER  ·  {sc} px/stud  ·  bust 4.24 studs (head 2.2)  ·  landmark heights in studs. Hair fringe is asymmetric, so both sides are shown.", 14, fill="#333"))
    # hand rows
    hs = 115; cell = 270; ytop = gy + 80
    hviews = [("Top (dorsal)", 180, 90, HAND), ("Palm", 0, -90, HAND), ("Thumb side", -90, 0, HAND), ("Outer side", 90, 0, HAND),
              ("Fingertips (front)", 0, 0, HAND), ("3/4 from behind (FP view)", 205, 35, HAND), ("LEFT hand top (mirror)", 180, 90, HAND_L)]
    for i, (name, yaw, pitch, asset) in enumerate(hviews):
        col, row = i % 4, i // 4
        x = 40 + col * (cell + 22); y = ytop + row * (cell + 50)
        o.append(f'<rect x="{x}" y="{y}" width="{cell}" height="{cell}" rx="8" fill="none" stroke="#ddd"/>')
        cx, cy = x + cell / 2, y + cell / 2
        cam = Cam(yaw, pitch, hs, cx, cy)
        s, W, bones = render(asset, {}, cam)
        o.append(s); o.append(joint_dots(asset, W, bones, cam, 2.6))
        o.append(f'<path d="M{cx - 9},{cy} h18 M{cx},{cy - 9} v18" stroke="#000" stroke-width="1.5"/><circle cx="{cx}" cy="{cy}" r="5" fill="none" stroke="#000"/>')
        o.append(text(cx, y + cell + 22, name, 15, "bold", "middle"))
    # relative scale inset in slot 8
    x = 40 + 3 * (cell + 22); y = ytop + (cell + 50)
    o.append(f'<rect x="{x}" y="{y}" width="{cell}" height="{cell}" rx="8" fill="none" stroke="#ddd"/>')
    s1, _, _ = render(CUST, {}, Cam(0, 0, 55, x + 120, y + cell - 12))
    s2, _, _ = render(HAND, {}, Cam(180, 90, 55, x + 228, y + 150))
    o += [s1, s2, text(x + cell / 2, y + cell + 22, "Relative scale (same px/stud)", 15, "bold", "middle")]
    o.append(text(24, H_ - 18, f"HAND (right)  ·  {hs} px/stud  ·  1.39 studs cuff-to-middle-tip  ·  crosshair = Wrist joint (asset origin). Left hand = X mirror.", 14, fill="#333"))
    return svg_doc(W_, H_, "\n".join(o), "02 · Turnaround — customer bust + glove hand")

# ------------------------------------------------------------------ 03 exploded
def face_explode(k=1.6, fwd=1.1):
    """Face bones fan out radially from the face center and forward; body chain separates vertically."""
    C = [0, 2.85, -1.0]
    bones = {b["name"]: b for b in CUST["bones"]}
    e = {"Neck": [0, 0.45, 0], "Head": [0, 0.5, 0], "Jaw": [0, -0.75, -0.55], "Tongue1": [0, -0.2, -0.9], "Tongue2": [0, 0, -0.3],
         "LipLower": [0, -0.25, -0.5], "EarL": [-0.55, 0.35, 0.2], "EarR": [0.55, 0.35, 0.2]}
    extra = {"LidUpper": [0, 0.42, 0], "LidLower": [0, -0.38, 0], "Brow": [0, 0.2, 0], "Nose": [0, 0.05, -0.7], "LipUpper": [0, -0.1, -0.3]}
    for n, b in bones.items():
        if b["parent"] == "Head" and n not in e:
            d = sub(b["head"], C)
            off = [d[0] * k, d[1] * k, -fwd]
            for pre, v in extra.items():
                if n.startswith(pre): off = add(off, v)
            e[n] = off
    return e
C_EXPLODE = None  # filled after CUST is loaded
H_EXPLODE = {"Forearm": [0, 0, 0.3], "Palm": [0, 0, -0.18], "Thumb1": [-0.25, -0.02, 0.06], "Thumb2": [-0.1, 0, -0.1], "Thumb3": [-0.06, 0, -0.1],
             "Index1": [-0.1, 0, -0.2], "Index2": [0, 0, -0.12], "Index3": [0, 0, -0.12], "Middle1": [0, 0, -0.22], "Middle2": [0, 0, -0.12], "Middle3": [0, 0, -0.12],
             "Ring1": [0.1, 0, -0.2], "Ring2": [0, 0, -0.12], "Ring3": [0, 0, -0.12]}

def arrow_head(x, y, dx, dy, col, size=7):
    l = math.hypot(dx, dy) or 1; dx, dy = dx / l, dy / l
    return f'<path d="M{f(x)},{f(y)} L{f(x - dx * size - dy * size * 0.5)},{f(y - dy * size + dx * size * 0.5)} L{f(x - dx * size + dy * size * 0.5)},{f(y - dy * size - dx * size * 0.5)} Z" fill="{col}"/>'

def exploded_panel(asset, explode, cam, box, label_w=210, ymin=None):
    x0, y0, w, h = box
    s, W, bones = render(asset, {}, cam, explode=explode, exploded=True)
    o = [s]
    Wr, _ = solve(asset, {}, None)
    pts = {}
    for b in asset["bones"]:
        n = b["name"]; col = DRIVER_COL[b["driver"]]
        J = to_world(W, bones, n, b["head"])
        jx, jy = cam.p(J); pts[n] = (jx, jy)
        if b["parent"]:
            sock = add(Wr[n][0], W[b["parent"]][2])  # child head carried by the (exploded) parent
            sx, sy = cam.p(sock)
            if math.hypot(sx - jx, sy - jy) > 4:
                o.append(f'<line x1="{f(sx)}" y1="{f(sy)}" x2="{f(jx)}" y2="{f(jy)}" stroke="#555" stroke-width="1.2" stroke-dasharray="3 3"/>')
                o.append(f'<circle cx="{f(sx)}" cy="{f(sy)}" r="4.5" fill="white" stroke="#555" stroke-width="1.5"/>')
        ax = b["primary_axis"]
        if ax in AXV and b["driver"] != "rigid":
            a = AXV[ax]; P1, P2 = cam.p(add(J, mul(a, 22 / cam.s))), cam.p(add(J, mul(a, -22 / cam.s)))
            if math.hypot(P1[0] - P2[0], P1[1] - P2[1]) > 6:
                o.append(f'<line x1="{f(P1[0])}" y1="{f(P1[1])}" x2="{f(P2[0])}" y2="{f(P2[1])}" stroke="{col}" stroke-width="1.4" stroke-dasharray="6 2 1 2"/>')
            else:
                o.append(f'<circle cx="{f(jx)}" cy="{f(jy)}" r="7" fill="none" stroke="{col}" stroke-width="1.2" stroke-dasharray="2 2"/>')
            v = sub(b["tail"], b["head"]); v = sub(v, mul(a, dot(v, a)))
            if dot(v, v) < 1e-6: v = [0, 0, -1] if ax != "z" else [0, 1, 0]
            v = mul(norm(v), max(30 / cam.s, min(0.6 * math.sqrt(dot(v, v)), 55 / cam.s)))
            lo, hi = b["limits"][ax]
            if hi - lo > 1:
                arc = [cam.p(add(J, mv(axis_rot(ax, lo + (hi - lo) * k / 16), v))) for k in range(17)]
                o.append(f'<polyline points="{" ".join(f"{f(x)},{f(y)}" for x, y in arc)}" fill="none" stroke="{col}" stroke-width="2"/>')
                o.append(arrow_head(arc[-1][0], arc[-1][1], arc[-1][0] - arc[-2][0], arc[-1][1] - arc[-2][1], col))
                o.append(f'<circle cx="{f(arc[0][0])}" cy="{f(arc[0][1])}" r="2.5" fill="{col}"/>')
        if ax == "pos":
            o.append(f'<rect x="{f(jx - 5)}" y="{f(jy - 5)}" width="10" height="10" fill="{col}" stroke="white"/>')
        else:
            o.append(f'<circle cx="{f(jx)}" cy="{f(jy)}" r="5" fill="{col}" stroke="white" stroke-width="1.5"/>')
    # labels in side columns with leader lines
    mid = x0 + w / 2
    left = sorted([b for b in asset["bones"] if pts[b["name"]][0] < mid], key=lambda b: pts[b["name"]][1])
    right = sorted([b for b in asset["bones"] if pts[b["name"]][0] >= mid], key=lambda b: pts[b["name"]][1])
    while len(left) > len(right) + 2: right.insert(0, left.pop(0)); right.sort(key=lambda b: pts[b["name"]][1])
    while len(right) > len(left) + 2: left.insert(0, right.pop(0)); left.sort(key=lambda b: pts[b["name"]][1])
    gap = 40
    for side, lst in (("L", left), ("R", right)):
        ys = []; prev = (ymin or {}).get(side, y0) - gap
        for b in lst:
            yy = max(pts[b["name"]][1], prev + gap); ys.append(yy); prev = yy
        over = (ys[-1] if ys else 0) - (y0 + h - 20)
        if over > 0:
            ys = [yy - over for yy in ys]
            for i in range(len(ys) - 2, -1, -1): ys[i] = min(ys[i], ys[i + 1] - gap)
        for b, yy in zip(lst, ys):
            jx, jy = pts[b["name"]]; col = DRIVER_COL[b["driver"]]
            lx = x0 + 8 if side == "L" else x0 + w - 8
            anchor = "start" if side == "L" else "end"
            ex = x0 + label_w if side == "L" else x0 + w - label_w
            o.append(f'<polyline points="{f(ex)},{f(yy - 4)} {f(ex + (8 if side == "L" else -8))},{f(yy - 4)} {f(jx)},{f(jy)}" fill="none" stroke="{col}" stroke-width="0.9" opacity="0.7"/>')
            par = f' ← {b["parent"]}' if b["parent"] else " (root)"
            o.append(text(lx, yy, f'{b["name"]}{par}', 14, "bold", anchor, col))
            lim = b["limits"]
            if b["primary_axis"] == "pos":
                pl = b.get("pos_limits", {})
                ls = "translate " + " ".join(f'{k.upper()}{v[0]:+g}..{v[1]:+g}' for k, v in pl.items())
            elif b["driver"] == "rigid":
                ls = "no rotation"
            else:
                ls = " ".join(f'{k.upper()} {v[0]}..{v[1]}' for k, v in lim.items() if v != [0, 0])
            o.append(text(lx, yy + 15, f'{b["driver"]} · {ls}', 12, anchor=anchor, fill="#555"))
    return "\n".join(o)

def sheet_exploded():
    W_, H_ = 1200, 1700
    o = [legend_drivers(24, 106),
         text(24, 64, "3/4 view, same orientation as inset. Dot = joint center (bone head), square = translation bone, ring = socket on parent, dashed = connection,", 14, fill="#555"),
         text(24, 82, "dash-dot = primary rotation axis, colored arc = bend range min→max (arrow at max). Labels: Bone ← Parent, driver, limits in degrees / studs.", 14, fill="#555")]
    # customer panel
    o.append(f'<rect x="20" y="120" width="1160" height="840" rx="10" fill="white" stroke="#ddd"/>')
    o.append(text(40, 148, "CUSTOMER — 24 bones", 18, "bold"))
    cam = Cam(30, 8, 102, 610, 935)
    o.append(exploded_panel(CUST, face_explode(), cam, (20, 150, 1160, 800), 230, {"L": 420}))
    # inset
    o.append(f'<rect x="30" y="160" width="270" height="235" rx="8" fill="{BG}" stroke="#ccc"/>')
    ci = Cam(30, 8, 46, 130, 385)
    s, W, bones = render(CUST, {}, ci)
    o += [s, joint_dots(CUST, W, bones, ci, 2)]
    s, W, bones = render(HAND, {}, Cam(30, 8, 46, 250, 280))
    o += [s, text(165, 180, "assembled (same scale + view)", 13, "bold", "middle")]
    # hand panel
    o.append(f'<rect x="20" y="980" width="1160" height="660" rx="10" fill="white" stroke="#ddd"/>')
    o.append(text(40, 1008, "HAND (right) — 15 bones, thumb + 3 fingers", 18, "bold"))
    cam = Cam(205, 48, 265, 610, 1400)
    o.append(exploded_panel(HAND, H_EXPLODE, cam, (20, 1030, 1160, 600), 230, {"R": 1270}))
    o.append(f'<rect x="935" y="1040" width="235" height="200" rx="8" fill="{BG}" stroke="#ccc"/>')
    ci = Cam(205, 48, 110, 1050, 1180)
    s, W, bones = render(HAND, {}, ci)
    o += [s, joint_dots(HAND, W, bones, ci, 2), text(1052, 1060, "assembled", 13, "bold", "middle")]
    # rigid attachments list
    ra = [p for p in CUST["parts"] if p["kind"] == "rigid"]
    names = {}
    for p in ra: names.setdefault(p["bone"], []).append(p["id"])
    s = "Rigid attachments: " + "; ".join(f'{b}: {", ".join(v) if len(v) < 4 else v[0] + "…" + v[-1] + f" ({len(v)})"}' for b, v in names.items())
    o.append(text(24, 1675, s[:190], 13, fill="#333"))
    return svg_doc(W_, H_, "\n".join(o), "03 · Exploded view — joints, sockets, axes, bend ranges")

# ------------------------------------------------------------------ 04 key poses
HAND_VIEW = {"default": (-95, 45), "pinch": (-60, 50), "grip_suction_wand": (-60, 50), "hold_glass": (-60, 45), "massage_knead": (-60, 50), "grip_clippers": (-35, 25),
             "slap_follow_through": (-100, 65), "point": (-100, 60), "massage_flat": (-100, 60), "apply_cream": (-100, 60)}
CUST_VIEW = {"default": (22, 4), "slapped_left": (0, 4), "slapped_right": (0, 4)}
def wrap(s, n):
    words, lines, cur = s.split(), [], ""
    for wd in words:
        if len(cur) + len(wd) + 1 > n: lines.append(cur); cur = wd
        else: cur = (cur + " " + wd).strip()
    return lines + [cur]

def sheet_keyposes():
    W_ = 1200; cell_w, cell_h = 285, 310; gx = 22
    rows_c = math.ceil(len(CP) / 4); rows_h = math.ceil(len(HP) / 4)
    H_ = 110 + rows_c * (cell_h + 14) + 60 + rows_h * (cell_h + 14) + 20
    o = [text(24, 64, "Target poses the IK/spring layers blend between (stepped holds). Customer: 3/4 head framing. Hand: right, thumb side from above, wrist registered; props are placeholders.", 14, fill="#555")]
    y = 90
    o.append(text(24, y + 4, "CUSTOMER", 18, "bold")); y += 16
    for i, (name, p) in enumerate(CP.items()):
        col, row = i % 4, i // 4
        x0, y0 = gx + col * (cell_w + 8), y + row * (cell_h + 14)
        cid = uid("kc")
        o.append(f'<clipPath id="{cid}"><rect x="{x0}" y="{y0}" width="{cell_w}" height="{cell_h - 62}" rx="8"/></clipPath>')
        o.append(f'<rect x="{x0}" y="{y0}" width="{cell_w}" height="{cell_h}" rx="8" fill="white" stroke="#ddd"/>')
        cam = Cam(*CUST_VIEW.get(name, CUST_VIEW["default"]), 64, x0 + cell_w / 2, y0 + 20 + 4.45 * 64)
        s, _, _ = render(CUST, p["bones"], cam)
        o.append(f'<g clip-path="url(#{cid})">{s}</g>')
        o.append(text(x0 + 10, y0 + cell_h - 42, name, 15, "bold"))
        for k, ln in enumerate(wrap(p["desc"], 40)[:2]): o.append(text(x0 + 10, y0 + cell_h - 24 + k * 15, ln, 12, fill="#555"))
    y += rows_c * (cell_h + 14) + 30
    o.append(text(24, y, "HAND (right)", 18, "bold")); y += 12
    for i, (name, p) in enumerate(HP.items()):
        col, row = i % 4, i // 4
        x0, y0 = gx + col * (cell_w + 8), y + row * (cell_h + 14)
        o.append(f'<rect x="{x0}" y="{y0}" width="{cell_w}" height="{cell_h}" rx="8" fill="white" stroke="#ddd"/>')
        yaw, pitch = HAND_VIEW.get(name, HAND_VIEW["default"])
        cam = Cam(yaw, pitch, 135, x0 + 0.7 * cell_w, y0 + 128)
        s, _, _ = render(HAND, p["bones"], cam, extra_parts=PROPS.get(name, ()))
        cid = uid("kh")
        o.append(f'<clipPath id="{cid}"><rect x="{x0}" y="{y0}" width="{cell_w}" height="{cell_h - 62}" rx="8"/></clipPath>')
        o.append(f'<g clip-path="url(#{cid})">{s}</g>')
        o.append(text(x0 + 10, y0 + cell_h - 42, name, 15, "bold"))
        for k, ln in enumerate(wrap(p["desc"], 40)[:2]): o.append(text(x0 + 10, y0 + cell_h - 24 + k * 15, ln, 12, fill="#555"))
    return svg_doc(W_, H_, "\n".join(o), "04 · Key poses — customer (12) + hand (12)")

# ------------------------------------------------------------------ main
def main():
    sheets = [("01_palette.svg", sheet_palette()), ("02_turnaround.svg", sheet_turnaround()),
              ("03_exploded.svg", sheet_exploded()), ("04_keyposes.svg", sheet_keyposes())]
    for name, svg in sheets:
        open(os.path.join(HERE, name), "w", encoding="utf-8").write(svg)
    inline = lambda s: s.replace("<svg ", '<svg style="width:100%;height:auto" ', 1)
    body = "\n".join(f"<section><h2>{escape(n)}</h2>{inline(s)}</section>" for n, s in sheets)
    html = ('<!DOCTYPE html><html><head><meta charset="utf-8"><title>Salon ragdoll — design sheets</title>'
            '<style>body{margin:0 auto;max-width:1200px;padding:12px;background:#eee;font-family:Segoe UI,Arial}'
            'section{background:#fff;margin:0 0 16px;padding:8px;border-radius:8px}h2{font-size:15px;margin:4px 8px}</style></head>'
            f'<body><h1 style="font-size:20px">Salon ragdoll — design pass (generated from rig.json)</h1>{body}</body></html>\n')
    open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(html)
    print("wrote", ", ".join(n for n, _ in sheets), "index.html")

if __name__ == "__main__":
    main()
