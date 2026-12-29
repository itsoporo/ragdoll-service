# Salon tools • Edition 02

[Overview](00_overview.png) · [Decor palette](../decor_v2/00_overview.png) · [Salon front](../../../research/style/game-salon-front.jpg) · [Salon side](../../../research/style/game-salon-side.jpg) · [Counter clearances](../../../art/STATION.md)

Each sheet contains a colour study, six faces, a labelled exploded view, grip details and motion limits. The studies use broad bevels and clean blocks of colour so the working end stays legible against the warm counters. Read each row of the overview from left to right. Days give the first sale in the full catalogue.

| Tier | Cut | Sweep | Skin |
| --- | --- | --- | --- |
| 1 | [Safety Scissors](01_cut_1_safetyscissors.png) | [Brush](05_sweep_1_hairbrush.png) | [Face Cream](09_skin_1_cream.png) |
| 2 | [Kitchen Scissors](02_cut_2_scissors.png) | [Hand Fan](06_sweep_2_fan.png) | [Clay Mask](10_skin_2_maskbrush.png) |
| 3 | [Hand Trimmer](03_cut_3_handtrimmer.png) | [Leaf Blower](07_sweep_3_leafblower.png) | [Tweezers](11_skin_3_extractor.png) |
| 4 | [Electric Clippers](04_cut_4_clippers.png) | [Pressure Blower](08_sweep_4_airblower.png) | [Skin Vacuum](12_skin_4_suction.png) |

## Reading the drawings

The tool ID sits at the top right. Red labels name moving groups. The lavender shapes show where the glove can cover a tool. The drawings have independent scales. Use the written X × Y × Z dimensions in studs and the triangle limits from the [first edition](../tool_ladders/README.md). The grip is the origin, +Y is up and −Z points towards the working tip. Keep the original poses, hover gaps and joint axes in [ToolDefs](../../../../src/client/ToolDefs.luau) and [tool_design.py](../../../../tools/blender/tool_design.py).

Each parked tool gets a 1.02 × 1.94 well with 0.03 side clearance. Measure the scissors closed, tweezers resting and blowers upright. The parked limit is 400 triangles per well. The open jar and lid use 320. For a held tool, count all visible moving parts in its budget.

## What to keep visible

- **Cut.** The red spines of the kitchen scissors extend beyond the glove. The gold pivot stays in view even when the thumb covers the hook. The squeeze trimmer has a gap around the spring. On the clippers, keep both three-stack banks clear of the switch. Reserve 900 triangles for the housing and trim, 600 for the banks, 540 for the blades and controls, and 460 for one guard. Use the [existing guard colours, reach and drop](../../../gen_clippers.py) and keep the digit visible.
- **Sweep.** Keep 15 grouped tufts on the brush, three silver blades behind four stays on the fan, and one six-vane impeller between two open intakes on the leaf blower. W4 has one kick per press. The bell recoils, the red needle swings and every clipping leaves the cape in the same beat. Recover in 0.20 s even if the player holds the button. Allow 460 triangles for bell and slide, 340 for the tanks, 260 for dial and needle, and 640 for the rest.
- **Skin.** Only the cream dab or spreader leaves its pot. Keep the gold slants and cut-through windows of the tweezers ahead of the thumb. The vacuum wand and hose share 1,300 triangles while the pump uses 400. When docked, split 400 between the wand (120) and pump (280). The pump turret faces −Z. The sight glass faces the player on +Z. Route the hose beside the wand rotor. Put the amber accent on the far wall so the [beads](../../../../src/client/PoreStream.luau) remain visible.

## Small-screen review

The 48 px comparison used unlabelled colour studies on white. The scissor blades, trimmer spring, blower bell and tweezer tips still separate the tiers. The tweezer windows disappear edge-on, and the vacuum hose and clear cup are the smallest details. Check the pinch against both light and dark faces, the guard 5 thumb clearance and the height of the tanks in the in-game camera during the next build. These are offline design references. No meshes, rigs or gameplay changed.

