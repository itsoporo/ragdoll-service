# Ragdoll Service · Station build sheet

[Palette](../png/art/station/00_palette.png) · [Finish](../png/art/station/01_counter.png) · [Dimensions](../png/art/station/02_plan.png) · [Phone](../png/art/station/03_phone.png) · [Joint splits](../png/art/station/11_joints.png)

**Blender targets, in studs.** The beauty views exaggerate size for recognition. Use the plan for construction and the existing grip, working tip, gap, pivot and travel in `ToolDefs`, `tool_design.py` and `gen_clippers.py` for gameplay. Keep the MeshData export and parts fallback. No runtime changes in this handoff.

## Counter

- At `Config.benchCFrame`, +Z faces the player. Centre the 7.60 × 0.35 × 2.40 rolled top at (0, −0.175, −0.10). Keep the two vanilla drips on the player's left. Wrap a 0.12 coral gasket beneath. Overall height 3.80 at current seats.
- Body 7.20 × 3.00 × 2.10 above a recessed 7.00 × 0.45 × 1.80 plinth. Two fixed 2.74 × 1.98 faces at X ±1.54, Y −1.83. Capsule pulls 1.32 × 0.39, flush within front overhang. Radius 0.30 on outer corners, 0.08 on the lip. Back plain. Retain tier wear on body only.
- Inlay 6.76 × 2.12 in plan. Six wells 1.02 × 1.94, depth 0.06, radius 0.20, X = −2.75 + 1.10 × column (0–5), Z = −0.10. Centre each parked **bounding box** at its well, heel toward player. Lay long tools lengthwise. Leave 0.03 clear on each side. No overlapping riser.
- Proposed picker pages match `Config.TOOLS` order within each view. Hair = left 1–5, Skin = right 1–6, Finish = right 7–12, Clean up = back 1–2. One visible row at a time. On the back bench keep only the two wells at X −1.20 and −0.10 between cooler and register. Phone art shows the selection overlay, independent of furniture.
- At 568 × 320 use 80 × 94 wells with 4 px gutters and 46 × 44 page controls. Use a 4 px sun rim **and** triangle for focus. Locked gets a dim silhouette and padlock, unused gets a dash. Only enable pickup in the open station view on a fresh press and release inside the same well. Swapping pages cancels a press. Skip unavailable wells on gamepad.

## Tool kit

[Cut](../png/art/station/04_cut.png) · [Wash](../png/art/station/05_wash.png) · [Skin](../png/art/station/06_skin.png) · [Sweep](../png/art/station/07_sweep.png)

Read each plate across. Sizes are approximate overall length × widest span in the display plane, upright items height first. Origin at grip, +Y up, working end −Z. Keep unused faces plain and continue inserts around the sides. Round tips, bevels 0.02–0.04, three broad ribs per thumb pad. Joint names and axes on 11. Parent rigid groups to the grip, with pivots at assembled seats.

| ID | Size | Shape to preserve under the glove |
|---|---|---|
| handtrimmer | 1.52 × 0.66 | Open wishbone, gold spring, wide comb |
| clippers | 1.55 × 0.47 | Waisted shell, seven fixed teeth, six sliding, retain five guard colours and digits |
| safetyscissors | 1.30 × 0.94 | Two round loops, short yellow paddles, star pin |
| scissors | 1.66 × 0.94 | Longer silver V, coral loops, oval thumb hole |
| trimmer | 1.27 × 0.32 | Thin T shoulder, narrow centre cutter for one brow slit |
| browpencil | 1.27 × 0.13 | Triangular coral barrel, dark exposed point |
| spray | 0.96 × 0.56 | Pear reservoir, side trigger |
| towel | 0.96 × 0.76 | Double fold, twin stripes and corner tag |
| foam | 1.00 × 0.46 | Drum, offset pump with bubble cluster |
| rinse | 1.45 × 0.44 | Disc with blue ports, hooked lever |
| toothbrush | 1.16 × 0.16 | Kinked neck, stepped bristles |
| cup | 0.59 × 0.44 | Taper, rolled rim, moving water plane |
| suction | 1.36 × 0.22 | Bell wand, spinning yellow tail. Hose to 0.86-wide bench unit |
| extractor | 1.48 × 0.36 | Deep U, separated silver tips |
| maskbrush | 1.46 × 0.36 | Flat paddle, clay curl. Park beside 0.48-wide tub |
| cream | 0.30 × 0.28 | Two-finger dollop from 0.72-wide heart jar |
| strip | 0.94 × 0.34 | Butterfly strip, teal tabs. Leave 0.80-wide dispenser |
| lipstick | 0.70 × 0.24 | Slant bullet and stepped ferrule |
| blush | 1.20 × 0.42 | Broad rose dome, short plum handle |
| shadow | 1.12 × 0.15 | Flat plum seed on pale stem |
| hairbrush | 1.87 × 0.60 | Oval cushion, hanging hole, grouped tufts |
| fan | 1.82 × 0.94 | Open ring with three lobes |
| leafblower | 1.76 × 1.75 | Side turbine, flat duckbill, battery foot |
| airblower | 1.64 × 1.78 | Twin tanks, rear dial, flared bell |

