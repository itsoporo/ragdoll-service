# Fun + Unique review, round 0

Lenses: **FUN** (is touching a customer funny and satisfying in 10 s?) and **UNIQUE** (which moments exist in no
other Roblox salon game?). Based on the code and docs only, never played, so both scores are capped at 6 by
`SCORECARD.md`. Content stays Mild: cartoon puffs, stars and goo; no blood, needles or injuries.

## Scores

| Axis | Score | Why |
|---|---|---|
| Fun | **4** | The toy is good: spring-bone heads, chair-spin fling (`CustomerView.luau:479-520`), a sleepy customer who droops and snores, a ticklish one who giggles and wobbles (`:525-567`). But touching the head is either harmless or a fine. The slap is a `-10` toast and a 2.2 s annoyed face (`Tools.luau:1216-1229`, `CustomerView.luau:765`, `Orders.luau:340`), so after one try the funniest verb becomes something to avoid. Every `Config.SFX` entry is still `""` (`Config.luau:93-96`), so the ASMR half is silent today. Co-op is three solo games in one room: one chair per player (`Shift.luau:191`), and remote hands are only drawn, they never touch a head (`init.client.luau:540-548`). |
| Unique | **5** | First-person floppy two-hand IK on skinned, painted, wobbling busts is rare on Roblox. Almost everything built around it copies the genre: reference ticket, match it, star rating, mirror reveal, cash, linear unlocks, a tycoon decor list. |

## What is generic or likely to read as slop

1. **The core loop is Barber Simulator / Barber Empire / Cut Hair.** In those, customers bring a reference photo, you match it, get 1-5 stars, the customer looks in the mirror, you get paid and buy better tools. Barber Empire (about 47K peak CCU) already adds a before/after video for social proof, and Barber Showdown adds a runway vote. Ours matches beat for beat: ticket in `HUD.luau`, `Orders.score`, and the camera orbit in `CameraRig.reveal` (`init.client.luau:337`). A camera orbit is not a reveal. The customer has to *do* something.
2. **Haircut styles as a paid ladder.** Taper $30, High Fade $60 and so on (`Config.luau:70-74`) are content gates, not upgrades. Five of the 14 unlocks are "same tools, new target shape".
3. **Decor is a stat stick.** Plants, lava lamps, claw machine, jukebox, piano, golden statue, each "+N tip" (`Config.luau:137-149`). This is the default tycoon list, and none of it touches the customer or the hands.
4. **The slap is moralized, not designed.** The brief says "you can slap them but are meant to serve". That tension *is* the comedy, and right now it is settled with a fine. Players will either never slap (and lose the hook) or grief (and lose the game).
5. **Personalities are text-bubble archetypes.** chill/ticklish/sleepy/chatty/vip plus generated pun names ("Wobblesworth", "Kerfuffle", `Orders.luau:42-44`) read like a random-name generator. Only sleepy and ticklish change the physics. Chatty just hums, and VIP lifts its chin 5 degrees.
6. **The juice is stock:** "PERFECT POP!", "SHHHLURP", "SLAP!" pop text, star bursts and camera shake. Fine, but every simulator has it.
7. **ASMR skincare is already crowded on mobile** (Acne ASMR, Pimple Pop, Pluck Pop Squeeze, Skin Makeover and many more). Goo and pops alone will not make anyone remember *this* game.
8. **Teeth are underused.** The brief asks for "a mouth with teeth you can do something interesting with", and we have brushing stains plus one spinach leaf (`CustomerView.luau:632-647`). That is a chore, not something interesting.
9. **"Steady the head" is a passive flag.** Parking a hand on the head sets `view:setSteadied(true)` (`init.client.luau:532-534`), so the second hand has no active job.
10. **Phase 6 reads like a retention checklist:** daily goals, leaderboards, collection book, cosmetics (`ROADMAP.md:42-43`). Each is fine alone, but together they are the genre default.

What is genuinely ours, so the ideas below build on it: two floppy hands, heads on springs that follow the wobble even for raycasts, a chair spin that flings the head, paintable skin, cuttable hair cards that drop debris, face bones (Nose, Ears, Cheeks, Jaw, Lids in `rig.json`), and a shop that changes from a dump to a spa.

## Ten ideas that make it unmistakably this game

Ranked by impact divided by effort. S = under a day, M = 1-2 days, L = more.

