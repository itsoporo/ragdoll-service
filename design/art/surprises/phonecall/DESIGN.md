# Phone call

Mid-haircut a chunky lime flip phone rings. The customer takes the call and keeps swinging that ear into your way. You smack the phone out of their hand.

Fits the contract in `design/SURPRISES.md` as it stood on 2026-12-30. `shared/surprises/Phone` and `client/surprises/Phone` were
placeholders then. Built on 2026-12-31, with two differences: the slap goes through the framework's `smackable`/`smack` (no `strike`), and the
motion is in `src/shared/PhoneMotion.luau`.

| File | What |
| --- | --- |
| `phonecall_sheet.png` | palette, turnaround, parts and hinge, nine key frames (drawn first, by `sheet.py`) |
| `phonecall_mesh.png` | the exported mesh on three customers, with small thumbnails |
| `src/shared/meshes/PhoneCall.luau` | the phone |
| `tools/blender/surprises/phonecall_design.py` | every colour, size and pose number, in one table |
| `tools/blender/surprises/phonecall.py`, `phonecall_check.py` | builds and draws the mesh; checks the arm's reach and the phone's flight |

## What the player does: smack it away

The user's words: "I want you to be able to smack the phone away with barely any penalty." One smack with an empty hand. It tumbles off in
an arc and clatters over the floor, they talk on into an empty hand for a moment, complain once, and the haircut goes on.

- **Obvious:** the phone is what is in the way, and smacking is already what an empty hand does here.
- **Funny:** the arc, the clatter, and the empty hand still held to the ear.
- **Cheap:** 1 point. Never a slap: see "Never a slap" below.
- **Nobody has to.** After every swing there is a gap of 0.9 s to cut in, and holding the head (as always) calms the swings to 0.15 of their
  size. Sit the call out and they shut the phone themselves and tip a little.

## States

Ring to call are timed from `ctx.t`, so a redrawn customer or a late partner lands in the right one.

| State | Seconds | What happens |
| --- | --- | --- |
| ring | 0 to 2.2 | the phone comes up shut (0.3 s, Back Out), shakes 3 degrees at 14 a second, the light flashes 4 times a second. They stare at it |
| answer | 2.2 to 2.7 | the lid flicks from -180 to -95 (0.12 s, Quad Out), then it goes to the ear and opens to -14 |
| call | 2.7 to 23.5 | 8 swings of 2.6 s: in 0.35 (Quad Out), hold 0.9, back 0.45 (Sine InOut), gap 0.9 |
| smacked | any time from 0.4 | the smack, below |
| done | 23.5 | nobody smacked it: they shut it in front of them (0.08 s, Quad In), smile 0.8, arm away 0.5 |

- `finish("smacked")` returns 2.7, `finish("done")` returns 1.5.
- Start the smack in `onAct`, not in `finish`: the server's answer comes later.
- **Which ear:** the side the last snip was on, the same on every screen: the sign of `view.decoded.positions[view.state.scalp[ctx.cell]].X`
  (+X is their right).
- **Which way it swings:** by this player's own camera. In front of them `swing`, on the side of the phone `swing_side`, behind them
  `swing_back`. On the side away from the phone use whichever of front and back is nearer. Pick it as each swing starts, never during one.
- First time (`ctx.teach`): swings at 0.6 of their size.
- `GuiService.ReducedMotionEnabled`: swings at 0.3, no shake, no tumble, the light stays lit.

## The smack

Seconds from the hit:

| Time | Phone | Customer |
| --- | --- | --- |
| 0 to 0.05 | held still, tipped 10 degrees. "SMACK!", `Fx.burst("stars", at, 6)`, `CameraRig.shake(0.25)`, `Input.haptic("soft")` | the head stays where it is: it was not hit |
| 0.05 to 0.90 | in the air: 2 and a quarter turns, the lid flaps between -14 and -120 about six times a second | to 0.35: talks on, hand at the empty ear. Then 0.25 to look at it |
| 0.90 | first landing, flat, light up. The lid slams shut (-180): "CLACK!" | from 0.6: glares at the empty hand |
| 0.90 to 1.26 | bounce, 0.9 studs on, 0.52 high | |
| 1.26 to 1.46 | bounce, 0.35 on, 0.16 high | |
| 1.46 to 1.76 | slides 0.3 on, Quad Out | 1.75 to 2.25: the arm goes down |
| 2.40 to 2.60 | shrinks away | |

