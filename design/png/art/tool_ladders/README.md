# Hand tools

[Overview](00_overview.png) · [Station palette](../station/00_palette.png) · [Counter and glove clearances](../../../art/STATION.md)

Each row follows `Config.LADDERS`. The lavender shapes on the overview mark the part a glove can hide. Sizes are in studs, with the origin at the grip, +Y up and −Z working away from the player. Each view is enlarged independently. Use the written dimensions and joint travel for construction. Use the shaded studies for materials and wear. All triangle counts are targets for one visible copy, including moving pieces.

| Tier | Cut | Sweep | Skin |
| --- | --- | --- | --- |
| 1 | [Safety Scissors](01_cut_1_safetyscissors.png) | [Brush](05_sweep_1_hairbrush.png) | [Face Cream](09_skin_1_cream.png) |
| 2 | [Kitchen Scissors](02_cut_2_scissors.png) | [Hand Fan](06_sweep_2_fan.png) | [Clay Mask](10_skin_2_maskbrush.png) |
| 3 | [Hand Trimmer](03_cut_3_handtrimmer.png) | [Leaf Blower](07_sweep_3_leafblower.png) | [Tweezers](11_skin_3_extractor.png) |
| 4 | [Electric Clippers](04_cut_4_clippers.png) | [Pressure Blower](08_sweep_4_airblower.png) | [Skin Vacuum](12_skin_4_suction.png) |

The heading on each plate gives the selectable tool ID. Bare hands can sweep before the brush. Nose strips have their own unlock. The five snap-on guards on C4 set length, so they share one build sheet.

## Assembly

Retain the contact point, hover gap, pose, slot and moving group names in [ToolDefs](../../../../src/client/ToolDefs.luau) and [tool_design.py](../../../../tools/blender/tool_design.py). Axes and centres are in grip space. The diagram labels in red identify animated groups. Exploded offsets are for legibility. Dots on leader lines identify parts. Park tools in the station's 1.02 × 1.94 wells with 0.03 side clearance. Measure the scissors closed, tweezers at rest and blowers upright. Keep parked proxies at or below 400 triangles per well.

- **Cut** — `scissors` uses `kitchenscissors`. The brass pin, oval ring and tang distinguish it from the starter behind the glove. On the squeeze trimmer, keep the spring visible in the gap. The electric clipper uses the existing [ClipperModel](../../../../src/client/ClipperModel.luau) path. Keep the six intake stacks fixed on the shell. Use dark inset caps to suggest hollow tubes. Budget 900 triangles for housing and trim, 600 for both stack banks, 540 for blades and controls and 460 for the fitted guard. Preserve the [guard colour, reach and drop](../../../gen_clippers.py). The coloured chip and digit sit on black. The cut values are the settings in `Config.GUARDS`.
- **Sweep** — Use three broad silver fan blades as in the station study. Keep the existing `rotor` driver. Leave the leaf blower's battery below the fist and both intake rings open. On the pressure blower, reserve 460 triangles for bell and slide, 340 for tanks, 260 for dial and needle, and 640 for the rest. W4 shows one kick per press. The [sweep handler](../../../../src/client/Tools.luau) already gathers every active pile for that press. Keep the gauge, bell recoil, ring of wind and flying cuttings on the same beat. The needle returns as the kick decays, even if the button stays down.
- **Skin** — `cream` leaves `creamjar` on the bench and puts `creamdollop` on the fingers. `maskbrush` takes `maskspreader` and leaves `masktub`. `extractor` uses `tweezers`. The through-slots and the tips should remain visible beyond the thumb. For `suction`, the held piece is the wand and `skinvac` stays on the bench. The 0.30 diameter follows the live [PoreStream](../../../../src/client/PoreStream.luau) chamber, larger than the earlier 0.22 wand estimate. Keep the bore clear from Z −0.49 to −0.18. Put the amber accent along the far wall so the filling beads read. Carry the hose from beside the tail rotor to the pump, clear of the spindle. Allow 1,300 triangles for the wand and hose together and 400 for the pump. While docked, use a 120-triangle wand and 280-triangle pump. Keep the machine's three-way turret on its −Z face and its moving amber swirl behind the glass on +Z.

## Finish and review

Use brushed nickel on contact edges and petrol enamel on broad panels. Retain small chips on the grip corners, a few wide walnut grain bands and a light bevel on the metal. Bake the value shifts into vertex colours. Preserve the existing guard tints under skins. Simplify the illustrated teeth and brush fibres to the grouped counts on the technical plates.

The riskiest step is the jump from clay to tweezers. From the narrow edge, the slots can disappear. Check an open pinch against light and dark skin with both hands. On the clippers, check the innermost intake against the thumb with guard 5. On the pressure blower, check that both tank caps sit below the customer's eyes when aimed at the cape. These are illustration targets for the next build. The glove overlays are composition guides. The sheets have yet to be tested with a rig in the game.

<details>
<summary>Finish studies · built-in imagegen prompt set</summary>

The three four-up studies use this shared direction followed by one family brief. The views, exploded diagrams, captions and glove overlays are separate two-dimensional drawings.

