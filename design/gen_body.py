#!/usr/bin/env python3
"""Sheets 07-09: the seated customer body (turnaround, exploded joints, key poses).

    python design/gen_body.py   -> design/07_body_turnaround.svg, 08_body_exploded.svg, 09_body_keyposes.svg + png/

Drawn from rig.json `assets.body` + the existing head, with the same IK the game runs (src/shared/BodyPose.luau),
so a drawn pose is a reachable pose.
"""
import math, os, shutil, subprocess
import gen_sheets as g
from gen_sheets import add, sub, mul, dot, cross, norm, mm, mv, tr, f, text, Cam

HERE = g.HERE
BODY, CUST = g.RIG["assets"]["body"], g.RIG["assets"]["customer"]
POSES = g.RIG["poses"]["body"]
for c in BODY["palette"]:
    g.COL[c["id"]] = c
BONES = {b["name"]: b for b in BODY["bones"]}
STRETCH = 1.15
# the sheet's customer: head from the bust rig, everything below the collar from the body rig
WHOLE = {"bones": BODY["bones"] + [b for b in CUST["bones"] if b["name"] not in ("Root", "Chest")],
         "parts": BODY["parts"] + [p for p in CUST["parts"] if not p["id"].startswith("Cape")],
         "draw_groups": {**CUST["draw_groups"], **BODY["draw_groups"]}}
CUP_AT = [0.0, 2.36, -1.32]
FACE = {"sit_relaxed": "neutral_idle", "flinch": "surprised", "slap_recoil": "slapped_left", "annoyed_crossed": "annoyed",
        "delighted": "happy_reveal", "drinking": "drinking", "breathing_idle": "neutral_idle"}
CHAIR = [("back", (-1.5, -0.5, 1.35), (1.5, 1.5, 1.85)), ("seat", (-1.5, -1.0, -1.1), (1.5, -0.4, 1.5)),
         ("arm", (-1.9, 0.125, -0.7), (-1.4, 0.475, 1.5)), ("arm", (1.4, 0.125, -0.7), (1.9, 0.475, 1.5)),
         ("foot", (-1.2, -2.025, -1.8), (1.2, -1.775, -1.0))]
CHAIR_COL = {"back": "#E6DCD2", "seat": "#E0D4C8", "arm": "#CFC1B2", "foot": "#C3CAD2"}


# ------------------------------------------------------------------ IK (mirrors BodyPose.luau)
def axis_angle(k, a):
    c, s = math.cos(a), math.sin(a); x, y, z = k; t = 1 - c
    return [[t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x],
            [t * x * z - s * y, t * y * z + s * x, t * z * z + c]]

def arc(a, b):
    k = cross(a, b); s = math.sqrt(dot(k, k))
    return g.I3 if s < 1e-6 else axis_angle(mul(k, 1 / s), math.atan2(s, dot(a, b)))

def frame(d, up):
    x = norm(d); z = norm(cross(x, up)); y = cross(z, x)
    return tr([x, y, z])

def ik(S, T, l1, l2, pole):
    v = sub(T, S); d = math.sqrt(dot(v, v)); u = norm(v)
    k = min(max(d / ((l1 + l2) * 0.999), 1), STRETCH); l1, l2 = l1 * k, l2 * k
    d = min(d, l1 + l2 - 1e-4); T = add(S, mul(u, d))
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    p = norm(sub(pole, mul(u, dot(pole, u))))
    return add(S, add(mul(u, a), mul(p, math.sqrt(max(l1 * l1 - a * a, 0))))), T, k

def to_euler(R):  # R = Rx*Ry*Rz
    return [math.degrees(math.atan2(-R[1][2], R[2][2])), math.degrees(math.asin(max(-1, min(1, R[0][2])))), math.degrees(math.atan2(-R[0][1], R[0][0]))]

def mirror_arm(a):
    m = lambda v: [-v[0], v[1], v[2]]
    return {**a, "at": m(a["at"]), "pole": m(a["pole"]), "fingers": m(a["fingers"]), "palm": m(a["palm"])}

