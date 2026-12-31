"""Design sheet of the phone call surprise, drawn before the mesh: python design/art/surprises/phonecall/sheet.py -> phonecall_sheet.png
Phone measurements, colours and poses come from tools/blender/surprises/phonecall_design.py; customers are drawn by design/gen_body.py from
the game's own solver, so a drawn pose is a reachable pose."""
import math, os, shutil, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, *[".."] * 4))
sys.path[:0] = [os.path.join(ROOT, "design"), os.path.join(ROOT, "tools", "blender", "surprises")]
import gen_sheets as g
import gen_body as b
import phonecall_design as D

INK, HEX = "#2A2140", {k: v[0] for k, v in D.PALETTE.items()}
A = lambda v: np.array(v, float)
unit = lambda v: A(v) / np.linalg.norm(v)


def axis(up, face):                       # columns x, y, z of a frame whose -Z is `face`
    y = unit(up); z = -unit(A(face) - y * (A(face) @ y))
    return np.stack([np.cross(y, z), y, z], 1)


def tilt(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return A([[1, 0, 0], [0, c, -s], [0, s, c]])


def slab(y0, y1, z0, z1, inset=0, w=D.W, r=D.ROUND):
    r = max(r - inset, .02); q = []
    for cx, cy, a0 in ((w / 2 - inset - r, y1 - inset - r, 0), (-w / 2 + inset + r, y1 - inset - r, 90), (-w / 2 + inset + r, y0 + inset + r, 180), (w / 2 - inset - r, y0 + inset + r, 270)):
        for a in np.radians(a0 + np.linspace(0, 90, 6)):
            q += [(cx + r * math.cos(a), cy + r * math.sin(a), z) for z in (z0, z1)]
    return A(q)


def disc(x, y, z, r, rx=None):
    a = np.linspace(0, 2 * math.pi, 28, endpoint=False)
    return np.c_[x + (rx or r) * np.cos(a), y + r * np.sin(a), np.full(28, z)]


def shapes():
    """(piece, colour, points, outward normal or None): hulls. One with a normal is drawn only from its side."""
    I, O, q = (0, 0, -1), (0, 0, 1), []
    for piece, (y0, y1) in (("body", D.BODY), ("lid", D.LID)):
        q += [(piece, "leaf", slab(y0, y1, .02, D.T - .02), None), (piece, "lime", slab(y0, y1, 0, D.T, .03), None), (piece, "ink", slab(y0, y1, 0, 0, .065), I)]
    for r in range(4):
        for c in range(3):
            q.append(("body", "cream", slab(-.64 + r * .085, -.58 + r * .085, 0, 0, 0, .1, .02) + [(c - 1) * .135, 0, 0], I))
    q += [("body", "mint", slab(-.27, -.17, 0, 0, 0, .13, .04) + [.135, 0, 0], I), ("body", "coral", slab(-.27, -.17, 0, 0, 0, .13, .04) + [-.135, 0, 0], I)]
    q += [("lid", "sky", slab(.17, .49, 0, 0, 0, .36, .04), I), ("lid", "cream", slab(.565, .605, 0, 0, 0, .2, .02), I)]
    q += [("light", "ink", disc(D.LIGHT[0], D.LIGHT[1], D.T, D.LIGHT[2] + .025), O), ("light", "sun", disc(D.LIGHT[0], D.LIGHT[1], D.T, D.LIGHT[2]), O)]
    r, l = D.BARREL
    a = np.linspace(0, 2 * math.pi, 20, endpoint=False)
    q.append(("body", "leaf", np.concatenate([np.c_[np.full(20, x), r * np.cos(a), r * np.sin(a)] for x in (-l / 2, l / 2)]), None))
    p0, p1, r, ball = D.AERIAL
    ring = lambda c, k: np.c_[c[0] + k * np.cos(a), np.full(20, c[1]), c[2] + k * np.sin(a)]
    q.append(("body", "ink", np.concatenate([ring(p0, r), ring(p1, r)]), None))
    q.append(("body", "coral", np.concatenate([[(p1[0] + ball * math.cos(v) * math.cos(u), p1[1] + ball * math.sin(v), p1[2] + ball * math.cos(v) * math.sin(u)) for u in a] for v in np.linspace(-1.5, 1.5, 7)]), None))
    return [(a, c, P * D.SCALE, n) for a, c, P, n in q]


SHAPES = shapes()


def phone(cam, R, o, lid, apart=0, flash=False):
    L, items = tilt(lid), {}
    for piece, col, P, normal in SHAPES:
        M = L if piece != "body" else np.eye(3)
        off = A({"body": (0, 0, 0), "lid": (0, apart, 0), "light": (0, apart, apart * .9)}[piece])
        X = ((P + off) @ M.T) @ R.T + o
        if normal is None or (R @ M @ A(normal)) @ A(cam.d) > .05:
            # painter: whole piece by whole piece; the aerial and the hinge by themselves
            key = "aerial" if P[:, 0].min() > .1 * D.SCALE and normal is None else "hinge" if col == "leaf" and len(P) == 40 else "lid" if piece == "light" and not apart else piece
            items.setdefault(key, []).append((col, X, normal))
    s = []
    for key in sorted(items, key=lambda k: float((items[k][0][1] @ A(cam.d)).mean())):
        for col, X, normal in items[key]:
            q = b.hull([cam.p(list(p)) for p in X])
            c = "#FFF3B0" if col == "sun" and flash else HEX[col]
            s.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % (" ".join("%.1f,%.1f" % p for p in q), c, INK, max(.7, cam.s * (.022 if normal is None else .009))))
    return "\n".join(s)


