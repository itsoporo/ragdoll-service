# Fine jewellery · Blender handoff

[Collection](../png/art/accessories/00_collection.png) · [Catalog](accessories.json) · [Working poses](../png/art/accessories/14_first_person.png)

Sheets 01–10 follow catalog order. Each row includes a beauty view, a first-person fit check and six independently scaled orthographic views. These cropped offline views use HandData, simulated Hands transforms and CameraRig's 70° projection for cheek and lap poses. Check final shine in salon lighting on a phone.

## Fit and movement

Use studs and right-hand rest space from `design/rig.json`. Map game (X,Y,Z) to Blender (X,−Z,Y). Fingers point along game −Z, dorsal is +Y, thumb is −X. Use the catalog's `bones` and the posed `h.boneWorld` after FK in Hands. Align each digit piece's −Z along its bone with +Y dorsal. Mirror X and reverse winding on the left. Keep watch faces and sweep direction readable.

| Mount | Construction |
|---|---|
| cuff | Forearm offset (0,0,−0.020), hand Z 0.200. Oval X/Y radii 0.376/0.338. Centre the case on +Y, clasp on −Y. Limit case diameter to 0.32 and studs to 0.065 relief. Soften exposed points. |
| bridge | 21–23 use a closed cuff, flexible traces, a Palm setting and one to three proximal rings. Seat the centre at hand (0,0.17,−0.282). Route over the cuff lip via (0,0.316,0.066) and wrist via (0,0.195,−0.077). Fan laterally toward each anchor. |
| mitt | 24–25 follow the glove's weights. Bind trim to Forearm, short hems to the four digits. Stop near hand Z −0.60, thumb −0.35. Keep the pads bare. Generate a 64 × 64 knit or fishnet tile locally, with the base colour in the gaps and solid edging. Fall back to solid cloth. |
| digit | Centre at 45% of each listed segment. Outer radius 0.111, thumb 0.120 on Thumb2, distal segments 0.103. Thin bands 0.015–0.023 wide, broad bands up to 0.066. Keep settings within ±0.075 X. Cap the claw before the pad. |
| caps | One design repeated on four distal bones. Centre at 79% of head to tail, dorsal lifts 0.098/0.092/0.092/0.090 for thumb/index/middle/ring. Curve to each pad, ~0.12 × 0.16, 0.012 thick. |

[Watch assembly](../png/art/accessories/11_watch_assembly.png) shows the single moving seconds hand on 01–05. Pivot +0.412 Y from band centre, 0.002 clearance each side, clockwise 6°/s viewed from above. Pin the hour and minute hands, subdials, clasps and charm. Freeze motion for remote hands.

[Flexible assemblies](../png/art/accessories/12_flex_assembly.png) show attachment regions. Weight each bridge link as a unit, blending between neighbouring bones along the strand. Lock endpoints to their receiving loops, with overlap at bends. Keep 38's three overlapping plates rigid on Index1/2/3. Test fist, pinch, scissors, clippers and ghost fade. No physics constraints, collision, query or touch.

## Metal in runtime meshes

1. Export indexed triangles, split normals and sRGB colours in the project's MeshData convention. Build locally with [MeshBuilder](../../src/client/MeshBuilder.luau) and [CreateMeshPartAsync](https://create.roblox.com/docs/reference/engine/classes/AssetService#CreateMeshPartAsync) from editable content. Use static mode for rigid geometry, share frozen parts and skip embellishments if allocation fails. No asset IDs or uploads.
2. Group by material, never by link. After building, keep part colour white. Set the metal MeshPart to `Enum.Material.Metal`. Start with Reflectance 0.08 for polish or 0 for brushed and oxidized finishes. Roblox [Reflectance](https://create.roblox.com/docs/reference/engine/classes/BasePart#Reflectance) controls sky reflection and some materials ignore it. [EnvironmentSpecularScale](https://create.roblox.com/docs/reference/engine/classes/Lighting#EnvironmentSpecularScale) affects metal. World caps it at 0.35. Preserve room settings.
3. Bake a narrow bright bevel and a dark return into the [face-corner colours](https://create.roblox.com/docs/reference/engine/classes/EditableMesh#SetFaceColors) with AddColor and SetFaceColors. Use recess / base / edge ramps of #885522 / #EABB63 / #FFF2C5 for gold, #515865 / #C6CDD7 / #F8FAFF for silver, #8C4F43 / #E7A48C / #FFE2D1 for rose. Smooth across a polished arc. Break up hammered flanks with shallow irregular facets, brush along the grain and blacken recesses while retaining bright ridges.
4. Combine stones in a separate opaque SmoothPlastic part. Start at 0.04 Reflectance. Give each cut a dark girdle, alternating crown values and one small white facet. Smooth ivory pearls with a cool rim. Use matte leather, restrained contrast on stitching and smooth lacquer for manicures. No glass layers or per-stone lights.

## Phone targets

`triMax` covers the whole item per hand after triangulation, including fasteners. Budget 980 for watches, 1,200 for ordinary cuffs, 1,880 for link or station bracelets, 2,300 for hand chains, 1,600 for mitts, 580 for single rings, 960 for sets or armour and 400 for four nails. Heaviest legal combination adds 3,240 triangles per hand. These are build ceilings, pending profiling.

- A hollow link with eight path steps and four cross-section points costs 64 triangles. Use 24 links for a curb (1,536) plus up to 344 for clasp and detail. Interlock successive planes. Flatten and twist the curb. For double trace use 36 links at 8 × 3 × 2 = 1,728 plus 152 for closures.
- For 22 allow 18 wrist links at 48 triangles and 48 tiny drape links at 20 (five-sided open-centre fronts with five inner walls). Reserve 476 for rings, stones and closures. Use bright bevel colours to separate crossings. Simplify distant hands to a striped band and one setting. Hide fine traces and use tip colours.
- Keep rigid pieces together by finish. Share the glove skeleton for deforming assemblies. Batch distant cosmetics into the hand where possible. No per-frame mesh rebuilding.

## Inventory

`slot` lists the shop category. Reserve every entry in `occupies` together per hand. Chains and mitts occupy wrist + finger. Gauntlet and Talon occupy finger + nails. A multi-slot piece is one equip and remains available without Jewelry Box. Map finger to the existing ring slot. Suppress legacy polish below caps.

Grant starter items immediately. For purchases, reach `earn.served` customers on this save (default zero), then pay `price` once in salon cash. Keep both book rewards tied to their pages. [All 32 colours](../png/art/accessories/13_colours.png) retain their existing IDs and prices. Skin replaces glove fill and disables patterns. The preview proposes a #2B2A32 cuff while equipped. Restore coral on removal. Preserve sleeve stripes.