### 1. Squirmy customers: the off hand holds the head (impact 9, effort S)
**The beat:** mid-fade, a chatty customer whips round to *look at you* while talking, and the clippers carve a racing stripe. Players learn to cup the chin with the other floppy hand, which is the whole two-hand fantasy in one move.
**Sketch:** in `init.client.luau:say()`, besides `view:express("talk")`, call `view:lookAt(camera.Position)` with an extra yaw kick. Add a turn-to-talk impulse in `CustomerView:_targets`: when `expr == "talk"` and the head is not steadied, raise `follow` from 0.3 to about 0.9. Ticklish customers already flinch (`_touched`). Add a sleepy nod-off jolt during cuts (already there, `:555`). Hair cutting already raycasts against the wobbled pose, so a wrong cut is automatic and fair. In `Tools.contact`, drop the steady factor while the parked hand is off the head. No server change needed.

### 2. The Sneeze (impact 9, effort M)
**The beat:** clippings or blush powder tickle the nose. Nose twitch, "ah... ahh..." (about 1.2 s of telegraph), then **ACHOO**: the head snaps forward on its springs, knocks the tool out of your hand, and blows a cartoon cloud of hair or powder into the camera. Or you put a finger under their nose in time ("Bless you!", bonus tip). It is clippable, kind, and the customer does it to *you*.
**Sketch:** the server decides, so co-op sees the same sneeze. In `Shift.tick`, roll a chance that grows with recent `cut`/`makeup` ops near the nose, then broadcast `Shop("sneeze", chair, t0)`. `CustomerView`: add an `ahchoo` windup expression (Nose bone up, Lids closing), then `_impulse(nosePos, Vector3.new(0, -2, -25), 1.5)` and a cloud from `emit`. Client: if `Hands.attachment(hand, "IndexTip")` is within 0.25 of the Nose bone during the windup, send `{t="bless"}` and the server cancels the sneeze and adds tip. Otherwise any held tool calls `Tools.drop(hand)` with `Hands.impulse`, and `CameraRig.shake`. No penalty to the player for a sneeze they did not block.

### 3. Chomp: the toothbrush tug-of-war (impact 8, effort S-M)
**The beat:** scrub the tongue or the back molars too long and the customer bites down on the toothbrush. You pull, the whole wobbly head comes with it, and it lets go with a **BOING** that flings the head back. This is the "interesting thing with teeth" the brief asks for, and nobody else has it.
**Sketch:** the `bite` expression already exists (`CustomerView.luau:74`). In `Tools.luau`, in the toothbrush branch, add a timer on hits tagged `tongue` or the back teeth. Past 0.8 s: `view:express("bite", 3)` and `hand.stuck = true`. While stuck, every frame pull the tool tip to `view:mouthPosition()`, and call `view:push(mouth, hand.vel * 0.5)` so the head follows the hand. Release when the hand speed away from the mouth is over about 18 for 0.15 s: `Sfx.play("boing")`, plus a reverse `_impulse`. Send `{t="mistake", kind="ouch"}` only if you yank with more than 2x the release speed, so the bite itself costs nothing.

### 4. Spin Cycle: flick the chair, dizzy eyes (impact 7, effort S)
**The beat:** flick Q/E repeatedly and the chair keeps spinning. Hair cards fly outward, the eyes spiral, and the customer says "wheeee" (chill) or "put me DOWN" (VIP). This is the safe outlet for kids who would otherwise slap: zero cost the first time, a small mood hit if you overdo it.
**Sketch:** `state.spin` already allows up to |1000| rad (`Shift.luau:131`), and `CustomerView:_step` already flings the head from the spin's acceleration. Add a `self.dizzy` value that builds from `abs(self.spinV)` and decays over about 4 s. In `_targets`, add a circular offset to the EyeL/EyeR `tr` (`dizzy * Vector3.new(sin(t*9), cos(t*9), 0) * 0.3`), loosen the Neck spring by `1 - 0.5*dizzy`, and fire a speech line on the rising edge. Score: add a `dizzy` mood term in `Orders.score` that only counts above a threshold.

