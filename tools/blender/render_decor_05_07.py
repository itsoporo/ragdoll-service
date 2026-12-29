"""Decode, check and render the actual Luau modules on plates 05-07.

    python tools/blender/render_decor_05_07.py [--check]

Uses tools/analysis/bin/luau.exe (installed by tools/analysis/check.ps1) and the
same Python environment as the original plates. Only the left image of each pair
comes from the design PNG. On the right we rasterize the decoded vertex colors
and normals under the plate's neutral plastic lighting. No extra glow, materials,
textures or two-sided faces.
"""

import json
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image

from decor_plates import ROOT, OUT, RULE, PINE, board, font
from salon_plates import draw_view, projection

ANALYSIS = ROOT / "tools/analysis"
DATA = ROOT / "src/shared/meshes/decor"
ART = ROOT / "design/png/art/decor_v2"
CAT = json.loads((ROOT / "design/art/decor.json").read_text(encoding="utf8"))

# Only the value types in MeshData need substitutes outside the engine. Render exactly
# the values returned by the production decoder, including its palette and quantization.
DECODER = """
local mt = {}
local function new(x, y, z)
    return setmetatable({X=x, Y=y, Z=z}, mt)
end
mt.__sub = function(a,b) return new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
mt.__index = function(v,key)
    assert(key == "Unit")
    local n = math.sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z)
    return new(v.X/n, v.Y/n, v.Z/n)
end
local Vector3 = {new=new}
local Vector2 = {new=vector.create}
local Color3 = {fromHex=function(s)
    assert(s:match("^#%x%x%x%x%x%x$"))
    return tonumber(s:sub(2), 16)
end}
local MeshData = (function()
__MESH_DATA__
end)()
local function check(name, data)
    local m = MeshData.decode(data)
    assert(data.motion == nil and #data.tags == 1 and data.tags[1] == "body")
    assert(#m.bones == 1 and m.bones[1].name == "body")
    assert(#m.positions == data.n and #m.tris == data.t and data.t <= 1500)
    print(name, data.n, data.t)
    for i, p in m.positions do
        local s, n = m.skin[i], m.normals[i]
        assert(m.tags[i] == "body" and #s.ids == 1 and s.ids[1] == 1 and s.weights[1] == 1)
        assert(m.colors[i] and m.uvs[i])
        print(p.X, p.Y, p.Z, n.X, n.Y, n.Z, m.colors[i])
    end
    for _, t in m.tris do
        assert(m.positions[t[1]] and m.positions[t[2]] and m.positions[t[3]])
        print(t[1], t[2], t[3])
    end
end
"""


def decode(rows):
    code = DECODER.replace("__MESH_DATA__", (ROOT / "src/shared/MeshData.luau").read_text(encoding="utf8"))
    paths = []
    for row in rows:
        name = row["name"].lower().replace(" ", "_")
        assert row["id"] == "stamp_" + name and not row["animated"] and not row["joints"]
        paths.append(DATA / (name + ".luau"))
        code += f'check("{name}", (function()\n{paths[-1].read_text(encoding="utf8")}\nend)())\n'
    with TemporaryDirectory() as temp:
        path = Path(temp) / "decor.luau"
        path.write_text(code, encoding="utf8")
        result = subprocess.run([ANALYSIS / "bin/luau.exe", path], check=True, stdout=subprocess.PIPE)
    lines = iter(result.stdout.splitlines())
    for row, file in zip(rows, paths):
        name, n, t = next(lines).split()
        assert name.decode() == file.stem
        points = np.loadtxt([next(lines) for _ in range(int(n))])
        tris = np.loadtxt([next(lines) for _ in range(int(t))], dtype=int) - 1
        assert np.isfinite(points).all() and len(np.unique(tris)) == int(n)
        assert len(np.unique(np.sort(tris, axis=1), axis=0)) == int(t)
        p = points[:, :3]
        norm = points[:, 3:6]
        assert np.allclose(np.linalg.norm(norm, axis=1), 1, atol=1e-6)
        a, b, c = p[tris].transpose(1, 0, 2)
        areas = np.cross(b - a, c - a)
        assert np.all((areas * norm[tris].mean(axis=1)).sum(axis=1) > 1e-10), file
        dims = np.array(row["sizeStuds"])
        lo = -dims / 2
        if row["placement"] == "wall":
            lo[2] = -dims[2]
        else:
            lo[1] = -dims[1] if row["placement"] == "ceiling" else 0
        assert np.allclose(p.min(0), lo, atol=0.00006), file
        assert np.allclose(p.max(0), lo + dims, atol=0.00006), file
        colors = (points[:, 6].astype(int)[:, None] >> [16, 8, 0]) & 255
        print(f"{file.stem:22} {int(n):4} vertices  {int(t):4} tris  {file.stat().st_size:5} bytes")
        yield (p[tris] * [-1, 1, -1], norm[tris] * [-1, 1, -1], colors[tris] * 1.0, np.zeros(int(t), dtype=int))
    assert next(lines, None) is None


