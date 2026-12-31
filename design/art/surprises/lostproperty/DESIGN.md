# Lost property

The scissors hit something hard. A TV remote, half a sandwich or a tiny shoe is stuck in the hair. Pull it out by hand.

**Built on 2026-12-31, and not quite as below.** The owner asked for things that always show, that no scissors can cut and that are fun to pull. What the
game does is in `src/shared/surprises/Property.luau` (rules) and `src/client/surprises/Property.luau` (looks, hands); from here on this file is the first
draft, right only for the meshes. On for everybody since 2026-12-31 (`ready`). What changed:

- All three things at once, 1.3 times as big, at fixed places on top of the head (left, middle, right), never where the last snip was.
- A pull is time and not distance: hold, drag any way, 2.2 seconds each. The server holds everybody to that pace. Letting go keeps what was won.
- The hair holds on with three locks that let go one by one; the head leans along; creaks, shaking, then the pop and the thing flies off.
- Scissors on one: CLINK!, nothing is cut there and nothing is lost.
- They are in the hair already when the customer comes in, and stay until somebody pulls them out or rings DONE. The timer only waits while somebody pulls.
- 20% of the price for all three, less for some of them (paid at DONE).

`hairstyles.png` and `phone_size.png` (`tools/blender/render_property_styles.py`) show them on every hairstyle; `studio_*.jpg` are from the game.

| File | What |
| --- | --- |
| `sheet.png` | palette, all sides, key poses (drawn first, by `sheet.py`) |
| `mesh.png` | the three exported meshes, read back from the Luau module |
| `in_hair.png` | found, pulled and popped, on the game's own customers, hair and glove |

## Meshes

`Shared.meshes.LostProperty`, built by `tools/blender/lost_property.py`, drawn by `tools/blender/render_lost_property.py`.

`props = { "LostProperty:remote", "LostProperty:sandwich", "LostProperty:shoe" }`

| Item | Triangles | Studs, wide x long x thick | `found` |
| --- | --- | --- | --- |
| remote | 404 | 0.43 x 1.25 x 0.27 | -0.23 |
| sandwich | 330 | 0.99 x 0.76 x 0.48 | -0.13 |
| shoe | 465 | 0.63 x 1.06 x 0.44 | -0.27 |

- 1,199 triangles in all. Vertex colours only, plain SmoothPlastic, no textures, no bones. The framework freezes them, so they hold no EditableMesh memory.
- Origin = where the fingers pinch. +Y = the way out of the hair. -Z = the side to show the player. `part:PivotTo(cf)` puts the origin at `cf`.
- `found` = the height on the item where the hair closes round it. It is also in the module, as `items.<name>.found`.

## Where it sits

It must stand on top of the hair, not on the scalp. On the scalp the remote is completely hidden in curly hair.

1. Cell: `ctx.cell`, the last snip. `n` = the scalp normal there (`ctx:spot(cell).LookVector`).
2. `depth` = `view:hairDepth` of the cells within 0.25 studs; take the value three quarters of the way up, not the average. The test pictures use 0.45 on curly hair, 0.28 on classic, 0.36 on spiky.
3. `way = (0.65 * world up + 0.35 * n).Unit`. -Z of the item turns to the camera.
4. Origin = scalp point + `way * (depth - found + pulled)`. `pulled` = 0 while stuck.
5. Keep the place in the head's space so it moves with the head. If the hair round it is cut, ease `depth` to its new value in 0.2 s. On a bald patch it stands on the skin and can still be pulled.

## States

| State | Seconds | Item | Customer |
| --- | --- | --- | --- |
| clunk | 0 to 0.2 | pushes up from 0.35 studs lower, Back Out | `express("surprised", 1)`, `vocal("gasp")` |
| found | until touched | sways 7 degrees each way for 0.4 s, every 1.6 s, Sine InOut | normal |
| pull | as long as it takes | follows the hand at half speed | `express("wince", 0.3)` while it is held |
| let go | 0.2 | slides back in, Quad Out | normal |
| pop | 0.12 | from 0.55 studs out to the hand, Back Out | `express("surprised", 0.6, "happy", 1)` |
| show | 1.0 | upright beside the head, front to the player | looks happy, says a line |
| gone | last 0.2 of show | hops up 0.4 studs and shrinks, Quad In | |
| late | 0.3 | sinks into the hair, Quad In | says a line |

With `GuiService.ReducedMotionEnabled`: no sway and no overshoot.

While it is stuck, a cut within 0.4 studs (`stroke(op)`, `op.t == "cut"`) plays the clunk again, at most once every 0.6 s. The cut itself still counts: a surprise cannot stop one.

