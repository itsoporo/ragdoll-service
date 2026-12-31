# Lice party

**Not in the game for now (the user, 2026-12-31).** Kept for later; see `design/SURPRISES.md`.

Six tiny head lice in party hats stand round a party table in the customer's hair: cake with a candle, two cups, pizza, cookies.
**Step one:** smack the table. It flies off, the food scatters, the lice gasp and run. **Step two:** flick the lice off, one by one.
Cute, never gross: no biting, no scratching, no specks, no eggs, no blood, nobody is squashed.

Why the smack comes first: the table is the big, bright thing you see, so it is what you try first. It is an easy first hit, it shows that an empty
hand is the tool, and it turns six bugs standing still into a chase. Until it is gone the lice cannot be flicked; a press on one smacks the table.

Fits the contract in `design/SURPRISES.md` as of 2026-12-30. `Shared.surprises.Lice` and `client/surprises/Lice` are still placeholders. Nothing here is wired up.

| File | What |
| --- | --- |
| `01_design_sheet.png` | palette, turnaround, table, smack, walk and hop, flick, play size (drawn first, by `sheet.py`) |
| `02_mesh.png` | the exported meshes, decoded from the Luau |
| `03_on_heads.png` | the party on six heads built by the game's own code, laptop and 844 x 390 phone |
| `04_after_the_smack.png` | the table in flight, and where the lice run to |

## Meshes

One module, `Shared.meshes.Lice`, taken apart by tag. Shape numbers: `tools/blender/liceparty/form.py`. Model: `build.py`. Pictures: `render.py`.

`props = { "Lice:one", "Lice:two", "Lice:coral", "Lice:gold", "Lice:pink", "Lice:table", "Lice:cake", "Lice:cup", "Lice:pizza", "Lice:cookies" }`

| Tag | Triangles | Origin | |
| --- | --- | --- | --- |
| `one`, `two` | 118 each | between the feet | the whole louse in the two steps of its walk. Show one, take the other out of the folder |
| `coral`, `gold`, `pink` | 33 each | the seat of the hat | the lean is built in |
| `table` | 66 | between the feet | 0.63 studs across, 0.17 high |
| `cake` | 58 | its foot | |
| `cup` | 34 | its foot | white: tint it with `Color`, one coral, one gold |
| `pizza`, `cookies` | 68, 70 | its foot | with their plates |

