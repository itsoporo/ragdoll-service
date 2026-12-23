#!/usr/bin/env python3
"""Sheets 07-09: the seated customer body (turnaround, exploded joints, key poses).

    python design/gen_body.py   -> design/07_body_turnaround.svg, 08_body_exploded.svg, 09_body_keyposes.svg + png/

Drawn from rig.json `assets.body` + the existing head. Poses, silhouettes and chairs come out of the game's own Luau
(tools/blender/luau_body.py runs src/shared/BodyPose.luau and Chairs.luau), so a drawn pose is a reachable pose.
"""
import math, os, shutil, subprocess, sys
import gen_sheets as g
from gen_sheets import add, sub, mul, dot, cross, norm, mm, tr, f, text, Cam
sys.path.insert(0, os.path.join(g.HERE, "..", "tools", "blender"))
import luau_body

HERE = g.HERE
BODY, CUST = g.RIG["assets"]["body"], g.RIG["assets"]["customer"]
for c in BODY["palette"]:
    g.COL[c["id"]] = c
BONES = {b["name"]: b for b in BODY["bones"]}
HEAD_BONES = [b for b in CUST["bones"] if b["name"] not in ("Root", "Chest")]
CUP_AT = [0.0, 2.36, -1.32]
# sheet pose: face pose (rig.json poses.customer), game expression, chair, camera, caption, timing
P = [("rest, no armrests", "neutral_idle", "idle", "stool", (28, 14), "Stool: up on the toes, shoulders at the ears, hands braced on the thighs, never still. Wooden chair: the same, settled.", "base pose"),
     ("rest, armrests", "neutral_idle", "idle", "salon", (28, 14), "Salon chair: forearms on the pads, feet on the plate. Barber: legs out on the rest. Throne: legs crossed, a hand in the air.", "base pose"),
     ("flinch", "surprised", "surprised", "wood", (20, 10), "Hands jump up beside the face, fingers splayed. Also for wincing.", "in 0.05 s, out 0.4 s"),
     ("slap recoil", "slapped_left", "slapL", "stool", (-28, 12), "Near arm flung out, far arm guards, feet leave the floor.", "at contact, springs, out 0.4 s"),
     ("annoyed", "annoyed", "annoyed", "barber", (14, 12), "Arms crossed, fingers folded over the other arm, right foot taps.", "in 0.35 s"),
     ("delighted", "happy_reveal", "happy", "throne", (24, 10), "Both hands wave, open palms, fingers loose.", "in 0.2 s, 2.2 Hz wave"),
     ("drinking", "drinking", "drink", "wood", (44, 8), "Right hand wraps round the cup and follows it. Left stays on the thigh.", "in 0.25 s"),
     ("knocked", "slapped_left", "knocked", "salon", (18, 12), "Both arms up and out, a big kick.", "in at once, out 0.5 s")]


# ------------------------------------------------------------------ the game's solver
def lua(v):
    if v is None: return "nil"
    if isinstance(v, str): return '"%s"' % v
    if isinstance(v, (list, tuple)): return "V3.new(%s)" % ",".join("%.5f" % x for x in v)
    return repr(v)

def chest_of(face):
    c = g.CP[face]["bones"].get("Chest", {})
    return c.get("rot", [0, 0, 0]), c.get("pos", [0, 0, 0])

def solve_all():
    s = ['local BP, Chairs = load("shared/BodyPose"), load("shared/Chairs")', "local bones = {"]
    s += ['{ name = "%s", parent = %s, position = %s },' % (b["name"], lua(b["parent"]), lua(b["head"])) for b in BODY["bones"]]
    s += ["}", """local fake = { bones = bones, positions = {}, normals = {}, skin = {}, tags = {}, tris = {} }
local sil = {}
for name in BP.SILHOUETTES do sil[name] = { bones = BP.shape(fake, bones, name, "regular").bones, w = BP.SILHOUETTES[name] } end
emit(sil)
local chairs = {}
for id, c in Chairs.BY_ID do chairs[id] = c.parts end
emit(chairs)
local function pose(name, expr, chair, rot, pos)
	local at = CF.new(V3.new(0, 0.6, 0.05))
	local chest = at * CF.new(pos) * CF.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z)) * at:Inverse()
	local rig = BP.new(sil[name].bones, Chairs.get(chair), 3)
	for _ = 1, 90 do rig:step(1 / 60, CF.identity, "idle") end
	if string.sub(expr, 1, 4) == "slap" or expr == "knocked" then rig:hit(V3.new(26, 0, 8)) end
	for _ = 1, if string.sub(expr, 1, 4) == "slap" or expr == "knocked" then 10 else 90 do rig:step(1 / 60, chest, expr) end
	emit(rig.out)
end"""]
    want = [("classic", expr, chair, *chest_of(face)) for _, face, expr, chair, *_ in P] + [(n, "idle", c, [0, 0, 0], [0, 0, 0]) for n, c in (("classic", "stool"), ("broad", "wood"), ("curvy", "salon"))]
    s += ["pose(%s)" % ", ".join(lua(x) for x in w) for w in want]
    sil, chairs, *poses = luau_body.dump("\n".join(s))
    return sil, chairs, poses