```text
Use case: stylized-concept. Create a square 2048 x 2048 prop design atlas with EXACTLY FOUR separate studio render studies, arranged strictly TWO across and TWO down in four perfectly equal square quadrants. Center each product in its own quadrant at 25%,25% / 75%,25% / 25%,75% / 75%,75%. Keep 12% empty padding all round each item. No overlaps. Invisible grid. No text, NO labels, NO numbers, NO lines, no markings, no logos, no hands or scenery. Seamless solid warm very light stone gray background (#e0d7d0) and very subtle short soft contact shadows.
Art direction: matching a collection of slightly stylized, convincing, real professional barber equipment in a vintage high-end salon, painterly PBR game art, premium industrial design concept renders like carefully simplified Blender props. Large bold planes, shallow bevels, angular crisp sides, oiled walnut, satin nickel, dark petrol enamel #28494B, aged brass #dbb46e, matte black rubber, light brushed scratches and tiny chips on high contact edges. Worn but well maintained. No toys, no cute faces, no chunky bubbly cartoon proportions, zero sci-fi, minimal decoration and quiet softboxes. Independent scale, clear beautifully illuminated silhouettes, oblique orthographic 3/4 from above and behind looking toward the working end so we see the part visible to a stylist holding it. Whole object in frame each time. Working end points upper left and grip bottom right. Dramatically escalating from humble in top left to extraordinary flamboyant mechanical masterpiece in bottom right.
```

### Cut

```text
Four CUT tools. No extra objects.
TOP LEFT: one pair of modest safety scissors, slightly open scissors with very short blunt round-ended steel blades and two thick dull sage green plastic loops and plain steel pivot screw.
TOP RIGHT: one pair of impressive long fully forged stainless steel kitchen scissors with elegant narrow blade bevels, slightly OPEN in a narrow V. Warm gold brass pivot screw. Slim integral steel oval loops, one long oval loop and one round loop with small outward curving pinky hook.
BOTTOM LEFT: antique manual squeeze hair trimmer, head is a straight wide silver comb with a row of prominent steel teeth, flared stainless wishbone with two splayed curved squeeze handles, black rubber inlay grips and a huge EXPOSED gold brass spring bridging the negative space between, brass butterfly nut at the comb. No finger holes.
BOTTOM RIGHT: barber's showstopper, professional electric HAIR CLIPPER with broad T-shaped comb head and black clip-on guard attached, five or six prominent black guard teeth. A bold side taper lever and a red-orange colour chip on guard. Tapered petrol blue-green enamel body like 1930s streamliner. Enormous golden brass supercharger rising out of the top of the shell immediately behind the steel blades like a hot rod. Two symmetrical banks of THREE short thick polished and wide open golden velocity stacks angled OUT on either side of the spine framing one central wide ribbed ivory rocker switch. Low wide fins, like a miniature V6 engine on top of hair clippers. Keep it an unmistakable short fat cordless barber clipper. Exuberant Art Deco, with luxurious gold racing stripe along spine, no cord, no separate pieces.
```

### Sweep

```text
Four salon CLEAN UP tools:
TOP LEFT: single simple old walnut paddle clothes brush, oblong narrow oval head, warm grain and brass hanging eyelet at handle tip, black cushion, short orderly rows of honey wood tufts turned up.
TOP RIGHT: one slim handheld portable retro electric fan, deep petrol long straight handle; slim circular nickel wire cage with two ring hoops and four radial spokes, THREE large curved silver paddle blades with central brass knob seen almost face on.
BOTTOM LEFT: short one-handed leaf blower, snail shaped petrol enamel shell, round exposed brushed nickel side intake with large impeller, chunky black battery foot below stout rubber upright grip, long flat black duckbill nozzle pointing LEFT with copper lip.
BOTTOM RIGHT: glorious absurd one-handed pneumatic salon pressure blower, like a portable ship's foghorn made by a luxury vintage espresso machine maker. In use upright, seen from back RIGHT corner at 45 degrees so we see its very large round ivory manometer gauge with red needle and thick brass bezel facing the viewer at the REAR RIGHT end. TWO identical squat brushed steel air canisters side by side with dark wine-red wide waist bands strapped ABOVE dark petrol barrel. At opposite end one enormous very WIDE flaring short satin BRASS trumpet bell, widest part of machine, blasts to upper LEFT, concert tuba proportions, chunky stepped telescoping collars. Short vertical charcoal grip below barrel with small brass button and thick black air hose loop from handle butt to barrel under nose. Readable and coherent construction, no loose ends, no stand, no extras.
```

### Skin

```text
Four SKIN tools.
TOP LEFT: a single small plain open squat round frosted off-white glass jar of ivory face cream. One curled whipped peak. Its plain steel screw-on lid rests leaning against it.
TOP RIGHT: a long oiled walnut handled clay mask spreader brush with satin brass ferrule and a wide, flat, flared pale sage green silicone paddle loaded with darker green clay. Accompanied by one small low open tub of sage clay mask in a dark petrol pot, behind the handle and clear of it.
BOTTOM LEFT: one very legible pair of precision slant-tip beauty tweezers, two sculpted bowed stainless spring arms open at the tips, joined in a U at heel. Heroic slanted flat blunt tips, gapped. Near the nose, each arm has one LONG open elongated lightening slot cut through, near the heel a deep petrol oblong rubber pad with THREE raised gold brass diagonal ribs. A fine tool made by a watchmaker. Show the opening between arms. Exactly one pair of tweezers, nothing else.
BOTTOM RIGHT: compact salon pore vacuum machine, a miniature vintage OVER THE TOP laboratory cyclone extractor. A slim separate shiny steel fountain-pen shaped suction wand with a flared transparent bell at the tip, large clear glass barrel holding a vivid amber helical ribbon, a petrol grip and gold turbine at its tail. WAND occupies entire FOREGROUND of this quadrant. One short black hose runs from its tail to a compact boxy dark petrol enamel pump behind. Pump has a carry handle, an enormous transparent glass capture jar with a glistening golden corkscrew cyclone inside on the front left and an ivory brass-rimmed analog dial front right, three little colour indicator lights, brass fittings. Exuberant Art Deco mechanical details. Keep wand AND pump entirely inside their square of the page. No extra attachments.
```

</details>