# ---------------------------------------------------------------------------------------- the customer
BONES = "local bones = {" + "".join('{ name = "%s", parent = %s, position = %s },' % (x["name"], b.lua(x["parent"]), b.lua(x["head"])) for x in b.BODY["bones"]) + "}\n"
NAMES = list(D.POSES)
OUTS = dict(zip(NAMES, D.solved(BONES, NAMES)))
HANDS = {x["name"] for x in b.BODY["bones"] if x["name"].endswith("R") and x["name"].startswith(("Hand", "Index", "Middle", "Ring", "Little", "Thumb"))}


def customer(cam, name, front):
    """front = the hand is on the viewer's side of the phone."""
    p = D.POSES[name]
    pose = b.pose_of(OUTS[name], p["face"])
    for k in ("chest", "neck", "head"):
        pose[k.title()] = {**pose.get(k.title(), {}), "rot": list(p[k]), "pos": [0, 0, 0]}
    s, W = b.person(cam, "classic", pose, "salon")
    bone = p["arm"]["on"].title()
    at, R, _ = W[bone]; R = A(R); rest = A({"Head": (0, 2.1, .05), "Chest": (0, .6, .05)}[bone])
    a = p["arm"]
    F = R @ axis(a["up"], a["face"]); o = R @ (A(a["hinge"]) - rest) + A(at)
    ph = "" if p["lid"] is None else phone(cam, F, o, p["lid"], flash=name == "ring")
    hand = {**b.WHOLE["classic"], "parts": [q for q in b.WHOLE["classic"]["parts"] if q.get("bone") in HANDS]}
    h = g.render(hand, pose, cam)[0] if front else ""
    return (ph + s if name == "clear" else s + ph + h), F, o


def spin(deg_z, deg_x=0):
    c, s = math.cos(math.radians(deg_z)), math.sin(math.radians(deg_z))
    return A([[c, -s, 0], [s, c, 0], [0, 0, 1]]) @ tilt(deg_x)


def arc(x, y):
    """The whole flight in one wide shot from the player's side, by D.flight itself."""
    cam = g.Cam(0, 24, 56, x + 380, y + 262)
    s, _, hinge = customer(cam, "still", False)
    o = [f'<rect x="{x}" y="{cam.p([0, D.FLOOR, 7])[1]:.0f}" width="580" height="400" fill="#EFE7DA"/>', s]
    T = [i / 60 for i in range(0, 106)]
    o.append('<path d="M%s" fill="none" stroke="%s" stroke-width="4" stroke-dasharray="3 9" stroke-linecap="round"/>' % (" L".join("%.1f,%.1f" % cam.p(list(D.flight(hinge, t))) for t in T), HEX["coral"]))
    for t, turn, lid in ((.05, 10, D.OPEN), (.22, 170, -50), (.42, 400, -110), (.66, 640, -40), (.90, 810, D.SHUT), (1.76, 900, D.SHUT)):
        flat = t > .85
        R = spin(0, 90) @ spin(turn) if flat else spin(turn)
        o.append(phone(cam, R, A(D.flight(hinge, t)), lid))
    for t, word, dx, dy in ((.90, "CLACK!", 62, 34), (1.26, "clack", -86, 8)):
        q = cam.p(list(D.flight(hinge, t)))
        o.append(text(q[0] + dx, q[1] + dy, word, 17, "bold", "middle", fill=HEX["coral"]))
    return "\n".join(o)