def to_euler(R):  # R = Rx*Ry*Rz
    return [math.degrees(math.atan2(-R[1][2], R[2][2])), math.degrees(math.asin(max(-1, min(1, R[0][2])))), math.degrees(math.atan2(-R[0][1], R[0][0]))]

def pose_of(out, face):
    pose = dict(g.CP[face]["bones"])
    for n, (p, x, y, z) in out.items():
        pose[n] = {"pos": p, "rot": to_euler(tr([x, y, z]))}
    return pose

SIL, CHAIRS, SOLVED = solve_all()

def whole(sil):
    """The sheet's customer in one silhouette: head from the bust rig, everything below from the body rig."""
    w = SIL[sil]["w"]; at = {b["name"]: b["position"] for b in SIL[sil]["bones"]}
    def k(y):
        t = max(0, min(1, (y + 0.25) / 1.05)); u = max(0, min(1, (y + 0.95) / 0.7))
        return w["waist"] + (w["chest"] - w["waist"]) * t if y > -0.25 else w["hip"] + (w["waist"] - w["hip"]) * u
    bones = []
    for b in BODY["bones"]:
        d = sub(at[b["name"]], b["head"]); bones.append({**b, "head": at[b["name"]], "tail": add(b["tail"], d)})
    parts = []
    for p in BODY["parts"]:
        q = dict(p); d = sub(at[p["bone"]], BONES[p["bone"]]["head"])
        if p["type"] == "ellipsoid":
            s = k(p["center"][1]) if p["bone"] in ("Pelvis", "Chest") and p["id"] != "NeckSkin" else 1
            q["center"] = add(add(p["center"], d), [p["center"][0] * (s - 1), 0, 0]); q["radii"] = [p["radii"][0] * s, *p["radii"][1:]]
        parts.append(q)
    if w["bust"] > 0.1:
        parts += [{"id": "Bust" + s_, "type": "ellipsoid", "group": "shirt", "color": "shirt", "bone": "Chest", "center": [0.36 * m, 0.5, -0.33], "radii": [0.36, 0.32, 0.3]} for s_, m in (("R", 1), ("L", -1))]
    parts += [p for p in CUST["parts"] if not p["id"].startswith(("Cape", "Collar"))]
    return {"bones": bones + HEAD_BONES, "parts": parts, "draw_groups": {**CUST["draw_groups"], **BODY["draw_groups"]}}

WHOLE = {n: whole(n) for n in SIL}

def arc(a, b):
    c = cross(a, b); s = math.sqrt(dot(c, c)); C = dot(a, b)
    if s < 1e-6: return g.I3
    x, y, z = mul(c, 1 / s); t = 1 - C
    return [[t * x * x + C, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + C, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + C]]

def standing(sil):
    """Not a game pose: legs and arms straight down, to judge the proportions."""
    at = {b["name"]: b["position"] for b in SIL[sil]["bones"]}; pose = {}
    for s, m in (("R", 1), ("L", -1)):
        for chain, dirs in ((("Thigh", "Shin", "Foot"), ([0.03 * m, -1, 0.02], [0.02 * m, -1, 0.05])), (("UpperArm", "LowerArm", "Hand"), ([0.16 * m, -1, 0.05], [0.05 * m, -1, -0.12]))):
            R = g.I3
            for a, b, d in zip(chain, chain[1:], dirs):
                W = arc(norm(sub(at[b + s], at[a + s])), norm(d)); pose[a + s] = {"rot": to_euler(mm(tr(R), W))}; R = W
            pose[chain[2] + s] = {"rot": to_euler(mm(tr(R), g.I3 if chain[2] == "Foot" else mm(g.rx(math.radians(-82)), g.rz(math.radians(80 * m)))))}
        for n, c in (("Index", 10), ("Middle", 14), ("Ring", 17), ("Little", 20)):
            pose[n + "1" + s] = pose[n + "2" + s] = {"rot": [-c, 0, 0]}
    return pose