<details>
<summary>Colour studies · built-in imagegen prompts</summary>

The first three prompts use the decor overview as the style reference. Combine the shared direction with the applicable family. The blower studies and brush received the revisions below. All orthographic views, part diagrams, action strips and type were drawn separately in two dimensions.

### Shared direction

```text
Use case: stylized-concept. Draw an atlas of FOUR very legible prop illustrations for a cheerful salon game. The image input is a STYLE reference: match the bright, friendly, low-polygon prop finish of the individual fans, clocks, and desk lamps in the picture. Do NOT include the reference items themselves, any layout elements, typography, scenery, borders, graphic lines, lettering, numbers, logos or hands. Our entire square image has ONLY FOUR products precisely centered in four equal square quadrants in strict reading order on solid white #FFFFFF. Invisible grid, one separate large object study in each quadrant. Each uses about 82% of its square, plenty of blank space separating all four; no ground plane. 2048 x 2048 square.
Match the reference closely: believable usable proportions, chunky simplified low-poly silhouettes with clean cut angular bevels and smooth shading over broad flat planes. Bright game lighting, short soft ambient shadows under joins. Satin flat saturated color blocks and simple pale bevel highlights, bright buttery yellow gold as accent. Stainless steel is pale cool blue silver with just two clean highlight planes. Clean matte finishes like Roblox props, halfway between cartoons and real salon objects. No black outlines around objects. No texture, photorealism, reflections of a room, grit, grain, micro scratches, individual fibers, steampunk, brass plumbing, surface clutter or fussy detail. Each fully isolated in a separate three-quarter view seen from slightly above at an orthographic angle, working end pointing up left, handle down right. Escalate the impact from simplest at top left to the biggest showpiece at bottom right.
```

### Cut

```text
CUTTING TOOLS.
Top left: starter safety scissors. Very short, wide silver blades with very blunt round ends slightly open into a V, plain small gray rivet, two identical big round simple pastel mint-green plastic finger rings.
Top right: professional kitchen shears with substantial LONG pointed satin stainless steel blades OPEN in a clear V, bold crisp silver cutting bevels, bright tomato red enamel stripe on both blade spines fading to points before the tips. Oversized round yellow gold pivot screw with a dark slot. Rich cherry red heavy forged rings with dark navy rubber inner lining. One ring is a long stretched oval D shaped finger hole, and the other smaller round hole has a distinct little upswept metal pinkie hook on the outside. Decisive athletic silhouette.
Bottom left: manual squeeze barber hair trimmer, a steel wishbone, with a wide horizontal straight row of 7 big squared-off silver comb teeth across the very front, gold wing nut. Two splayed curved steel arms with thick cobalt blue rubber pads, a large visible bright yellow coiled spring bridging the open space between arms. No rings. A small finger hook on one handle.
Bottom right: professional cordless electric hair clipper like a racing car. A thick tapered streamlined deep teal housing with one wide yellow stripe down the middle of the handle, black side grips, a small yellow taper lever on one side and a cream rectangular thumb switch. Wide T head with six chunky black plastic clipper guard teeth over steel blades, and a small orange chip. RISING from the housing behind the blade: two banks of three short thick golden flared intake stacks, exactly SIX with dark open centers each the size of a thumb, like a little hot rod V6, three on each side of the switch. Make a fun extravagant final upgrade with a simple, very readable silhouette.
```

### Sweep