def front(data, angle):
    a, b, c = (data[0] @ projection(angle).T).transpose(1, 0, 2)
    visible = np.cross(b - a, c - a)[:, 2] > 0
    return tuple(part[visible] for part in data)


def compare(rows, meshes):
    size, step, height = 416, 866, 348
    img, g = board(
        3 * step + 28,
        10 * height + 178,
        "Floppy Salon     /     Stamp collection",
        "DESIGN     +     DECODED MESH       •       30 FIXED BODIES       /       TRIANGLES",
    )
    for k in range(3):
        category = CAT["categories"][4 + k]
        plate = Image.open(ART / Path(category["sheet"]).name)
        x = 21 + k * step
        title = category["name"].split("/")[-1].strip()
        g.text((x + 5, 90), f"0{k + 5}   {title}", fill=PINE, font=font(28, "georgiab"))
        g.text((x + size // 2, 143), "SALON FINISH", fill=PINE, font=font(20, "consolab"), anchor="mm")
        g.text((x + size * 1.5, 143), "EXPORTED", fill=PINE, font=font(20, "consolab"), anchor="mm")
        for i in range(10):
            row, mesh = rows[10 * k + i], meshes[10 * k + i]
            angle = [(21, 16), (13, 7), (26, -16) if row["placement"] == "ceiling" else (20, 12)][k]
            y = 166 + height * i
            yy = 298 + 468 * i
            box = (1134, yy + 2, 1894, yy + 465)
            tile = plate.crop(box).resize((size, 254), Image.Resampling.LANCZOS)
            img.paste(tile, (x, y + 15))
            g.rectangle((x + size, y + 15, x + size * 2, y + 268), "#F9E9CC")
            g.line((x + size, y + 22, x + size, y + 261), RULE, 2)
            draw_view(
                img, front(mesh, angle), (x + size + 15, y + 25, size - 30, 224), angle, shadow=row["placement"]
            )
            g.text(
                (x + 8, y + 292),
                f"{i + 1:02}    " + row["name"],
                fill=PINE,
                font=font(24, "georgiab"),
                anchor="lm",
            )
            g.text(
                (x + size * 2 - 10, y + 292),
                f"{len(mesh[0]):,} tri",
                fill=PINE,
                font=font(20, "consolab"),
                anchor="rm",
            )
            g.line((x, y + 336, x + size * 2, y + 336), RULE, 2)
    OUT.mkdir(exist_ok=True, parents=True)
    img.save(OUT / "contact.jpg", quality=94, subsampling=0)


if __name__ == "__main__":
    rows = CAT["items"][40:70]
    meshes = list(decode(rows))
    assert len(meshes) == 30
    print(
        f"Passed 30 MeshData decodes, triangle geometry, skin, tags and mount bounds. {sum(len(m[0]) for m in meshes)} triangles."
    )
    if "--check" not in sys.argv:
        compare(rows, meshes)