Keep the two blowers upright, barrel along −Z and crosswise width ≤0.94. The vacuum wand sits diagonally on the base when parked. Retain the machine's `turret` on the rear port, `swirl` behind the tank and `button` in its socket. See existing exploded sheets 15, 24–26 and 31 for hidden hardware. Park the mask tub and handle side by side within slot 6.

## Cloth

[All six looks](../png/art/station/08_cloth.png) · [Hand towel](../png/art/station/09_towel_rig.png) · [Cape and neck towel](../png/art/station/10_cape_rig.png)

- **Held towel** — `TowelRoot` at grip. Core 0.22 thick. Pin through Z −0.38. From there run `TowelR1 → TowelR2 → TowelR3` at X +0.26, Y +0.07, Z −0.38 / −0.48 / −0.58. Mirror as `TowelL1…3` at −X. Lip ends at −0.68. Blend across centre. Tag follows L3. Keep the contact pad rigid. Replace the single `flap` driver only on skinned copies.
- **Wearables** — retain `build_body.py` collar radii 0.47 / 0.46 and 44 × 11 drape grid. Front / side / back cloth lengths from collar are 0.98 / 0.42 / 0.36 for neck towel, 1.72 / 2.00 / 1.75 for cotton and striped, 1.95 / 2.20 / 1.90 for silk and gold. UV seam behind neck, cloth V 0–0.88. Keep `towel`, `cape`, `robe`, gold-only `mantle` and `regal` tags.
- Preserve `Pelvis → Chest`, both `UpperArm` and `Drape` pairs. Add `HemF1 → HemF2 → HemF3` under Chest, `HemR1…3` under DrapeR and `HemL1…3` under DrapeL. Use ring 5 / 7 / 9 positions at columns 22 / 33 / 11 for F / R / L respectively. Neck towel uses F only. Keep collar and clasp on Chest. Fade from original weights at ring 4 to full chain by 7, feather over four neighbouring columns either side. Copy weights to lining and piping. Four influences max, normalised, identity bind rotations.
- **30 fps keys** — follow sheets 09–10. Drive from grip or shoulder acceleration, lag each link one frame. Limit local X pitch to 18° for towel, 8° for cape front and mirrored Z roll to 8° on sides. Use a quick ease-out on lift and one damped rebound, then rest by frame 17 / 19. Halve amplitude for gold. Keep the free edges clear of skin, arms and chair. Reset on dock or seat change. Write hem motion into the same pose table used by `Clippings.moves` so cut hair follows.

## Phone limits

Use sheet 00 sRGB colours as vertex tints. Satin plastic shells, matte rubber recesses, silver metal cutters, sun hardware, fabric towel and cotton, smooth low-gloss silk and gold. Reserve translucency for one layer of water or suction glass. Paint stripes, petals and ports. No simulated fibres.

Target triangles **per visible asset**, including trim and moving groups. Counter ≤2,400, parked proxy ≤400 per well, simple held tool ≤800, powered tool ≤1,700, clippers with one guard ≤2,500. Held towel ≤800, neck towel ≤1,800, cape ≤2,400 or ≤3,500 with mantle and clasp. Freeze docked meshes. On low memory keep the folded flap and existing shoulder motion. Check both grips, all guards, small and broad shoulders, and clippings at peak shrug before export.