```text
CAPE CLEANUP TOOLS. Four studies, each item separate and entirely in its own quadrant. Make each rung feel more powerful.
Top left: one simple maple brown paddle clothes brush, oval solid head, broad coral cushion, short orderly chunky groups of light honey yellow bristles turned up. A modest wooden handle with a round hanging hole near the tip.
Top right: a single slim handheld portable desk fan. Entire face with exactly THREE big sweeping curved silver fan blades inside a slim round bright turquoise cage with four silver spokes and a round yellow hub. Long turquoise stick handle, little ivory switch. Viewed almost straight at the face, tipped on a slight diagonal.
Bottom left: a compact electric leaf blower held in one hand, in side view tilted towards the viewer slightly, long flat dark navy tapering duckbill nozzle pointing LEFT with a thin yellow lip. Rounded snail-shaped bright tangerine orange motor shell, very prominent circular open dark side intake with large silver turbine blades and an orange hub. Short upright graphite rubber grip, blocky navy battery foot below with an orange latch.
Bottom right: the pressure blower is an exaggerated ultimate upgrade! One enormous SUNNY YELLOW trumpet horn, distinctly flared and wide, blasting to the LEFT. Short exposed silver slide collar. Cobalt blue barrel, two identical squat bright scarlet red air tanks with silver caps in a ROW along the top, one behind the other, a thick dark navy hose that loops like a U between the underside of the barrel and the bottom of the chunky vertical dark navy handle. Yellow button on grip. On the REAR circular end of the barrel facing us towards the right, one especially large ivory pressure gauge in a thick golden rim with a bold red needle pointing to a red sector, upward tilted at the player. See the gauge clearly in three-quarter view and the trumpet in profile. A huge absurd one-shot air horn. Simple clean geometric shapes, no pipes, no rivets.
```

### Skin

```text
SKIN CARE TOOLS. Four studies, each one completely separate in its own quadrant.
Top left: a small squat open pastel pink frosted face cream jar, ivory rim and one ivory whipped cream peak. Simple white heart on front. One plain pale blue lid leans against the jar on its right.
Top right: one salon clay mask spreader, a long honey maple handle with a narrow yellow gold ferrule and a broad flared mint green silicone spatula blade loaded with a swipe of deep leafy green clay in the foreground. Accompanied by a single small open round teal pot with green clay behind it, clear of the brush.
Bottom left: one pair of luxurious PRECISION SLANT TIP BEAUTY TWEEZERS. Two long, beautifully tapered, slightly bowed spring arms joined at rounded U heel, OPEN at the other end in a very readable V gap. Both arms are deep rich VIOLET enamel, with a long open elongated slot THROUGH each arm near the tip. Wide beveled GOLD metallic slanted blunt chisel tips and gold heel. A thick dark indigo rubber pad with THREE diagonal high contrast gold grip ridges on each outside face near heel. Big, bold and expensive, clearly show both pointed-toward-upper-left jaws apart in space. No scissors, no hinges.
Bottom right: a glorious high end electric salon pore vacuum machine with a separate suction wand as the large main element in the foreground. Elegant emerald teal rounded boxy pump behind it with a black carry handle across the top, enormous clear light aqua glass canister containing a bright yellow-orange spiral on left front and a simple gold rimmed analog dial high on right with three color indicator lights under the dial. One short dark hose connects the pump to the tail of a single matching pen shaped vacuum wand with a teal grip, golden tail rotor, clear light blue tubular chamber containing a bright amber corkscrew, flared transparent suction cup at its tip. Simple, no pipes, no rivets, no extra fittings. Make sure the whole pump, hose and wand ensemble occupies only the lower right quadrant with clear white margins.
```

### Blower placement

