# UI spec: "Paper & Rubber"

Mockups: `design/ui/index.html` (render one frame with `index.html?f=a`, frames a b c c2 d d2 e f g).
PNGs: `design/ui/png/`. The scene art in the mockups comes from `rig.json` via `design/ui/gen_art.py`. It stands in
for the 3D view and is not UI.

## 0. Crisp first (round 8, overrides everything below)

Measured in Studio at 100% (native pixels): `UIScale`, `CanvasGroup`, half-pixel positions and the graphics quality level change
nothing. Two things blur text: **tilt** (at -1.5 degrees a letter gets 3.5-5x as many grey edge pixels and its edges lose a
quarter of their contrast) and **size** (under about 15 real pixels, worst in the thin handwriting; also small text with an outline).

- **Text never tilts.** Paper with text is straight. The crooked charm is a blank sheet under it (`Ui.card{Rotation=}`) and
  textless ornaments (clip, tape). Rotations given below for cards, stamps, notes, chips, cover and catalogue mean that under-sheet, or 0.
  Things may swing while they fly in or out, and always land at 0. Only the catalogue's index tabs are turned, by exactly 90.
- **Nothing under 14 real pixels** (12 pt on a phone): `Ui.floor`, set by the HUD from the current scale, enforced by `Ui.text`.
- **PEN from 24 px up only** (names, big notes). Everything smaller you have to read is BODY: `Ui.F.body`, BuilderSans SemiBold.
- **No outlined small text over the scene**: use `Ui.plate` (paper text on ink at 0.15). Outlines are for 40 px and up.
- **Counter layout now**: SHOP, BOOK and settings are one row under the till. The key legend is one dark plate that lists only the keys that
  do something now (guard and drop appear with a tool in hand). Hand tags are chips either side of the tray: lilac on paper = working hand,
  dark plate = parked. Toasts sit beside the top bar unless the co-op rail is up. The open catalogue dims the HUD.

## 0b. Drawn things over the scene (overrides 6.3, 6.6 to 6.10, 6.17 and the Counter layout in 0)

Paper is for reading between customers (catalogue, cover, day card). While you work there are only drawn things, loose over the scene.

- **Ticket** = a thought bubble: the goal face, the guard map, name, pay. Under it the customer's timer (face, red / yellow / green, what the tip is worth, seconds left), the NOW strip (tool, guard, place, bar), then the other steps in order with ticks. Folds to the timer and the strip.
- **Big words and numbers** on drawn things are `Ui.F.comic`, white with a fat ink outline, never under about 17 px. Everything else keeps the rules in 0.
- **Tools** hang loose down the right edge with their key: lilac disc = in hand, orange ring = take this next. **Guard cards** stand bottom centre and lift when chosen; a ring marks the one the hair needs.
- **Top**: day pill in the middle, card / book / shop / rules right, own money with + CASH under them. **Bell** bottom right (phone: under the rules key).
- **Title, right side**: today's card in a punch clock, PUNCH IN with a poking glove, a note with who is waiting and their cut, INVITE. Nothing else.

## 1. The idea in one rule

**Everything you read is the salon's paperwork. Everything you press is the glove.**

- **Paper** (information): the order is a *salon-pad slip* clipped to the mirror, cash is *till tape*, alerts are
  *sticky notes*, toasts are *Dymo label tape*, the shop is a *mail-order beauty-supply catalogue*, results are the
  cover of **GLOSSIP**, the gossip magazine. Paper is cream, has 2-3 px ink outlines, sits a degree or two off
  straight and casts a hard offset shadow with no blur.
- **Rubber** (actions): every pressable thing is lilac glove rubber (`glove`) on a darker base. It squashes down when
  pressed. Buying is a *rubber stamp* (still rubber, stamp red). On a phone the touch controls *are* a glove reaching up
  from the bottom-right corner: the palm is USE, the thumb is SWAP, the fingers are GUARD / DROP / ZOOM.
- **Ink** `#2A2140` is the same outline colour as the 3D toon outline, so the HUD and the world read as one drawing.

A new player learns one thing: lilac means "push me". The rule holds on every screen.

Deliberately absent: blue rounded panels, gradient buttons, emoji, glass blur, drop-shadow blur, icon fonts.
Glyphs used: letters, digits, `$`, `#`, `★` (check that the font renders ★. If it does not, use the starburst
built from two squares in §4.16). Ticks, crosses, chevrons and spin arrows are all made from rotated bars.

## 2. Colour tokens