## Input

Empty hand only. The framework passes no ray while a tool is held, and its lesson shows how to put the tool down. The player picks the scissors up again themselves.

| | Put the tool down | Pull |
| --- | --- | --- |
| Mouse | G | hold on the item, drag away |
| Touch | DROP | hold on the item, drag away |
| Gamepad | B | left stick to the item, hold RT, move the stick away |

- Starts on `pressed`, with the ray within 0.35 studs of the item's origin (mouse) or 0.5 (touch, gamepad). Otherwise return nil, so holding the head and booping still work.
- Travel = how far the pointer moved from the press, on the plane through the item that faces the camera. Any direction counts except down into the head.
- `pulled = travel / 2`, at most 2.5 studs a second. At 0.55 it pops, so the hand moves 1.1 studs.
- Return the item's origin while it is held, and through the show for the player who pulled it.
- No time limit on the pull, no strength check and no way to fail it. Letting go only slides it back.

## Rules (`Shared.surprises.Property`)

- State: `{ item = 1 to 3 (from rng), p = 0, out = 0 }`.
- `{ k = "tug", p = 0 to 1 }`: refused once `out > 0`. Sets `p`, so a partner sees it move. Send at most every 0.1 s, and `p = 0` on letting go.
- `{ k = "out" }`: refused if `out > 0` or `t < 0.5`. Sets `p = 1`, `out = t`. A tug just before it can make `ctx:act` return false: try again next frame.
- `done`: `"remote"`, `"sandwich"` or `"shoe"` once `out > 0` and `t >= out + 1`, or `t >= secs`. That second is the show, and the timer still stands still.
- `every = 0.1`, `secs = 30`.

One outcome per item gives each its own lines. `tools/analysis/surprises.luau` uses the move `done` and the outcome `found`, so both must change there.

## Reward

`bonus = { remote = 0.15, sandwich = 0.15, shoe = 0.15 }`, a share of the order's price: $5 on a $30 cut, $12 on an $80 cut. The framework pays it and shows the `+$`.
Leaving it in costs nothing.

## Lesson

One note, with `empty = true, mouse = true, button = Enum.KeyCode.ButtonR2`:

| | |
| --- | --- |
| title | Something is in there! |
| text | Hold it and pull it out! |
| touch | Hold it and drag it out! |
| pad | Left stick to it, hold RT, pull! |

`point()` returns the item's origin, 0.4, `"PULL"`, 1. Nil during the show.

## What the customer says

- start: "Clonk? What was that?" / "Careful, I store things in there." / "Did you hit something?" (already in the file)
- remote: "My remote! I looked everywhere!" / "So that's why the TV was on."
- sandwich: "Oh good, lunch." / "I was saving that."
- shoe: "That is not my size." / "Where's the other one?"
- late: "Fine. It lives there now."

New lines, the new note and its device versions each need a row in `design/Localization.csv`.

## Sounds

All from `Config.SFX`, nothing to upload. Volume, pitch:

| When | Sound |
| --- | --- |
| clunk | `drop` 0.8, 1.7 and `scissors` 0.4, 0.7 |
| sway | `squeeze` 0.12, 1.8 |
| touched | `grab` 0.5, 1.5 |
| pulling | `squeeze` 0.3, 1.4 + pulled, every 0.2 s while it moves |
| slides back | `squeeze` 0.2, 1.1 |
| pop | `pop` 1, 0.9 and `whoosh` 0.4, 1.4 |
| show | sandwich `chomp` 0.5, 1; remote `pick` 0.6, 1.5; shoe `boing` 0.4, 1.6 |

## Effects

- Clunk: `CameraRig.bob(0.003)`, `haptic("thud")`, `Fx.burst("hair", at, 3)`.
- Pull: `haptic("tick")` every 0.1 studs. `view:push(at, way * 1.5)` with each squeak, so the head nods after it.
- Pop: `Hands.hitstop(50)`, `haptic("pop")`, `Fx.burst("stars", at, 12)`, `Tools.popText(at, "SHLOOP!")`.

## For whoever builds it

- `hand` is not given the glove, so it cannot set the `pinch` pose the pictures show. The lice party needs the same. Without it the pull still works.
- The sheet shows hair bulging round the item. `Hair` has no way to do that. The pictures in `in_hair.png` do without it and still read.

## Not checked

- Nothing has run in Studio or on a device. The pictures are Blender renders.
- Nobody has seen it move: times, pull distance and nod strength are first guesses.
- Sounds and pitches were not listened to.
- Only one spot on the head was drawn, at the front on the right. Look at the back, the sides and the fringe first.