The path is `flight(p0, t)` in `phonecall_design.py`, plain sums to copy. In the chair's own space (`Config.CHAIRS[chair]`, not `view.cf`,
which turns with a spun chair):

- From the hinge as it is at the hit to `(3.6 * side, -2.5, 3.0)`, `side` = the sign of the hinge's x. Always that bit of floor: beside the
  chair and behind the benches. So it needs no raycast and no physics.
- Level: straight and even, plus a bow of `0.8 * 4k(1 - k)` studs away from the neck, so it goes round the head and not through the hair.
- Height: gravity 32, thrown up just enough to land after 0.85 s (7.3 to 8.5 studs/s, 0.8 to 1.1 studs over the ear).
- It is only a picture: anchored, no collisions, and it never comes back.

## Never a slap

A slap is counted in one place only: `Tools.contact` sends `{t = "slap"}` when `HandInput` reports a strike. Two things keep the smack out of it:

1. **Any slap stroke while the phone is out goes to the phone**, wherever on the head it lands. There can be only one: then the phone is gone.
2. **`view.reaction.settleUntil = os.clock() + 0.6`** as it is hit, on every screen (`onAct`). `Tools.contact` already takes no slap until then
   (it is how a sneeze is kept from being one), so neither the follow-through nor a partner's hand a moment later counts. Guard: `reaction` can be nil.

So: no slap op, no slap count, no red cheek, no handprint, no grudge, no slap badge, and no "SLAP!" words or sound.

**This needs one small addition to the framework.** A press reaches `hand()`, but a quick flick of the mouse with no button down is a slap too
and does not. In `init.client`, right after `HandInput.step`:

```lua
if strike then
	Surprises.strike(chair, strike) -- a surprise may take it for itself
end
```

and in `client/Surprises`, a `strike(strike)` method for the modules, called like `stroke`. The phone's sets `settleUntil` as above, then
`ctx:act({ k = "smack" })`. Leave `strike` itself alone: the glove's own swing uses it. Without this, that flick is still a real slap (6 points).

## Rules (`Shared.surprises.Phone`)

```lua
local Phone = {
	id = "phone", name = "Phone call",
	ready = false,
	weight = 1,
	every = 0.3,
	secs = 24,
	bonus = { done = 0.05 },
	cost = { smacked = 1 }, -- points
	props = { "PhoneCall:body", "PhoneCall:lid", "PhoneCall:light" },
	steps = {
		{ title = "They took a call!", text = "Click the phone to smack it away!", touch = "Tap the phone to smack it away!",
			pad = "Left stick to the phone, then RT!", mouse = true, button = Enum.KeyCode.ButtonR2, empty = true },
	},
	says = {
		start = { "Hold on, I have to take this.", "It's my mother. HELLO?", "Shh. Important call." },
		smacked = { "Hey! I was on hold!", "My mother heard that!", "I had one minute left!", "Wow. It flies." },
		done = { "No, YOU hang up.", "Sorry about that. Wrong number.", "Mother says hello." },
	},
}

function Phone.new(rng: Random)
	return { smacked = false }
end

function Phone.act(state, a, t: number): boolean
	if a.k ~= "smack" or state.smacked or t < 0.4 or t >= 23.5 then
		return false
	end
	state.smacked = true
	return true
end

function Phone.done(state, t: number): (string?, number?)
	return if state.smacked then "smacked" elseif t >= 23.5 then "done" else nil
end

return Phone
```

## What it costs and pays

| | Score | Money |
| --- | --- | --- |
| smack it | 1 point off, once | nothing directly. The lost point takes about $1 off an $80 tip |
| sit it out | none | 0.05 of the order's price: $2 on a $30 order, $4 on an $80 one |

The real reward for the smack is the time: up to 23 seconds of swings you do not have to work round. The customer's timer stands still either way.

**The point needs a line in the framework**, which can pay but not charge. In `finish` of `server/Surprises`:

```lua
c.state.penalty += x.def.cost and x.def.cost[outcome] or 0
```

It then shows on the receipt under "Slips", as being spun dizzy does. Without the line a smack costs nothing, which is also within what the user asked.
One point can still tip a score that sits right on the edge of a star. If that feels bad in play, drop `cost`.

## Input

