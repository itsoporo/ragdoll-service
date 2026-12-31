"""Lost property on every hairstyle and at phone size, placed as src/client/surprises/Property.luau places it.

    python tools/blender/render_property_styles.py      -> design/art/surprises/lostproperty/hairstyles.png and phone_size.png

shortcut: this is render_gum.py with its one spot swapped for three; stops with an assert if that script's middle changes.
"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
src = open(os.path.join(HERE, "render_gum.py"), encoding="utf-8").read()


def swap(old, new):
    global src
    assert src.count(old) == 1, old
    src = src.replace(old, new)


a, b = src.index("        # the top of the hair along"), src.index("        for o in made:\n            o.rotation_euler")
src = src[:a] + '''        for name, want in zip(("remote", "sandwich", "shoe"), PLACES):
            base, d = SCALP(want)
            S = frame(d, (0, 0, 1))
            trees = [BVHTree.FromPolygons(q.tolist(), f.tolist()) for q, f in solid]
            tops = [0]
            for x, z in ((0, 0), (.12, .06), (-.12, -.06), (-.05, .14), (.06, -.13)):
                r = [t.ray_cast(Vector(base + S @ np.array([x, 1.5, z])), Vector(-d)) for t in trees]
                tops += [1.5 - h[3] for h in r if h[0] is not None]
            way = d * .6 + want * .4 + np.array([0, .35, 0])
            at = base + d * min(max(tops), .9)
            made.append(mesh(*ITEM(name, at, way), material(rough=.5), ITEM.colour)[1])
''' + src[b:]
swap('def frame(y, toward):', '''PLACES = [np.array(v) / np.linalg.norm(v) for v in ((-.64, .74, -.2), (0, .96, -.28), (.64, .74, -.2))]
SIZE, LIFT = 1.3, .12


def ITEM(name, at, way):
    P, N, C, T, _ = mesh_of("LostProperty")
    s = open(os.path.join(rf.ROOT, "src", "shared", "meshes", "LostProperty.luau")).read()
    a, b, found = re.search(name + r" = \\{tris = \\{(\\d+), (\\d+)\\}.*found = (-?[\\d.]+)", s).groups()
    A = frame(way, (0, 0, 1))
    ITEM.colour = C
    return (P * SIZE + [0, LIFT - float(found) * SIZE, 0]) @ A.T + at, N @ A.T, T[int(a) - 1:int(b)]


def frame(y, toward):''')
swap("    return P[scalp][np.argmax((N / np.linalg.norm(N, axis=1, keepdims=True))[scalp] @ d)]", '''    N = (N / np.linalg.norm(N, axis=1, keepdims=True))[scalp]
    k = np.argmax(N @ d)
    return (P[scalp][k], N[k]) if full else P[scalp][k]


SCALP = lambda d: HEAD_AT(d, True)''')
swap("def HEAD_AT(d):", "def HEAD_AT(d, full=False):")
src = re.sub(r"PULL = \[.*?\]\n", "", src, count=1, flags=re.S)
src = re.sub(r"SHEETS = dict\(.*\n", '''STYLES = [who(s, s, c) for s, c in zip(("classic", "long", "curly", "spiky", "mullet", "bowl", "quiff", "rattail", "crown", "horseshoe"), (BROWN, RED, DARK, BLOND, PALE, GREY, BLOND, BROWN, RED, GREY))] + [who("cut short", cut="trim", upTo=99), who("bald patch", patch=True)]
SHEETS = dict(styles=(STYLES, 4, "hairstyles.png"), size=([STYLES[0], STYLES[2], STYLES[5]], 3, "phone_size.png"))
''', src, count=1)
swap('"surprises", "gum")\nTMP', '"surprises", "lostproperty")\nTMP')
swap('os.path.join(rf.GEN, "gum")', 'os.path.join(rf.GEN, "property")')
swap('name="gum_" + sheet', 'name="property_" + sheet')
exec(compile(src, __file__, "exec"))
