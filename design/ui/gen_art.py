#!/usr/bin/env python3
"""Render the customer and glove from rig.json into design/ui/art/*.svg for the UI mockups.

    python design/ui/gen_art.py
"""
import os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import gen_sheets as G

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art")
os.makedirs(OUT, exist_ok=True)

def bbox(svg):
    xs, ys = [], []
    for m in re.finditer(r'<ellipse cx="([-\d.]+)" cy="([-\d.]+)" rx="([\d.]+)" ry="([\d.]+)"', svg):
        x, y, a, b = map(float, m.groups()); r = max(a, b)
        xs += [x - r, x + r]; ys += [y - r, y + r]
    return min(xs), min(ys), max(xs), max(ys)

def save(name, asset, pose, yaw, pitch, scale=100, crop_bottom=None):
    s, _, _ = G.render(asset, pose, G.Cam(yaw, pitch, scale, 0, 0))
    x0, y0, x1, y1 = bbox(s)
    if crop_bottom is not None: y1 = min(y1, crop_bottom)
    pad = 6
    vb = f"{x0 - pad:.1f} {y0 - pad:.1f} {x1 - x0 + 2 * pad:.1f} {y1 - y0 + 2 * pad:.1f}"
    open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}">{s}</svg>\n')

C, CP, HP = G.CUST, G.CP, G.HP
save("cust_front", C, CP["neutral_idle"]["bones"], 4, 6, crop_bottom=40)
save("cust_talk", C, CP["ordering_talking"]["bones"], 18, 4, crop_bottom=40)
save("cust_happy", C, CP["happy_reveal"]["bones"], 16, 4, crop_bottom=40)
save("cust_annoyed", C, CP["annoyed"]["bones"], -14, 4, crop_bottom=40)
save("cust_side", C, CP["neutral_idle"]["bones"], 70, 6, crop_bottom=40)
save("glove_R_hover", G.HAND, HP["hover"]["bones"], 165, 55)
save("glove_L_hover", G.HAND_L, HP["hover"]["bones"], -165, 55)
save("glove_R_clip", G.HAND, HP["grip_clippers"]["bones"], -35, 25)
save("glove_R_point", G.HAND, HP["point"]["bones"], -100, 60)
save("glove_L_open", G.HAND_L, HP["rest_open"]["bones"], 95, 45)
print("wrote", sorted(os.listdir(OUT)))
