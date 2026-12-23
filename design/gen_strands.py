"""Sheet 07: hair as separate strands. Run: python design/gen_strands.py  (writes 07_strands.svg and png/07_strands.png)
The same layout rules as src/client/Hair.luau on an egg-shaped head: tiers of roots round the crown whorl, each strand lies on
the approved silhouette (sheet 06) and is as long as the scalp cells round its root."""
import math, os, shutil, subprocess
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
INK, SKIN = "#1f1a33", "#f0c39a"
CROWN = np.array([0, .86, .5]); CROWN /= np.linalg.norm(CROWN)
FRONT = np.cross(CROWN, [1, 0, 0]); FRONT /= np.linalg.norm(FRONT)
RAD = np.array([.98, 1.02, 1.0])
def sm(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)
def fr(e): return sm(.1, .6, -e[2])
def reach(th):  # where the scalp ends, as an angle from the whorl
    return 1.45 + .2 * math.cos(th) * (1 if math.cos(th) > 0 else 1.6) - .1 * abs(math.sin(th))
# colour, volume, hang past the hairline, how far up the shortest tips end (share of the way to the hem), strands in the widest tier, width, tip lift, taper
S = {
 "classic": ("#c9551f", lambda e: .32 + .14 * sm(.2, .9, e[1]) + .08 * fr(e), lambda e: .2 + .1 * fr(e) + .3 * sm(.1, .8, e[2]), .74, 15, .27, .06, 2.6),
 "long": ("#7b2d1c", lambda e: .3 + .1 * sm(.2, .9, e[1]), lambda e: .04 + 1.3 * sm(-.6, -.2, e[2]), .8, 14, .29, .02, 3),
 "mullet": ("#9aa0ab", lambda e: .26 + .12 * sm(.3, .9, e[1]), lambda e: .12 + 1.2 * sm(-.05, .35, e[2]), .72, 14, .28, .04, 2.8),
 "spiky": ("#e08a1e", lambda e: .3 + .1 * e[1], lambda e: .24, .55, 11, .34, .4, 1.5),
 "bowl": ("#4a5fc1", lambda e: .38, lambda e: .22 + .15 * sm(-.6, .2, e[2]), .97, 17, .24, 0, 9),
}
def surf(st, a, th, u):
    """Point on the style's surface: a = angle from the whorl, u = 0 cropped .. 1 full."""
    r = reach(th); on = min(a, r)
    e = CROWN * math.cos(on) + (FRONT * math.cos(th + .3 * on) + np.array([1., 0, 0]) * math.sin(th + .3 * on)) * math.sin(on)
    p = e * RAD * (1 + .24 * (1 - u) + st[1](e) * u)
    if a > r:
        d = np.cross(np.cross(e, [0, 1, 0]), e); d = -d / max(np.linalg.norm(d), 1e-6)
        d = d * .55 + np.array([0, -.75, 0]) + e * .05
        p = p + d * (a - r)
    return p, e
def strands(name):
    st, out, rng = S[name], [], np.random.default_rng(4)
    for tier, a0 in enumerate((1.3, .9, .5, .12)):
        n = max(5, round(st[4] * math.sin(a0) ** .8)) if a0 > .2 else 5
        for i in range(n):
            th = (i + .5 * (tier % 2) + rng.uniform(-.2, .2)) / n * 2 * math.pi
            e = surf(st, a0, th, 1)[1]
            hem = reach(th) + st[2](e)
            end = hem * rng.uniform(st[3], 1) if tier else hem * rng.uniform(.93, 1.07)
            out.append(dict(a=max(.05, a0 - .15), th=th, end=max(end, a0 + .35), tone=rng.uniform(-.13, .13), tier=tier))
    return out