# ------------------------------------------------------------------ drawing
def hull(pts):
    pts = sorted(set((round(x, 2), round(y, 2)) for x, y in pts))
    def half(it):
        o = []
        for p in it:
            while len(o) > 1 and (o[-1][0] - o[-2][0]) * (p[1] - o[-2][1]) - (o[-1][1] - o[-2][1]) * (p[0] - o[-2][0]) <= 0: o.pop()
            o.append(p)
        return o[:-1]
    return half(pts) + half(pts[::-1])

RING = [(math.cos(a * math.pi / 8), math.sin(a * math.pi / 8)) for a in range(16)]
SHAPE = {"box": [(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)],
         "cyl": [(c / 2, y, s / 2) for y in (-.5, .5) for c, s in RING],
         "ball": [(c / 2 * k, h / 2, s / 2 * k) for h, k in ((-1, 0), (-.7, .71), (0, 1), (.7, .71), (1, 0)) for c, s in RING]}

def chair(cam, id, front=None):
    """front = None: all of it; else only the parts in front of (True) / behind (False) the sitter."""
    o = []
    for p in sorted(CHAIRS[id], key=lambda p: cam.depth(p["cf"][0])):
        c, x, y, z = p["cf"]; s = p["size"]
        if front is not None and front != (cam.depth(c) > 0.75 or (cam.depth(c) > 0 and abs(c[0]) > 1.4 and c[1] < -0.9)): continue
        q = hull([cam.p(add(c, add(add(mul(x, u * s[0]), mul(y, v * s[1])), mul(z, w * s[2])))) for u, v, w in SHAPE[p["shape"]]])
        col = "#" + "".join("%02X" % round(255 * k) for k in p["color"])
        o.append(f'<polygon points="{" ".join(f"{f(a)},{f(b)}" for a, b in q)}" fill="{col}" stroke="#4A3F45" stroke-width="0.8" stroke-linejoin="round"/>')
    return "\n".join(o)

def person(cam, sil, pose, id=None, extra=()):
    s, W, _ = g.render(WHOLE[sil], pose, cam, extra_parts=extra)
    return "\n".join([chair(cam, id, False), s, chair(cam, id, True)] if id else [s]), W

def cup_part():
    return [{"id": "Cup", "type": "ellipsoid", "group": "prop", "color": "glass", "bone": "Pelvis", "center": CUP_AT, "radii": [0.21, 0.3, 0.21], "rot": [-28, 0, 0]}]

