# Surprises

Now and then something silly happens in the middle of a haircut. This is the shared part and what each surprise has to bring.
Checked headlessly; not played yet.

| id | what | rules (pure) | looks and hands |
| --- | --- | --- | --- |
| `property` (built) | Pull out one remote, sandwich or tiny shoe. Scissors clink on it. | `src/shared/surprises/Property.luau` | `src/client/surprises/Property.luau` |
| `phone` (built) | they take a call and keep swinging that side at you: smack it away | `src/shared/surprises/Phone.luau` | `src/client/surprises/Phone.luau` |
| `gum` (built) | soap it, pull it out, rinse the smear off; scissors only get gummed up | `src/shared/surprises/Gum.luau` | `src/client/surprises/Gum.luau` |

The lice party is out of the game for now (the user, 2026-12-31): not in the list, no placeholder, no copy. Its design, art and mesh wait in
`design/art/surprises/liceparty` and `Shared.meshes.Lice`. To bring it back: two new files, a line in `Shared.Surprises.LIST`, a key in HudPause.

Each agent owns the two files of its row, its meshes and its Blender script, and nothing else (the phone's motion is in
`Shared.PhoneMotion`). The framework (`shared/Surprises`, `server/Surprises`, `client/Surprises`, and the small hooks in
Shift, Reactions, Rewind's request, Continue, Save, OwnerTools, HUD, HudPause and init.client) should need no changes.

**When it is finished set `ready = true` in the rules file.** Until then only the owner's test keys start it:
pause menu, TEST, CUSTOMERS, SURPRISES. The gum and the lost property are on since
2026-12-31. That menu seats a plain haircut and starts it at the first snips (the lost property: at once), always with its lesson.

## When one comes

**Salon day 2 has one for certain** (`SURE`; the owner, 2026-12-31): the lost property, once, with the first customer who may have one by the
rules below. That day has two customers (for each stylist); if it is still owed when the last one comes, that one has a haircut, nothing on loan, and a purchase waits a day.
(The first VIP comes on day 3.) A rejoin brings it back with the same customer until it is paid (`shift.had.surprise`), and a day 2 saved before this rule gets it too.
Only miss: that last customer was already in the chair without a plain haircut, or is a newcomer's tutorial. Not in Compete.

Otherwise the server rolls when somebody sits down: 1 haircut in 5 (`CHANCE`), from day 4, never twice in a row the same one. Never in Compete, in a
lesson, with a purchase to try, with a tool on loan, or without a haircut on the order. One roll a customer, so at most one each.
It starts once the haircut is somewhere between 15% and 55% done, within 1.5 s of a snip, and past 85% not at all. Everybody who works
there must have said their hands are free: no lesson, menu, other bench or tool that does not cut, and no squirm or sneeze going on. The
props must be built by then too: a device without room for them never says it is free, so that salon has no surprise.

While it runs the customer's timer stands still (at most `secs`), and there are no squirms or sneezes. The bell still works; it just ends it.
It is over when `done` says so, or after `secs` ("late", no bonus). It is called off without a bonus on DONE, when they leave, on a rewind,
and when the salon, the slot or the head goes. Not saved: a customer who is continued has none (but for day 2), and keeps a bonus already earned.

**With `sits = true` (the lost property)** it is there from the start: in their hair as they walk in, for everybody who sees them, with no waiting for a snip or
for free hands. The lesson comes once they sit and the player has nothing else open. The timer runs as always and stands still only while somebody is
at it (4 s after each move, `secs` in all); squirms and sneezes wait for those moments only. It never runs out: `done` is asked with t = 0, and once with t = `secs`
at DONE, which pays for what was done by then. The Time Stone leaves it as it is. Device without room for the props: it does not show there, and does no harm.

The salon owner's slot keeps `propertyTurn`. Each new lost-property customer advances both the three-item list and the seven
scalp positions. The first is in front, the next behind. The two cycles give 21 combinations. The guaranteed visit stores
its turn in `shift.had.propertyTurn` so a rejoin keeps the same object and location. Owner tests have a separate counter.
Everyone sees the same scalar progress `state.p`. Only a complete pull pays, and the item's name selects the customer's line.
An item behind the head prompts the player to walk around before grabbing it.

## Two Phones and Tilly's sandwich (2027-01-01, checked headlessly and rendered, never run in Studio)

Switches: `Config.CALLS`, `Config.SANDWICH`. Test keys: pause, TEST, CUSTOMERS, TWO PHONES (any caller) and SURPRISES, TILLY'S SANDWICH.

**Two Phones.** Once a salon day, before a plain haircut that is not the first (never a VIP, a purchase to try, or Compete), two phones ring and the
player answers one. That caller comes with their twist; the other is thrown over the shoulder. `Shared.Callers` has the eight callers, `Shared.CallMotion` the
timing and the poses (pure, rendered by `tools/blender/render_calls.py`), `server/Callers` decides, `client/Callers` plays it, `client/HudCall` draws the words.
- The first pair ever is always the remote and the phone. After that: not the same pick twice in a row, unless nobody else fits.
- While day 2's sure surprise is owed, only callers with a surprise ring, one not met yet first.
- Whoever was hung up on rings again next time, with "You hung up on me!". Saved: `profile.call = {pick, snub}`; the order keeps `order.call`.
- Nobody answered (8 s, and 6 s grace on the server): an ordinary customer, who still gets the ordinary roll or the sure surprise.
- Together: everybody sees it over the empty chair, the first tap counts, one player alone cannot hang up.
- With CALLS on, day 1 has no clay mask on loan; it can come on days 2 and 3.

**The sandwich.** Six snips into the very first haircut half a sandwich springs out of the hair into the free glove, or onto the cape if that is busy.
`server/Surprises.snack` and `client/Sandwich`. No pay, no lesson, nothing to do.

## Rules file (shared, runs on the server and on every client)

- `ready`, `weight`, `every` (fewest seconds between two moves of one player; only their own device keeps to it, the server goes by `act`), `secs` (60 at most).
- `bonus = { outcome = share }`: of the order's price, 0.35 at most. An outcome that is not there pays nothing.
- `cost = { outcome = points }`, optional: whole points off the score, 3 at most, taken once by the server when it ends that way. They show under
  "Slips" on the receipt; it is no slap and no mistake. `late` costs nothing.
- `props`: names in `Shared.meshes`, or `"Mesh:tag"` for one tagged piece of a mesh (`"LostProperty:shoe"`, `"PhoneCall:lid"`).
- `lends`, optional: ids of tools it brings along (the gum: soap and water). Their models are built before it may start, so they are there from the first frame.
- `steps`: the lesson. `title`, `text` (ten words at most), optional `touch`, `pad`, and `empty = true` for a step done with an empty hand (whoever
  holds a tool is first shown how to put it down). Such a step gets the pictures of the mouse button and of RT by itself: leave `button` and
  `mouse` out.
- `says`: lines for the customer, `start`, one list per outcome, and `late` if you like. Keep them short. Things that differ get an outcome each,
  or a `line` from `act` (the lost property: one for each thing that comes out).
- `new(rng) -> state`: plain data only (numbers, strings, booleans, lists without gaps): it goes over the wire as it is.
- `act(state, a, t) -> boolean, line?`: one move. `line` = a key of `says`: the server has the customer say it then, in the middle of it all. Check everything here: this is the only thing between a cheat and the bonus. Reject = return false and
  change nothing. `a = { k = string of 12 at most, i = whole number?, p = 0 to 1?, at = Vector3 in head space? }`; other fields are dropped.
  `t` = seconds since the start. The server's is a little later than the client's, so leave slack when you check speed.
- `done(state, t) -> outcome?, part?`: asked about ten times a second. `part` (0 to 1) scales the bonus: half the bugs, half the money. It is also
  asked at `secs`, so return an outcome there if running out of time is worth something.

Never read a clock, a random number or anything of the game in there, and no `Enum`. The headless checks skip a shared file that has
"workspace", "Instance.new", or the word "game" followed by a full stop or a colon anywhere in it, also in a comment.

## Client file

`start(ctx) -> self`, called again on a new head if the customer is redrawn: always draw from `ctx.state`, not from the beginning. Must not yield.
All other functions are methods, all optional but `cancel`:

- `update(dt)`: every frame, after the customer has moved. Place the props here.
- `hand(ray, pressed, dt, glove) -> Vector3?, pose?`: every frame for the working hand. `ray` is there while an **empty** hand presses, `pressed` in the first of those
  frames. Return where the hand is held and it goes there and does nothing else; nil = not yours. With `ray` nil: let go.
  What it had hold of keeps the hand for the rest of that press (0.2 s at least), also once it is over, so a click never goes on to the face.
  `pose` = a name from `Hands.POSES` for as long as you hold it: `"pinch"` (what you get without one), `"point"` for a flick. Do not call
  `Hands.setPose`: Tools sets the pose after you and would undo it. `glove` is that hand, for where its fingers are (`Hands.attachment`).
  To lend a tool: `Hands.attachTool(glove, model, ToolDefs.def(id).grip, false)` and set `glove.lent = id` every frame it is in there: the hand then holds it as if
  it were the player's own, and its tip goes to the place you return. Take it out yourself, also in `cancel` (the gum's soap and water: `Gum.lend`, `Gum.putDown`).
  With a tool in hand `ray` is nil, but `pressed` still comes: that is how the gum notices the scissors.