| token | hex | RGB | role |
|---|---|---|---|
| ink | #2A2140 | 42,33,64 | every outline, primary text, shadows (at 0.65 transparency) |
| paper | #F7F4EC | 247,244,236 | slips, receipts, cards, catalogue pages (rig `collar`) |
| paper2 | #E9E1CC | 233,225,204 | track fills, page shade |
| wax | #FFF8E6 | 255,248,230 | patience candle |
| muted | #6B6280 | 107,98,128 | secondary text on paper (5.2:1) |
| glove | #9A7BFF | 154,123,255 | rubber key face, active hand (rig `glove`) |
| glove-hi | #BBA6FF | 187,166,255 | key gloss strip |
| glove-lo | #6F52D9 | 111,82,217 | key base, selected outline |
| cuff | #FF7A59 | 255,122,89 | hand-tag cuff, bell base, clips, warning flame (rig `cuff`) |
| cuff-lo | #D9573A | 217,87,58 | section headers in the catalogue |
| teal | #23B5A6 | 35,181,166 | done / good, salon brand (rig `cape`) |
| teal-lo | #16877C | 22,135,124 | text in teal: printed headers, prices (4.0:1, use at 17 px or larger) |
| navy | #4A5A8C | 74,90,140 | backdrop (rig `backdrop`) |
| note | #FFF0A8 | 255,240,168 | sticky notes, squeeze fill, 5-star sticker (rig `pimple`) |
| sore | #FF6F6F | 255,111,111 | bad / low, last third of patience, SCANDAL cover (rig `inflamed`) |
| stamp | #D9576B | 217,87,107 | rubber-stamp ink, personality stamp, error toast (rig `lips`). Paper text on stamp is 3.5:1, so 18 px bold or larger only |
| steel | #C9D2DC | 201,210,220 | tool tray, rail, bell dome (rig `steel`) |
| glass | #BFE8FF | 191,232,255 | thirst note (rig `glass`) |
| star | #FFC83D | 255,200,61 | stars, the stripe on the logo's clippers |

Score bands, used everywhere a score shows (comb meters, cover lines, till): below 40 `sore`, 40-79 `star`,
80 and up `teal`. Done (80 and up) also gets the marker tick.

Contrast checked: ink on paper 13.7, ink on glove 4.8, ink on cuff 5.9, ink on teal 5.9, ink on note 13.2.
Rubber key labels are always **ink**, never white. The one exception is the big USE label: paper with a 3 px ink stroke.

## 3. Type

Use `TextLabel.FontFace` with these exact faces. Every one is a font file that ships with the client (no asset fetch,
no fallback flash); `Merriweather` Italic is the one bundled Merriweather face besides Regular.

| role | face (Roblox) | used for |
|---|---|---|
| PRINT | `Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)` | printed headers on the pad, catalogue names, magazine headline and cover lines |
| PEN | `Enum.Font.PatrickHand` | the receptionist's handwriting: customer name, quote, checklist, hints, annotations |
| MARKER | `Enum.Font.PermanentMarker` | grease pencil: GOAL / NOW, tutorial titles, scores on the cover, "POP!", "WATER!" |
| TILL | `Enum.Font.SpecialElite` | typewriter / till: cash, ticket numbers, catalogue codes, prices, receipts, time cards |
| RUBBER | `Font.new("rbxasset://fonts/families/BuilderExtended.json", Enum.FontWeight.Bold)` | rubber key labels: USE, SHOP, ORDER, PUNCH IN, NEXT CUSTOMER, the logo's text fallback |
| KEY | `Enum.Font.BuilderSansExtraBold` | keycaps, guard numbers, hand-tag cuff labels, Dymo toasts, finger labels |
| MAST | `Font.new("rbxasset://fonts/families/AccanthisADFStd.json")` (the face behind `Enum.Font.Bodoni`) | GLOSSIP masthead, "The Catalogue" |
| GLOSS | `Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)` | magazine pull-quote, catalogue blurbs, settings sub-lines |

Roblox has no letter-spacing, and the mockups use none.

### Scale (design px at 1920x1080, UIScale 1; phone values in points at 844x390)

| step | desktop | phone | face |
|---|---|---|---|
| masthead | 150 | 56 (cover at 240 wide) | MAST |
| display | 52 | 30 | PRINT (headline), TILL (cash 48 / 25) |
| title | 38 | 22 | PEN (customer name), PRINT 31-38 (catalogue item) |
| heading | 24 | 15 | PRINT |
| label | 20-23 | 16 | PEN (checklist, hints), RUBBER (keys 19-22) |
| body | 19 | 14 | PEN quote / GLOSS blurb |
| small | 15-17 | 12-13 | TILL codes, KEY keycaps, finger labels (13, never below) |

Minimums: desktop 15 design px, phone 12 pt (button labels 13 pt). Desktop tertiary labels (the "patience" word, key
hints) hide when `UIScale < 0.85`.

## 4. Layout, scaling, spacing

**Grid:** 4 px. Gaps: 4 / 8 / 16 / 24 / 36. Screen margin: 36-40 px desktop, 8-14 pt phone.

**Two layouts, chosen in `applyLayout()`:**
- **Counter** (mouse or gamepad, viewport height 500 or more): reference 1920x1080,
  `UIScale = clamp(vp.Y / 1080, 0.75, 1.3)`.