def sheet_turnaround():
    W_, H_, sc = 1760, 1330, 58
    top, chin = 4.07, 1.97
    o = [text(24, 64, "Adult proportions round the unchanged head: neck, broad shoulders, waist, hips, long limbs, five-digit hands. 58 px per stud. Hair is a placeholder.", 14, fill="#555")]
    # standing: how many heads tall
    gy = 330
    foot = 0
    for i, (sil, yaw) in enumerate((("classic", 0), ("classic", 90), ("broad", 0), ("curvy", 0), ("curvy", 40))):
        cam = Cam(yaw, 0, sc, 260 + i * 330, gy)
        s, W = person(cam, sil, standing(sil)); o.append(s)
        foot = W["FootR"][0][1] - 0.45
        o.append(text(260 + i * 330, 712, ("Classic", "Classic, side", "Broad", "Curvy", "Curvy, three-quarter")[i], 17, "bold", "middle"))
    head = top - chin
    n = (top - foot) / head
    for k in range(6):
        y = gy - (top - k * head) * sc
        if top - k * head >= foot - 0.3: o.append(f'<line x1="70" y1="{f(y)}" x2="{W_ - 60}" y2="{f(y)}" stroke="#999" stroke-dasharray="5 4"/>' + text(64, y + 4, f"{k}", 13, anchor="end", fill="#777"))
    o.append(text(24, 736, f"Standing height {top - foot:.1f} studs = {n:.1f} heads (head without hair {head:.1f}).", 14, fill="#555"))
    o.append(f'<line x1="70" y1="{f(gy - foot * sc)}" x2="{W_ - 60}" y2="{f(gy - foot * sc)}" stroke="#555"/>')
    # seated on the real chairs
    gy = 1090
    for h, lab in ((4.07, "4.07 crown"), (1.97, "1.97 chin"), (1.0, "1.0 shoulder"), (-0.55, "-0.55 armrest"), (-1.4, "-1.40 seat"), (-2.6, "-2.60 floor")):
        y = gy - h * sc
        o.append(f'<line x1="100" y1="{f(y)}" x2="{W_ - 10}" y2="{f(y)}" stroke="#bbb" stroke-dasharray="5 4"/>' + text(96, y + 4, lab, 11, anchor="end", fill="#777"))
    seats = (("classic", "stool", 0, 0, 8), ("classic", "stool", 90, 0, 8), ("classic", "stool", 180, 0, 8), ("broad", "wood", 38, 14, 9), ("curvy", "salon", 38, 14, 10))
    for i, (sil, id, yaw, pitch, k) in enumerate(seats):
        cam = Cam(yaw, pitch, sc, 260 + i * 330, gy)
        s, W = person(cam, sil, pose_of(SOLVED[k], "neutral_idle"), id); o += [s, g.joint_dots({"bones": [b for b in BODY["bones"] if not b["name"][-2].isdigit()]}, W, BONES, cam, 2.5)]
        o.append(text(260 + i * 330, H_ - 24, ("Front", "Side", "Back", "Broad on the wooden chair", "Curvy on the salon chair")[i], 17, "bold", "middle"))
    return g.svg_doc(W_, H_, "\n".join(o), "07 · Body turnaround: adult customer, three silhouettes")

EXPLODE = {"Belly": [0, -0.2, -0.9], "Chest": [0, 0.8, 0]}
for s, k in (("R", 1), ("L", -1)):
    EXPLODE.update({"UpperArm" + s: [0.6 * k, 0, 0], "LowerArm" + s: [0.3 * k, -0.3, -0.3], "Hand" + s: [0.1 * k, -0.15, -0.5],
                    "Thigh" + s: [0.25 * k, -0.4, -0.3], "Shin" + s: [0, -0.4, -0.1], "Foot" + s: [0, -0.35, -0.1]})
DIGITS = ("Index", "Middle", "Ring", "Little", "Thumb")
HAND_X = {}
for i, d in enumerate(DIGITS):
    HAND_X[d + "1R"] = [-0.28, 0, 0.02] if d == "Thumb" else [(i - 1.5) * 0.09, 0, -0.16]
    HAND_X[d + "2R"] = [-0.09, 0, -0.14] if d == "Thumb" else [0, 0, -0.16]

