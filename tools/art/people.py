"""The models of the catalogue: which customer (a name gives the face, see Shared.Faces), in what colours, making what face.

Head, neck and chest stay upright here; draw.py tilts a whole head."""
import json, os

RIG = json.load(open(os.path.join(os.environ.get("ART_TREE", os.path.join(os.path.dirname(__file__), "..", "..")), "design", "rig.json"), encoding="utf-8"))
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def face(name, **more):
    """A pose of the game's customer rig; more = bone = (rx, ry, rz, px, py, pz) on top."""
    out = {}
    for b, v in RIG["poses"]["customer"][name]["bones"].items():
        if b not in ("Head", "Neck", "Chest"):
            out[b] = (*(v.get("rot") or (0, 0, 0)), *(v.get("pos") or (0, 0, 0)))
    out.update(more)
    return out


lids = lambda up, low=8: {"LidUpperL": (-up, 0, 0, 0, 0, 0), "LidUpperR": (-up, 0, 0, 0, 0, 0), "LidLowerL": (low, 0, 0, 0, 0, 0), "LidLowerR": (low, 0, 0, 0, 0, 0)}
look = lambda x, y: {"EyeL": (y, x, 0, 0, 0, 0), "EyeR": (y, x, 0, 0, 0, 0)}
corners = lambda out, up, skew=0: {"MouthCornerL": (0, 0, 0, -out, up + skew, 0), "MouthCornerR": (0, 0, 0, out, up - skew, 0)}
SMIRK = face("neutral_idle", **lids(24, 10), **corners(0.05, 0.08, 0.07), BrowL=(0, 0, 6, 0, 0.10, 0), BrowR=(0, 0, 6, 0, -0.03, 0))


def who(id, name, skin, hair, eyes, pose, **looks):
    return dict(id=id, name=name, seed=101 + 37 * NAMES.index(name), skin=rgb(skin), hair=rgb(hair), eyes=rgb(eyes), pose=pose, looks=looks)


from render_faces import NAMES  # noqa: E402

PEOPLE = [
    # cuts
    who("buzz", "Rufus Butterbean", "#F6CFA6", "#3A2A24", "#4A6FB0", face("happy_reveal"), glasses="none", beard="none"),
    who("taper", "Hector Muffintop", "#E8B184", "#5B3A22", "#3C78C8", {**SMIRK, **look(-10, 0)}, glasses="none"),
    who("highfade", "Boris Pinecone", "#8A5A38", "#241A1C", "#4A3020", face("happy_reveal")),
    who("mohawk", "Marisol Tumbleweed", "#FAD9C4", "#F0502E", "#2F8F86", {**face("happy_reveal"), "BrowL": (0, 0, -14, 0, 0, 0), "BrowR": (0, 0, 14, 0, 0, 0)}, glasses="none", beard="none"),
    who("burstfade", "Yuki Doodlebug", "#B97648", "#2A1C1E", "#3E9A5A", face("ordering_talking", **look(0, 0), **corners(0.04, 0.10)), glasses="none", beard="none"),
    who("curtains", "Percival Fernsby", "#EDBB90", "#A8662C", "#4C86C8", {**SMIRK, **lids(34, 14), **corners(0.02, 0.05), **look(8, 4)}, glasses="none", beard="none"),
    # treatments
    who("massage", "Kwame Sprocket", "#F0C09A", "#D8A64A", "#4A8FD0", face("relaxed_massage", **corners(0.04, 0.13)), glasses="none"),
    who("pores", "Clyde Spatula", "#F8D9C2", "#4A3228", "#3E7CC4", {**face("surprised"), "Jaw": (-3, 0, 0, 0, 0, 0), "EyeL": (-16, -26, 0, 0, 0, 0), "EyeR": (-16, 26, 0, 0, 0, 0), **corners(-0.05, -0.02)}, glasses="none", beard="none"),
    who("pimples", "Lulu Puddlefoot", "#F2C196", "#C8862E", "#3E9A5A", {**face("pop_wince"), "LidUpperR": (4, 0, 0, 0, 0, 0), "LidLowerR": (6, 0, 0, 0, 0, 0), **look(-20, 0)}, glasses="none", beard="none"),
    who("mask", "Priya Wafflecone", "#F0C49C", "#4A2C24", "#5A3A24", {**face("happy_reveal"), "Jaw": (-4, 0, 0, 0, 0, 0), **lids(20, 12)}, glasses="none", beard="none"),
    who("teeth", "Wanda Kerfuffle", "#8E5B3A", "#2A1C1E", "#5A3A24", {**face("happy_reveal"), "Jaw": (-9, 0, 0, 0, 0, 0), "LipUpper": (0, 0, 0, 0, 0.13, 0), "LipLower": (0, 0, 0, 0, -0.06, 0), **corners(0.14, 0.2), "BrowL": (0, 0, 10, 0, 0.16, 0), "BrowR": (0, 0, -10, 0, 0.16, 0)}, glasses="none", beard="none"),
    who("brows", "Mortimer Snoozington", "#DDA374", "#4A2C22", "#4A3020", {**face("neutral_idle"), **look(-14, -10), "BrowL": (0, 0, 6, 0, 0.1, 0), "BrowR": (0, 0, -4, 0, 0.0, 0)}, glasses="none", beard="none"),
    # capes
    who("cotton", "Mabel Crumpet", "#F2C6A0", "#B8622A", "#3E9A5A", face("neutral_idle", **corners(0.04, 0.08)), glasses="none", beard="none"),
    who("striped", "Desmond McFluff", "#B77B52", "#2A1C1E", "#4A3020", face("happy_reveal"), glasses="none", beard="none"),
    who("silk", "Penelope Bobbleton", "#E9B48C", "#3A2430", "#3E9A5A", {**SMIRK, **look(10, 0)}, glasses="none", beard="none"),
    who("gold", "Ignatius Fizzlewick", "#7A4C30", "#241A1C", "#4A3020", {**SMIRK, **lids(40, 14), **look(0, 6)}, glasses="none", beard="none"),
]
CAPES = {"cotton": ("classic", "regular", "#F2C6A0", "#F2B632"), "striped": ("broad", "regular", "#B77B52", "#3FA7A0"),
         "silk": ("curvy", "regular", "#E9B48C", "#D8607E"), "gold": ("classic", "regular", "#7A4C30", "#F2B632")}
HANDS = {"pinch": "pinch", "flat": "massage_flat", "knead": "massage_knead", "open": "rest_open", "hold": "grip_suction_wand", "point": "point"}