- **Pocket** (`UserInputService.PreferredInput == Enum.PreferredInput.Touch`, or viewport height under 500): its own
  frame tree, laid out in points at 844x390. Paper gets `UIScale = clamp(vp.Y / 390, 1, 1.5)`. The touch layer lives in
  a separate ScreenGui (`SalonTouch`) whose scale is never below 1 and at most 1.3, so targets stay at least 44 pt.

Both ScreenGuis: `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` (keeps clear of notches) and `ZIndexBehavior = Sibling`.
Keep the slip and rail out of the Roblox top bar: read `GuiService.TopbarInset` and put anything near the top-left corner
below `TopbarInset.Max.Y + 8`. The dashed box in mockup (b) marks that area.

### Counter placement (frame a)
| element | anchor | position / size |
|---|---|---|
| Slip | top-left | (40, 96), width 420, auto height, Rotation -1.5 |
| Ticket rail | top-centre | x 650-1270, y 74; chips 186x78; `C` keycap + "next chair" to its right |
| Toasts | top-centre | first at y 200, stack downward, max 3 |
| Till receipt | top-right | right 36, y 72, 284x140 |
| SHOP key / settings key | left of receipt | 140x62 / 72x54 |
| Key legend | bottom-left | (36, 962), two rows of 34 px keycaps; context line above it ("hold LMB on hair to buzz") |
| Tool tray (guards or compact) | bottom-centre | 600x118, bottom 16 |
| Hand tags | either side of tray | L 102x112 (parked, 72% opacity), R x1.08 (active) |
| Service bell (Finish) | bottom-right | 140x110, right 50, bottom 40, `F` keycap on its base |
| Squeeze meter | follows hand | 56x260, at the hand's screen x + 150 (clamped on screen) |

### Pocket placement (frame b): thumb zones
- **Right thumb** (arc of about 230 pt around the bottom-right corner): the glove cluster. Palm/USE 140x112 at
  (vp.X-168, vp.Y-128). Fingers 50x78 fanned -16° / 0° / +16°, 56 pt apart, tips 8-14 pt apart. Thumb/SWAP 50x80 at -62°.
  The coral cuff band runs off the bottom edge, so the cluster reads as a glove coming up from below. When clippers or makeup
  are held, the guard combs (5 x 52x60) or the compact (7 x 44) appear bottom-centre-right, left of the palm.
- **Left thumb** (bottom-left arc): TURN pair 62x62 and SPIN CHAIR pair 54x54, 8 pt apart, labelled in PEN above.
  Tapping the slip (a transparent TextButton over it) expands it to show the side-view GOAL/NOW panels.
- **Stretch zone** (upper right, deliberately a reach): service bell 78x62 at the right edge, about y 96. Finishing is
  rare and costly, so it stays out of the resting thumb's path. SHOP and settings keys are 50x50 beside the receipt.
- **Top centre:** rail chips 70x44 (tap = go to that chair). The toast sits under the rail.
- Every touch target is at least 44x44 pt with at least 6 pt between neighbours (fingers fan apart toward the tips).

## 5. Building blocks (Roblox recipes)

- **Ink stroke:** `UIStroke` Thickness 3 (2 on small parts), Color ink, `ApplyStrokeMode.Border`, `LineJoinMode.Round`.
  Text outline: `UIStroke` on the TextLabel (Contextual), 2-3 px ink.
- **Hard shadow:** a sibling Frame behind the element, same size and UICorner, offset (+6,+6) desktop or (+4,+4) phone,
  ink at `BackgroundTransparency 0.65`.
- **Rotation, not clipping:** nothing relies on `ClipsDescendants` inside a rotated frame, which does not clip.
  Dots in the style chart are placed inside the head by maths, not clipped. If a rotated piece must clip, wrap it in a
  `CanvasGroup` and rotate the group.
- **Dim / focus:** put non-focus HUD in a `CanvasGroup` and set `GroupColor3 = Color3.fromRGB(140,134,166)`. It stays
  opaque, so nothing shows through (frame e).
- **Scalloped tear:** a horizontal `UIListLayout` row of 22 px paper circles, each with a stroke, placed behind the bottom
  edge of the receipt (lower ZIndex). Only their lower halves show, which gives a continuous scalloped outline.
- **Punched holes:** 6 px ink circles at 0.78 transparency along the top of the slip.
- **Starburst (price, star sticker):** two squares, the second at Rotation 45, both stroked; then two slightly smaller
  unstroked squares on top to hide the inner stroke lines.
- **Chevron / tick / cross:** two bars (Frames with UICorner) rotated ±40° / 45°+(-55°) / ±45°.
- **Spin arrow:** a circle Frame with a `UIStroke`. Put a `UIGradient` on the stroke with Transparency keypoints
  `0:0, .12:0, .121:1, .28:1, .281:0, 1:0` to cut a gap, and use the gradient Rotation to place it. The arrowhead is a
  chevron. Counter-clockwise has the head on the right end of the gap, clockwise on the left.
