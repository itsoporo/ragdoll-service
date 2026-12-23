"""Sheet 06: sculpted hair, one silhouette per style. Run: python design/gen_hair.py  (writes 06_hair.svg and png/06_hair.png)"""
import os, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
INK, SKIN = "#1f1a33", "#f0c39a"
# name: colour, note, outline, strand ridges, highlight band (front view, 200 x 220 box; the head is centred on 100,125)
S = {
 "classic": ("#c9551f", "whorl at the crown, fringe swept to one side, flicks at the nape",
  "M50 122 C38 92 46 48 98 42 C150 38 166 82 152 124 L146 138 L143 112 C140 100 132 94 124 92 L116 104 L104 90 L92 100 L82 88 C70 94 60 102 57 116 L54 138Z",
  ["M98 44 C78 54 62 78 58 112", "M98 44 C88 60 84 74 92 98", "M100 44 C112 58 118 76 116 102", "M102 44 C130 54 144 80 146 120"], "M56 82 C70 58 126 54 146 80"),
 "long": ("#7b2d1c", "centre part, one curtain to the shoulders, tips gather into points",
  "M46 196 C36 140 40 54 98 42 C160 52 164 140 154 196 L146 182 L140 200 L134 150 C136 120 128 98 100 78 C72 98 64 120 66 150 L60 200 L54 182Z",
  ["M100 44 C72 62 54 110 54 180", "M100 48 C84 66 66 100 62 190", "M100 44 C130 62 146 110 146 180", "M100 48 C118 66 134 100 139 190"], "M54 98 C62 76 82 62 98 60 M102 60 C120 62 138 78 146 98"),
 "curly": ("#5a3420", "a cloud of ringlets: every clump is twisted, the outline is scalloped",
  "M44 140 C28 132 30 112 38 106 C28 90 40 74 52 74 C52 54 72 46 82 52 C92 36 114 38 120 50 C136 44 152 58 150 74 C166 78 170 96 160 106 C172 116 168 134 156 140 C150 128 146 112 140 104 C130 92 112 98 100 92 C86 98 70 92 60 104 C54 112 50 128 44 140Z",
  ["M58 100 q8 -12 14 0 q6 12 14 0", "M84 74 q8 -12 14 0 q6 12 14 0", "M114 98 q8 -12 14 0 q6 12 14 0", "M58 78 q8 -12 14 0", "M122 74 q8 -12 14 0", "M88 56 q8 -10 14 0"], "M56 86 C74 62 126 62 146 86"),
 "spiky": ("#e08a1e", "a few big spikes grow out of the mass on a wide fillet",
  "M52 126 L30 106 L50 100 L34 70 L60 76 L58 38 L82 60 L98 20 L114 58 L142 34 L140 74 L168 66 L150 100 L172 108 L148 126 L142 108 L128 94 L116 106 L102 90 L88 106 L76 92 L58 108Z",
  ["M58 40 C66 64 74 78 80 92", "M98 22 C96 50 98 72 102 88", "M142 36 C128 58 122 76 118 100", "M34 70 C50 80 58 90 62 102", "M168 66 C150 78 144 90 140 104"], "M60 82 C78 66 122 66 142 82"),
 "crown": ("#d65fae", "the same mass as classic, open at the top",
  "M50 128 C36 96 46 62 72 58 C84 70 116 70 128 58 C156 62 164 98 150 128 L146 140 L143 114 C138 98 122 90 100 92 C78 90 62 98 57 114 L54 140Z",
  ["M72 60 C58 78 54 100 55 128", "M82 66 C74 78 72 86 74 94", "M118 66 C126 78 128 86 126 94", "M128 60 C142 78 146 100 145 128"], "M52 92 C58 80 66 74 76 72 M124 72 C134 74 142 80 148 92"),
 "horseshoe": ("#8f8f99", "two wings that flare over the ears, bare on top",
  "M56 88 C40 78 28 92 30 106 L20 116 L32 122 L26 138 L42 136 L50 146 C58 130 60 108 56 88Z M144 88 C160 78 172 92 170 106 L180 116 L168 122 L174 138 L158 136 L150 146 C142 130 140 108 144 88Z",
  ["M54 92 C44 96 36 106 30 118", "M56 104 C48 112 42 124 40 134", "M146 92 C156 96 164 106 170 118", "M144 104 C152 112 158 124 160 134"], "M36 102 C42 94 48 92 54 94 M146 94 C152 92 158 94 164 102"),
 "rattail": ("#2b2330", "short cap, one twisted tail over the shoulder",
  "M54 118 C46 84 58 56 100 52 C142 56 154 84 146 118 L140 104 C132 92 116 90 100 88 C84 90 68 92 60 104Z M140 128 C158 140 160 158 154 170 C162 180 160 192 150 204 C146 192 142 184 146 172 C138 160 138 146 134 136Z",
  ["M100 54 C80 62 68 80 64 100", "M100 54 C96 66 94 78 96 88", "M100 54 C120 62 132 80 136 100", "M136 144 L156 152", "M144 162 L158 168", "M146 180 L158 184"], "M62 84 C76 68 124 68 138 84"),
 "mullet": ("#9aa0ab", "short and brushed in front, a full curtain at the back",
  "M42 188 C46 160 48 140 52 122 C44 86 56 52 100 48 C144 52 156 86 148 122 C152 140 154 160 158 188 L148 176 L142 192 L136 134 L140 106 C130 94 116 88 100 92 C84 88 70 94 60 106 L64 134 L58 192 L52 176Z",
  ["M100 50 C78 60 64 80 60 104", "M100 50 C92 64 90 76 94 90", "M100 50 C122 60 136 80 140 104", "M56 134 C54 150 52 164 52 176", "M144 134 C146 150 148 164 148 176"], "M60 80 C76 62 124 62 140 80"),
 "quiff": ("#d8a63a", "one wave rolled up and back from the forehead, tight sides",
  "M56 116 C52 96 54 84 60 74 C50 40 84 18 122 28 C152 36 160 60 146 76 C150 88 150 104 144 118 L140 98 C130 90 112 90 98 92 C82 94 68 92 60 100Z",
  ["M62 76 C78 88 116 92 142 80", "M60 66 C80 82 124 84 148 66", "M64 50 C88 70 126 72 150 56", "M78 36 C98 54 126 56 142 42"], "M70 54 C90 42 122 42 140 54"),
 "bowl": ("#4a5fc1", "a smooth helmet with one straight blunt hem",
  "M46 136 C36 80 58 42 100 42 C142 42 164 80 154 136 C148 140 142 140 138 136 L138 104 C120 98 80 98 62 104 L62 136 C58 140 52 140 46 136Z",
  ["M100 44 C76 54 58 84 56 134", "M100 44 C88 58 82 78 82 100", "M100 44 C112 58 118 78 118 100", "M100 44 C124 54 142 84 144 134"], "M52 86 C70 60 130 60 148 86"),
}
def mix(h, k):
    r = [int(h[i:i+2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(int(c + ((255 if k > 0 else 0) - c) * abs(k)) for c in r)
def head():
    return (f'<g stroke="{INK}" stroke-width="2"><rect x="88" y="168" width="24" height="24" fill="{SKIN}"/><circle cx="54" cy="128" r="9" fill="{SKIN}"/><circle cx="146" cy="128" r="9" fill="{SKIN}"/>'
            f'<ellipse cx="100" cy="126" rx="45" ry="52" fill="{SKIN}"/><circle cx="83" cy="124" r="11" fill="#fff"/><circle cx="117" cy="124" r="11" fill="#fff"/></g>'
            f'<circle cx="85" cy="125" r="4.5" fill="{INK}"/><circle cx="115" cy="125" r="4.5" fill="{INK}"/><ellipse cx="100" cy="141" rx="9" ry="7" fill="#dfa679"/><path d="M86 157 Q100 166 114 157" fill="none" stroke="{INK}" stroke-width="2.5"/>')
def hair(c, d, ridges, band):
    out = f'<path d="{d}" fill="{c}" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>'
    out += "".join(f'<path d="{r}" fill="none" stroke="{mix(c, -.35)}" stroke-width="3" stroke-linecap="round"/>' for r in ridges)
    return out + f'<path d="{band}" fill="none" stroke="{mix(c, .5)}" stroke-width="5" stroke-linecap="round" stroke-dasharray="13 5" opacity=".9"/>'
W = 1240
o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} 1010" font-family="Segoe UI, Arial" fill="{INK}"><rect width="{W}" height="1010" fill="#faf8f3"/>',
     '<text x="28" y="42" font-size="24" font-weight="700">06 · Sculpted hair: one silhouette per style</text>',
     '<text x="28" y="64" font-size="13">Each style is a single closed surface. Ridges run from the crown whorl to the tips, a pale band rings the head, tips taper. No loose pieces.</text>']
for i, (n, (c, note, d, r, b)) in enumerate(S.items()):
    x, y = 28 + i % 5 * 240, 80 + i // 5 * 290
    behind = n in ("long", "mullet")
    back = f'<path d="{d.split("L134")[0] + "Z" if n == "long" else d}" fill="{mix(c, -.45)}"/>' if behind else ""
    o.append(f'<g transform="translate({x} {y})"><rect width="226" height="276" rx="12" fill="#fff" stroke="#e4dfd2"/><g transform="translate(13 0)">{back}{head()}{hair(c, d, r, b)}</g>'
             f'<text x="113" y="232" font-size="15" font-weight="700" text-anchor="middle">{n}</text>')
    words, line, ly = note.split(), "", 248
    for w in words + [None]:
        if w is None or len(line) + len(w) > 38:
            o.append(f'<text x="113" y="{ly}" font-size="10.5" text-anchor="middle">{line.strip()}</text>'); line, ly = "", ly + 13
        line += (w or "") + " "
    o.append("</g>")
y = 680
o.append(f'<text x="28" y="{y}" font-size="19" font-weight="700">How a cut reads</text>')
c = S["classic"][0]
stages = [("1.0  full style", S["classic"][2], S["classic"][3], S["classic"][4]),
          ("0.8  same shape, drawn in", "M54 118 C44 92 52 56 98 50 C146 48 158 86 148 120 L142 110 C138 100 130 94 122 92 L104 90 L84 90 C72 94 62 102 58 112Z", ["M98 52 C80 62 66 82 62 106", "M98 52 C92 66 90 76 94 90", "M102 52 C126 62 138 84 141 110"], "M60 84 C74 64 124 62 142 82"),
          ("0.6  short, fine ridges", "M55 114 C48 90 58 66 100 62 C142 66 152 90 145 114 C138 98 122 90 100 90 C78 90 62 98 55 114Z", ["M100 64 C84 70 70 84 64 100", "M100 64 C116 70 130 84 136 100"], "M66 84 C80 72 120 72 134 84")]
for i, (t, d, r, b) in enumerate(stages):
    o.append(f'<g transform="translate({28 + i * 200} {y + 4})">{head()}{hair(c, d, r, b)}<text x="100" y="212" font-size="13" text-anchor="middle">{t}</text></g>')
o.append(f'<g transform="translate(628 {y + 4})">{head()}<path d="M56 112 C54 102 57 92 62 86 C60 76 74 64 100 62 C126 64 140 76 138 86 C143 92 146 102 144 112 C138 98 122 90 100 90 C78 90 62 98 56 112Z" fill="{mix(c, .35)}" stroke="{INK}" stroke-width="1.5"/>'
         f'<path d="M62 86 C60 76 74 64 100 62 C126 64 140 76 138 86 C126 82 112 90 100 90 C88 90 74 82 62 86Z" fill="{c}"/><text x="100" y="212" font-size="13" text-anchor="middle">fade: skin shows through below</text></g>')
o.append(f'<g transform="translate(860 {y})" font-size="10.8"><text font-size="19" font-weight="700">Construction</text>')
for k, t in enumerate(["A polar grid round the crown whorl: columns = strands, rows = root to tip.",
                       "Every grid point knows its short place on the scalp and its place in",
                       "the full style. The length of the nearest scalp cells picks between them.",
                       "Neighbouring columns form a clump: domed, with a dark crease between.",
                       "Extra rows past the hairline hang free and gather into a tip;",
                       "a dark underside closes the shape back to the skin.",
                       "Spikes and ringlets are the same grid, pulled or twisted."]):
    o.append(f'<text y="{26 + k * 19}">{t}</text>')
g = []
import math
for j in range(13):
    a = math.pi * j / 12
    g.append(f'<path d="M150 172 Q{150 - 60 * math.cos(a):.0f} {172 + 4 - 0 * math.sin(a):.0f} {150 - 110 * math.cos(a):.0f} {180 + 95 * math.sin(a) ** .8:.0f}" fill="none" stroke="{c if j % 3 == 0 else mix(c, .55)}" stroke-width="{2.4 if j % 3 == 0 else 1.2}"/>')
o.append("".join(g) + '</g></svg>')
svg = os.path.join(HERE, "06_hair.svg"); open(svg, "w", encoding="utf8", newline="\n").write("\n".join(o))
exe = shutil.which("msedge") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
subprocess.run([exe, "--headless=new", "--disable-gpu", f"--window-size={W},1010", "--hide-scrollbars", "--screenshot=" + os.path.join(HERE, "png", "06_hair.png"), "file:///" + svg.replace("\\", "/")], check=True, capture_output=True)