def pose_bones(name):
    p = POSES[name]
    out = {k: v for k, v in g.CP[FACE[name]]["bones"].items()}
    chest = dict(out.get("Chest", {}))
    if p.get("breath"): chest = {"rot": [3.5, 0, 0], "pos": [0, 0.05, 0]}
    out["Chest"] = chest
    W, bones = g.solve(WHOLE, out)
    Rc = W["Chest"][1]
    for s in "RL":
        a = p.get(s) or mirror_arm(p["R"])
        S = W["UpperArm" + s][0]
        E0, W0, H0 = BONES["UpperArm" + s]["head"], BONES["LowerArm" + s]["head"], BONES["Hand" + s]["head"]
        at, pole = a["at"], a["pole"]
        if a["on"] == "chest": at, pole = add(W["Chest"][0], mv(Rc, sub(at, BONES["Chest"]["head"]))), mv(Rc, pole)
        if a["on"] == "cup": at = add(CUP_AT, at)
        d1, d2 = sub(W0, E0), sub(H0, W0)
        E, T, k = ik(S, at, math.sqrt(dot(d1, d1)), math.sqrt(dot(d2, d2)), pole)
        Ru = mm(arc(norm(mv(Rc, d1)), norm(sub(E, S))), Rc)
        Rl = mm(arc(norm(mv(Ru, d2)), norm(sub(T, E))), Ru)
        Rh = mm(frame(a["fingers"], a["palm"]), tr(frame([0, 0, -1], [0, -1, 0])))
        out["UpperArm" + s] = {"rot": to_euler(mm(tr(Rc), Ru))}
        out["LowerArm" + s] = {"rot": to_euler(mm(tr(Ru), Rl)), "pos": mul(d1, k - 1)}
        out["Hand" + s] = {"rot": to_euler(mm(tr(Rl), Rh)), "pos": mul(d2, k - 1)}
        out["Fingers" + s] = {"rot": [-a["curl"], 0, 0]}
        out["Thumb" + s] = {"rot": [0, (-1 if s == "R" else 1) * a["curl"] * 0.6, 0]}
        kick = p.get("kick", 0) * (1 if s == "R" else 0.55)
        out["Shin" + s] = {"rot": [kick, 0, 0]}
        out["Foot" + s] = {"rot": [-kick * 0.5 + (16 if name == "annoyed_crossed" and s == "R" else 0), 0, 0]}
    return out


# ------------------------------------------------------------------ drawing
def chair(cam):
    o, faces = [], []
    for kind, lo, hi in CHAIR:
        P = [[(lo, hi)[i >> a & 1][a] for a in range(3)] for i in range(8)]
        for ax in range(3):
            for side in (0, 1):
                n = [0, 0, 0]; n[ax] = 1 if side else -1
                if dot(n, cam.d) <= 0.01: continue
                q = [i for i in range(8) if (i >> ax & 1) == side]
                q = [q[0], q[1], q[3], q[2]]
                c = [sum(P[i][a] for i in q) / 4 for a in range(3)]
                faces.append((cam.depth(c), kind, [cam.p(P[i]) for i in q], ax))
    for _, kind, q, ax in sorted(faces, key=lambda t: t[0]):
        o.append(f'<polygon points="{" ".join(f"{f(x)},{f(y)}" for x, y in q)}" fill="{CHAIR_COL[kind]}" fill-opacity="{0.75 if ax == 1 else 0.95}" stroke="#A89A8C" stroke-width="1.2" stroke-linejoin="round"/>')
    return "\n".join(o)

CAPE = [{"id": "Cape" + k, "type": "ellipsoid", "group": "cape", "color": "cape", "bone": "Chest", "center": c, "radii": r_} for k, c, r_ in
        (("A", [0, 1.0, 0.08], [1.36, 0.42, 0.82]), ("R", [0.9, 0.96, 0.08], [0.62, 0.36, 0.66]), ("L", [-0.9, 0.96, 0.08], [0.62, 0.36, 0.66]))]

def cup_part():
    return [{"id": "Cup", "type": "ellipsoid", "group": "prop", "color": "glass", "bone": "Pelvis", "center": CUP_AT, "radii": [0.21, 0.3, 0.21], "rot": [-28, 0, 0]}]

def sheet_turnaround():
    W_, H_, sc = 1500, 690, 74
    gy = 440
    o = [g.legend_drivers(1020, 40), text(24, 64, "Seated rest pose on the real chair (dimensions from World.luau). Dots = joint centres. 74 px per stud. Data origin = seat origin, 2.6 studs over the floor.", 14, fill="#555")]
    for h, lab in ((4.24, "4.24 hair top"), (1.78, "1.78 chin"), (1.02, "1.02 shoulder"), (0.475, "0.48 armrest"), (-0.4, "-0.40 seat"), (-1.775, "-1.78 footrest")):
        y = gy - h * sc
        o.append(f'<line x1="118" y1="{f(y)}" x2="{W_ - 10}" y2="{f(y)}" stroke="#bbb" stroke-dasharray="5 4"/>' + text(112, y + 4, lab, 12, anchor="end", fill="#777"))
    p = pose_bones("sit_relaxed")
    for i, (name, yaw, pitch) in enumerate((("Front", 0, 0), ("Side", 90, 0), ("Back", 180, 0), ("Three-quarter", 38, 14))):
        cx = 280 + i * 345
        cam = Cam(yaw, pitch, sc, cx, gy)
        ch = chair(cam)
        s, W, bones = g.render(WHOLE, p, cam)
        o += ([s, ch] if name == "Back" else [ch, s])
        o.append(g.joint_dots(BODY, W, BONES, cam, 3))
        o.append(text(cx, H_ - 32, name, 17, "bold", "middle"))
    return g.svg_doc(W_, H_, "\n".join(o), "07 · Body turnaround: seated customer")

