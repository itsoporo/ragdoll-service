"""Ink for the props of tools/hud/props.py: a fat rim round the silhouette, thin lines where two pieces meet."""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "logo"))
from ink import INK, outlined, over  # noqa: E402


def inked(path, rim, line):
    """Float RGBA 0..255. rim, line = widths in pixels of the render."""
    im = outlined(path, rim)
    ids = path[:-4] + "_id.png"
    if line and os.path.exists(ids):
        a = np.asarray(Image.open(ids).convert("RGBA"), int)
        solid = a[..., 3] > 128
        edge = np.zeros(solid.shape, bool)
        for ax in (0, 1):
            edge |= (np.abs(np.roll(a, 1, ax) - a)[..., :3].max(-1) > 8) & solid & np.roll(solid, 1, ax)
        d = distance_transform_edt(~edge)
        k = gaussian_filter(np.clip(line / 2 + 0.5 - d, 0, 1), 0.7)[..., None] * 0.85
        im[..., :3] = im[..., :3] * (1 - k) + INK * k
    return im


def crop(im, pad=2):
    ys, xs = np.where(im[..., 3] > 0.5)
    return im[max(ys.min() - pad, 0):ys.max() + pad + 1, max(xs.min() - pad, 0):xs.max() + pad + 1]


def image(im):
    return Image.fromarray(np.clip(im + 0.5, 0, 255).astype("uint8"), "RGBA")
