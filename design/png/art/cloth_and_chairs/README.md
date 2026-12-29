# Floppy Salon art handoff

[Overview](overview.png) • dimensions in studs • size order width × height × depth • Y up • front −Z for a customer or tool

Use the colour studies for finish and the measured drawings for proportions, handedness and fit. The studies enlarge small details. Use broad folds, small bevels, bright satin colours and a few clear marks of wear along contact edges. All changes here are design proposals. No models or runtime changes are included.

## A · Working cloth

[Hot Towel](A01_hot_towel.png) · [Old Towel](A02_towel.png) · [Cotton](A03_cotton.png) · [Striped](A04_striped.png) · [Silk](A05_silk.png) · [Golden](A06_gold.png) · [Sleeve, gauze and rail](A07_sleeve_gauze_rail.png) · [Contact tests](A08_contact.png)

- A01 is the **tool** `towel` unlocked by `hottowel`. A02 is **gear** `cape.towel`. The wash service uses foam and rinse. A07 also covers the hanging linens in Corner Shop. The nose strip is paper and already has a peel rig, shown in [the strip study](../../40_nose_strip.jpg).
- For A01, keep the grip and working point from `ToolDefs`. The loose edge only moves the silhouette. Use `TowelRoot` and two three-link rails, with `TowelL3` carrying the tab. Skin the edge across both rails. The single flap remains the fallback. Keep the grip stable while cooling and pressing. The upper lip carries the tab on −X. The two stripes sit on +X. Read the tool-space top view for that orientation.
- A02–06 use the current `Cloth.rig` layout. This replaces the earlier three-chain cape sketch in [the station notes](../../../art/STATION.md) for this pass. Every numbered circle is a `Net` bone parented to Chest. Vertical lines show motion travelling down the cloth. The dotted horizontal ties wrap at the rear seam. On A02 the grey nodes still solve contact. Only the two brass columns receive extra swing.
- Read the grid from column 0 at the back through the customer's left, front and right. Net column k samples cloth column 4k. Its motion order is Net(k+1) → Net(k+12) → Net(k+23). Front falls halfway between k = 5 and 6. Keep the current 44 columns, 11 rings, four weights maximum, and V = 0–0.88. Use the same pose for lining, edge and cut hair.
- **Existing fit** uses a 0.07 body gap and 0.13 allowance for folded arms. The gold hem adds 0.10 to the contact radius. **Proposed follow-through** starts at the shoulder, stays inside the contact limits and settles once. The head and player glove offsets on A01–08 are review targets. A08 illustrates the intended poses for later testing. Check chin down, folded arms, moving knees and two hands at the crown before committing to the drape.
- Orthographic drawings use the existing `CapeData` bind silhouettes with proposed colour and pattern treatments. Fold, clasp and seam placement may differ from the three-quarter finish studies. A07 distinguishes the current segmented sleeve and attached gauze from the proposed slight flex. A01 and A07 are drawn to design dimensions.

## B · Seating

[Wobbly Stool](B01_stool.png) · [Wooden Chair](B02_wood.png) · [Salon Chair](B03_salon.png) · [Barber Chair](B04_barber.png) · [Velvet Throne](B05_throne.png)

Six views and the assembly groups come from the indoor shapes in `Chairs.BY_ID`. Dimensions include trim, shims and support parts below floor level. Queue versions raise the first three seats by 1.05, 0.85 and 0.90 respectively. In the salon all cushions top out at Y −1.40 in seat space, 1.20 above the floor. Keep the head clear of all back detail.

The exploded order separates construction groups. Only the boundary between Stand and Swivel is a moving joint. The decorative pump, back and leg supports have no independent travel. In B01, keep the shim under the short rear leg even though the finish study brings it forward for visibility. The throne stool sits 0.30 off centre toward −X. Use the measured views wherever a study differs.

**Sweep review.** Maximum horizontal radii of the turning parts are 1.34, 1.87, 2.72, 2.63 and 2.79. The last three exceed the 2.60 bench guide in `Chairs`. The self-test uses 2.80. The guide ignores the height of each obstacle. These radii flag a fit check, and do not establish a collision. Test the forward corners against the actual cabinet and kick before changing any support point. A radius of 2.55 is a proposed target for the toe. Preserve arm, ankle and thigh targets.

## C · Rooms

[The Dump](C01_dump.png) · [Corner Shop](C02_clean.png) · [Studio Salon](C03_stylish.png) · [Floppy Grand Spa](C04_luxury.png) · [Entrance](C05_entrance.png) · [Dividers and lights](C06_partitions_lights.png)