Empty hand: the lesson shows how to put a tool down, and no cut can ever smack by accident.

| | Smack | Or, as a slap |
| --- | --- | --- |
| Mouse | click the phone | sweep across it, or flick at the head |
| Touch | tap the phone | swipe across it |
| Gamepad | left stick to the phone, then RT. B drops the tool | hold RT and sweep across it |

- It counts in `hand(ray, pressed, dt)` when there is a ray and it passes within 0.6 studs of the middle of the phone, 0.75 with touch or a gamepad.
  Not only on `pressed`: that is what makes the sweep work. The phone moves, so be generous.
- After a hit return the phone's place at the hit until 0.2 s have passed **and** the press is over, or the rest of the press works the customer.
- A miss returns nil: holding the head and booping stay as they are.
- No arrow keys, no new keys.
- Glove: the `"slap_follow_through"` pose, which exists. `hand` is not given the glove, so without a change there it only reaches over.

## Lesson

One note, shown by the framework once per player. While a tool is in hand its ring goes round DROP; with an empty hand it follows the phone.
`point()` returns the middle of the phone, 0.6, `"SMACK"`, 1, from 0.4 s on.

| | Words | |
| --- | --- | --- |
| title | 4 | They took a call! |
| mouse | 7 | Click the phone to smack it away! |
| touch | 7 | Tap the phone to smack it away! |
| gamepad | 7 | Left stick to the phone, then RT! |

## What the customer says

`start`, `smacked` and `done` are above; the server says one of them. During the call there are no words to follow: `Tools.popText` "HELLO?!" as they
answer, then `Voice.say(view, nil, 0.9)` (their own babble) in each swing. After a smack only the one line, and they never bring it up again.

New rows for `design/Localization.csv`: the three note texts, "SMACK!", "HELLO?!", "CLACK!", the four `smacked` lines and "No, YOU hang up."
The row "Watch the phone. Cut the other side." and the line "Okay bye. Bye. No, you hang up." go with the placeholder.

## Sounds

The six `phone_*` are its own (ElevenLabs sound effects, 2026-12-31; files, prompts and ids: `audio/manifest.json`). No voices. Volume, pitch:

| When | Sound |
| --- | --- |
| ring, at 0, 0.8 and 1.6 s | `phone_ring` 0.55 |
| lid opens | `phone_open` 1.6 |
| each swing | `whoosh` 0.3, 0.8 |
| the head goes back: the other end answers | `phone_talk` 0.6, 0.9 to 1.14 (a muted trumpet in a tiny earpiece); a smack cuts it off |
| smack | `phone_smack` 1.8 with `drop` 0.9, 1.7 for its body, and `whoosh` 0.25, 1.4 (louder, it covers the smack). Not `slap`: that sound means a slap |
| first landing | `phone_clatter` 1.4, at the phone |
| second landing | `phone_clatter` 0.6, 1.3 |
| they shut it themselves | `phone_shut` 1.2 |

## The phone

810 vertices, 670 triangles, vertex colours only. Three rigid pieces, all with their origin in the middle of the hinge:

| Piece | Triangles | Follows |
| --- | --- | --- |
| `body` | 390 | the ear, or the hand |
| `lid` | 240 | `body * CFrame.Angles(math.rad(angle), 0, 0)`. Angles: -14 on the call, -95 half, -180 shut |
| `light` | 40 | the lid. `Material = Neon` on the copy; flash it with `Color` |

+Y runs from the hinge to the earpiece, -Z is the side with the keys and the screen. Already at its final size, about 1.8 studs open.

## Posing them

Chest, neck and head in degrees (x, y, z), added to the bone targets, for the **right** ear. +y turns the face to their left, -z tips the head to the phone.
The roll of the face's own expression is taken off the head while the arm is out: "talk" tips it 7 degrees to the left, away from a phone on the right.

