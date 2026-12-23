# Intuitive critic, round 0 (code trace, unplayed)

Lens: a 10-year-old on a phone and a new PC player, first 5 minutes. I read the code only: no Studio, no
playtest. Every score is capped at 6 because nothing has been played.

## Scores

| Axis | Score | Evidence |
|---|---|---|
| Intuitive | **3** | A player who follows the tutorial exactly gets 1 star (see the trace at minute 1). On a phone, touching the screen never uses a tool. The Finish button is tiny and has no confirm. |
| UI | **4** | Readable Fredoka styling and a good paper ticket idea. Touch targets shrink to about 33 px. The GOAL/NOW dot plot is abstract. The PC controls line is a 9-item wall of text. The result card hides your actual pay. |
| Mobile (controls only) | **3** | Aiming means dragging one finger while the other thumb holds USE (`Input.luau:56-61`). UIScale clamps at 0.55 (`HUD.luau:508`), so Turn is 33 px and Finish/Shop are about 44x16 px. Steady hands defaults on for touch (`HUD.luau:560`), which is good. |
| Fun (first contact) | **5** | Bare-hand SLAP! has stars, shake, boing and a popup word (`Tools.luau:1216-1229`), which is funny. But it costs -10 and fires by accident (see #5). |
| Repeatable (pull into the shop) | **4** | The first unlock ($30) takes 1 customer if you know about guards and about 8 if you don't. Nothing points at the Shop, and decor has no buy UI at all. |
| Unique, ASMR, Shop, Stability | n/a | Outside this lens, or needs a playtest. |

## Moment-by-moment trace (PC and phone)

**0 s, join.** There is no character (`init.server.luau:4`). The camera is scripted at chair 1 and looks
at an empty chair. `HUD.setProfile` starts the tutorial as soon as the profile arrives (`HUD.luau:572`),
before any customer exists. The hint says "Press A / D to turn. Your tools are on the benches!" but doesn't
say which bench. On PC a 9-shortcut line sits at the bottom (`HUD.luau:262`).

**~3 s.** The customer pops into the chair. There's no walk-in on the client, only a bell
(`init.client.luau:97`). The ticket appears top-left. The speech bubble comes 4 s later (`Shift.luau:176`).

**Turn.** The hair tools are on the LEFT bench (`Config.luau:46-48`). If the player presses D (or `>`)
first, they see the right bench: 11 grey LOCKED tools. Any turn advances the tutorial to "grab the
clippers", but the clippers are now two turns away and nothing tells the player that.

**Grab.** The hover outline is good feedback (`Tools.luau:498`). The tutorial waits for exactly
`grab:clippers` (`HUD.luau:517`). If the player grabs scissors, which also cut, the tutorial stalls. The
spray bottle in the starter kit has no effect on the score (`Tools.luau:920-932`), so it's a decoy for new
players.

**Turn back.** If the hands are empty, turning back into the head swings the hand target through it.
`Tools.contact` reads that as a slap when vIn > 20 (`Tools.luau:1190,1216`). The PC hand spring is
underdamped (freq 3.4, zeta 0.36, `Hands.luau:344-345`) and overshoots. Result: "SLAP! (-10)" in the
first 30 seconds, through no fault of the player.

**Cut (the core failure).** `guard = 3` (0.4) by default (`init.client.luau:152`). A starter order is
buzz or lowfade, 50/50 (`Config.luau:69`). The buzz target is 0.2, which is guard 2
(`Orders.luau:211-212`). The tutorial says "1-5 changes the guard length!" but never says which length.
The slots show only the digits 1-5 (`HUD.luau:603-607`). Buzzing the whole head on the default guard
gives a per-cell score of 1 - 0.2/0.25 = 20%. total = 0.8 x 20 + 0.2 x 100 = 36, which is **1 star and
$4**. The same head on guard 2 gives about 96, which is **5 stars and about $30**. Lowfade is worse: it
needs guard 1 low and guard 4 on top. A kid can't work that out from a dot cloud. The game already
auto-picks the colour for makeup (`makeupDefault`, `init.client.luau:158`) but does nothing like it for
guards.

**Check.** The GOAL/NOW panels are two dot clouds per view (`HUD.luau:134-191`), which is too abstract
for a child. Red dots on the ticket are far from the hair they describe. The "check" tutorial step
advances on a 6 s timer, not on progress (`HUD.luau:531`).

**Finish.** F sits next to D (turn right). Finish has no confirm and no hold (`init.client.luau:269-288`),
so one stray key ends the customer at 20%. On a phone, Finish is the 80x30 button inside the top-right
stats box (`HUD.luau:417`). At 0.55 scale it's about 44x16 px.

**Pay.** The result card lists step scores, Speed, TOTAL and "Tip $X" (`HUD.luau:446-455`). It never
shows `result.cash` (`Orders.luau:353`), which is the real pay. The player sees "Tip $1" while the cash
counter jumps. The card is titled "All done!" even at 1 star.

**Unlock.** Nothing tells the player they can afford Taper. The Shop button is 70x30 with no badge
(`HUD.luau:405`). The row text says "New orders" (`HUD.luau:361`), which doesn't explain anything. After
buying, the toast just says "Unlocked Taper!". Decor (`Config.DECOR`) has no shop UI.

**Co-op.** Every client starts at chair 1 (`CameraRig.luau:10`). The server opens chair 2 for player 2
(`Shift.luau:191`), and that customer waits unseen unless someone finds C or the Chair button.

## Top 10 fixes, ranked by impact

1. **Script the first customer and auto-set the guard.**
   - `Shift.spawnCustomer`: when any present player has `served == 0`, force `style = "buzz"` and the line
     "Number two all over, please!". No thirst. Freeze patience until the first cut.
   - `init.client.luau`: add `guardDefault()` next to `makeupDefault()`. It runs on `grab:clippers` and
     `grab:scissors` and sets `guard` to the closest `Config.GUARDS` value for the style (buzz -> 2).
   - The ticket shows "Clippers on guard 2".
   - This alone turns the tutorial's 1-star result into 5 stars.

2. **Show what to cut on the head, not in a chart.**
   - `Hair.luau` / `CustomerView`: while clippers or scissors are held, tint hair cells with
     `len > target + 0.12` a pulsing warm red. Tint cells that are too short blue.
   - `HUD.update` / tool bar: replace the guard digits with five little hair-length bars, and gold-ring
     the guard that matches the cell under the cursor (`Orders.hairTarget` for `hit`).
   - Keep the dot plot as a secondary, collapsible view.

3. **On touch, hold on the 3D view to use the tool.** In `Input.update`, when
   `PreferredInput == Touch`, a touch that is held and not over a button sets `Input.using = true` and
   drives `Input.aim`. Tapping a bench tool grabs it. Keep the USE button as an alternative. Phone
   tutorial copy: "Tap the glowing clippers", "Rub your finger on the hair".

4. **Make Finish safe and big.**
   - `init.client.luau finish()`: if any `Orders.score` step is under 60, the first press shows "Red spots
     left! Press F again to finish anyway" and waits 3 s for a second press.
   - On touch, move Finish out of `stats` into a 140x64 bottom-left button that glows gold once every step
     is at 80 or more.

5. **Stop accidental slaps.**
   - `Tools.contact`: ignore slaps for 0.6 s after `TurnLeft`, `TurnRight`, `Spin*` or `Chair`.
   - Measure `hand.vel` relative to the camera's motion, so a camera turn can't count as a swing.
   - The first slap of a profile is free: "That's a SLAP! Customers hate it. (free this time)".
   - Consider `steady = true` by default on PC for the first customer.

6. **Make the tutorial robust (`HUD.TUTORIAL`, `HUD.event`, `startTutorial`).**
   - Start only once a customer is seated in your chair.
   - Accept `grab:clippers` or `grab:scissors`.
   - Name the direction: "A = LEFT to the hair bench". If the player turns right, show "Wrong bench, hair
     tools are LEFT".
   - Advance "check" on haircut score at 80 or more, not on a 6 s timer.
   - Add a bouncing world arrow (BillboardGui) over the current target: clippers, then the customer, then
     Finish.

7. **Result card tells the truth (`HUD.showResult`).**
   - Big "+$30" from `result.cash`, then a stars line.
   - One "next time" tip taken from the lowest step ("Use guard 2 for a Buzz").
   - Title depends on stars ("WOW!" / "Not bad" / "Yikes").
   - Second button "Shop: Taper $30" when affordable.

8. **Pull into the shop.**
   - `HUD.setProfile`: when `cash >= next unlock price`, pulse the Shop button with a "!" badge and toast
     "You can afford Taper! Open the Shop."
   - Rows say what changes ("Customers will ask for a Taper", with a small picture).
   - After a purchase, show one toast that previews the new order.
   - Add the decor list (`Config.DECOR`) to the shop.

9. **Phone layout (`applyScale`, touch frame).**
   - Put the touch buttons in their own unscaled ScreenGui with a 56 px minimum.
   - Move Shop and Settings into a compact top-right pill.
   - Collapse the ticket on phones to name, checklist and patience; tap to expand the reference.
   - Check for overlap between TurnLeft (`0,16 / 0.5,-30`) and the bottom of the ticket at 844x390.

10. **Reduce noise and fix co-op seating.**
    - PC: replace the 9-key controls line with 3 context prompts for the held tool (clippers:
      "LMB buzz · 1-5 guard · Q/E spin").
    - Hide the locked bench tags until the player first opens the shop.
    - Move the spray bottle off the starter bench or give it a visible use (wet hair = scissors work).
    - `Shift.onPlayer`: send each joiner a chair assignment, and have `CameraRig.setChair` use it.

## The first-customer script I would ship

Rules: chair 1, customer "Tilly Tutorial" (chatty), buzz cut, guard preset to 2, patience frozen until the
first cut, first slap free, no thirst. Each hint stays until its condition is met. The world arrow
(**→**) points at the target. PC text / phone text:

| # | Trigger to show | Hint (PC / phone) | Arrow | Advances when |
|---|---|---|---|---|
| 0 | join, chair empty | "Your first customer is on the way!" | door | customer seated |
| 1 | bubble: "Hi! Buzz it all, number two please!" | "Turn LEFT to your hair tools. Press **A** / Tap **<**" | `<` button pulses | view == left (if right: "Other way! Hair tools are LEFT") |
| 2 | view left | "Click the glowing clippers" / "Tap the glowing clippers" | over clippers | `grab:clippers` or `grab:scissors` |
| 3 | grabbed | "Turn back to Tilly. Press **D** / Tap **>**" | `>` button pulses | view == front |
| 4 | front | "Guard **2** is set. Hold **left mouse** on the hair to buzz / Hold your finger on the hair and rub" | over head | 25% of scalp cells cut |
| 5 | 25% | "Spin Tilly to reach the back. Press **Q / E** / Tap **↻**" | spin button pulses | `spin` |
| 6 | spun | "Buzz every RED spot. The ticket bar turns green when you're done" | none (red tint does it) | haircut step >= 80 |
| 7 | >= 80 | "Looking good! Press **F** / Tap **FINISH**" | Finish button glows | `finish` |
| 8 | result card | "+$30! Spend it in the Shop" | Shop button badge | shop opened |
| 9 | shop open | "Buy **Taper**. New customers will ask for it!" | Taper row pulses | bought, or shop closed |
| any | first slap | "That was a SLAP! Customers hate it. Free this time, -10 next time." | none | 4 s |

Exit line from Tilly at 4 or more stars: "WOW! Everyone at school is getting this cut."

## Not checked
- I didn't playtest or open Studio. Hand lag, ray hit rates, EditableMesh budgets on phones, the real
  head's scalp normals (which change the lowfade numbers) and whether `TouchPosition` tracks the right
  finger with two touches are all unverified.
- Other agents are editing `World`, `Shift` and `Config`, so line numbers may drift.