Four wall elevations, floor and reflected ceiling show the interior. The entry is at the top of each plan. C05 supplies the common street assembly, C06 the two faces of the dividers. The exterior swinging leaves follow `Street.leaves`. The fixed interior glazing belongs to `World`. The street pole's colours advance on fixed bands. The interior striped pole is fixed. Damage is removable per `Repairs.LIST`. C02 can still have broken windows and a leaking roof. Chair purchases are independent of renovations.

Shell figures use [the shop breakdown](../../../SHOP.md). The complete room counts are the headless scenery test with each tier's cash decor. Budgets on C06 are included in the room targets. Do not add the shell to the complete room count. Count the temporary street front, chairs, tools, characters and cloth separately. Each of the four chair upgrades and four cape upgrades replaces the preceding item.

## Review points

- **B03** has the weakest front read. The lumbar pad hides a seam. Keep both stitch lines visible and the plum arm pads apart from the blush cushion at phone size.
- **A04** needs a distance check. The red hairlines can shimmer on the side folds at phone size. Drop every other red line at distance and retain the navy hem.
- **B05** has the least sweep clearance. Its offset footstool and the low front feet need a full turn test with the side benches present.

## Finish art sources

The three finish studies use built-in imagegen. The colour and shape reference was the second edition of Salon Decorations (`decor_v2/00_overview.png` on `salon-game`). The room study also used the [front salon screenshot](../../../research/style/game-salon-front.jpg). The reference sheets pair those studies with separate measured projections and hand-drawn diagrams. The warm ivory background, green headings and gold rule follow the decor sheets. No game assets were uploaded.

<details>
<summary>Cloth study prompt</summary>

```text
Use case: stylized-concept. Make ONE clean illustrated asset lineup sheet of six Floppy Salon game props, three columns by two rows. Landscape 3:2 aspect ratio. Reference 1 is for art style ONLY, the same slightly simplified and friendly stylized 3D video game look as the lamps and furniture on the given object sheet. These are six new assets. NOT a collage from the reference. Do NOT copy any graphics or lettering. No text anywhere, no borders, no labels. Use the same pale warm cream flat background #FFF9EC behind the whole page. Use broad even warm lighting, short very soft contact shadows. Believable cloth and real object construction halfway between cartoon and realistic. Simplify into graceful graphic planes, a handful of big draped folds, softly beveled HEMS. Soft matte finish, pleasing low-poly planes. Colours lively and clear, no black outlines. No photorealism, no texture detail, no fibers, no realistic fur, no grunge, no stitching details, no hard reflections. Use an even 3x2 contact sheet grid. Six equally large, complete objects with background margin all round, centered in identical cells. Elevated front three-quarter view. Each of the last five is a separate barber shoulder cape shown empty without people or mannequins, facing the camera, with a clear round open neck hole and a wide short silhouette draping over invisible shoulders.
Upper left: a folded warm ivory hand towel with two ocean teal stripes near the left edge and one tiny orange corner laundry tab. One loose lip.
Upper middle: a SHORT creamy white towel wrapped around a neck like a short pointed bib, twin teal woven bands near the V hem, small wooden peg closes it at one side. Much shorter than a cape.
Upper right: a plain rich bright teal-green cotton hairdresser's cape. Thin warm ivory piping down one side ending at the hem. One small circular gold snap at the neck.
Lower left: professional arcade barber cape of warm ivory with distinct vertical navy blue pinstripes and just a few red hairline stripes. Dark navy hem and collar.
Lower middle: rich raspberry red silk cape with a slim gold piping and a soft red-on-red pattern of widely spaced tonal diamond shapes, fluid broad folds, NOT shiny.
Lower right: a deluxe golden yellow barber cape with subtle pale gold diamond pattern, a short cream shoulder mantle edged in burgundy with two gold buttons linked with a short gold clasp, burgundy rolled hem at bottom.
No extra props, no bodies or faces, no writing, only these six fabric items, all six complete.
```

</details>

<details>
<summary>Chair study prompt</summary>