text, W_ = g.text, 1760
box = lambda x, y, w, h: f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="white" stroke="#ddd"/>'


def main():
    o = [text(24, 66, "Mid-haircut a chunky flip phone rings. The customer answers, and keeps swinging that ear in front of your scissors. Your answer: smack the phone away.", 15, fill="#555")]
    # 1 palette
    o.append(text(24, 104, "1  Palette", 19, "bold"))
    for i, (k, (h, fin, where)) in enumerate(D.PALETTE.items()):
        x, y = 24 + i * 215, 116
        l = round(.299 * int(h[1:3], 16) + .587 * int(h[3:5], 16) + .114 * int(h[5:], 16))
        o += [box(x, y, 205, 104), f'<rect x="{x + 8}" y="{y + 8}" width="110" height="44" rx="6" fill="{h}" stroke="{INK}"/><rect x="{x + 122}" y="{y + 8}" width="75" height="44" rx="6" fill="rgb({l},{l},{l})" stroke="{INK}"/>',
              text(x + 8, y + 70, f"{k}  {h}", 13, "bold"), text(x + 8, y + 85, fin, 11, fill="#8E24AA"), text(x + 8, y + 99, where, 11, fill="#555")]
    # 2 turnaround
    o += [text(24, 252, "2  Turnaround, one scale (185 px per stud)", 19, "bold"), box(24, 264, 1120, 400)]
    base = np.eye(3)
    views = [("Open, inside", 0, 0, D.OPEN, 0), ("Open, side", -90, 0, D.OPEN, 0), ("Open, back", 180, 0, D.OPEN, 0), ("Three-quarter", 32, 14, D.OPEN, 0), ("Half shut", -60, 10, D.AJAR, 0), ("Shut", 0, 0, D.SHUT, 1), ("Shut, side", -90, 0, D.SHUT, 1)]
    for i, (lab, yaw, pitch, lid, low) in enumerate(views):
        x = 104 + i * 160
        o += [phone(g.Cam(yaw, pitch, 185, x, 460), base, A((0, 0, 0)), lid), text(x, 652, lab, 13, "bold", "middle")]
    o.append(f'<line x1="34" y1="626" x2="1134" y2="626" stroke="#bbb" stroke-dasharray="5 4"/>')
    # 3 exploded
    o += [text(1160, 252, "3  Exploded: three rigid pieces, one hinge", 19, "bold"), box(1160, 264, 576, 400)]
    c = g.Cam(148, 16, 160, 1320, 510)
    o.append(phone(c, base, A((0, 0, 0)), 0, .34))
    line = lambda p, q: '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#D43D34" stroke-width="2" stroke-dasharray="7 5"/>' % (*c.p(p), *c.p(q))
    o += [line([0, 0, 0], [0, .42, 0]), line([0, .82, .18], [0, .82, .48]), line([-.6, 0, 0], [.6, 0, 0])]
    for i, (h, t) in enumerate((("body (root)", "in the customer's hand, or on the ear"), ("lid, child of body", "hinge at the origin, turns about X only"), ("lid angles", f"{D.OPEN} on the call, {D.SHUT} shut (faces meet)"), ("light, child of lid", "Neon, on its own so it can flash"), ("rigid details", "keys, screen, earpiece, aerial: no joints"))):
        o += [text(1478, 312 + i * 46, h, 14, "bold"), text(1478, 312 + i * 46 + 17, t, 12, fill="#555")]
    o.append(phone(g.Cam(148, 16, 72, 1650, 585), base, A((0, 0, 0)), 0)); o.append(text(1588, 600, "assembled", 12, "bold", "end"))
    # 4 key poses
    y0 = 706
    o.append(text(24, y0 - 10, "4  Key poses, right ear (left mirrors)", 19, "bold"))
    K = [("ring", "1  RING", "Pops up and buzzes, the light flashes. They stare at it.", "0 - 2.2 s"), ("answer", "2  ANSWER", "Flicks open, goes to the ear. \"HELLO?!\"", "0.5 s"),
         ("swing", "3  HEAD SWING", "That ear swings to your side. The blade stays off as it moves.", "in 0.35, hold 0.9"), ("clear", "4  GAP", "Laughs and turns away: hair is free, cut now.", "back 0.45, gap 0.9"),
         ("smack", "5  SMACK", "Your empty hand knocks it off the ear. The face is not touched.", "hit held 0.05"), ("arc", "6  ARC AND CLATTER", "Tumbles past the shoulder, two bounces, a slide. Shuts at the first.", "air 0.85, floor 0.86"),
         ("still", "7  STILL TALKING", "For a moment they talk on into an empty hand.", "to 0.35 s"), ("hey", "8  HEY!", "Sees the empty hand, says one short line, forgets it.", "0.25, holds 1.15"),
         ("done", "9  LEFT ALONE", "Nobody smacked it: they shut it themselves, and tip a little.", "at 23.5 s")]
    cw, ch = 572, 520
    for i, (n, lab, desc, tim) in enumerate(K):
        x, y = 24 + (i % 3) * (cw + 2), y0 + (i // 3) * (ch + 10)
        o += [box(x, y, cw - 8, ch), f'<clipPath id="k{i}"><rect x="{x + 1}" y="{y + 1}" width="{cw - 10}" height="{ch - 62}"/></clipPath><g clip-path="url(#k{i})">']
        if n == "arc": o.append(arc(x, y))
        else:
            cam = g.Cam(0 if n in ("swing", "clear", "smack", "still") else 12, 8, 104, x + cw / 2 - 30, y + 440)
            s, F, at = customer(cam, n, n not in ("ring", "answer", "done"))
            o.append(s); px, py = cam.p(list(at))
        if n == "ring":
            for r in (70, 92):
                for a0 in (-1, 1): o.append(f'<path d="M{px + a0 * r:.0f},{py - 10:.0f} q{a0 * 14},38 0,76" fill="none" stroke="{HEX["sun"]}" stroke-width="7" stroke-linecap="round"/>')
        if n == "swing": o.append(f'<path d="M{px + 215:.0f},{y + 88} q-90,-46 -190,-12" fill="none" stroke="{HEX["coral"]}" stroke-width="9" stroke-linecap="round"/><path d="M{px + 48:.0f},{y + 58} l-30,20 l34,16" fill="none" stroke="{HEX["coral"]}" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>')
        if n in ("swing", "clear", "smack"):
            hc = g.Cam(*((214, 42, 104, px + 74, py + 74) if n == "smack" else (150, 40, 104, x + 78, y + (150 if n == "swing" else 92))))
            pose = "slap_follow_through" if n == "smack" else "grip_scissors"
            o.append(g.render(g.HAND, g.HP[pose]["bones"], hc, g.PROPS.get(pose, ()))[0])
        if n == "smack":                                  # the hit: a star behind nothing but the phone, and where it goes
            for k in range(7):
                a = math.radians(150 + k * 32)
                o.append(f'<line x1="{px - 20 + 74 * math.cos(a):.0f}" y1="{py - 30 + 74 * math.sin(a):.0f}" x2="{px - 20 + 104 * math.cos(a):.0f}" y2="{py - 30 + 104 * math.sin(a):.0f}" stroke="{HEX["sun"]}" stroke-width="8" stroke-linecap="round"/>')
        o.append("</g>")
        if n == "smack": o.append(text(x + 392, y + 74, "SMACK!", 34, "bold", fill=HEX["coral"], extra=f'stroke="{INK}" stroke-width="1.5"'))
        o += [text(x + 12, y + ch - 38, lab, 17, "bold"), text(x + cw - 20, y + ch - 38, tim, 13, anchor="end", fill="#8E24AA"), text(x + 12, y + ch - 16, desc, 14, fill="#555")]
    H_ = y0 + 3 * (ch + 10) + 14
    svg = g.svg_doc(W_, H_, "\n".join(o), "Surprise: PHONE CALL")
    path = os.path.join(HERE, "phonecall_sheet")
    open(path + ".svg", "w", encoding="utf-8", newline="\n").write(svg)
    exe = shutil.which("msedge") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
    subprocess.run([exe, "--headless=new", "--disable-gpu", f"--window-size={W_},{H_}", "--hide-scrollbars", "--screenshot=" + path + ".png", "file:///" + path.replace("\\", "/") + ".svg"], check=True, capture_output=True)
    print("wrote", path + ".png")


if __name__ == "__main__":
    main()