- **Flame:** a square with UICorner 0.5 scale at Rotation 45 (rounded diamond) plus a smaller paper dot for the hot core.
- **Dashed border (order coupon):** four `UIListLayout` rows of 14x3 frames with 10 px gaps.

## 6. Components

### 6.1 Rubber key (all buttons)
`TextButton` (transparent, AutoButtonColor false) containing: **Base** (glove-lo, stroke 3, inset top 6) and **Face**
(glove, stroke 3, inset bottom 6), with a **Gloss** strip on the face (glove-hi, 85% opaque, 12%-70% of the width, 10% from the top, 18% tall).
Corner: min(18, h/2); circular keys use h/2. Label: RUBBER, ink. Variants: **stamp** (face stamp, base #9E3446, label
paper) for buying; **paper** (face paper, base #B5AA8E, no gloss) for secondary actions; **off** (face #C9C4D6, label
#6D6880) for disabled. States: hover lifts the face 2 px, press drops the face 5 px onto the base, disabled shakes.

### 6.2 Keycap (input hints)
Paper, UICorner 6, stroke 2, hard shadow 3. KEY 15 ink. 34x34 for single keys, 52-80 wide for TAB / RMB / ENTER /
SPACE. Gamepad variant shows RT / LB RB / Y / B / X / VIEW (frame g). Touch: no keycaps anywhere.

### 6.3 Salon-pad slip (order ticket)

> Replaced in round 8: pictures first (GOAL and NOW portraits, a row of tools per service), no quote, stamp, title or number. See ARCHITECTURE.md, round 8.
420 wide desktop, 196 phone; auto height; Rotation -1.5; paper, UICorner 4, stroke 3, shadow 7.
From top to bottom:
1. Duckbill clip: cuff bar 160x30 at -4°, with a glove spring 44x20 on top. It overhangs the top edge by 26.
2. Punched-hole row.
3. Header: "SALON PAD" PRINT 19 teal-lo; "No.0042 · CHAIR n" TILL 16 muted, right-aligned; then a 2 px ink rule.
4. Name: PEN 38 (`order.name`). At the top right: the **patience candle** (26x112) and "patience" PEN 15.
5. Personality stamp (`order.personality`, upper case) PRINT 18 stamp in a 3 px stamp box at -5°; then price TILL 26 teal-lo.
6. Quote (`order.line` in curly quotes) PEN 19 #4A4060, wraps, max 4 lines (phone: hidden; shown for 4 s as a speech line instead).
7. Style chart (only when there is a haircut): "CUT — STYLE" PRINT 17; a 2x2 grid of white panels (UICorner 6, stroke 2),
   front and side heads, rows GOAL (MARKER 15 teal-lo) and NOW (MARKER 15 stamp). Each panel has a skin head silhouette
   (with ears, or a nose bump in side view) and the existing dot plot: size `3 + len*6`, colour skin→hair; red where the cut is off.
8. Checklist: one row per step, 38 tall. 26 px checkbox, label PEN 23, comb meter 136x26 on the right. Done: marker tick, label
   muted with a 2 px line-through.
9. Thirst note (when thirsty): a glass sticky note slapped over the slip's right edge, "WATER!" MARKER, "cooler behind you" PEN.

### 6.4 Comb meter (step score)
A 5 px ink spine with 10 teeth (7 on phone) under it. Each tooth is rounded at the bottom with a 2 px stroke. A tooth
fills when `(i+0.5)/n*100 <= score`. Fill colour follows the score band.

### 6.5 Patience candle (now only on the receipt; the ticket and the rail chips have the timer, ARCHITECTURE.md "The customer's timer")
A steel saucer with stroke, the wax (stroke 2.5, height = `patience` × max), a melted drip, a 3 px ink wick and the
flame. Flame colour: that of the zone (`Ui.ZONE`). Wax height
tweens linearly.

### 6.6 Ticket rail (co-op)
A steel bar 12 tall with stroke. One chip per chair (`#Config.CHAIRS` = 3): paper 186x78, a cuff peg on top, slight
random rotation. Contents: "CHAIR n" TILL 15, customer short name PEN 26, timer bar, and a stylist badge (36 circle)
in the bottom-right corner: "YOU" in glove, or a co-op player's initial in their colour. Open chair: paper at 45%
opacity, "chair n: open" PEN. The current chair has a 4 px glove-lo outline. Clicking or tapping a chip goes to that chair.
`C` still cycles.

### 6.7 Till receipt (cash, stars, served)
Paper strip 284x140 with a scalloped bottom and shadow. "TILL · TODAY" PRINT 15 muted; cash TILL 48; "★ 4.6  128 served" TILL 19
(the star in #C98A00). Phone: 140x54, cash 25, one line under it.

### 6.8 Hand tags (both hands, swap state)
Mitten: 3 finger pills (22x44) and a thumb (on the outside edge), palm 94x62 with the letter L or R in RUBBER 30, cuff band
110x30 underneath with the held tool name in KEY 15 ("free" when empty). Active: glove and cuff colours, scale 1.08.
Parked: #B7A9E0 and #E9B7A6 at 72% opacity. A `TAB` keycap sits next to the active tag.

### 6.9 Tool tray: guard combs / makeup compact
Steel tray 600x118 with stroke and shadow, "GUARD" PRINT 18 set vertically on the left. Five guard cards 64x76 (paper,
UICorner 10): a comb spine plus 6 teeth whose height = `6 + Config.GUARDS[i]*40` × 0.62, so the tooth length *is* the
guard length. "#n" KEY 18. Selected: lifted, with an ink IN USE tag; the one to take instead: yellow ring and TAKE; the rest dimmed. With lipstick, blush or shadow
held, the tray shows the **compact** instead: an ink pan 330x64 holding 7 swatches of 36 (`Orders.MAKEUP` colours); the
selected swatch gets a 4 px paper ring, lifts 8 and shows its name in PEN under the tray.

### 6.10 Service bell (Finish)
A steel dome (circle 104 with stroke and a white glint) behind a cuff base 140x52 reading "DONE!" in RUBBER 20, an ink
nub on top, and an `F` keycap on the base. Hint "ring when it's done" PEN 21 to its left (hidden on touch). Visible only
while the current chair has an order.

### 6.11 Squeeze meter (pimple)
A paper capsule 56x260 with stroke. Inside: a note-coloured fill up to `p`, a sore band at the top (above 92%: "OUCH"),
and a teal sweet zone with a 3 px teal-lo outline between `lo` and `hi` (MARKER "POP!" beside it). The needle is an ink
bar 12 tall across the whole meter and turns teal-lo inside the zone. "SQUEEZE" PRINT 20 with outline above it.

### 6.12 Dymo toast
An ink strip 40 tall (26 on phone; taller when the text wraps), UICorner 3, two faint end slots, text KEY 20 in paper, upper case, padding 22.
Errors use a stamp-coloured strip. At most 3 (4 lines in all), the newest on top, each held
`Reading.seconds(text)`. They wrap to stay between the thought bubble and the CARD key, 640 wide at most.

### 6.13 Sticky note (tutorial, thirst)
Note (or glass) fill, stroke 2.5, shadow 6, Rotation -3 to +7, with a translucent tape strip on top (white at 0.45).
Tutorial note: title MARKER 40, body PEN 30, an input picture built from frames (mouse with the LMB filled glove, or a
keycap), progress as 7 dots (done ink, current cuff, upcoming outline) and "step n of 7" PEN 20. Touch text comes from the
existing `TUTORIAL[i].touch` and the picture becomes the glove-cluster part to press.

### 6.14 Marker ring and arrow (tutorial target)
A stroked ellipse (UICorner 0.5 scale, `UIStroke` 9 px cuff, no fill) at -8°, projected from the target's
`Camera:WorldToViewportPoint`, plus an arrow from the note made of three cuff bars.

### 6.15 Catalogue (shop)
Desktop: a teal cover board 1568x920 with an open two-page spread (paper pages 770 + 760, a linear-gradient spine
shadow) at -0.8°. Coloured index tabs on the right edge: CUTS / SPA / SKIN / GLAM / DECOR / COMFY / HQ, which jump to sections. Left page:
"FLOPPY & CO. PROFESSIONAL BEAUTY SUPPLY" TILL, "The Catalogue" MAST 84, tagline GLOSS, section header PRINT 24 cuff-lo.
**Item row** (one per `Config.UNLOCKS` entry, in order): illustration box 124x112 (white, built from frames: a head with
the cut, a cooler, a wand, a jar), "No. 1xx" TILL 15, name PRINT 31, blurb GLOSS 15 (drawn from the order lines), "+ what
it adds" TILL 15 teal-lo. State:
- owned: "IN YOUR SALON" stamp mark (teal-lo, -9°)
- next: the row is highlighted note at 60%, cuff price burst, stamp-key ORDER 138x56; if you cannot afford it, the key is off and "$88 short" MARKER shows in stamp red
- later: faded illustration, grey burst, "after No. 1xx" PEN muted
Order coupon at the bottom right: dashed border, "ORDER FORM · account" TILL, balance TILL 58, "next up: X, $N" PEN.
Close: a round rubber key with a cross (64) and an ESC keycap.
Phone (frame c2): one item per page in a 780x306 page, tabs across the top (84x58), prev/next rubber keys 56x52, swipe
also turns the page, ORDER 170x60, close 52x48.

### 6.16 GLOSSIP cover (results)
640x960 desktop at -2.5°, with a stroke 4 and a 14/16 hard shadow. Cover colour by stars: 3 or more teal (#2CC4B4 inset);
1-2 the **SCANDAL edition** in sore (#FF8585 inset) with headline template "SALON DISASTER". Layers:
- strapline TILL 15 ("THE SALON EVERYONE'S TALKING ABOUT · No. {served}")
- GLOSSIP MAST 150 in paper with a 3 px ink stroke
- **cover photo:** a `ViewportFrame` with a clone of the customer in the `happy_reveal` / `annoyed` pose (camera matching the reveal shot)
- headline PRINT 52 in paper with stroke: "{FIRST}'S / SHOCK / {STYLE}" (no haircut: "{FIRST}'S / GLOW-UP")
- pull-quote: a paper box with stroke, GLOSS 21, the reaction line from `Orders.LINES[stars]`
- star sticker: a starburst 150 at +8° (note, or steel when the score is bad) with stars, TOTAL% PRINT 44 and "TOTAL" TILL
- **before polaroid:** white frame 150x180 at -7° holding a `ViewportFrame` of the customer as they arrived (cloned when
  the order starts), desaturated; "before" PEN
- tip flag: a paper box at the bottom right with "TIP" TILL 16 and "$n" TILL 40
- footer line PRINT 20: "STYLIST TELLS ALL: {slaps} SLAPS"
Beside the cover: NEXT CUSTOMER rubber 330x86 (SPACE keycap) and SAVE COVER paper key 240x62
(`CaptureService:CaptureScreenshot`, then `PromptSaveCapturesToGallery`). The till receipt on the left lists each step
with its `score%` (desktop: on its band colour), then Speed, then what came off the total in stamp red (`result.lost`: slaps, slips,
work nobody ordered), the pay, the tip and the new balance: on the cover the scores hid the face. Phone (frame d2): the cover is 240 wide. Buttons sit under the right thumb: NEXT 260x72, SAVE 180x52.

To check on device: a `ViewportFrame` under a rotated parent. If it does not rotate, set the cover to Rotation 0 and
keep the tilt on the polaroid and sticker only.

### 6.17 Title and join (frame f)
A round-top salon window (navy glass, steel frame 10 + ink 4) with the logo (`Logo.luau`, 735 wide): RAGDOLL in
floppy glove-rubber letters, the last L is the glove itself (index up, thumb out, orange cuff), over the clippers with
SERVICE on their yellow stripe. Rendered offline by `tools/logo/`; concepts and mock-ups in `design/ui/logo/`. Under it
a Dymo strip, "SALON · SPA · SLAPSTICK". A customer waits behind the glass and the two gloves wave from the bottom corners.
Right side: the **time clock** (teal body 380x460, clock face, slot) with **your time card** in the slot (TILL "TIME
CARD", PEN name, the stats line in TILL, a glove dot). PUNCH IN rubber 320x100 (ENTER keycap). **Today's staff** rack:
a steel bar holding co-op players' cards (name, colour dot, chair and served count) and an empty card with an INVITE paper
key (`SocialService:PromptGameInvite`). First visit: "first shift? Mabel's cut is on the house" PEN.

### 6.18 House rules card (settings)
Paper 480x580 with shadow (phone: 932x400 at 0.76, sliders beside the toggles). "HOUSE RULES" PRINT 34 over an ink rule. "Steady hands" PEN 30 with a GLOSS 17 sub-line, and a
toggle (a 110x52 track, teal when on, holding a rubber knob 48). "Voices" the same, on by default, saved. "Volume" PEN 30 with a 14 tall track, glove fill and a
rubber knob (drag, or tap the track; steps of 0.1 as now), "80%" TILL 22. CLOSE rubber 154x54.

## 7. Motion

All tweens use `TweenService`. Times are in seconds. "Back Out" means `Enum.EasingStyle.Back, Enum.EasingDirection.Out`.
SFX names refer to `audio/manifest.json` (vol is volume, p is pitch). A reveal sequence can be skipped: any input
completes it instantly.

| element | trigger | animation | time / easing | sfx |
|---|---|---|---|---|
| Slip | new customer at your chair | drops from above the screen, Rotation -10 to -1.5 | 0.5 Back Out | `whoosh` vol .4 p 1.3 |
| Slip clip | 0.08 after the slip lands | clip scale 1.15 to 1 | 0.12 Quad Out | `pick` vol .5 |
| Slip | finish or chair change | flies up and off, Rotation to -12 | 0.3 Quad In | `whoosh` vol .3 |
| Comb tooth | a tooth fills | height 60% to 100% | 0.12 Back Out | none (tool sounds are already playing) |
| Checklist row | score crosses 80 | tick scale 0 to 1, line-through width 0 to 100%, comb flashes teal | 0.25 Back Out / 0.2 Linear / 0.15 | `ding` vol .35, p 1.0 / 1.12 / 1.25 for the 1st / 2nd / 3rd done row |
| Candle | patience changes | wax height | Linear, continuous | none |
| Candle flame | always | Rotation ±6° on a sine | 0.6 loop | none |
| Candle, low | patience below 0.3 | flame 1.4x and sore; slip wobbles ±1.2° at 4 Hz for 0.4 every 3 s | Sine | `grumble` once when it crosses 0.3 |
| Thirst note | `order.thirsty` turns true | scale 1.6 to 1, Rotation 20 to 7 | 0.22 Back Out | `towel` vol .5 p 1.4 |
| Thirst note | watered | peels off: Rotation +30, fades | 0.3 Quad In | (the cup's `gulp`) |
| Toast | `HUD.toast` | slides in 20 px from the left, transparency 1 to 0; holds `Reading.seconds`; then slides up and fades | 0.18 Quad Out / 0.3 Quad In | errors: `boing` vol .3; co-op join: `ding` vol .4 p .9 |
| Rubber key | press / release | face drops 5 px with Size X +4% / Y -6%; release returns with overshoot | 0.06 Quad Out / 0.18 Back Out | `grab` vol .25 p 1.5 |
| Rubber key | hover (mouse) | face lifts 2 px | 0.1 Quad Out | none |
| Rubber key | press while disabled | shake ±4 px three times | 0.25 Linear | `boing` vol .2 |
| Hand tags | Swap | active tag scales 1 to 0.82 and fades to parked, the other does the reverse | 0.2 Back Out | `whoosh` vol .25 p 1.4 (already in code) |
| Guard card / swatch | select | lifts 10, the previous one drops | 0.12 Back Out | `ding` vol .3 p .8+0.08·n (already in code) |
| Squeeze meter | shows | scale 0.6 to 1 | 0.2 Back Out | none |
| Squeeze needle | input | follows `p` with no tween; inside the zone it turns teal and the meter jiggles ±2° | 0.1 | none |
| Squeeze meter | pop | scale 1.15, then hides | 0.15 Quad Out | (the tool's `pop`) |
| Service bell | press | dome dips 6, returns with overshoot | 0.05 / 0.2 Back Out | `ding` vol .8 |
| Results flash | after `CameraRig.reveal` | white full-screen frame, transparency 0 to 1 | 0.25 Quad Out | `whoosh` vol .8 p .7 (already in code) |
| Cover | after the flash | drops from above, Rotation -12 to -2.5 | 0.55 Back Out | `drop` vol .7 |
| Cover headline / quote | after the cover lands | `MaxVisibleGraphemes` 0 to n | 0.4 / 0.3 Linear | none |
| Cover lines | one by one, 0.12 apart | slide in 12 px, fade in | 0.15 Quad Out | `pick` vol .3 each |
| Star sticker | after the lines | scale 2 to 1, then the stars fill one by one 0.12 apart | 0.18 Quad In + 0.1 Back Out | `ding` p 1+0.06·i per star |
| TOTAL % | with the stars | counts up from 0 | 0.6 Quad Out | none |
| Tip flag | last | flips in (Size Y 0 to 1) | 0.2 Back Out | `register` vol .8 (already in code) |
| Reaction | with the tip | customer voice | | `happy` for 3 stars or more, else `grumble` (already in code) |
| Catalogue | open | rises from below, Rotation -6 to -0.8 | 0.4 Back Out | `whoosh` vol .5 p .8 |
| Catalogue page | tab or arrow | page Size X to 0 at the spine, then the new page from 0 to full | 0.12 Quad In + 0.12 Quad Out | `towel` vol .4 p 1.6 |
| ORDER | bought | "IN YOUR SALON" stamp scale 2.2 to 1, Rotation -20 to -9; the row's highlight moves to the next item | 0.16 Quad In | `register` (already in code) |
| ORDER | refused | stamp key shakes | 0.25 | `boing` vol .3 |
| Tutorial note | next step | old note flies off (x -60, Rotation -25, fades); new note scales 0.8 to 1, Rotation -10 to -3 | 0.25 Quad In / 0.3 Back Out | `towel` vol .4 p 1.5 |
| Marker ring | new target | scale 1.3 to 1, transparency 1 to 0, then breathes 1 to 1.04 | 0.25 Quad Out / 1.2 Sine loop | none |
| Tutorial dot | step done | fills | 0.15 Back Out | `ding` vol .4 p 1.3 |
| Till cash | profile cash goes up | number counts up; the strip grows 8 and settles | 0.5 Quad Out / 0.2 Back Out | `register` (the code plays `cash`, which is not in the manifest: use `register`) |
| Rail chip | chair change | current outline moves to the new chip | 0.2 Quad Out | `whoosh` vol .4 (already in code) |
| Rail chip | co-op player takes a chair | badge pops in, scale 0 to 1 | 0.25 Back Out | `ding` vol .3 p .9 |
| Title gloves | idle | Rotation ±8° on a sine | 1.6 loop | `ambience` playing underneath |
| Title logo | idle | letters sway ±2° in a wave, the clippers ±0.5° and buzz 0.5 s every 6 s; still with Reduced Motion | 3.3 sine | none |
| Time card | PUNCH IN | card slides down into the slot (behind the body by ZIndex), clock jolts 4 px; then the whole title slides away and the camera flies to the chair | 0.25 Quad In / 0.35 Quad In | `chomp` vol .7 (the punch), then `ding` |
| Staff card | co-op player joins | slides into the rack | 0.3 Back Out | `pick` vol .4 |
| Settings card | open | slides in from the right | 0.3 Back Out | `whoosh` vol .4 |
| Toggle knob | toggle | slides across | 0.15 Quad Out | `pick` vol .4 |

Budget: at most 2 sfx from UI events in any 100 ms. Tool sounds stay in charge during play.

## 8. Where every current HUD element goes

| `HUD.luau` today | New home |
|---|---|
| `ticket` (tName, tMood, tLine) | Slip: name in PEN, personality stamp, price in TILL, quote |
| `refBox` GOAL/NOW panels (`buildReference`, `refreshNow`) | Slip style chart, the same dot plot on head silhouettes; phone shows front views only and expands on tap |
| `checklist` rows (box, label, bar) | Slip rows: checkbox with marker tick, PEN label, comb meter |
| `patienceRow` | Timer in the slip, plus a bar on the rail chip |
| `thirst` label | Glass sticky note slapped on the slip |
| `stats` cash / stars / served | Till receipt (top right) |
| Shop button | SHOP rubber key with a catalogue icon |
| Settings button | Rubber key with a sliders icon, opens the House rules card |
| `finishBtn` | Service bell (F) |
| `toolName` | Cuff label of the active hand tag |
| `slots` guards 1-5 | Guard combs in the tool tray |
| `slots` makeup colours | Makeup compact in the same tray |
| `controls` hint (mouse / gamepad) | Keycap legend at the bottom left, gamepad variant; hidden on touch |
| `meter` (squeeze) | Squeeze meter |
| `toasts` | Dymo tape stack under the rail |
| `hint` (tutorial) | Sticky note plus marker ring and arrow; non-focus HUD dimmed with GroupColor3 |
| `shop` modal | Catalogue |
| `settingsPanel` | House rules card |
| `results` modal | GLOSSIP cover plus till receipt |
| Touch: Use, Swap, Drop, GuardCycle | Glove cluster: palm, thumb, DROP finger, GUARD finger |
| Touch: `ViewPad` (stick, eye bar), `Station` | Bottom left: stick = walk round, bar with eyes = view height (all devices). "Tools" / "Back" key in the right column (`TouchKeys`) |
| Touch: Chair | Rail chips |

**New pieces** (wiring needed, `src/` untouched by this pass): the ticket rail (needs `HUD.on("chair", i)` to jump
straight to a chair; `C` keeps cycling), both hand tags (needs both hands' held tool in `ctx`), a ZOOM finger (bind the
existing `Zoom` action with `UIButton`, held), the title/join screen, SAVE COVER, INVITE, and the before snapshot (clone
the customer when the order starts). The button names given to `Input.bindButtons` stay the same.

## 9. Self-critique log (what changed between renders)

Round 1 problems seen in the PNGs, all fixed in round 2:
- Phone: left/right chevrons pointed the wrong way; the receipt was clipped by its own top offset; the squeeze meter
  covered the SWAP thumb and its label was cut; finger labels overflowed the fingers; the thirst note hid the checklist
  combs. The meter moved, the labels shrank to 13 pt with wider fingers, and the note moved beside the slip.
- Desktop: icons inside the SHOP and settings keys overlapped their labels; "TILL" collided with the `$` glyph; the
  CHATTY stamp sat on the name's descenders; the YOU badge covered "CHAIR 1"; "ring it" floated away from the bell.
- Shop: the cut illustrations read as jars, so they became faces with eyes, nose, ears and the cut; Mohawk's price was
  missing; four repeated "back-ordered" lines were noise and became a single "after No. 1xx".
- Results: the pull-quote box had a fixed height and sat half empty; the tip flag ignored its line break; phone cover
  lines rendered at 8 px, so they moved to the receipt.
- Tutorial: the dimmed slip was see-through (CanvasGroup transparency), so the bench showed through it. Dimming now
  uses GroupColor3 and stays opaque. The slip also showed the wrong order, and the arrow was a stub.
- Title: the punch clock looked like a plain panel. The time card now sits in the clock's slot, and the wordmark is two
  stroked layers, as Roblox would build it.

Known gaps: the GOAL dot plot in frame e still shows the high-fade pattern rather than low fade (the mockup reuses one
pattern). Spin-arrow direction is subtle at 30 pt; if playtests confuse it, add "L" / "R" PEN micro-labels.