| Pose | Chest | Neck | Head | Phone | Face |
| --- | --- | --- | --- | --- | --- |
| ring | -3, 0, 0 | 0, -8, 0 | -8, -18, -4 | SHOW, shut | openwide |
| answer | 2, 0, 0 | 0, -6, -4 | 2, -14, -12 | FLICK, half | talk |
| swing | 0, 8, -4 | 0, 18, -10 | -2, 36, -22 | EAR, open | talk |
| swing_side | 0, -4, -5 | 0, -6, -11 | -2, -8, -22 | EAR, open | talk |
| swing_back | 0, -10, -3 | 0, -22, -10 | 2, -44, -20 | EAR, open | talk |
| gap | 0, -4, -1 | 0, -10, -5 | 3, -18, -12 | EAR, open | talk |
| smack (from the front; else the pose they are in) | 0, 8, -4 | 0, 18, -10 | -2, 36, -22 | in the air | talk |
| still talking | 0, 0, 0 | 0, 4, -5 | 0, 10, -14 | EAR arm, no phone | talk |
| hey | -2, 0, 0 | 0, -8, 0 | -6, -22, 8 | SHOW arm, palm -0.35, 0.1, 1, no phone | idle, brows down |
| done | 0, 0, 0 | 0, -8, 0 | -4, -18, 4 | SHOW, shut | idle, then happy once the arm is down |

The faces on the sheet are the target look. In the game keep to those in the table while the phone is out: surprised, happy, annoyed and wince
throw both arms about (`BodyPose`).

Arm targets for `BodyPose.arm(at, pole, fingers, palm, BodyPose.GRIP[grip], "seat")`, and the phone's hinge, up and face (-Z) directions:

| | EAR (moves with the head) | SHOW (with the chest) | FLICK (with the chest) |
| --- | --- | --- | --- |
| grip | cup | relax | relax |
| at | 1.66, 2.04, -0.36 | 1.12, 1.12, -1.42 | 1.42, 1.32, -1.12 |
| pole | 0.75, -1, -0.1 | 1, -0.8, 0.3 | 1, -0.8, 0.2 |
| fingers | -0.12, 0.86, -0.5 | -0.05, 1, -0.05 | 0.05, 0.95, -0.3 |
| palm | -1, -0.12, 0.05 | -0.12, 0, -1 | -0.75, 0.1, -0.65 |
| hinge | 1.40, 2.66, -0.30 | 1.04, 2.30, -1.92 | 1.10, 2.24, -1.56 |
| up | 0.10, 0.72, 0.69 | -0.05, 1, -0.05 | 0.05, 0.95, -0.3 |
| face | -1, 0.10, 0.04 | -0.12, 0, -1 | -0.75, 0.1, -0.65 |

- Left ear: `BodyPose.mirror` for the arm; for the phone and the bones turn the sign of every x position and direction, and of the y and z angles.
- Arm: `view.body.rig.free = { arms = { R = ... } }`, as `Gait` does. Back to nil in `cancel`, and only if it is still yours.
- Bones: wrap `view.onTargets` (call the old one first), as `Reactions` layers its squirm. Put the old one back in `cancel` if yours is still there.
- **Pin the wrist during the call**, in that same wrapper: `rig.arms[side].p, rig.arms[side].v = headMove * at, Vector3.zero`. On its own
  spring the hand trails the ear by 0.38 studs in a swing. The wrapper runs before the head has moved this frame, so expect it one frame behind.
- Place the phone in `update`, from the head (EAR) or the chest (SHOW, FLICK), never from the hand. Once smacked, from the flight.
- `view.steady` (somebody holds the head): swings times 0.15.
- `view.reaction.settleUntil = os.clock() + 0.35` (and 0.45) as the head goes in and back: blades stay off.

## Reused, and not

- The arm mechanism of `Gait` and the way its waiting customers hold a phone (screen to -Z, up along +Y).
- That phone itself is a plain Studio part, 0.5 x 0.95, with nothing to shut: too small and the wrong kind of thing.
- `client/Phone.luau` is the HUD on small screens. There is no phone art in it.

## Not checked

- Nothing has run in Studio or on a device. Pictures are Blender renders and drawings; nobody has seen it move, so timings are a first guess.
- Nobody has listened to the sounds: only levels, lengths and spectra were compared. Smack, lesson and co-op are untested.
- Reach was checked in the game's own rig on three chairs, both ears, all builds. The wrist pin was checked there too, but not the one frame behind.
- The flight was checked from every pose, both ears: clear of the head, the shoulders, the side benches and the walls, by the numbers in
  `Shared/Orbit`. Not with a spun chair, and not against what players put on the floor (decor, a pet): it would pass through.
- The poses were drawn with the sheet's faces. The brows of "hey" with the idle face have not been drawn.
- The two framework additions are read off its code, not tried.
- Scissors held to the ear can still pass through the phone: props are not solid.