### 5. Boop, tickle, ear-flick: friendly physical verbs (impact 7, effort S)
**The beat:** a slow index-finger poke on the nose goes *honk* and squashes the Nose bone. Ear tickles on a ticklish customer set off a 2-second giggle fit with the head shaking. In co-op this is **kind griefing**: boop your friend's customer while they are mid-fade. The customer is happy, your friend's cut is not.
**Sketch:** in `Tools.contact`, for a slow (`vIn < 4`) bare-hand touch, raycast the tag. `nose` sends `{t="boop"}`, `ear` sends `{t="tickle"}`. `CustomerState.apply`: boop adds +0.02 mood up to 3 times, after that it counts as annoyance. `CustomerView`: Nose bone scale/press spring, a honk sound (add to the `Config.SFX` list), and for a tickle the existing `_touched` ticklish branch with `tickleCD` skipped and longer giggle wobble. Remote players need idea 6 to reach your head.

### 6. Four-hand customers: real co-op on one head (impact 9, effort M)
**The beat:** big orders (VIP, "wedding day") need two stylists: one holds or cuts, the other does skincare. Friends' floppy hands physically bump the same wobbling head, so the funny moment comes from two people working on one head.
**Sketch:** (a) In `init.client.luau` after `Hands.updateRemotes`, for each remote hand on your current chair (decoded `chair` byte), call `Tools.contact(remoteHand, view, chair, {pos}, steady, false)`. `active=false` already means push only: no slap ops and no double sending. You need a velocity from consecutive remote targets. (b) In `Shift.tick`, stop the one-chair-per-player cap (`:191`) for VIP orders: spawn them only when 2 or more players are present and give them `order.crew = 2`, double price and double patience. (c) Pay goes to everyone present, as now.

### 7. The Grudge Regular (impact 8, effort M)
**The beat:** the customer you slapped last week comes back in a bike helmet with a suspicious squint, and **flinches away from any fast hand**. The head dodges sideways on its springs, which makes the cut harder. Serve them well and the helmet comes off (a reveal *within* the reveal). Now the slap has a story instead of a fine, and "regulars who remember you" (phase 6) means something.
**Sketch:** `Save.luau`: keep the last 12 customers `{name, seed, look, stars, slaps}` in the profile. `Orders.generate`: 20% chance to reuse one, with `order.grudge = slaps > 0` and `order.fan = stars >= 5`. `CustomerView`: build a helmet hat from Parts on the Head bone. Each frame, if any local hand is within 1.8 studs of the head and moving faster than 14 studs/s, `_impulse` the head away. Fans bring a gift (a Parts prop dropped on the bench) and a bigger tip. Lines go in `Orders.LINES.grudge/fan`.

### 8. A mirror reveal the customer performs, plus a split-face card (impact 8, effort M)
**The beat:** on Finish, the chair spins to the mirror (`state.spin -> pi`), the customer leans in, and the reaction is physical and scaled by stars. 5 stars: hair flip using the hair springs, head bobble, cheeks up. 1 star: slow jaw drop, eye twitch, the last clippings slide off the head. The result card shows a *before | after* face split, a better clip than Barber Empire's video, because the customer is the punchline.
**Sketch:** in `onResult` (`init.client.luau:325`), replace `CameraRig.reveal` with: send the spin to the mirror, wait 0.6 s, then a reaction timeline on `view:express` plus scripted `_impulse` beats. Keep the camera orbit only as the ending. Before image: at `setCustomer`, store `State.snapshot` and `order.look`. Render both into two `ViewportFrame`s in `HUD.showResult`, cloning the finished MeshPart and its texture. The bald "before" can use the starting state, if EditableImage memory allows a second texture; if not, show the hair only. Check the Roblox capture/Moments docs for a share-a-clip prompt before you build one yourself.

### 9. Decor that moves the customer (impact 6, effort S)
**The beat:** buy the jukebox and every customer head-bobs to the beat. That is a happier customer and a harder fade, and you can time your clipper strokes to the bob. The disco ball makes eyes follow the sparkles, and the aquarium makes the sleepy customer drowsier. Decor becomes a choice that changes the play, not a +2.
**Sketch:** the server already knows the shown decor. Add it to `customerInfo` (`Shift.info`). In `CustomerView:_targets`, add Neck pitch `+ sin(t * 2*pi * BPM/60) * 4*RAD` when `jukebox` is shown, a sparkle `lookAt` target under `disco`, and `droop` faster under `fountain`. In `Orders.score`, mood +0.05 per active vibe piece, replacing the flat `tip` for those three.

