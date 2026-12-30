# Stamp decorations · Blender handoff

## Salon finish for review

The [overview](../png/art/decor_v2/00_overview.png) follows the ten categories in order. Open the
same sheet filename under [decor_v2](../png/art/decor_v2/) to compare the previous drawing with the
new finish. Each row adds six views at one scale. For the 56 moving designs the last panel separates the
fixed body and the moving group. Each is enlarged independently. Red crosses mark the same socket on
both pieces. Slide travel is measured from centre to either end. The time covers a full cycle.

The new finish follows the salon study at `89e06b6`. Use smooth shading, short bevels, warm highlights on
metal, lit screens and warm flame tips, with wear in individual chips and repairs. The original palette
and surface notes below describe the first pass. The new display colours are in `salon_plates.py`.
The item identifiers, sizes, mounts and joint data still come from `decor.json`. The dimensions include
the sweep, so the drawing at rest may occupy only part of the box.

Run `python design/art/decor_v2.py` with the dependencies below and Georgia. Pass `overview` or category
IDs such as `fans candles` to draw selected sheets. This is an offline illustration pass for approval.
The drawings do not set production geometry or triangle counts.

## Original plates

The reference is [decor.json](decor.json) and the [ten plates](../png/art/decor/). Match each
`category` to its `sheet`, then use the one-based `row`. Keep the permanent `stamp_*` ID on export.
The six orthographic views share a scale within a row. Assembly and exploded details are enlarged
independently. Every cross marks the joint socket on the fixed body. Swatches follow `colors` in order.

## What the player sees

> Earn Stamps by serving customers, completing goals and closing shifts. Each draw gives one decoration.
> Common 50% · Uncommon 30% · Rare 16% · Epic 3% · Legendary 1%
> Each design within a rarity has the same chance. You can get repeats.

Show this before the draw. Stamps are play-only. No Robux, cash, paid boosts, trades or conversions
into Stamps or draws. Keep these separate from cash décor and its tip bonus.

| Rarity | Designs | Chance per design | Mood |
|---|---:|---:|---:|
| Common | 40 | 1.25% | +1 |
| Uncommon | 30 | 1% | +2 |
| Rare | 20 | 0.8% | +3 |
| Epic | 5 | 0.6% | +4 |
| Legendary | 5 | 0.2% | +5 |

Proposed tuning for playtests. Count each distinct ID displayed in the host salon once, up to
10 mood. Give each arriving customer 1% more starting patience per point. Keep that starting
value for their visit, even if the room changes. A collection of common pieces can reach the cap.

## Model in studs

- Start with real appliance proportions. Keep the useful details visible at 64 px, such as the
  fan guard, spindle and stamped blades, filter slots and TV vents. Use hard planes and a narrow
  one-step chamfer on exposed edges. Save the jokes for the programmes, prints and awards.
- Carry the shop's worn steel and terracotta through mint enamel and oak to emerald and brushed brass.
  Aim for dry surfaces in Blender previews (roughness 0.65–0.85). Break up a lip or handle with
  a few lighter vertex colours where hands would rub it. Let one seam darken. Keep spa pieces
  cleaner. The grain on the sheets is a finish cue, no extra texture or geometry required.
  Avoid candy gloss, puffy corners, thick outlines and faces on ordinary appliances.
- Drawing coordinates are X right on the front view, Y up, Z toward the viewer. In Blender use
  `(x,-z,y)`. For the shop's front facing -Z use `(-x,y,-z)` from the drawing, including pivots
  and axes. Apply scale. One unit is one stud.
- Origin is bottom centre for counter and floor, top centre for ceiling, back centre for wall.
  `sizeStuds` is the full swept clearance box W × H × D rounded up to 0.05 stud. Stay within it
  through the whole loop. Keep the contact face flush. `footprintStuds` is W × H on walls,
  W × D elsewhere. Check the entire box against tool pads, mirrors, aisles and camera space.

## Phone budget per placed copy

| Triangulated total including motion | Target | Ceiling |
|---|---:|---:|
| Print, candle, plant | 120 | 240 |
| Lamp, trophy, clock, purifier | 240 | 400 |
| TV, fan, tank | 360 | 600 |

Use 6–10 sides for turnings, a single bevel at the silhouette and flat vertex colours from the
24 shared sRGB hex values. Share pot rims, plinths, bulbs, dials, blades, fins and die cuts.
Bake repeated fixed elements together. Keep one matte body plus one rigid moving group at most.
Use painted highlights for glass and gold. Paint poster shapes into the front triangles. No
per-item textures, real lights, translucent water volumes or particles.

## Rig and export

1. Make `body` the mount root. Parent each named mover directly under it, origin at its JSON
   `pivot` in item space. Preserve the bind pose. No skin weights. `seconds` is one full cycle.
   For `spin`, turn by the signed `amplitude` in degrees per cycle. For `rock` (degrees) and
   `slide` (studs), multiply amplitude by the sine of the cycle phase along the specified local axis.
2. The fan hub travels with its blades. Leave the cage fixed. Rock the flame from its wick and
   the needle from the gauge pin. Clocks move either the red hand or the bob and rod together.
   Slide each fish family as one group behind the glints. Flatten the TV actor to a thin cutout,
   reveal it on power-up and loop the little show in `detail` inside the bezel. Park at bind for
   reduced motion or distance. Check both extremes and the quarter turns.
3. Follow `tools/blender/build_props.py` for packed MeshData and the Scenery freeze/clone pattern.
   Separate geometry by ID and mover, independent of fixed shop placements. Build only visible
   selections, one at a time. Pivot rigid frozen copies. If a piece fails, keep the whole proxy.
   No collisions, queries or shadow casters. Verify exported triangle counts and rotated bounds.

Regenerate the design data and plates with `python design/art/gen_decor.py` on Windows
(NumPy, Pillow, Numba, Segoe UI and Consolas). Pass a category ID to redraw just that plate.
These are construction drawings. Budgets are targets for the later Blender models.

## The second collection

[decor_more.json](decor_more.json) lists 56 more pieces: trees, more plants, seating, tables, book shelves and
gaming. Design sheets: [decor_more](../png/art/decor_more/), drawn by `python design/art/decor_more/sheet.py <category>`.

- Models: `python tools/blender/decor_more/make.py <ids or category>` builds, runs the game's own decoder over the
  result and renders six views to `tools/blender/_out/decor_more/`. Ceiling 1500 triangles a piece; smooth normals,
  vertex colours and one moving group at most.
- Sizes are measured on the mesh, `target` in the list is only what it was designed to.
- `python design/art/export_decor_list.py` writes both collections and the water pieces (`decor_water.json`) to `src/shared/DecorList.luau`. A piece without a
  mesh is left out and named. Mood is the tier, as in the first collection.
- Floor pieces stay under 6.5 studs wide, so that two of them fit side by side on the fixed window spots.
- Retired: `good_egg`, `best_upper_lip` and `tallest_hat` (`RETIRED` in the export script). No box holds them any more.
  Whoever owns one keeps it and can still place it, so never delete their id or mesh.
- A new category needs a place in `KINDS` and a picture in `PICTURE` (`src/client/HudBuild.luau`). The pictures are drawn
  in `tools/hud/props.py` and packed with `python tools/hud/pack.py + <props dir>`.

With both collections and the water pieces, the boxes hold 59 Common, 44 Uncommon, 33 Rare, 9 Epic and 11 Legendary designs. The table
further up counts the first collection only; the game works out the chance of one design from the list (`F.share`).
