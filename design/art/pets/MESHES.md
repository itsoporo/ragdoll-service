# Salon pet mesh contract

Each `src/shared/meshes/pets/<id>.luau` returns one format-1 table for
`MeshData.decode(require(module))`. The raw table also has `size = {width, height, depth}`
and `pivots = {body = {x, y, z}, head = {x, y, z}, ...}` keyed by part name.
Positions and pivots are absolute rest coordinates in studs, with the origin
on the floor under the torso, +Y up, -Z forward and +X the animal's right.

| Rig | Raw tags and bones in order |
| --- | --- |
| Quadruped | `body`, `head`, `legFL`, `legFR`, `legBL`, `legBR`, `tail` |
| Bird | `body`, `head`, `wingL`, `wingR`, `legL`, `legR` |

Group decoded triangles by `decoded.tags[tri[1]]`. All three vertices have
the same tag and 100% weight on the corresponding bone. Each decoded bone has
`name`, `position` (the same pivot as a Vector3) and `parent` (nil for
`body`, otherwise `"body"`). Subtract the pivot once for joint-local vertices.
The neck and accessories move with the head. Bird tails move with the body.

## Rebuild from the repository root

Use Blender 5.1 for the first two commands and Python with NumPy and Pillow
for the Windows contact sheet. Replace `all` with any pet IDs for a subset.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/pets/build.py -- all
blender -b --factory-startup --python-exit-code 1 -P tools/blender/pets/portraits.py -- all
python tools/blender/pets/sheet.py
```
