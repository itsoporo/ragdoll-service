"""Shared toolkit for the salon mesh generators (run inside Blender's Python; only numpy + bpy).

Everything is in Roblox data space: studs, +Y up, the character faces -Z, +X is its right.
Pipeline per skin surface: analytic SDF -> surface nets (dense) -> Blender decimate per region ->
tangential relaxation projected back onto the SDF -> analytic normals. Rigid parts are parametric.
"""
import base64, json, math, os, struct
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RIG = json.load(open(os.path.join(ROOT, "design", "rig.json"), encoding="utf-8"))
PALETTE = {c["id"]: c["hex"] for c in RIG["palette"]}


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# ----------------------------------------------------------------------------------------------- SDF
def v(*a):
    return np.array(a, dtype=np.float64)


def ellipsoid(c, r):
    c, r = v(*c), v(*r)
    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=1)
        k1 = np.linalg.norm(q / r, axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)  # IQ's bound-corrected ellipsoid distance
    return f


def sphere(c, r):
    c = v(*c)
    return lambda p: np.linalg.norm(p - c, axis=1) - r


def capsule(a, b, ra, rb=None):
    """Round cone from a (radius ra) to b (radius rb)."""
    a, b = v(*a), v(*b)
    rb = ra if rb is None else rb
    ba = b - a
    L2 = ba @ ba
    def f(p):
        t = np.clip(((p - a) @ ba) / L2, 0.0, 1.0)
        d = np.linalg.norm(p - (a + t[:, None] * ba), axis=1)
        return d - (ra + (rb - ra) * t)
    return f


def torus(c, R, r, axis="y"):
    c = v(*c)
    i = {"x": 0, "y": 1, "z": 2}[axis]
    j = [k for k in range(3) if k != i]
    def f(p):
        q = p - c
        ring = np.sqrt(q[:, j[0]] ** 2 + q[:, j[1]] ** 2) - R
        return np.sqrt(ring ** 2 + q[:, i] ** 2) - r
    return f


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def grad(f, p, eps=1e-4):
    g = np.zeros_like(p)
    for i in range(3):
        d = np.zeros(3)
        d[i] = eps
        g[:, i] = (f(p + d) - f(p - d)) / (2 * eps)
    return g


def project(f, p, iters=4):
    """Newton-project points onto the zero set of f."""
    for _ in range(iters):
        d = f(p)
        g = grad(f, p)
        p = p - (d / np.maximum((g * g).sum(1), 1e-12))[:, None] * g
    return p


def normals_of(f, p):
    g = grad(f, p)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-12)