- `smackable() -> Vector3?, radius, any?` and `smack(v, glove)`: something that can be knocked away, see below.
- `stroke(op)`: this player just worked on the customer with a tool (`op.t == "cut"`, `op.cells`).
- `onAct(a, mine)`: after a move, yours or a partner's. `a` = nil: the server refused yours, draw `ctx.state` as it is now.
- `point() -> Vector3?, radius, word, step`: what the ring and the arrow go round (world, studs), the word under it (PULL, FLICK) and which of `steps`
  is on. Nil = nothing to point at now.
- `finish(outcome, bonus) -> seconds?`: it is over; keep getting `update` for that long. The runner shows the "+$" itself.
- `cancel()`: always the last call, also after `finish`, and the head may be gone already. Whatever is in `ctx.folder` is destroyed for you; stop
  sounds and put back anything you changed on the view. Must not yield.

`ctx`: `state` (read it anew every time, it can be replaced), `seed` (for looks: the same for everybody), `cell` (the patch of scalp under the last snip),
`t`, `chair`, `view` (CustomerView), `def`, `folder`, `over`, and

- `ctx:act(a) -> boolean`: your move. Checked with `act` here, sent, checked again there. False = did not count.
- `ctx:spot(cell, lift?) -> CFrame`: on the scalp, looking out of the head. `view:hairDepth(view.state.scalp[cell])` = how deep the hair is there.
- `ctx:place(p) -> Vector3`: head space (as `HeadData` has it) to the world.
- `ctx:prop(name) -> MeshPart?`: your copy, in `ctx.folder`, anchored. `PivotTo` puts the mesh's own origin there; `Color` tints it.
- `ctx:send(op)`: work on the customer as a tool would (`{t = "cut", cells = ..., len = 0}` for a bald patch). Scored like any other cut, and it comes
  back through `stroke`.