```text
Use case: stylized-concept. ONE horizontal 3:2 asset sheet for Floppy Salon. Use reference sheet 1 ONLY as STYLE GUIDE. Match the friendly clean low-poly 3D props of the shelf, TV, lamps and tank tiers. Match the warm saturated colours, diffused lighting and clear silhouettes. Five NEW well-spaced salon seats. Believable equipment halfway between cartoony and realistic. Confident simple shapes, slightly chunky proportions, small crisp chamfers, low gloss, soft warm light, matte coloured surfaces. A stylized video game collectible catalog. No photorealism, no heavy outlines, no steampunk, no realistic textures, no leather grain, no grungy wear, no noise, no elaborate ornament, no logos. Plain warm ivory seamless flat #FFF9EC background, very soft short grounding shadows only. Same slightly elevated three-quarter front view from viewer's right. All chairs are low, seat turned slightly toward viewer's left. NO headrests. Exactly THREE separate complete objects in top half, and TWO larger objects in bottom half. Leave margin around each and across middle. NO text, numbers, labels, gridlines or characters. Just chairs.
TOP LEFT: a small wobbly stool. Round seat and four splayed short legs, chipped warm tomato red paint and one bare pale wood front leg splinted with two silvery tape bands. Small cream folded paper shim under a rear leg.
TOP CENTRE: upright simple honey oak ladder-back chair. Exactly three horizontal planks between two rounded upright posts. A thin red seat cushion tied to it. No arms.
TOP RIGHT: beauty salon chair. Blush pink rectangular vinyl seat, square pink back with two low horizontal stitched creases, slim dark plum armrest pads ending in open chrome tube rails, brushed silver low disc base and silver tilted footplate with three dark treads. Open sides, no shell.
BOTTOM LEFT: a premium barbershop chair. Cherry red buttoned soft leather with rounded side rolls in a chunky ivory enamel shell, red padded arms with thick white side panels, red-knobbed side lever, wide silver and white pedestal, thick red calf pad over a ribbed footstep attached to the chair.
BOTTOM RIGHT: best chair. A regal deep purple tufted velvet barber throne, golden scroll arm ends, two golden posts with little bright ruby balls on top, very LOW crest dipping in the middle for neck clearance. Small matching purple upholstered footstool set in front of it, both on one round dark plum rug with narrow bright gold ring. Streamlined and restrained with big graphic shapes. No fantasy.
```

</details>

<details>
<summary>Renovation study prompt</summary>

```text
Use case: stylized-concept. ONE landscape image, aspect 3:2, precisely 2 by 2 grid split into four edge-to-edge EQUAL quadrants. No typography, borders, people, branding or UI. Four stylized 3D environment keyframes of the same hairdressing salon interior at 4 levels of renovation. ART STYLE ONLY from images: match reference 1 game item lineup's shape language, chunky simple believable props, warm graphic colours, halfway between cartoon and realistic. Match the bright soft lighting and materials of reference 2 Roblox salon screenshot. Omit characters, chair, HUD and overlays. DO NOT copy layouts, stickers or background pages from references. Full bleed images of just the rooms. No photorealism, harsh outlines, gritty detailed texture, steampunk, metal machinery, small detail clutter or excessive shine. Approachable craft, softly bevelled flat planes with simple geometric shading, no super round bubbles.
Each quadrant shows ONE complete empty work bay: same camera standing at eye level looking directly at a single centered upright wall mirror. Show the complete wall, some floor, and work lamp. One long simple low cabinet on each side wall running along left and right edges perpendicular to the back wall, a few chunky coloured shampoo bottles on top. Leave room in the middle for the player and customer. No chairs. Clear progression from shabby to luxury.
Top-left: old rundown yet inviting garage. Faded golden ochre plaster with one patch of exposed red brick, olive green lower wall, grey concrete slab floor, cracked rectangular mirror with silver duct tape on one corner. Old cream worktops, one rusty pipe high along wall, drip into a metal mop bucket off to the left with a yellow caution sign, ONE warm bare bulb on a cord. Warm daylight, no horror.
Top-right: bright welcoming new corner barbershop. Mint over white rectangular subway tile. Two thin red pinstripes. White framed upright rectangular mirror, bright white dome pendant light, small red wall clock, two tidy bottle shelves, pale oak plank floor with mint and cream checked small square mat. Mint green cabinets.
Bottom-left: the stylish studio with terracotta walls, walnut slats half way up the wall, a tall slim brass arched mirror with flat bottom, opal globe sconces flanking mirror, black cone pendant, big stylized green potted plant and smooth cream terrazzo floor. Salmon sides on walnut cabinets under cream counters.
Bottom-right: the most polished Floppy Grand Spa. Ivory marble and rich emerald green with warm gold trim. A tall capsule mirror with curved top AND bottom centered on an emerald panel, small gold fan crest on top. Chunky ivory pilasters, crystal sconces, gold ring ceiling lamp with hanging diamond-shaped crystal drops. Bright cyan rectangular built-in fish tank on side. Black and ivory checker marble floor with thin warm gold inlay. Emerald cabinets, ivory counters with gold trim. Same appealing colours as second image.
No letters, people, chairs, hands, labels or logos.
```

</details>