def mix(h, k):
    r = [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(int(min(255, max(0, c + ((255 if k > 0 else 0) - c) * abs(k)))) for c in r)
def view(p, side):
    x, z = (p[0], -p[2]) if side == 0 else (p[2] * .75 + p[0] * .66, p[0] * .75 - p[2] * .66) if side == 1 else (p[2], p[0])
    return 100 + x * 47, 118 - p[1] * 47, z
def draw(name, side, length):
    """length(e) = 0..1 for the scalp there."""
    st, polys = S[name], []
    for ring in range(1, 9):  # undercoat
        pass
    for s in strands(name):
        root = surf(st, s["a"] + .1, s["th"], 1)[1]
        l = length(root, s)
        if l < .3: continue
        u = max(0, (l - .65) / .35)
        full = s["end"] - s["a"]
        run = .34 * l / .65 if l <= .65 else .34 + (full - .34) * u
        blunt = 1 - run / full
        K, left, right = 9, [], []
        for k in range(K + 1):
            t = k / K
            p, e = surf(st, s["a"] + run * t, s["th"], u)
            w = st[5] * (.62 + .38 * math.sin(math.pi * min(1, t * 1.4) ** .8)) * (1 - t ** (st[7] + 5 * blunt)) ** .75 * (1 if l > .65 else .8)
            across = np.cross(e, surf(st, s["a"] + run * t + .03, s["th"], u)[0] - p); across /= max(np.linalg.norm(across), 1e-6)
            p = p + e * (st[6] * t ** 2 * (u * .8 + .2) + .012 * s["tier"])
            left.append(view(p - across * w, side)); right.append(view(p + across * w, side))
        z = np.mean([q[2] for q in left + right])
        facing = view(root, side)[2]
        polys.append((z, left, right, s["tone"], facing))
    back, frontp = [], []
    for z, L, R, tone, facing in sorted(polys, key=lambda q: q[0]):
        pts = L + R[::-1]
        d = "M" + " L".join(f"{q[0]:.1f} {q[1]:.1f}" for q in pts) + "Z"
        c = mix(st[0], tone - (.4 if facing < -.15 else 0))
        s = f'<path d="{d}" fill="{c}" stroke="{mix(st[0], -.55)}" stroke-width="1.1" stroke-linejoin="round"/>'
        mid = [((a[0] * .65 + b[0] * .35), (a[1] * .65 + b[1] * .35)) for a, b in zip(L, R)][1:6]
        if facing > -.15:
            s += '<polyline points="' + " ".join(f"{a:.1f},{b:.1f}" for a, b in mid) + f'" fill="none" stroke="{mix(c, .3)}" stroke-width="1.6" stroke-linecap="round" opacity=".75"/>'
        (back if facing < -.15 else frontp).append(s)
    return "".join(back), "".join(frontp)
def coat(name, side, length):
    pts = []
    st = S[name]
    dots = ""
    for i in range(11):
        for j in range(44):
            th = j / 44 * 2 * math.pi; a = reach(th) * i / 10
            e = surf(st, a, th, 0)[1]; l = length(e, None)
            if l < .04: continue
            p = e * RAD * (1.02 + .22 * min(l, .65) / .65)
            x, y, z = view(p, side)
            if z > -.05:
                dots += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="7.5" fill="{mix(st[0], -.3) if l > .35 else mix(SKIN, -.1 - .7 * l)}"/>'
    return dots
def face(side):
    x = {0: 0, 1: 30, 2: 46}[side]
    eyes = "".join(f'<circle cx="{c}" cy="118" r="10.5" fill="#fff" stroke="{INK}" stroke-width="2"/><circle cx="{c + (0 if side == 0 else -3)}" cy="119" r="4.5" fill="{INK}"/>' for c in ((83, 117) if side == 0 else (62, 92) if side == 1 else (62,)))
    ear = {0: (52, 148), 1: (128,), 2: (104,)}[side]
    ears = "".join(f'<ellipse cx="{c}" cy="122" rx="7" ry="11" fill="{SKIN}" stroke="{INK}" stroke-width="2"/>' for c in ear)
    nose = 100 if side == 0 else 68 if side == 1 else 50
    skull = f'<g stroke="{INK}" stroke-width="2"><rect x="88" y="160" width="24" height="24" fill="{SKIN}"/><ellipse cx="100" cy="122" rx="46" ry="50" fill="{SKIN}"/></g>'
    return skull, ears + eyes + f'<ellipse cx="{nose}" cy="134" rx="9" ry="7" fill="#dfa679" stroke="{INK}" stroke-width="1.5"/><path d="M{nose - 12} 150 q12 9 24 0" fill="none" stroke="{INK}" stroke-width="2.4"/>'
def bust(name, side, length):
    b, f = draw(name, side, length)
    skull, front = face(side)
    under = coat(name, side, length)
    return b + skull + front + under + f if side else b + skull + front + under + f
one = lambda e, s: 1.
W, H = 1280, 1110
o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" font-family="Segoe UI, Arial" fill="{INK}"><rect width="{W}" height="{H}" fill="#faf8f3"/>',
     '<text x="28" y="42" font-size="24" font-weight="700">07 · Hair as strands: every one can be cut</text>',
     '<text x="28" y="64" font-size="13">The silhouettes of sheet 06, combed out of wide tapered locks. Four tiers of roots, tips near the hem: the crown stays calm, the ends break up. A darker undercoat fills the gaps and carries the fades.</text>']
for i, n in enumerate(S):
    for k, side in enumerate((0, 1)):
        o.append(f'<g transform="translate({28 + i * 240} {76 + k * 218})"><rect width="226" height="210" rx="12" fill="#fff" stroke="#e4dfd2"/><g transform="translate(21 -2) scale(.92)">{bust(n, side, one)}</g></g>')
    o.append(f'<text x="{141 + i * 240}" y="526" font-size="15" font-weight="700" text-anchor="middle">{n}</text>')