## Smacking things away

For the phone, or a tiny party table. `smackable` is asked every frame: where the thing is now (world) and how big (studs), nil = nothing to hit.
A swing of an empty hand that goes through it, or past it within a quarter of its size, calls `smack(v, glove)` once (`v` = which way and how fast,
studs a second). It works with the same swing as a slap, on mouse, touch and gamepad.

**It is never a slap.** A swing that meets the head on its way to the thing, or behind it, is still a smack: no slap is sent, so there is no score,
grudge, mood, combo or slap sound, and the rest of that swing slaps nobody either (0.5 s). A swing that misses the thing is a slap as always,
unless `smackable` returns `true` as its third value (`any`): then every slap goes to the thing, wherever on the head it lands (the phone). A quick
flick with no button down counts too. There is no other hook for slaps: this is the one, and a click on the thing is yours in `hand`.
While `smackable` returns something, the customer does not duck, bite or take the hand for a boop.

What it does is up to you: in `smack`, fling the prop and send a move of your own (`ctx:act({ k = "smack" })`). The server learns of it only
through that, and checks it in `act` like any move; if it was refused (false), leave the thing where it is. Almost no penalty means: give it
an outcome of its own (`smacked`) with its own lines, a smaller share in `bonus` or none, and at most a point in `cost` (the phone: 1).
Return nil from `smackable` once it flies. `smack` is for partners too: they see it through `onAct`.

## Props

Blender to Luau like everything else: a script in `tools/blender` that writes `Shared.meshes.<Name>` with `meshkit.write_luau` (`build_wigs.py` is a
short one). Studs, the origin where the thing is held or stands. List the name in `props`. They are built once, frozen (no editable memory held
afterwards) and copied; many copies cost nothing more. Never edit one per frame: move, turn, size and tint the copies. Keep all of one surprise under
about 2500 triangles.

## Words and tests

New copy (notes, ring words with their "!", spoken lines) gets a row in `design/Localization.csv`; the first drafts have theirs. No long dashes.
`Shared.Surprises.selfTest` checks every rules file by itself; `tools/analysis/surprises.luau` has the framework's tests, with a surprise of their own: no need to
touch them, whatever your moves and outcomes are. Add your own `selfTest` to your rules file (as Property has); it is found and run by itself.