- A louse with its hat is 151 triangles, the set table 330, **everything at once 1,236** (the limit is about 2,500).
- Nose -Z. The table's player side is +Z. Vertex colours only, no bones, no textures. Always at the size they were built.
- **Set `DoubleSided = true` on every copy.** Shells are open below and the legs are flat strips.
- Numbers that come with the module, in studs: `seat` (hat on a body), `served` (piece, place on the table, tint, flight), `smacked` (the table's flight),
  `guests` (places round the table).
- Hat: `body * CFrame.new(seat * scale)`. Food: `table * CFrame.new(place)`.
- Squash is `part.Size`, and PivotOffset does not scale with it. For a squashed body set the CFrame yourself:
  `part.CFrame = feet * CFrame.new(-from.PivotOffset.Position * scale)`.

## What happens

| Seconds | |
| --- | --- |
| 0.0 | the table pops up out of the hair, 0 to full size in 0.3 s, Back Out. The food lands on it from 0.15 studs up, 0.05 s apart |
| 0.3 | the lice scuttle in from 0.3 studs further out, noses to the cake |
| 0.8 | party: each bobs 0.015 studs and turns 10 degrees left and right, twice a second, every second louse the other way |
| smack | see below |
| then | the lice run to their spots. Each rests 0.9 to 1.6 s, then scuttles or hops to a free spot, until it is flicked |
| end | all six gone: "cleared". Out of time: the rest walk into the hair and are gone |

A smack counts from 0.4 s on. A cut within 0.5 studs of the table (`stroke(op)`, `op.t == "cut"`) makes it wobble 6 degrees and the lice hop; it never knocks it
over. After the smack, a cut near a louse makes that one hop. Scissors never hurt one.

### The smack

| Time | |
| --- | --- |
| 0.00 | press. Glove to `rest_open` at the near edge of the table |
| 0.08 | hit: glove to `slap_follow_through`, `Fx.burst("stars", at, 6)`, `Input.haptic("soft")`, the table tips |
| 0.08 on | table and food fly, each with its own speed and spin (`smacked`, `served`), gravity 14. Mirrored when it goes left |
| 0.08 to 0.45 | the lice freeze. All hats jump 0.05 studs and fall back. `Tools.popText`: `HEY!` over the middle |
| 0.45 to 1.05 | they scatter, 0.07 s a step, to the spots below. They can be flicked from here on |
| 0.75 | what still flies shrinks away over 0.15 s. Nothing lands on the customer, nothing has to be cleaned up |

Which way: away from the hand. A press left of the table's middle on the screen sends it right, right of it left. In a swipe, the way the swipe goes.

The customer: `view:express("surprised", 0.6)`. The head is not pushed and it is not a slap: no score, no patience lost.

### Hop and scuttle

A scuttle swaps `one` and `two` every 0.07 s, about 0.04 studs a step. A hop (scale is wide x high):

| Time | Pose | Scale |
| --- | --- | --- |
| 0.00 | crouch, `one` | 1.15 x 0.6 |
| 0.08 | push, `two` | 0.9 x 1.3 |
| 0.18 | top, 0.10 studs over the straight line, hat 0.03 off the head | 1 x 1 |
| 0.30 | land, `one` | 1.2 x 0.6 |
| 0.40 | settle, then rest | 0.97 x 1.08, then 1 x 1 |

### The flick

| Time | |
| --- | --- |
| 0.00 | press. Glove to `pinch` |
| 0.05 | glove to `point`, `Fx.burst("stars", at, 4)`, `Input.haptic("soft")` |
| 0.11 | off it goes: 4 studs/s away from the middle of the head, 3 up, gravity 14, spin 14 rad/s (Fly Swat's falling fly) |
| 0.11 | the hat pops up at 1.6 studs/s, then sinks at 0.8 and rocks 16 degrees each way |
| 0.15 | `Tools.popText`: `3/6` |
| 0.60 | gone |

The customer: `view:express("happy", 0.6)`.

`hand` is not given the glove, so the framework has to hand it over for the poses. Without it both gestures still work, only plainer.

With `GuiService.ReducedMotionEnabled`: no flight, spin, bob or hop. Table and food fade in 0.2 s, a louse fades and comes back at its next spot.

## Where they stand

Everything is cast from the player's camera, so it can be seen and reached from any side of the chair. `render.py` does exactly this. `(x, y)` = studs right
and up of `view:headPosition()` on the screen's plane. "Hair there" = `view:hairHit` finds hair before `view:raycast` finds skin. Never on the face.

**The table.** Try `TABLES` in `render.py`, from (0, 0.80) on. Its top faces up the screen and leans to the player, so that they look 38 degrees down on it.
Raise it in steps of 0.05, up to 0.20, until no hair covers its rim or its food. The candle must be on the screen. Take the first that shows all;
if none does, the one that shows most.

**Round the table.** Go through `guests` in order: an angle from the player's side and a distance, on the plane of the table. No hair there, hair in
front of it, or another louse within 0.2 studs: the next one. Up to six. Nose to the middle of the table.

**After the smack.** Go through `SPOTS` in `render.py`, 0.27 studs apart, hat on the screen. Nose up the screen, up to 60 degrees either way, so the hat stands clear.

**A louse** lies flat with its back to the player: `up = (0.6 * out of the head + 0.4 * to the camera).Unit`. 0.03 studs over the hair it stands on; 0.07 or
0.11 when a strand covers it there.

Fewer than six places: the others wait in the hair and come up when a place is free. There are always six to flick. If there is no place at all, use `ctx:spot(ctx.cell, 0.05)`.

Keep the results in head space and carry them with the head. Cast again only for a move, after a cut under it, or when the camera went to another side:
`hairHit` walks every strand, so spread the casts over a few frames. In co-op each screen picks its own places; only numbers go over the net.

## Input

Empty hand only: `hand(ray, pressed, dt)` gets no ray while a tool is held, and the lesson points at DROP.

| | Smack the table | Flick a louse |
| --- | --- | --- |
| Mouse | click it | click it |
| Touch | tap it | tap it |
| Gamepad | left stick to it, RT | left stick to it, RT |

- **Invisible reach**, from the ray to the middle. Table: 0.45 studs with a mouse, 0.55 with touch or gamepad. Louse: 0.25 with a mouse, 0.45 with touch or
  gamepad (about 74 px across on an 844 x 390 phone, for a louse of 20 px). The nearest one wins.
- A swipe works too: while the press is held, whatever the ray passes goes. But the press that smacked the table flicks nobody; let go first.
- On a hit return its place until 0.16 s have passed **and** the press is over, or the rest of the press works the customer.
- A press that misses returns nil: holding the head, slapping and booping stay as they are.

## Rules (`Shared.surprises.Lice`)

- State: `{ up = true, hit = 0, n = 0, got = { false, false, false, false, false, false } }`. `up` = the table stands.
- `{ k = "smack", i = 0 or 1 }` (1 = it flies right): counts when `up` and `t >= 0.4`. Then `up = false`, `hit = t`.
- `{ k = "flick", i = 1 to 6 }`: counts when not `up`, `t >= hit + 0.3` and not `got[i]`. Then `got[i] = true`, `n += 1`.
  (The client allows it from 0.45 on; the rest is slack for the net.)
- `every = 0.2`, `secs = 30`.
- `done`: `n == 6` gives `"cleared"`. At `secs` with `n > 0`: `"some", n / 6`. Otherwise nil, and the framework makes it `"late"`.
- `selfTest`: no flick while the table stands, one smack only, no louse twice, six flicks clear it, three at `secs` give a half.

## Reward

`bonus = { cleared = 0.2, some = 0.15 }`, shares of the order's price, paid once at the end on top of the tip. The smack alone pays nothing.

| Order | All six | Three of six |
| --- | --- | --- |
| $30 | $6 | $3 |
| $80 | $16 | $6 |

Missing them costs nothing, and the customer's timer stands still meanwhile.

## Lesson

Two notes, shown once per player by the framework. `point()` returns the step.

| | Step 1 | Step 2 |
| --- | --- | --- |
| title | Lice party! | Now the lice! |
| text | Click the table to smack it away! | Click the lice to flick them off! |
| touch | Tap the table to smack it away! | Tap the lice to flick them off! |
| pad | Left stick to the table, then RT! | Left stick to a louse, then RT! |
| ring | the table, 0.45, "SMACK" | the louse nearest the middle of the screen, 0.3, "FLICK" |

Both: `empty = true, mouse = true, button = Enum.KeyCode.ButtonR2`. New lines, ring words with "!", and `HEY!` need rows in `design/Localization.csv`.

## What the customer says

The lines in the rules file are kept. Only `some` is new.

- start: "Do you hear tiny music?" / "Is it itchy in here?" / "They said it was a small party."
- cleared: "Aww. They were just dancing." / "Party's over, folks!" / "So quiet up there now."
- some: "A few stayed for cake." / "I can still hear dancing."

## Sounds

All from `Config.SFX`, nothing new to upload. Volume, pitch:

| When | Sound |
| --- | --- |
| the table pops up | `pop` 0.5, 1.2 |
| smack | `slap` 0.7, 1.2 and `whoosh` 0.5, 1.2 |
| the lice gasp, 0.1 s later | `squeaky_gasp` 0.4, 1.8 |
| they run | `boing` 0.15, 2.2, once |
| flick | `pop`, `pop_2` or `pop_3` 0.8, 1.3 and `whoosh` 0.4, 1.6. Each one after the first a step higher: pitch + 0.1 |
| all gone | `clap` 0.6, 1.2 (the framework adds `ding` with the money) |

No music loop: a borrowed track would fight with the salon's own.

## Reused, and not

- From Fly Swat (`client/AfterHours`): how a hit bug falls, and "the nearest one to the pointer within reach".
- `FlyMesh` (a realistic fly made in Studio code) and the roach (a flat picture) do not fit this look.
- The slap's own swing (`Shared.Swing`) is not the smack: it needs a fast sweep across the head and would hit the customer.

## Not checked

- Nothing has run in Studio or on a device: frame time, SmoothPlastic lighting and `DoubleSided` shading are untested. The pictures are Blender renders.
- All ten pieces were decoded and built with the game's own `MeshData` and `MeshBuilder`, but outside Studio, with stand-ins for the engine.
- `hairHit` tests points along each strand, the pictures the real surface: things may stand up to a strand's width off. Look at curly and spiky first.
- The pictures use fresh hair from the front. A half-cut head and the side and back views were not drawn.
- Nobody has seen it move: timings, flight and pitches are first guesses.
- On a phone a louse is about 20 px. It reads as a bug in a hat; the plates and claws only show at the phone's real sharpness. On blond and platinum hair it stands out least.