y = 566
o.append(f'<text x="28" y="{y}" font-size="19" font-weight="700">Cutting it</text>')
snipped = lambda e, s: .7 if e[0] > .1 and e[2] < .2 else 1.
crop = lambda e, s: .62
fade = lambda e, s: .62 if e[1] > .62 else max(.02, .62 * sm(-.1, .62, e[1]))
for i, (t, n, l) in enumerate((("untouched", "long", one), ("scissors: three strands shorter", "long", snipped), ("all snipped to a crop: short tufts", "long", crop), ("clipper fade: tufts only on top", "long", fade))):
    o.append(f'<g transform="translate({28 + i * 206} {y + 8})">{bust(n, 1, l)}<text x="100" y="238" font-size="12.5" text-anchor="middle">{t}</text></g>')
o.append(f'<g transform="translate(870 {y})"><text font-size="19" font-weight="700">One strand</text>'
  '<g transform="translate(6 26)"><path d="M0 60 C60 10 150 6 236 40 C190 34 130 44 60 78 C36 90 6 84 0 60Z" fill="#7b2d1c" stroke="#1f1a33" stroke-width="2"/><path d="M22 60 C80 28 140 22 196 34" fill="none" stroke="#c98a72" stroke-width="4" stroke-linecap="round"/>'
  '<path d="M132 -4 L142 66" stroke="#c0392b" stroke-width="2.5" stroke-dasharray="6 4"/><text x="118" y="-10" font-size="11" fill="#c0392b">blades close here</text>'
  '<g transform="translate(256 6)"><path d="M0 40 Q30 0 60 40 Z" fill="#7b2d1c" stroke="#1f1a33" stroke-width="2"/><text x="30" y="56" font-size="10.5" text-anchor="middle">section: a low arch</text></g></g>')
notes = ["Root in the undercoat, widest at a third, pointed tip; a cut end is blunt.",
         "Each scalp cell belongs to the strand rooted nearest to it. A strand is as",
         "long as its cells say, so scoring, sync, covers and late join stay as they are.",
         "Length 1 = the full strand. 0.65 = a short tuft. Under 0.3 the strand is gone",
         "and only the undercoat is left: fades stay smooth.",
         "Scissors: every strand between the blades ends where they close.",
         "Clippers: cells drop to the guard, the strand falls once its root is mown.",
         "The piece that comes off falls as one tapered lock of its own size and colour.",
         "About 45 to 50 strands a head, fewer rings each on a phone. One mesh per head."]
for i, t in enumerate(notes):
    o.append(f'<text y="{140 + i * 19}" font-size="11">{t}</text>')
o.append("</g>")
# root map
o.append(f'<g transform="translate(28 {y + 330})"><text font-size="19" font-weight="700">Where they are rooted</text><text y="20" font-size="11.3">Looking down on the whorl: four tiers, staggered. Lower tiers lie under the tips of the ones above.</text>')
for i, n in enumerate(S):
    cx = 90 + i * 240
    o.append(f'<ellipse cx="{cx}" cy="98" rx="86" ry="68" fill="{SKIN}" stroke="{INK}" stroke-width="1.5"/>')
    for s in strands(n):
        q = lambda a: (cx + math.sin(s["th"] + .3 * a) * a * 52, 98 - math.cos(s["th"] + .3 * a) * a * 41)
        (x0, y0), (x1, y1) = q(s["a"] + .1), q(min(s["a"] + .5, 1.6))
        o.append(f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="{S[n][0]}" stroke-width="{7 if s["tier"] else 6}" stroke-linecap="round" opacity=".5"/><circle cx="{x0:.1f}" cy="{y0:.1f}" r="3" fill="{INK}"/>')
    o.append(f'<text x="{cx}" y="184" font-size="12" text-anchor="middle">{n}: {len(strands(n))} strands</text>')
o.append("</g></svg>")
svg = os.path.join(HERE, "07_strands.svg")
open(svg, "w", encoding="utf8").write("\n".join(o))
exe = shutil.which("msedge") or next(p for p in (r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe", r"C:\Program Files\Microsoft\Edge\Application\msedge.exe", r"C:\Program Files\Google\Chrome\Application\chrome.exe") if os.path.exists(p))
subprocess.run([exe, "--headless=new", "--disable-gpu", f"--window-size={W},{H}", "--hide-scrollbars", "--screenshot=" + os.path.join(HERE, "png", "07_strands.png"), "file:///" + svg.replace("\\", "/")], check=True, capture_output=True)
