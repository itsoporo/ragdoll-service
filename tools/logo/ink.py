"""Ink outline and hard shadow for the logo sprites, the same drawing rules as the HUD (UI_SPEC 5)."""
import glob, os
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

INK = np.array([42, 33, 64], float)


def outlined(path, width):
    """Sprite over a solid ink rim `width` px wide. Straight alpha, float RGBA 0..255; clear pixels keep ink colour (no halo)."""
    im = np.asarray(Image.open(path).convert("RGBA"), float)
    a = im[..., 3:] / 255
    # sub-pixel distance to the silhouette, so the rim is as smooth as the render's own edge
    d = distance_transform_edt(im[..., 3] < 128) - np.where(im[..., 3] < 128, 0.5, 0)
    rim = np.clip(width + 0.5 - d, 0, 1)[..., None]
    rgb = im[..., :3] * a + INK * (1 - a)
    return np.concatenate([rgb, np.maximum(rim, a) * 255], -1)


def over(dst, src):
    a = src[..., 3:] / 255
    out = a + dst[..., 3:] / 255 * (1 - a)
    rgb = (src[..., :3] * a + dst[..., :3] * dst[..., 3:] / 255 * (1 - a)) / np.maximum(out, 1e-6)
    return np.concatenate([rgb, out * 255], -1)


def compose(folder, width, shadow, names=None):
    """All parts stacked by file name over their shared hard shadow."""
    parts = [outlined(p, width) for p in sorted(glob.glob(os.path.join(folder, "*.png")))]
    sh = np.zeros_like(parts[0])
    for p in parts:
        sh[..., 3] = np.maximum(sh[..., 3], np.roll(p[..., 3], (shadow, shadow), (0, 1)))
    sh[..., :3], sh[..., 3] = INK, sh[..., 3] * 0.45
    for p in parts:
        sh = over(sh, p)
    return Image.fromarray(np.clip(sh + 0.5, 0, 255).astype("uint8"), "RGBA")