def sheet_exploded():
    W_, H_ = 1760, 1240
    digit = lambda n: n[-2].isdigit()
    body = {**BODY, "bones": [b for b in BODY["bones"] if not digit(b["name"])], "parts": [p for p in BODY["parts"] if not digit(p["bone"])]}
    hand = {**BODY, "bones": [{**b, "parent": None} if b["name"] == "HandR" else b for b in BODY["bones"] if b["name"] == "HandR" or (digit(b["name"]) and b["name"].endswith("R"))]}
    names = {b["name"] for b in hand["bones"]}
    hand["parts"] = [{**p, "group": p["bone"]} for p in BODY["parts"] if p["bone"] in names]
    hand["draw_groups"] = {}
    o = [g.legend_drivers(24, 92), text(24, 66, "Dot = joint, ring = its socket on the parent, dashed = connection, dash-dot = primary axis, arc = bend range. The head rig (sheet 03) plugs in at Chest.", 14, fill="#555"),
         f'<rect x="20" y="108" width="1040" height="980" rx="10" fill="white" stroke="#ddd"/><rect x="1074" y="108" width="666" height="980" rx="10" fill="white" stroke="#ddd"/>']
    cam = Cam(30, 16, 104, 540, 560)
    o.append(g.exploded_panel(body, EXPLODE, cam, (20, 120, 1040, 950), 205, {"L": 420}))
    o.append(f'<rect x="34" y="122" width="250" height="280" rx="8" fill="{g.BG}" stroke="#ccc"/>')
    ci = Cam(30, 16, 36, 165, 290)
    s, W = person(ci, "classic", pose_of(SOLVED[8], "neutral_idle"))
    o += [s, text(159, 140, "assembled, same view", 13, "bold", "middle"), text(1407, 140, "Right hand (left mirrors it)", 17, "bold", "middle")]
    # seen from above and in front, like the player sees it
    at = BONES["HandR"]["head"]; hc = Cam(12, 62, 300, 0, 0); x, y = hc.p(add(at, [0, 0, -0.55]))
    o.append(g.exploded_panel(hand, HAND_X, Cam(12, 62, 300, 1407 - x, 600 - y), (1074, 170, 666, 890), 150).replace('stroke-width="9.0"', 'stroke-width="3"'))
    notes = ["Shells: shirt with short sleeves (Pelvis, Belly, Chest, UpperArm) · neck and arms in one skin (Chest to the finger tips) · trousers (Pelvis, Thigh, Shin) · shoes (Foot, rigid). Each shell runs inside the next, so no seam opens at a bend.",
             "Arms and legs: two-bone IK with a pole direction for elbow and knee; both segments stretch up to 15% when the target is out of reach. The forearm takes half of the hand's twist. Feet stay flat on what the chair offers except for a kick.",
             "Each finger: knuckle (curl + spread) and middle joint (curl). One grip = first joint, second joint, spread, thumb; the outer fingers curl a little more. Chest copies the head mesh's Chest every frame, so neck and shoulders cannot part."]
    for i, n in enumerate(notes):
        for j, ln in enumerate(g.wrap(n, 250)): o.append(text(24, 1116 + i * 40 + j * 17, ln, 13, fill="#333"))
    return g.svg_doc(W_, H_, "\n".join(o), "08 · Body exploded: joints, sockets, axes, bend ranges")

def sheet_keyposes():
    cw, ch_, sc = 420, 560, 56
    W_, H_ = 24 + 4 * (cw + 12), 96 + 2 * (ch_ + 14) + 12
    o = [text(24, 64, "Solved by the game's own code (src/shared/BodyPose.luau) on the game's own chairs (src/shared/Chairs.luau); faces are the existing expressions.", 14, fill="#555")]
    for i, (name, face, expr, id, view, desc, timing) in enumerate(P):
        x0, y0 = 24 + (i % 4) * (cw + 12), 84 + (i // 4) * (ch_ + 14)
        o.append(f'<rect x="{x0}" y="{y0}" width="{cw}" height="{ch_}" rx="10" fill="white" stroke="#ddd"/>')
        cam = Cam(*view, sc, x0 + cw / 2, y0 + 292)
        s, W = person(cam, "classic", pose_of(SOLVED[i], face), id, cup_part() if expr == "drink" else ())
        o += [s, text(x0 + 12, y0 + ch_ - 56, name, 16, "bold"), text(x0 + cw - 12, y0 + ch_ - 56, timing, 11, anchor="end", fill="#8E24AA")]
        for k, ln in enumerate(g.wrap(desc, 62)[:2]): o.append(text(x0 + 12, y0 + ch_ - 36 + k * 16, ln, 13, fill="#555"))
    return g.svg_doc(W_, H_, "\n".join(o), "09 · Body key poses")

def main():
    exe = shutil.which("msedge") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
    for name, svg in (("07_body_turnaround", sheet_turnaround()), ("08_body_exploded", sheet_exploded()), ("09_body_keyposes", sheet_keyposes())):
        path = os.path.join(HERE, name + ".svg")
        open(path, "w", encoding="utf-8", newline="\n").write(svg)
        w, h = svg.split('width="')[1].split('"')[0], svg.split('height="')[1].split('"')[0]
        subprocess.run([exe, "--headless=new", "--disable-gpu", f"--window-size={w},{h}", "--hide-scrollbars", "--screenshot=" + os.path.join(HERE, "png", name + ".png"), "file:///" + path.replace("\\", "/")], check=True, capture_output=True)
        print("wrote", name)

if __name__ == "__main__":
    main()
