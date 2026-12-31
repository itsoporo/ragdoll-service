# Gum in the hair

A wad of gum is stuck in the hair. **Soap it, pull it out, rinse the pink smear off.** Scissors never get it out: they only get gummed up
(the owner, 2026-12-31: "impossible to snip, satisfying to pull out").
Fits the contract in `design/SURPRISES.md`: rules in `src/shared/surprises/Gum.luau`, looks and hands in `src/client/surprises/Gum.luau`.
Both are built and checked headlessly. `ready` in the rules file is the switch, on since 2026-12-31; false = only from the test keys. `SECS` there is the pace.
What has not been seen or felt in the game is listed at the end.

| file | what |
| --- | --- |
| `01_gum_sheet.png`, `03_gum_pull.png` | the first design: palette, wad and strands still hold; the snip and the bald patch on them are **gone** |
| `02_gum_in_hair.png`, `04_gum_true_size.png` | the exported mesh on twelve heads, at the start camera and on a phone |
| `feel_check.py` | the pull against made-up hands; run it after changing a number |
| `src/shared/meshes/GumWad.luau`, `GumStrand.luau` | the meshes, from `tools/blender/gum.py`. The renders: `tools/blender/render_gum.py` |

## Props

`props = { "GumWad:gum", "GumWad:hair", "GumStrand" }`. Copies of frozen meshes, so no editable memory is held.

- **Wad**: 630 triangles, 0.50 x 0.18 x 0.44 studs, about a fifth of a head wide: `SIZE = .58` in `gum.py`, after the user found the first one too big. y = 0 is the top of the hair, +Y points away from the head, +Z up the head.
  `GumWad:hair` is the stuck hairs: tint it with the customer's hair colour, keep it on the same pivot as `GumWad:gum`.
- **Strand**: 176 triangles, used three times (1,158 in all). One stud long: foot at y = 0, wad end at y = 1, one wide.
  Stretch it through `Size`, tint it through `Color`: gum `#FF86B8`, taut `#FFD3E6`. Width = `max(0.09, 0.15 * sqrt(0.25 / length))`: a little thicker than to scale, for phones.
- **Feet** on the wad's own axes: `(-.215, .007, -.110)`, `(.226, .007, .110)`, `(-.035, .007, .215)`. They sink 0.03 into the hair.
- `PivotTo` puts the mesh's origin there only while the part has its own size. For a scaled part, work out the centre from the offset times the scale.

**Where.** The scalp cell whose normal is nearest `(.36, .86, -.36)`, or `(-.36, .86, -.36)`: `state.side` picks. Both can be seen from the start
camera and lie 0.44 studs or more behind the hairline. Height: the highest hair on five rays within 0.11 of the spot (`view.hair:hit`), else
`view:hairDepth`; sunk by 0.03. Work it out again after every cut: the hair under the gum can be cut as usual and the gum rides down with it.

## The three steps

| step | what they do | what they see | shortest time |
| --- | --- | --- | --- |
| 1 soap | hold on the gum and rub | the foam pump hops into the glove, lather lumps grow round the gum, it wobbles | 2 s (held still: 5 s) |
| 2 pull | hold the gum and drag it away | see below | 4.2 s |
| 3 rinse | hold on the pink smear | the rinse bottle hops into the glove, water, the smear shrinks | 1.6 s |

One press, one step: what is still held when a step ends has to be let go first. Letting go early loses nothing.

**Soap and water are lent.** In their step they hang beside the gum, on the side away from the head, nozzle towards it. A press on the gum or on the bottle
takes it, letting go puts it back. A press on the bottle with the scissors (or any other tool) in hand puts that away and takes the bottle.
Every gum brings a new pair, with or without the lesson, and none starts before both are built (`lends`). They are the salon's own `foam` and `rinse` models. A bottle of the player's own does it as well: `foam` for the soap,
`rinse` or `spray` for the water; then none hangs there. If a model has not loaded, the bare hand does it.

**The pull.** `p += clamp((drag - 0.08) / 0.42, 0, 1) * dt / 4.2`, drag in studs from where it was taken hold of, any direction. There is no "too fast" any more:
it is soaped, and a yank simply gets the shortest time. It stretches up to `0.35 + 1.9 p` studs, so the hand feels held back and wins more and more.
`strain = pull * (0.25 + 0.45 * (share of this strand) + 0.3 p)` drives everything that builds up: the crackle and its pitch, creaks that come closer together, the tremble,
the head that comes along, the hair, wince and then open mouth. At a third and two thirds a strand snaps: it whips back into the wad in 0.22 s, a pop higher
than the last, a jolt. At the end the big one: camera shake, 60 ms hitstop, pop, puff, stars, and the wad flies off the way it was pulled, turns over and lands flat.

The lost property has the same pull (hold, drag, hair that holds on, pop). Its module was written from the gum's; the small helpers (`frame`, `height`, `onSheet`,
`touched`) are in both files and could become one `Pull` module once both have been tried.

## Scissors

A press on the gum that begins there: "GUMMED UP!", then "SOAP IT FIRST!" or "PULL IT OUT!" by turns, squeeze, boing, a giggle. The blades stick for 0.35 s
(`reaction.settleUntil`, so no hair is cut from there) and trail a pink string for 0.6 s. Nothing is sent: the rules have no move for it. No points off.

## Input

- Within 0.5 studs of its middle, measured on the screen and never less than 48 points across. Scissors: 0.3 studs.
- Mouse: hold and move. Touch: press and drag. Gamepad: left stick to it, hold RT, move the stick. No keys of its own.
- Whoever cannot rub holds still: it only takes longer. Whoever cannot hold for long lets go and goes on.
- Reduced motion: no tremble, no bobbing, no turning over.

## Moves and rules

State: `{ side, step = 1 to 3, p, over, room, at }`. `every = 0.1`, `secs = 60`.
Moves: `soap {p}`, `pull {p, at}`, `rinse {p}`, each only in its own step, `p` = how much of that step is done.
`p` may grow by no more than `room`, which fills at `1 / SECS[step]` a second up to 0.08: nobody, alone or by turns, is quicker, and waiting first does not help.

| outcome | bonus, share of the price | when |
| --- | --- | --- |
| `clean` | 0.20 | rinsed; or the gum was out when the 60 s ran out |
| `late` | none | the gum is still in there. "TOO LATE!", no penalty |

## Lesson

All with `empty = true` but 5 and 6, so whoever still holds the scissors is first shown how to put them down.

| step | title | text | when | ring |
| --- | --- | --- | --- | --- |
| 1 | Gum! | Hold and rub soap on it! | soap | SOAP! |
| 2 | Slippery! | Hold it and pull it out! | pull | PULL! |
| 3 | Almost! | Hold the water on it! | rinse | RINSE! |
| 4 | Keep pulling! | Do not let go, it is coming! | held; until they drag, the ring stands where to drag it | PULL! |
| 5, 6 | as 1 and 3 | | with a bottle of their own in hand | |

## Not checked

- None of these three steps has been seen in Studio: where the bottles hang, how they sit in the glove, how big the lather and the smear are.
- No person has felt the pull; a finger, a stick and two players have only been played by the headless test.
- The sounds were chosen by name and use elsewhere, not listened to together.