```text
Use case: precise-object-edit. A matching pair of the two lower products in the first image ONLY. Landscape 2:1 ratio white backdrop with exactly TWO separate illustrated bright chunky low poly 3D objects, one per half. Retain the gorgeous bold colors of image one, clean satin color blocks, simple luminous planes, soft bevels, and details of the two original bottom-row tools. No brush, no fan, no captions, text, labels, hands, dividers, or extras. Correct their handle and dial placement. The second image ONLY explains the required silhouette of the orange leaf blower and the third explains the angle of the dial of the blue pressure blower; do NOT use their colors, realism, materials, fine details, surface textures or layout.
LEFT half: the orange duckbill leaf blower from image one but replace the upper handle with a VERTICAL NAVY PISTOL GRIP BEHIND AND BELOW the orange turbine, like image 2. Its orange shell curls over the back of the handle. A gold trigger just ahead of the handle, an air gap between the handle and turbine, and one rectangular navy battery brick BELOW the fist as the base of that handle. One large circular orange side intake with 6 thick silver impeller blades, central orange boss. Short navy tapered nozzle to upper left, wide flat mouth with thin yellow rim.
RIGHT half: Big beautiful cobalt single blast pressure blower from image one with red twin air tanks with silver caps in a row, short silver slide collar, vertical navy grip and black hose loop underneath. Enormous saturated sunny yellow trumpet bell, front of horn blasting away towards upper left. Rotate entire machine so gauge is on the very end of the barrel like image 3, NOT on side. The gauge faces to the right and towards us, pitched slightly upwards, large clear ivory dial with thick gold bezel and red needle pointing to a red hot zone on dial. Stronger than the first blower! Keep plenty of pure white breathing space around all edges. Completely isolated, equal scale. Bright simple Roblox game props in the exact soft low poly style of reference 1.
```

### Pressure blower rear view

```text
Use case: style-transfer. Please redraw just ONE object on a square white canvas. Use the top left shaded product study in reference 1 as the design, SAME perspective view from the rear, silhouette and proportions of this specific hair-cleanup pressure blower. Fully replace its finish with the EXACT colors and simple modern chunky low-poly Roblox game art style of the pressure blower ON THE RIGHT in reference 2. No other objects, text, logo, background, table, lines, dropped shadow or scenery. 8% margins all around.
One comically powerful handheld salon air blower. Absolutely essential spatial arrangement: a LOUD yellow-gold massively flared trumpet bell at the FAR upper LEFT, pointed AWAY from us so we see only its exterior and the thick edge of the rim like a flat gold ellipse, meeting a short silver sliding collar and a chunky cobalt blue barrel. On the NEAR END in the foreground lower right, the entire back end of this barrel is an oversized, very prominent round golden-rimmed pressure dial facing us, tilted up slightly: cream face, short dark tick marks and VERY bold bright red needle pointing at red hot sector. Two plump bright red little air tanks with silver caps sit end to end ON TOP of the blue cylinder, one behind the other. Dark navy ergonomic vertical grip underneath. Thick U-shaped dark rubber hose looping from under the nose to handle base, golden yellow thumb button. No screws, no plumbing, no thin wires, no metallic textures or realism. Halfway between real & cartoon, vibrant saturated satin enamel colors, short chamfers, very clean faceted planes, soft bright lighting. This is the ultimate air blower upgrade, designed to read at 48 pixels.
```

### Brush and impeller counts

```text
Use case: precise-object-edit. Create a clean wide white picture (2:1 landscape) of exactly TWO separate 3D game props from these pictures. Replicate their composition, materials, shapes and design as closely as possible, make only the two count corrections requested. No hands, lettering, graphics, text or scenery, white space at every edge and a wide margin between products.
LEFT HALF: Only the little wooden paddle brush in the top left of image 1, with the coral red cushion, honey yellow short thick bristle pegs, same wood heel with hole, same diagonal pose. Change only the number of yellow pegs to exactly FIFTEEN arranged in three rows with FIVE pegs along the long axis of the brush. Each row must have exactly 5 pegs. Neat rectangular 3 x 5 grid.
RIGHT HALF: Only the tangerine orange handheld LEAF BLOWER from the LEFT of reference image 2, the same satisfying clean chunky navy handle, orange and yellow accents, flat long navy nozzle with gold lip, low separate battery under the handle. Change only the big exposed wheel on the side to have exactly SIX very broad SILVER blades around its orange hub. These are spaced at 60 degree intervals, 12 o'clock, 2, 4, 6, 8, 10 like a six petal flower. Six turbine blades, distinctly separated in dark navy housing. No top handle.
The mint handheld fan and the horn are excluded. Same polished yet low poly Roblox game 3D illustration style, with clear facets and soft highlights.
```

</details>