EXPLODE = {"Belly": [0, -0.25, -1.0], "Chest": [0, 0.75, 0]}
for s, k in (("R", 1), ("L", -1)):
    EXPLODE.update({"UpperArm" + s: [0.55 * k, 0, 0], "LowerArm" + s: [0.3 * k, -0.25, -0.35], "Hand" + s: [0.1 * k, -0.1, -0.45], "Fingers" + s: [0, 0, -0.35], "Thumb" + s: [-0.35 * k, 0, -0.1],
                    "Thigh" + s: [0.2 * k, -0.35, -0.35], "Shin" + s: [0, -0.35, -0.1], "Foot" + s: [0, -0.35, -0.1]})

def sheet_exploded():
    W_, H_ = 1400, 1120
    o = [g.legend_drivers(24, 92), text(24, 66, "Dot = joint, ring = its socket on the parent, dashed = connection, dash-dot = primary axis, arc = bend range. The head rig (sheet 03) plugs in at Chest.", 14, fill="#555"),
         f'<rect x="20" y="108" width="1360" height="860" rx="10" fill="white" stroke="#ddd"/>']
    cam = Cam(32, 16, 120, 700, 520)
    o.append(g.exploded_panel(BODY, EXPLODE, cam, (20, 120, 1360, 830), 250, {"L": 430}))
    o.append(f'<rect x="34" y="122" width="270" height="272" rx="8" fill="{g.BG}" stroke="#ccc"/>')
    ci = Cam(32, 16, 41, 175, 318)
    s, W, _ = g.render(WHOLE, pose_bones("sit_relaxed"), ci)
    o += [s, g.joint_dots(BODY, W, BONES, ci, 2), text(169, 140, "assembled, same view", 13, "bold", "middle")]
    notes = ["Shells: shirt with short sleeves (Pelvis, Belly, Chest, UpperArm) · bare arms and hands (UpperArm to Fingers, Thumb) · trousers (Pelvis, Thigh, Shin) · shoes (Foot, rigid). Each shell runs inside the next, so no seam opens at a bend.",
             "Arm: elbow from two-bone IK with a pole direction; both segments stretch up to 15% when the target is out of reach. The forearm takes half of the hand's twist.",
             "Chest copies the head mesh's Chest every frame, so collar and shoulders cannot part. Legs do not leave the footrest except for a kick."]
    for i, n in enumerate(notes):
        for j, ln in enumerate(g.wrap(n, 200)): o.append(text(24, 996 + i * 40 + j * 17, ln, 13, fill="#333"))
    return g.svg_doc(W_, H_, "\n".join(o), "08 · Body exploded: joints, sockets, axes, bend ranges")

VIEW = {"drinking": (48, 8), "annoyed_crossed": (18, 12), "slap_recoil": (-32, 12)}
TIMING = {"sit_relaxed": "base, weight 1 minus the others", "flinch": "in 0.05 s, out 0.4 s", "slap_recoil": "in at contact, springs overshoot, out 0.4 s", "annoyed_crossed": "in 0.35 s, slow and deliberate",
          "delighted": "in 0.2 s with overshoot, 2.2 Hz wave", "drinking": "in 0.25 s, hand follows the cup", "breathing_idle": "0.2-0.26 Hz loop"}

def sheet_keyposes():
    cw, ch_, sc = 360, 490, 59
    W_, H_ = 24 + 4 * (cw + 12), 96 + 2 * (ch_ + 14) + 12
    o = [text(24, 64, "Targets for the IK and springs. Every arm here is solved by the game's own two-bone IK from wrist target + elbow direction; faces are the existing expressions.", 14, fill="#555")]
    caped = {"desc": "Haircut orders only: a short barber cape over the shoulders, hem at the elbows. Hands and forearms stay out.", "R": POSES["sit_relaxed"]["R"]}
    for i, (name, p) in enumerate([*POSES.items(), ("with_cape", caped)]):
        x0, y0 = 24 + (i % 4) * (cw + 12), 84 + (i // 4) * (ch_ + 14)
        o.append(f'<rect x="{x0}" y="{y0}" width="{cw}" height="{ch_}" rx="10" fill="white" stroke="#ddd"/>')
        cam = Cam(*VIEW.get(name, (24, 12)), sc, x0 + cw / 2, y0 + 270)
        s, W, _ = g.render(WHOLE, pose_bones("sit_relaxed" if p is caped else name), cam, extra_parts=cup_part() if name == "drinking" else CAPE if p is caped else ())
        o += [chair(cam), s]
        if name == "breathing_idle":
            x, y = x0 + cw - 40, y0 + 230
            o.append(f'<path d="M{x},{y} v-34" stroke="#F57C00" stroke-width="3"/>' + g.arrow_head(x, y - 36, 0, -1, "#F57C00", 11) + g.arrow_head(x, y + 2, 0, 1, "#F57C00", 11))
        o.append(text(x0 + 12, y0 + ch_ - 62, name, 16, "bold") + text(x0 + cw - 12, y0 + ch_ - 62, TIMING.get(name, ""), 11, anchor="end", fill="#8E24AA"))
        for k, ln in enumerate(g.wrap(p["desc"], 54)[:3]): o.append(text(x0 + 12, y0 + ch_ - 43 + k * 16, ln, 13, fill="#555"))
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