### 10. Wall of Fame / Wall of Shame (impact 6, effort L)
**The beat:** the Dump's corkboard fills with Polaroids of your best and worst jobs: a mohawk you meant, a mohawk you did not. Co-op visitors walk into *your* history. It renews every tier.
**Sketch:** save the last 4 five-star and 4 one-star results (snapshot + look) in the profile. `World` places frame Parts with SurfaceGuis per tier. Clients render a static head per frame in a `ViewportFrame`, reusing the `MeshBuilder` build with no bones driven. **Risk:** 8 extra EditableMeshes plus images on phones. Bake to a lower-detail palette, or cap it at 4 frames on touch devices.

## Ranked summary

| # | Idea | Impact | Effort | Order |
|---|---|---|---|---|
| 1 | Squirmy customers + holding the head | 9 | S | 1 |
| 4 | Spin Cycle | 7 | S | 2 |
| 5 | Boop / tickle | 7 | S | 3 |
| 3 | Chomp tug-of-war | 8 | S-M | 4 |
| 2 | Sneeze | 9 | M | 5 |
| 6 | Four-hand co-op | 9 | M | 6 |
| 8 | Performed mirror reveal | 8 | M | 7 |
| 7 | Grudge regular | 8 | M | 8 |
| 9 | Decor that moves customers | 6 | S | 9 |
| 10 | Wall of Fame/Shame | 6 | L | 10 |

Build 1, 4, 5 and 3 first. They are all client-side on code that exists and turn "touching the customer" into the
game. 2 and 6 are the clip and co-op headliners.

## The three I would cut

1. **Makeup (lipstick/blush/shadow, `Config.luau:57-59, 82`).** This is the most generic part (dress-up and
   mobile-ad territory). It takes three tools, a colour picker and the hardest thumb precision, and it is the
   last unlock, so few players reach it. Defer until after the council. If it stays, make it a floppy-hands
   comedy (clown lips allowed and scored by the customer's personality), not a precision task.
2. **Haircut styles as paid unlocks (`Config.luau:70-74`).** Let styles appear in orders as variety from the start
   and spend that unlock pacing on services and decor that change play. That gives 5 fewer "buy a new target"
   steps and a faster path to the Corner Shop renovation.
3. **Daily goals, leaderboards and the collection book from phase 6 (`ROADMAP.md:42-43`).** They are retention
   furniture every simulator ships. Put the time into 7 (regulars) and 10 (the wall), which give the same
   "come back" pull through the game's own fiction.

## Research notes (what the competition does)
- Barber Simulator: reference photo, scissors/clippers with guard sizes, razor at level 3, 3 stars plus a rainbow
  star, chores (sweep, trash), daily calendar, pet rolls. Comedy is chat bubbles and one "epic" customer
  cutscene. [allthings.how](https://allthings.how/how-to-play-roblox-barber-simulator-cuts-shaves-and-star-ratings/)
- Barber Empire (about 47K peak CCU per third-party trackers): strand cutting, 1-5 stars, mirror look, a
  **before/after video wheel** that brings customers, tool tiers with cash multipliers, hiring barbers.
  [allthings.how](https://allthings.how/barber-empire-starter-guide-tools-five-star-cuts-and-your-first-hire/),
  [rowatcher](https://rowatcher.com/games/10773971368/barber-empire)
- Barber Showdown: same theme for all players, 5-minute round, runway with peer star votes and emoji.
  [beatcopgame](https://beatcopgame.com/barber-showdown-beginner-guide-cash-fast-haircuts-5-star/)
- Ragdoll physics games keep charting (untitled ragdoll game, Crazy Ragdoll Physics), and janky physics is a
  known source of shared clips. [allthings.how](https://allthings.how/untitled-ragdoll-game-events-schedule/),
  [bloxodes](https://bloxodes.com/lists/top-trending-roblox-physics-sim-games)
- Roblox Moments (July 2026): an in-app clip feed with one-tap Join, so clip-worthy beats now turn directly into
  players. [Roblox newsroom](https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all)
- Skincare ASMR is a crowded mobile genre (Acne ASMR, Pimple Pop, Pluck Pop Squeeze, Skin Makeover). I found
  no Roblox pimple or skincare game with physics. [App Store](https://apps.apple.com/us/app/id1563803878)

Takeaway: nobody on Roblox has a customer who *fights back physically* (squirms, sneezes, bites, dodges). That
is the gap, and our spring-bone heads already cover most of the cost.