# --------------------------------------------------------------------------------------- surface nets
def surface_nets(f, lo, hi, h):
    """Naive surface nets on a regular grid. Returns (verts (N,3), quads (M,4)) outward-wound."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    xs = [lo[i] + h * np.arange(n[i]) for i in range(3)]
    X, Y, Z = np.meshgrid(*xs, indexing="ij")
    P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    F = np.empty(len(P))
    step = 2_000_000
    for s in range(0, len(P), step):
        F[s:s + step] = f(P[s:s + step])
    F = F.reshape(n)
    inside = F < 0
    nc = n - 1
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    def C(o):
        return F[o[0]:o[0] + nc[0], o[1]:o[1] + nc[1], o[2]:o[2] + nc[2]]
    cvals = [C(o) for o in corners]
    cmin = np.minimum.reduce(cvals)
    cmax = np.maximum.reduce(cvals)
    active = (cmin < 0) & (cmax >= 0)
    idx = -np.ones(nc, dtype=np.int64)
    ai = np.argwhere(active)
    idx[active] = np.arange(len(ai))
    acc = np.zeros((len(ai), 3))
    cnt = np.zeros(len(ai))
    edges = [(a, b) for a in range(8) for b in range(a + 1, 8)
             if sum(abs(corners[a][t] - corners[b][t]) for t in range(3)) == 1]
    for a, b in edges:
        fa, fb = cvals[a][active], cvals[b][active]
        m = (fa < 0) != (fb < 0)
        t = fa[m] / (fa[m] - fb[m])
        pa = np.asarray(corners[a], float)
        pb = np.asarray(corners[b], float)
        acc[m] += pa + t[:, None] * (pb - pa)
        cnt[m] += 1
    verts = lo + (ai + acc / cnt[:, None]) * h
    quads = []
    for axis in range(3):
        o1, o2 = [a for a in range(3) if a != axis]
        sl = [slice(0, n[0]), slice(0, n[1]), slice(0, n[2])]
        # edge from grid point g to g+e(axis); needs both neighbouring cell offsets >= 1 on o1/o2
        a0 = inside[tuple(sl)]
        sl2 = list(sl)
        sl2[axis] = slice(1, n[axis])
        sl1 = list(sl)
        sl1[axis] = slice(0, n[axis] - 1)
        A = inside[tuple(sl1)]
        B = inside[tuple(sl2)]
        diff = A != B
        g = np.argwhere(diff)
        g = g[(g[:, o1] >= 1) & (g[:, o2] >= 1) & (g[:, o1] < nc[o1]) & (g[:, o2] < nc[o2])]
        flip = A[tuple(g.T)]
        def cell(d1, d2):
            c = g.copy()
            c[:, o1] -= d1
            c[:, o2] -= d2
            return idx[tuple(c.T)]
        q = np.stack([cell(1, 1), cell(0, 1), cell(0, 0), cell(1, 0)], 1)
        q[flip] = q[flip][:, ::-1]
        quads.append(q)
    quads = np.concatenate(quads)
    quads = quads[(quads >= 0).all(1)]
    return verts, quads


def fix_winding(verts, tris, f):
    """Make every triangle face along the SDF gradient (outward)."""
    a, b, c = verts[tris[:, 0]], verts[tris[:, 1]], verts[tris[:, 2]]
    n = np.cross(b - a, c - a)
    g = grad(f, (a + b + c) / 3)
    bad = (n * g).sum(1) < 0
    tris[bad] = tris[bad][:, [0, 2, 1]]
    return tris


def quads_to_tris(q, verts=None, f=None):
    """Split quads along the shorter diagonal; with (verts, f) also orient every triangle outward."""
    if verts is None:
        return np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    d02 = np.linalg.norm(verts[q[:, 0]] - verts[q[:, 2]], axis=1)
    d13 = np.linalg.norm(verts[q[:, 1]] - verts[q[:, 3]], axis=1)
    a = d02 <= d13
    t = np.concatenate([np.where(a[:, None], q[:, [0, 1, 2]], q[:, [0, 1, 3]]),
                        np.where(a[:, None], q[:, [0, 2, 3]], q[:, [1, 2, 3]])])
    return fix_winding(verts, t, f) if f is not None else t


# ---------------------------------------------------------------------------------- mesh utilities
def compact(verts, tris, *extra):
    used = np.unique(tris)
    remap = -np.ones(len(verts), dtype=np.int64)
    remap[used] = np.arange(len(used))
    out = [verts[used], remap[tris]]
    out += [e[used] for e in extra]
    return out


def neighbours(nv, tris):
    e = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    e = np.unique(e, axis=0)
    return e


def relax(verts, tris, f, iters=10, lam=0.5, pinned=None):
    """Tangential Laplacian relaxation, re-projected onto the SDF after each step."""
    e = neighbours(len(verts), tris)
    deg = np.bincount(e[:, 0], minlength=len(verts)).astype(float)
    for _ in range(iters):
        s = np.zeros_like(verts)
        np.add.at(s, e[:, 0], verts[e[:, 1]])
        avg = s / np.maximum(deg, 1)[:, None]
        d = avg - verts
        n = normals_of(f, verts)
        d -= (d * n).sum(1)[:, None] * n
        if pinned is not None:
            d[pinned] = 0
        verts = project(f, verts + lam * d, 2)
    return verts


def edge_len_stats(verts, tris):
    e = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]])
    L = np.linalg.norm(verts[e[:, 0]] - verts[e[:, 1]], axis=1)
    return L.mean(), L.min(), L.max()


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------- Blender decimation
def bl_decimate_regions(verts, tris, region, ratios, name="tmp"):
    """Collapse-decimate each region (int per vertex) by ratios[region] inside Blender edit mode.
    Returns new (verts, tris). Region boundaries are kept because only one region is selected at a time."""
    import bpy, bmesh
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], tris.tolist())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    reg = me.attributes.new("region", "INT", "POINT")
    reg.data.foreach_set("value", region.astype(np.int32))
    for rids, ratio in ratios:
        if isinstance(ratio, tuple):          # ("count", n): aim for n vertices in these regions
            rr = np.empty(len(me.vertices), dtype=np.int32)
            me.attributes["region"].data.foreach_get("value", rr)
            ref = ratio[2] if len(ratio) > 2 else rids
            ratio = ratio[1] / max(1, np.isin(rr, list(ref)).sum())
        if ratio >= 0.999:
            continue
        bpy.ops.object.mode_set(mode="EDIT")
        bm = bmesh.from_edit_mesh(me)
        layer = bm.verts.layers.int.get("region")
        for fc in bm.faces:
            fc.select_set(all(vv[layer] in rids for vv in fc.verts))
        bmesh.update_edit_mesh(me)
        bpy.ops.mesh.decimate(ratio=ratio)
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.mesh.beautify_fill()
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    nv = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", nv)
    nt = np.empty(len(me.polygons) * 3, dtype=np.int64)
    me.polygons.foreach_get("vertices", nt)
    rr = np.empty(len(me.vertices), dtype=np.int32)
    me.attributes["region"].data.foreach_get("value", rr)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return nv.reshape(-1, 3), nt.reshape(-1, 3), rr


# ------------------------------------------------------------------------------------- Luau export
B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


def oct_encode(n):
    n = n / np.abs(n).sum(1, keepdims=True)
    x, y, z = n[:, 0].copy(), n[:, 1].copy(), n[:, 2]
    neg = z < 0
    ox = (1 - np.abs(y[neg])) * np.sign(x[neg] + 1e-12)
    oy = (1 - np.abs(x[neg])) * np.sign(y[neg] + 1e-12)
    x[neg], y[neg] = ox, oy
    q = lambda t: np.clip(np.round((t * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)
    return q(x), q(y)


def pack(mesh):
    """mesh: dict(positions, normals, uvs, color (palette idx), tag (idx), skin_ids (N,4), skin_w (N,4), tris,
    bones [(name,parent,pos)], tags [str], colors [hex]). Returns bytes + header."""
    P = mesh["positions"]
    N = len(P)
    lo = P.min(0) - 1e-4
    hi = P.max(0) + 1e-4
    q = np.round((P - lo) / (hi - lo) * 65535).astype(np.uint16)
    nx, ny = oct_encode(mesh["normals"])
    uv = np.round(np.clip(mesh["uvs"], 0, 1) * 65535).astype(np.uint16)
    w = mesh["skin_w"]
    wq = np.round(w * 255).astype(np.int32)
    # make each row sum exactly 255 by fixing the largest weight
    big = wq.argmax(1)
    wq[np.arange(N), big] += 255 - wq.sum(1)
    ids = mesh["skin_ids"].astype(np.uint8)
    parts = [
        q.astype("<u2").tobytes(),                                  # 6N
        np.stack([nx, ny], 1).astype(np.uint8).tobytes(),            # 2N
        uv.astype("<u2").tobytes(),                                  # 4N
        mesh["color"].astype(np.uint8).tobytes(),                    # N
        mesh["tag"].astype(np.uint8).tobytes(),                      # N
        ids.tobytes(),                                               # 4N
        wq.astype(np.uint8).tobytes(),                               # 4N
        mesh["tris"].astype("<u2").tobytes(),                        # 6T
    ]
    blob = b"".join(parts)
    header = {
        "n": N, "t": len(mesh["tris"]), "lo": lo.tolist(), "hi": hi.tolist(),
    }
    return blob, header


def write_luau(path_base, name, mesh, note, max_chars=180_000, fields=""):
    """Write <name>.luau (+ <name>_2.luau ... when the blob is too big) into src/shared/meshes.
    fields = extra Luau lines for the table."""
    blob, hd = pack(mesh)
    b64 = base64.b64encode(blob).decode("ascii")
    chunks = [b64[i:i + max_chars] for i in range(0, len(b64), max_chars)]
    os.makedirs(path_base, exist_ok=True)
    for f in os.listdir(path_base):
        if f.startswith(name + "_") and f.endswith(".luau"):
            os.remove(os.path.join(path_base, f))
    def lua_str(s):
        return '"' + s + '"'
    bones = ", ".join(
        "{%s, %s, %s}" % (lua_str(b[0]), lua_str(b[1]) if b[1] else "nil",
                          "{%.4f, %.4f, %.4f}" % tuple(b[2])) for b in mesh["bones"])
    tags = ", ".join(lua_str(t) for t in mesh["tags"])
    cols = ", ".join(lua_str(c) for c in mesh["colors"])
    extra = []
    for i, ch in enumerate(chunks[1:], start=2):
        fn = "%s_%d" % (name, i)
        with open(os.path.join(path_base, fn + ".luau"), "w", newline="\n") as fh:
            fh.write("-- GENERATED by tools/blender (%s). Do not edit. Chunk %d of %s.\nreturn %s\n"
                     % (note, i, name, lua_str(ch)))
        extra.append('require(script.Parent:WaitForChild("%s"))' % fn)
    body = (
        "-- GENERATED by tools/blender (%s). Do not edit; decode with Shared.MeshData.\n"
        "return {\n"
        "\tformat = 1,\n"
        "\tn = %d, t = %d,\n"
        "\tlo = {%.6f, %.6f, %.6f}, hi = {%.6f, %.6f, %.6f},\n"
        "\tbones = {%s},\n"
        "\ttags = {%s},\n"
        "\tcolors = {%s},\n"
        "\tdata = {%s},\n"
        "%s"
        "}\n"
    ) % (note, hd["n"], hd["t"], *hd["lo"], *hd["hi"], bones, tags, cols,
         ", ".join([lua_str(chunks[0])] + extra), fields)
    with open(os.path.join(path_base, name + ".luau"), "w", newline="\n") as fh:
        fh.write(body)
    return len(blob), [len(c) for c in chunks]


def smooth_normals(P, T, weld=1e-5):
    """Area-weighted vertex normals, shared across coincident vertices (UV seam twins get identical normals)."""
    key = np.round(P / weld).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    fn = np.cross(b - a, c - a)
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-20)
    n = np.zeros((inv.max() + 1, 3))
    corners = (a, b, c)
    for k in range(3):     # weight each face normal by its corner angle (robust to slivers)
        e1 = corners[(k + 1) % 3] - corners[k]
        e2 = corners[(k + 2) % 3] - corners[k]
        cosang = (e1 * e2).sum(1) / np.maximum(np.linalg.norm(e1, axis=1) * np.linalg.norm(e2, axis=1), 1e-20)
        ang = np.arccos(np.clip(cosang, -1, 1))
        np.add.at(n, inv[T[:, k]], fn * ang[:, None])
    n = n[inv]
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# ---------------------------------------------------------------------------------- skin weights
def top4(W, names):
    """W: (N, B) raw weights -> ids (N,4) 0-based, weights (N,4) normalised."""
    W = np.maximum(W, 0)
    order = np.argsort(-W, axis=1)[:, :4]
    w = np.take_along_axis(W, order, 1)
    w[w < 0.02] = 0
    s = w.sum(1, keepdims=True)
    w = w / np.maximum(s, 1e-9)
    order[w == 0] = order[:, :1].repeat(4, 1)[w == 0]
    return order, w


# ---------------------------------------------------------------------------------- Blender render
def bl_daylight(made, art, bl):
    """The scene bl_render made, for Eevee: afternoon sun, vertex colours (alpha 2 = glows) and pictures (png, its corners TL TR BR BL)."""
    import bpy
    from mathutils import Vector
    sc = bpy.context.scene
    sc.render.engine = next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in {i.identifier for i in sc.render.bl_rna.properties["engine"].enum_items} | {"BLENDER_EEVEE"})
    sc.view_settings.view_transform = "Standard"
    m = bpy.data.materials.new("vertex"); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.6
    c = n.new("ShaderNodeVertexColor"); c.layer_name = "Col"
    g = n.new("ShaderNodeMath"); g.operation = "SUBTRACT"; g.inputs[1].default_value = 1
    l.new(c.outputs[0], b.inputs["Base Color"]); l.new(c.outputs[0], b.inputs["Emission Color"]); l.new(c.outputs[1], g.inputs[0]); l.new(g.outputs[0], b.inputs["Emission Strength"])
    for o in made:
        o.data.materials.append(m)
    for i, (png, quad) in enumerate(art):
        me = bpy.data.meshes.new("a%d" % i); me.from_pydata(bl(np.asarray(quad, float)).tolist(), [], [(3, 2, 1, 0)]); me.update()
        me.uv_layers.new().data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1])
        m = bpy.data.materials.new("a%d" % i); m.use_nodes = True
        n, l = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.8
        t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(png, check_existing=True); t.image.alpha_mode = "CHANNEL_PACKED"
        l.new(t.outputs[0], b.inputs["Base Color"]); l.new(t.outputs[1], b.inputs["Alpha"]); m.surface_render_method = "BLENDED"
        ob = bpy.data.objects.new("a%d" % i, me); ob.data.materials.append(m); ob.visible_shadow = False; sc.collection.objects.link(ob)
    s = bpy.data.lights.new("sun", "SUN"); s.energy, s.angle = 2.6, 0.12
    ob = bpy.data.objects.new("sun", s); ob.rotation_euler = Vector((0.45, 0.8, -1.0)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(ob)
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.72, 0.9, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.75


def bl_render(objs, out, views, size=(900, 900), ortho_scale=5.0, look=(0, 2.4, 0), art=None):
    """objs: list of (verts, tris, rgb float (N,3)). views: list of (name, eye xyz[, look xyz, ortho scale[, vertical fov]]). Renders with
    Workbench, or with pictures on it (art, see bl_daylight) in Eevee."""
    import bpy
    from mathutils import Vector
    sc = bpy.context.scene
    for o in list(sc.objects):
        bpy.data.objects.remove(o)
    made = []
    bl = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)   # Roblox (x,y,z) -> Blender (-x,z,y), a rotation
    for i, obj in enumerate(objs):
        V, T, RGB = obj[:3]
        me = bpy.data.meshes.new("r%d" % i)
        me.from_pydata(bl(np.asarray(V)).tolist(), [], T.tolist())
        me.update()
        me.shade_smooth()  # first: it drops custom normals
        if len(obj) > 3:
            me.normals_split_custom_set_from_vertices(bl(np.asarray(obj[3])).tolist())
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        rgba = RGB if RGB.shape[1] == 4 else np.concatenate([RGB, np.ones((len(RGB), 1))], 1)
        ca.data.foreach_set("color", rgba.ravel().astype(np.float32))
        ob = bpy.data.objects.new("r%d" % i, me)
        sc.collection.objects.link(ob)
        made.append(ob)
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "VERTEX"
    sh.show_cavity = False
    sh.show_object_outline = True
    sh.object_outline_color = (0.16, 0.13, 0.25)
    sh.show_specular_highlight = True
    sh.background_type = "WORLD"
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.film_transparent = False
    world = bpy.data.worlds.new("w") if not sc.world else sc.world
    sc.world = world
    world.color = (0.29, 0.35, 0.55)
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    if art is not None:
        bl_daylight(made, art, bl)
    paths = []
    for view in views:
        name, eye = view[0], view[1]
        e = bl(np.array([eye], float))[0]
        lk = bl(np.array([view[2] if len(view) > 2 else look], float))[0]
        cam_data.ortho_scale = view[3] if len(view) > 3 else ortho_scale
        cam_data.type, cam_data.sensor_fit = ("PERSP", "VERTICAL") if len(view) > 4 else ("ORTHO", "AUTO")
        if len(view) > 4:
            cam_data.angle_y, cam_data.clip_end = np.radians(view[4]), 400
        cam.location = Vector(e)
        d = Vector(lk) - Vector(e)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        p = out + "_" + name + ".png"
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)
    return paths
