# Ragdoll Service · release art

[Phone overview](../png/art/ui/overview.png) · [Ink and paper VFX proof](../png/vfx/contact.png) · [Existing design system](../ui/UI_SPEC.md)

These are offline mockups. The illustrated shop stands in for the camera view. The customer and glove use the existing rig drawings from `design/ui/art`. Names, scores, balances, track names, code format, switch states and furniture values are illustrative. No runtime or asset IDs change here.

## What to fix first

1. **Protect the face.** In [HUD.toast](../../src/client/HUD.luau#L69) three messages can consume four lines. [placeToasts](../../src/client/HUD.luau#L213) centers that stack between fixed gutters and pushes it down again for the pore counter. The co-op example in the [current HUD proof](../ui/png/hud_result.jpg) shows tape crossing the customer's forehead. Keep one two-line notice beside the cheek. Replace repeat messages in place. With a close zoom or a moving head, use the free space next to the projected head bounds. If neither side fits, put essential instructions in NOW and queue the rest. Never cover hair, eyes, mouth or the tool tip.
2. **Separate camera movement from tool pickup.** The current touch layout offers both turn and spin pairs. They consume most of the lower-left thumb area and give two plausible answers to the same question. Keep one orbit pair and a vertical eye control. In [the aim loop](../../src/client/init.client.luau), a closer station entry can displace a customer hit. Only allow countertop pickup in Station view. Preserve deliberate shortcuts from the order ticket and Tools. A drag that starts on a view control stays captured until release, even across a face.
3. **Say what the order needs.** The goal bubble and guard map are the strongest parts of the HUD. Keep them. [HudSlip.linesOf](../../src/client/HudSlip.luau#L20) gives most services one label while their tool can change. An available bottle does not tell a new player whether to use it. Only show washing on wash orders, then change NOW from *Lather* to *Rinse* with a new progress bar. After the final required step, change it to *Ring bell*. Leave optional tools in the tray.
4. **Give the edge one owner at a time.** An open tool rack, wallet, bell, height control and co-op notices compete on the right. Collapse the rack to Tools while dragging the eye. In two-thumb mode, move the eye above the glove or collapse it to a press-and-drag tab. Do not shrink guard targets below 44 pt to make space. The play board shows one-finger mode with the rack closed.
5. **Protect the host's decision.** The title's existing Invite key opens the platform invite prompt directly. Open the host sheet first. A pending request must show the account handle, mode and both decisions. Never put Accept under a pointer that was already touching the scene. Return focus to the previous key on dismissal.

## Board index

| Screen | Counter | Pocket | Behavior |
|---|---|---|---|
| 01 Save files | [Desktop](../png/art/ui/01_slots_desktop.png) | [Phone](../png/art/ui/01_slots_phone.png) | Four primary slots. Open resumes, Start creates. Slot 1 carries existing progress. Slots 5–8 open a second page for owners. Solo and Friends are example labels, both allow guests. |
| 02 First shift | [Desktop](../png/art/ui/02_first_desktop.png) | [Phone](../png/art/ui/02_first_phone.png) | Ask once before the first salon. Avoid close-up examples. Each row toggles independently. Respect every participant's exclusions when creating orders. |
| 03 Host | [Desktop](../png/art/ui/03_invite_desktop.png) | [Phone](../png/art/ui/03_invite_phone.png) | Co-op is selected here. Compete changes the helper line to “Same order. Highest score wins.” New Code invalidates the previous code. Enter Code opens 09. Keep requests private until the host opens this sheet. |
| 04 Compete | [Desktop](../png/art/ui/04_result_desktop.png) | [Phone](../png/art/ui/04_result_phone.png) | Keep the GLOSSIP cover photograph. Rank by the authoritative total, with per-service scores alongside. Show a tie explicitly. Allow scrolling for more rows with Leave and Rematch fixed. |
| 05 In the chair | [Desktop](../png/art/ui/05_play_desktop.png) | [Phone](../png/art/ui/05_play_phone.png) | Drag the eye or tap an end to step between chin and crown. The foam notice sits between the cheek and the rail. Desktop A/D orbit and W/S height. |
| 06 House Rules | [Desktop](../png/art/ui/06_rules_desktop.png) | [Phone](../png/art/ui/06_rules_phone.png) | Switch Save returns to 01 after saving. Services reopens 02 with a Done button. Master music mute preserves per-track choices. Keep the playlist scrollable. |
| 07 Decor | [Desktop](../png/art/ui/07_catalog_desktop.png) | [Phone](../png/art/ui/07_catalog_phone.png) | Direct selection at a stated price. Show the mood effect and a Place button for inventory. |
| 08 Placement | [Desktop](../png/art/ui/08_place_desktop.png) | [Phone](../png/art/ui/08_place_phone.png) | Drag or tap a tile, rotate by a quarter turn, then confirm. Cancel restores the previous position. An occupied area gets a crossed outline, “Blocked” and an inactive Place key. |
| 09 Guest | [Desktop](../png/art/ui/09_join_desktop.png) | [Phone](../png/art/ui/09_join_phone.png) | Show the host and mode before sending. Pin the input above the software keyboard. Pending replaces Request with Cancel. Give expired codes an inline retry. |

## Paper & Rubber specifications

| Role | Tokens and values |
|---|---|
| Outlines, labels, sheet | Ink `#2A2140`, paper `#F7F4EC`, second sheet `#E9E1CC`, secondary text `#6B6280` |
| Pressable rubber | Glove `#9A7BFF`, highlight `#BBA6FF`, base `#6F52D9`. Paper faces with a raised edge are secondary actions. |
| Clip, positive state, tape | Cuff `#FF7A59`, teal `#23B5A6`, dark teal `#16877C`, note `#FFF0A8`, gold `#FFC83D`. Keep ON/OFF and knob position visible. |
| Titles and names | Oswald Bold 30 pt for sheets, 15–16 pt for columns. Patrick Hand 24–26 pt for names. Luckiest Guy 21–34 pt with 2–3 pt visible ink edge for action words. |
| Reading and controls | Builder Sans SemiBold 16–20 pt, secondary copy 14–16 pt. Builder Extended Bold 14–15 pt for key labels. Builder Mono 32–34 pt for codes. The offline proof uses installed Builder Sans Bold as a weight approximation. |

- Pocket uses an 844 × 390 landscape canvas. Modals measure 640 × 314 with 24 pt side margins, 2–3 pt outlines and a 4 pt rubber base. Only the rear sheet and clip tilt. Text stays upright. The 84 × 34 switch sits inside a full-width target at least 44 pt tall.
- Counter exports are 1440 × 810. The centered sheet is 1088 × 534, about 1.7 times the Pocket measurements. Scale to available safe space with a 14 px reading floor. On shorter screens, scroll the rows and pin the primary action. Reserve system insets before positioning.
- At 844 × 390 the eye center is x=776 with a 48 pt target. The example notification is 141 × 53 at (589,145), ink at 76% opacity. These positions illustrate available space at one zoom. Re-evaluate on viewport, camera or hand-layout changes.
- On gamepad, focus the current save, then the first service. A activates, B dismisses or cancels. Use the stick to adjust a focused slider or move a placement preview. Keep a visible focus ring independent of selection. Avoid default focus on Accept, a purchase or a save change.

## Effects handoff

[Contact sheet](../png/vfx/contact.png) shows frames 2, 5, 8, 11 and 14 against ink and paper. All nine animation sheets are 1024 × 1024 RGBA. Read 16 squares of 256 × 256 left to right, then down. For a static fallback use the frame below, numbered from 1. Fade single bursts near the end. Times are proposed starting points for playtesting.

| Texture | Playback | Still | Direction |
|---|---|---|---|
| [slap](../png/vfx/slap.png) | Once, 0.38 s | 5 | Two or three gold stars leave the contact point. Reserve for a registered slap. |
| [daze](../png/vfx/daze.png) | Loop, 0.72 s | 1 | One lilac spiral above the temple. Stop with the reaction. |
| [shine](../png/vfx/shine.png) | Once, 0.44 s | 7 | White four-point flash on a polished edge or upgrade. |
| [water](../png/vfx/water.png) | Once, 0.36 s | 6 | Follow the rinse arc with individual blue drops. |
| [foam](../png/vfx/foam.png) | Once, 0.58 s | 7 | One cluster reads as several bubbles. Keep emissions sparse. |
| [snips](../png/vfx/snips.png) | Once, 0.48 s | 9 | Emit only on actual cuts. The sheet already contains three locks. |
| [pop](../png/vfx/pop.png) | Once, 0.32 s | 6 | Yellow cartoon splat breaks into beads. Suppress with the service. |
| [coin](../png/vfx/coin.png) | Loop, 0.64 s | 1 | Spin from dollar to star and back near the till. |
| [rewind](../png/vfx/rewind.png) | Loop, 0.8 s | 1 | Full-screen overlay. Stretch one frame to the viewport. The clear center protects the customer. Use [full-size still](../png/vfx/rewind_full.png) for a gentler fade or reduced motion. |

For a fresh export, run `python -B design/art/effects.py` and `python -B design/art/boards.py` from the repository root. Both render original vector drawings with `resvg-py` and use local fonts under `%LOCALAPPDATA%/Roblox/Versions/*/content/fonts`. The boards need the existing vector art in `design/ui/art`. No network or Studio session is required.
