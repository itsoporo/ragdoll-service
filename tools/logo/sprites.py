"""Packs RGBA pictures into a Luau data module that src/client/Logo.luau can unpack (the logo, the shop front's art).

Raw layout before zstd: a 256-colour RGBA palette per picture, then its w*h palette indices, picture after picture.
"""
import base64, os, subprocess, tempfile
import numpy as np
from scipy.cluster.vq import kmeans2, vq

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLEAR = (42, 33, 64, 0)


def index(im, colors=256):
    """im: h x w x 4, 0..255. Returns the palette + index bytes and the 99th percentile of the error."""
    px = im.reshape(-1, 4)
    pal, _ = kmeans2(px[:: max(1, len(px) // 40000)], colors, 30, minit="++", seed=1)
    pal = pal[np.lexsort((pal[:, :3].sum(1), pal[:, 3] > 250))]                    # neighbours in shade are neighbours in index
    pal[0] = CLEAR
    pal = np.clip(np.nan_to_num(pal) + 0.5, 0, 255).astype("uint8")
    idx, err = vq(px, pal.astype(float))
    pal = np.concatenate([pal, np.zeros((256 - colors, 4), "uint8")])
    return pal.tobytes() + idx.astype("uint8").tobytes(), np.percentile(err, 99)


def write(name, head, raw, rows, fields=""):
    """src/client/<name>.luau; rows = one Luau table per picture. Returns the size of the text."""
    with tempfile.TemporaryDirectory() as tmp:       # through a file: zstd then writes the size header DecompressBuffer needs
        a, b = os.path.join(tmp, "raw"), os.path.join(tmp, "z")
        open(a, "wb").write(raw)
        subprocess.run(["zstd", "--ultra", "-22", "-q", a, "-o", b], check=True)
        assert subprocess.run(["zstd", "-dcq", b], check=True, capture_output=True).stdout == raw
        text = base64.b64encode(open(b, "rb").read()).decode()
    assert len(text) < 190_000, "over Studio's 200k script limit: split it like HeadData"
    with open(os.path.join(ROOT, "src", "client", name + ".luau"), "w", newline="\n") as f:
        f.write(f"{head}\n-- zstd, base64: per sprite a 256-colour RGBA palette, then w*h indices.\nreturn {{\n")
        f.write(f"{fields}\tsprites = {{\n" + "\n".join(f"\t\t{{ {r} }}," for r in rows) + f'\n\t}},\n\tdata = "{text}",\n}}\n')
    return len(text)
