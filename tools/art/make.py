"""Draws the catalogue: the game's geometry -> Blender passes -> ink and gouache -> src/client/CatalogueData*.luau and the contact sheet.

    python tools/art/make.py [--blender path/to/blender.exe] [--cast] [item id ...]      (no ids: everything)

Needs numpy, scipy, pillow, zstd and Blender 4.4+. --cast takes the heads, capes, chairs, tools and decorations from the game again (needs
tools/analysis/bin/luau.exe, which check.ps1 downloads; ART_TREE = another checkout to take them from). Working files: tools/art/_out.
"""
import argparse, os, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "_out")
sys.path.insert(0, HERE)
import ink    # noqa: E402

# the catalogue in page order (SECTIONS and SECTION_OF in HudShop.luau) with the paper and the paint spot behind each section's pictures
SECTIONS = {
    "cuts": ("#E9F2FC", "#B9D9F6", "starter kitchen spray handtrim clippers taper highfade mohawk burstfade curtains"),
    "spa": ("#E6F5F2", "#BDE3DD", "wash hottowel cooler massage brush fan leafblower airblower"),
    "skin": ("#FDF5DC", "#F9E09C", "pores strips clay tweezers skinvac pimples mask teeth"),
    "glam": ("#FEEEF3", "#FBCBDB", "makeup brows"),
    "decor": ("#F1EEFC", "#D3CAF5", "plant lavalamp luckycat art neon claw jukebox disco fountain piano statue"),
    "comfy": ("#EEF7E6", "#CBE7B4", "wood salon barber throne cotton striped silk gold"),
    "hq": ("#FFF3E0", "#FFD79C", "franchise timestone"),
    "repairs": ("#EEEAFB", "#C9BBF4", "sweep bulb potholes holes drain graffiti mirror paint leak floor windows mold"),     # last: a module of their own (pack.py)
}
ITEMS = [(i, card, spot) for card, spot, ids in SECTIONS.values() for i in ids.split()]


def draw(blender, ids):
    subprocess.run([blender, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(HERE, "draw.py"), "--", os.path.join(OUT, "pass"), *ids],
                   check=True, stdout=open(os.path.join(OUT, "blender_%s.log" % ids[0]), "w"), stderr=subprocess.STDOUT)


def colour(job):
    n, (i, card, spot) = job
    rgb = lambda h: [int(h[k:k + 2], 16) / 255 for k in (1, 3, 5)]
    im = ink.gouache(ink.load(os.path.join(OUT, "pass", i + ".npz")), n * 10 + 1, rgb(card), rgb(spot))
    Image.fromarray(np.round(im * 255).astype(np.uint8)).save(os.path.join(OUT, i + ".png"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--blender", default=r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
    ap.add_argument("--cast", action="store_true")
    ap.add_argument("--ink", action="store_true", help="only colour again")
    ap.add_argument("ids", nargs="*")
    a = ap.parse_args()
    if a.cast or not os.path.exists(os.path.join(OUT, "cast.pkl")):
        subprocess.run([sys.executable, os.path.join(HERE, "cast.py")], check=True)
    jobs = [(n, it) for n, it in enumerate(ITEMS) if not a.ids or it[0] in a.ids]
    ids = [it[0] for _, it in jobs]
    os.makedirs(os.path.join(OUT, "pass"), exist_ok=True)
    with Pool(4) as p:
        if not a.ink:
            p.starmap(draw, [(a.blender, ids[k::4]) for k in range(4) if ids[k::4]])
        p.map(colour, jobs)
    if len(ids) == len(ITEMS):
        import pack
        pack.data([i for i, _, _ in ITEMS], OUT)
        pack.sheet(SECTIONS, OUT)
