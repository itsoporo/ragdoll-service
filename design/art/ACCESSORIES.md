# Hand collection · Blender handoff

Use [the index](../png/art/accessories/00_collection.png) to pick a design. [The catalog](accessories.json)
gives its stable ID, sheet and one-based row. Sheets 01–10 show an assembly and six orthographic
views at independent scales. [Sheet 13](../png/art/accessories/13_fit.png) gives the actual proportions
on the right HandData mesh in bind pose. Model from the dorsal silhouette first. At gameplay size
the lime bolt, frog eyes or red sweep should read before any engraving.

## Scale and attachment

Use studs in hand space. In Blender use (X, −Z, Y) for game (X, Y, Z). Fingers point forward
along game −Z, the palm faces −Y, the thumb sits on −X. Use `rig.json` → `assets.hand_R.bones`.
For digit mounts orient local −Z from head to tail, keeping +Y dorsal. Place from the posed
`h.boneWorld[bone]` in Hands after forward kinematics. For the left hand mirror X and reverse
winding, but keep digits, emblems and clockwise motion readable.

| Catalog mount | Parent and centre | Shape limits in studs |
|---|---|---|
| bell | Forearm offset (0, 0, −0.020), giving hand Z 0.200 | Oval around coral cuff, outer radii 0.388 × 0.349 on X/Y. Strap width 0.17 along Z, up to 0.21 for wraps. |
| slimBell | Same centre and parent | Narrow the backing to 0.05–0.15 wide under beads or raised trim. Keep the complete envelope within ±0.45 X and ±0.46 Y. |
| loop | Ring1, 45% toward Ring2 | Outer radius 0.111, inside 0.094, width 0.050–0.064. Keep the topper within ±0.075 X and below +0.175 Y relative to centre. |
| caps | Thumb3, Index3, Middle3, Ring3, each 79% toward its tail | Lift the underside centre by 0.098, 0.092, 0.092, 0.090 respectively along +Y. Curve a 0.12 × 0.16 plate around each pad, about 0.013 thick. |

The cuff flares from hand Z 0.055 to 0.345. Tuck the inner band into the rubber and keep
the outer surface clear at the wide end. Keep accents off the grip side. Preserve the blue
and cream sleeve links. Match the glove's hide and ghost fades, including the sweep.

## Mesh and motion

Export triangulated, opaque vertex-coloured data using the project's MeshData convention.
Use the four sRGB swatches in catalog order, with ink #2A2140 and cream #FFF9ED for details.
Keep the bevel on silhouettes. Paint checks, seeds, tile gaps and tiny highlights into faces.
Combine fixed pieces per mount. Use one nail design four times with rigid weights on the
existing distal bones. Do not add colliders, springs, lights or individual parts for beads.

**Phone ceilings per hand** after triangulation are 480 for a watch including its sweep,
560 for a bracelet, 300 for a ring and 320 for all four nails together. The heaviest combination
adds 1,180 triangles. Start with 16 radial sides on cuffs and 12 on rings. For distant partners
freeze the sweep, simplify nails to tip colours and omit small relief.

Only watches 01–05 move. [Sheet 11](../png/art/accessories/11_sweep.png) separates the body
and spindle (A), sweep with dot (B) and pinned button (C). Join A and C at export. Set B's
origin at the dial centre, about +0.433 Y from the band centre. Leave 0.002 clearance on both
sides. Rotate B clockwise viewed from +Y at 6°/s. The shorter hands are printed. All displays,
scissors, beads and charms are fixed. Check both hands in rest, pinch, clippers, grip and
fine-tool fade before shipping.

## Inventory handoff

`earn.method = starter` grants immediately. For `purchase`, reach `earn.served` completed
customers on that save (absent means zero), then pay `price` once in salon cash. All 50 are
earnable solo. Jewelry Box can increase simultaneous equips. Keep one item per physical mount
on each hand. Map `finger` to the existing `ring` slot and suppress legacy nail paint under caps.

[Sheet 12](../png/art/accessories/12_colours.png) covers base colours. Keep the nine existing
glove IDs, including the two `book` page rewards. Their zero price means reward only. Seven more
gloves use cash. All 16 skin tones are free and equally available. Skin and glove are alternative
fills of the `glove` tag. Leave `cuff` coral and disable glove patterns in skin mode.
