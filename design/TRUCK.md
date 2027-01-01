# The supply truck: a real truck that pulls up

Checked on 2026-12-31 in Studio and offline. `check.ps1` runs `truck.py` and `truck_shop.py`.

Where the wiring differs from this design:
- `HudDay.card` drives it (`H.Truck`, `H.TruckShop`; without them, the paper page). `api.home()` puts the truck away when the title comes up.
- `Upgrade.update` runs before `Truck.update`, so no frame of the salon shows between a salon show and the counter. `TruckShop.update` waits during a show, so the sold thing hops off afterwards.
- While `Intro.active()` (NEXT DAY pressed in company, a repaired front is shown) the truck is out of workspace: the title's street is in the same place.
- With a partner waiting the truck comes by itself 30 s before the day opens, but not under a minigame, the decorator or a sheet, and not again after BACK.
- If the day has not opened 5 s after NEXT DAY in a salon of one, the results card comes back.

The owner's words: "it would be cool that the "truck" is actually real and a cutscene happens of it pulling up and then rolling up the metal window in order to see all the goods, kind of like daves garage in pvz".

Pictures: `design/art/truck/storyboard.png` (cameras, times, the shop on computer, phone and tablet; it uses a blockout truck whose slots are a little closer together than the real ones) and `design/art/truck/01` to `04` (how the truck itself looks). Where a picture and this file differ, this file wins, except for the look of the truck.

## The plan in short

1. After the results card, NEXT takes the player outside. A violet van with a moustache drives up, brakes, someone knocks twice from inside, the shutter sticks, then rattles up. The goods hop onto the counter.
2. The first visit takes 4.2 s. Every later one takes 2.0 s. Leaving takes 1.8 s so the truck drives completely out of frame. Any of them can be skipped at any moment.
3. The counter is the shop. Tap a thing, read what it does, press BUY. It sells exactly what the paper page sells today, through the same server call.
4. The seller is Fringe: somebody in a bowling shirt under a heap of curls, with half-shut eyes, leaning on the counter and admiring one hand.
5. The paper page stays as the fallback.

## 1. The shop today

| Question | Answer |
|---|---|
| Where | Page 2, "SUPPLY TRUCK", of the closing-day card: `supplies()` inside `Day.card` in `src/client/HudDay.luau`. There is no truck in the world. |
| When | After closing: `endShift` on the server, `Shop("summary")`, `HUD.showSummary`, page 1 (results), NEXT, page 2. |
| Sells | `Config.supplies(profile)`: two unlocks (one may be a "DAY n" tag that is not in stock yet), next chair, next cape, one decoration, up to two open repairs. Six at most. |
| Buying | Price key, `H.buy(id)`, `HUD.on("buy")` in `init.client.luau`, `Request:InvokeServer("buy", id)`. The server refuses while the shift is open. Too poor: the key is grey but still asks, so the server can answer "Need $X more". |
| Who | Each player sees and buys their own stock. Watchers, spectators and title visitors get no card. Someone who joins between days does. |
| Rejoin | Solo saves `profile.truck` until NEXT DAY, so rejoining shows the card again. |
| Leaving | NEXT DAY, `H.onNext`. Co-op opens the next day when everybody pressed it, or 45 s after the first press (90 s if only a guest asked). |
| Hangs on it | The Starter Pack offer and an analytics step (`H.marker("truck")`, DayCard attribute `Truck`), tour steps 6 and 7 on the first closing, the salon show in `Upgrade.luau`, checks in `phone.luau` and `controller.luau`. |
| Test menu | TEST, closing page: CLOSE DAY NOW, CLOSING CARD, TWO SHOP CHOICES. |

## 2. What we borrow, and what we do not

| Seen in | What it does | What we take |
|---|---|---|
| Plants vs. Zombies shop ([wiki](https://plantsvszombies.fandom.com/wiki/Crazy_Dave's_Twiddydinkies)) | A shop in the back of a car. It opens partway through the game, stock grows with progress, the seller chats when you idle. | A vehicle is the shop, stock grows, the seller talks a little. |
| Resident Evil 4 Merchant ([Wikipedia](https://en.wikipedia.org/wiki/Merchant_(Resident_Evil))) | The seller is the shop, known by a few catchphrases. There is a [mod to make him speak less](https://gamerant.com/resident-evil-4-mod-merchant-speak-less/). | One strong silhouette and very few lines. |
| Animal Crossing, Redd ([Nookipedia](https://nookipedia.com/wiki/Redd)) | A visiting boat with only a handful of things. | Six things, all visible at once, no scrolling. |

Not taken: a car boot, a man with a pot, any PvZ character, art, line, sound or music. Ours is a delivery van with a shutter and a barber's comb on the roof. I could not find reliable sources on the exact timing or layout of the PvZ shop, so nothing here claims to match it.

Rules from accessibility and Roblox sources that shaped this:

- Touch targets are large, apart and standing still ([Game accessibility guidelines](https://gameaccessibilityguidelines.com/full-list/); 48 dp in [Google's advice](https://support.google.com/accessibility/android/answer/7101858)). So the camera stops before anything can be tapped.
- No sudden movement for people who asked for less of it. So Reduced Motion gets a cut, not a drive.
- A cutscene camera is `Scriptable`, gets its `CFrame` every frame, and needs `Focus` updated too ([Camera guide](https://create.roblox.com/docs/workspace/camera)).
- `FieldOfView` is vertical and covers the whole screen, notches included ([Camera](https://create.roblox.com/docs/reference/engine/classes/Camera)). So it is worked out from the aspect ratio, or a tablet would lose the outer goods.
- There is a [report](https://devforum.roblox.com/t/camera-scriptable-type-not-working-properly-for-mobiletablet-players/4079118) of tweened Scriptable cameras sticking on some phones. So no tweens: position is a function of time, computed each frame. That also makes skipping trivial.

## 3. The cutscene

### Places

World studs. The shop front faces -Z; the player looks from the pavement towards -Z, so screen right is +X.

| Name | Value |
|---|---|
| Parked, `STOP` | (3.4, -0.35, -35.5), no rotation. x is minus the shutter's x, so the window is centred on x = 0. |
| Drives | along +X in the near lane, from x = -70 |
| Counter when out | reaches z = -29.35, just over the kerb |

The set uses the detailed far-side street mesh (`src/shared/meshes/TruckStreet*.luau`, generated by `tools/blender/truck_street.py`: 9,924 triangles in 2 meshes, `StreetHouses` and `StreetGlow`, with striped awnings, window frames, shutters, flower boxes, blade signs, street lamps, bunting, trees, benches, hydrants, postbox, bins, crosswalk, manhole covers, patches, and end blocks kept clear of the salon at `z <= -24`). The road, kerb, pavements, and lane dashes come from `TruckRide.set(false)` spanning `x = -72..110`. If `TruckStreet` fails to load or build, `client/Truck` falls back to `TruckRide.set(true)` plain houses. Clock stays at 13 as on the title, where the truck's window side is in shade and the light inside shows.

### First visit, 4.2 s

One continuous low hero drift approach (`0.0` to `2.3` s, no repeated driving or hard cuts while driving), followed by one cut to the shutter window (`2.3` to `4.2` s) that eases smoothly into the browse camera.

| Time | Shot | Eye | Look at | FOV | What happens |
|---|---|---|---|---|---|
| 0.0 to 2.2 | 1 The drift | `(-2, 4, -23.2)` → `(16, 4.6, -22.8)` | `(-26, 5.2, -45.5)` → `(2.5, 5.4, -35.5)` | 54 → 50 | Horn at 0.15, brake/screech at 0.65. Enters from far lane `(-46, -46.5)`, whips tail out (`yaw -0.46 rad`, front wheels counter-steer `+0.50 rad`, outward body roll `-0.055 rad`), leaves pooled rear-tire skid marks & dissipating smoke puffs, snaps dead parallel onto the kerb at 2.2 with a nose-dip settle. |
| 2.3 to 2.7 | 2 Knock, knock | `(0, 6, -22.4)` | `(0, 6.7, -31)` | 48 | Cut to the shut window. Two knocks at 2.38 and 2.54 rattle the slats 0.05 studs. |
| 2.7 to 3.4 | 3 The shutter | same | same | same | Lamp on at 2.70. Shutter sticks at 0.25 (2.70 to 2.86, clunk at 2.88), then zips up (2.92 to 3.38). Counter slides out over the last quarter. |
| 3.35 to 4.2 | 4 The goods | eases to browse from 3.38 | | | Goods hop on left to right (0.09 s apart, `GOODS = 0.85`). Fringe pops up from 3.70 to 4.20. |
| 4.2 | 5 Open | browse | browse | fitted | Keys appear, taps count. |

All four truck body corners stay on the asphalt (`z ∈ [-56.2, -30.0]`) throughout the drift. FOVs use the same width rule as browse on narrower screens.

**Browse camera.** Eye (0, 7, -22.4), look (0, 5.1, -31). Vertical FOV = `2 * atan(max(H, W / aspect) / 2 / 7.9)`. `W x H` is 18.5 x 9.6 studs (the window, its awning and Fringe with air round them), and comes down to 14.8 x 7 where a place would get under 100 pixels wide: `W = clamp(viewport width * 1.6 / 100, 14.8, 18.5)`, `H` with it. That is 66.7 on 16:9 computers and TVs, 62.6 on 21:9, 55.5 on a 667x375 phone, 76 on a 1024x768 tablet. The eye cannot back off: the salon is right behind it. All six places fit on each, with goods up to 3.2 studs high. (Until 2026-12-31 every screen had 14.8 x 7: too close on a laptop, the owner said.)

### Later visits, 2.0 s

One shot from the browse camera. The truck does a brisk angled pull-in over the last 16 studs (`0` to `0.9` s, subtle drift yaw/roll/steer, smoke and skid marks), the shutter runs up without sticking (`0.9` to `1.5` s), the goods are on by `1.95` s, Fringe pops up `1.5` to `2.0` s.

### Leaving, 1.8 s

Shutter drops (`0` to `0.35` s), goods hop back (`0` to `0.15` s), Fringe ducks (`0` to `0.2` s), horn & peel-out hiss (`0.45` s), and the truck accelerates to `34` studs/s, driving its rear bumper past `x = +31` — completely off the right edge of 16:9, 19.5:9, 4:3, and 21:9 screens. Exposed via `TruckRide.LENGTH.leave` for the exit strip-wipe overlay. Any press ends it immediately.

The solo exit calls `cover(secondsLeft)` from the truck's animation clock. In the last 0.454 seconds, eight staggered
horizontal strips slide right across the viewport. They cover the camera change, hold for 0.5 seconds and slide off in the same
order. They arrive on Quart Out and leave on Quart In; no edge band (the owner disliked it). The overlay spans the device insets. An early skip and Reduced Motion both bypass the strips.

### Other cases

| Case | What the player sees |
|---|---|
| Skip (SKIP key or double tap, from `Intro.stage(state, true)`) | Straight to the open shop. Same end state as watching it. |
| BACK to the results, then NEXT again the same evening | The truck is still there, open. 0 s. |
| Reduced Motion | A cut to the open truck. No drive, no hops, no camera move. |
| Co-op with under 20 s to the next day | The later-visit version, even the first time. The full one stays unseen for next time. |
| Meshes not ready 1.5 s after NEXT, or an error in building | The paper page, as today. |
| Day opens, salon changes, player leaves | `Truck.stop()` at once, camera back to `CameraRig`. |
| Leaving, solo | Shutter drops (0.35 s), horn, truck pulls off. 1.8 s, any press ends it, then `H.onNext`. |
| Leaving, co-op | `H.onNext` straight away. The player stays at the counter, can still buy, and sees "waiting for n/of". |

"First visit" is a new save flag, `truckSeen`, kept like `closingSeen`. It is set when the full version ends or is skipped. Existing players have not seen it, so they get the full one once.

## 4. The shop at the counter

**Goods.** One row of up to six, in the order of `Config.supplies`, centred when fewer.

- Tools: the real model, `ToolModels.build(...)`, standing on its slot.
- Chairs: the real chair through `Seat.at`, scaled to fit.
- Haircuts, capes, decorations, repairs: the picture the shop already draws (`Shop.illustrate`) on a small crate. No new art.
- Each must fit 1.9 wide, 3.2 high, 1.4 deep. `SupplyTruck.slot` has room up to 3.8, but on a wide phone anything over 3.2 runs into the top of the screen, where the bubble is.
- Price hangs under each: coral if you can pay, grey if not. Not in stock: greyed, padlock, "DAY n".

**Picking.** One path for every input: an invisible button per slot in the ScreenGui, projected from the slot, named by the item id. The camera is still, so they are only placed again when the screen size changes. No raycasts.

| Input | How |
|---|---|
| Touch | Tap an item to show BUY directly below it. NEXT DAY stays at bottom right. |
| Mouse | Hover lifts it a little, click selects. |
| Controller | `PadFocus.menu`. Left and right along the goods, down to BUY and NEXT DAY, B is BACK. No arrow keys. |

Width from one place to the next, worked out from the numbers above: about 72 px on a 667x375 phone, 100 on a 1024x768 tablet, 118 on a 1366x768 laptop. The advised minimum is 48.

**Selecting an item** adds a Roblox Highlight and replaces its price with BUY. The shop opens with nothing selected. Every
item keeps its name, description and any service tag in view. Tapping the item only selects it.

**Screen layout** keeps cash at top left, under Roblox's own keys, and on a phone under the strip of toasts too (Fringe's bubble waits while one is up). It points the speech bubble at Fringe's face. BACK sits at bottom left on desktop.
On phones with enough space under Fringe, BACK moves beside NEXT DAY to leave the first item and its BUY button clear.

**Buying** calls `H.buy(id)`, as today. The bought thing hops off, the slot shows SOLD, then the next item from `Config.supplies` hops on when the profile arrives. A purchase that changes the salon plays the existing salon show, then returns to the counter.

**Too poor.** BUY is grey but still calls `H.buy(id)`. The truck never opens a purchase prompt by itself: whatever the shared buy path does (the cash pack offer is being built there) is what happens.

**Tour.** Steps 6 and 7 point at the paper page. With the truck they go: Fringe's second line does the job. They stay when the paper page is used.

## 5. Fringe

Owner, 2026-12-31: keep the curly hair, "make him lean on the countertop looking smug, admiring/looking at his hands". Later that day: "give the dude a body", not just hair and eyes. So: a head with the `Wig_curly` heap on top and round the face, half-shut eyes, brows and a lopsided smirk; neck, shoulders, chest and belly in a violet bowling shirt with cream stripes, bare arms, and the game's floppy gloves. No nails. The chest leans over the counter's edge: farther back the goods would hide it. Fringe leans at the right end, both elbows on the counter, chin by a fist; goods stand to the left of that, and the bubble at its widest ends before the hair on the smallest phone.

The thirty-second loop in `Shared.Fringe` uses the original gloved rig; each idle plays three times before the other. For five seconds at a time he admires the glove and scratches his chin with the index pad facing in. Then he rests his palm down and taps from ring finger to index. Picking an item moves his eyes and raises a brow for 1.1 seconds while the taps continue. A sale takes over for a 1.8-second wink and thumbs-up. Reduced Motion uses still poses. See `11_fringe_poses.png`.

Speech is a bubble with a muffled murmur. One line per moment, never two in a row on repeat visits, never blocking a key.

| Moment | Lines |
|---|---|
| First visit | "I'm Fringe. It's all clean. Mostly." then "Tap something. It won't bite. I asked it." |
| Later visits | "Back again! So am I." / "Fresh stock. The truck is less fresh." / "I braked for you. The boxes didn't." |
| Sold | "Sold! Careful, it's new." / "Good pick. I was getting attached." |
| Nothing left to sell | "Nothing tonight. I just like parking here." |
| Leaving | "Same time tomorrow!" |

On a controller or with a mouse "Tap" reads "Pick". All lines need rows in `design/Localization.csv`.

## 6. Sounds

New ids in `Config.SFX`, empty until a sound is uploaded (`Sfx` is silent on an empty id):

| Id | Sound |
|---|---|
| `truck_loop` | small, slightly wheezy engine, loops |
| `truck_horn` | two short toots |
| `truck_brake` | ElevenLabs tire slide, starting 0.65 s into the arrival. Short visits play it at 1.65x. |
| `truck_select` | ElevenLabs plastic click on selection changes. Hover, stock refresh and repeat presses stay quiet. |
| `truck_knock` | two knocks on thin metal |
| `shutter_up` | slats rattling, about 0.8 s |
| `shutter_stop` | metal clunk, used for the stick and the end |
| `fringe_talk` | muffled murmur through hair, about 0.5 s |

Already in the game and reused: pop and drop for the hops, register for a sale, jingle_unlock for an unlock.

## 7. Budget on a phone

| Thing | Limit |
|---|---|
| Truck | 8,500 triangles drawn, 20 or so parts, 8 meshes (slats and wheels repeat one mesh) |
| Set | `TruckStreet` mesh (`StreetHouses` + `StreetGlow`, 9,924 tris) + 11 ground parts; fallback `TruckRide.set(true)` plain boxes (≤ 45 parts), no textures |
| Skid marks | 16 pre-allocated pairs (32 thin dark rubber segments in `Skids`), 0 allocations while moving |
| Smoke & dust | Rear-wheel `SmokeNear` / `SmokeFar` + front `Dust`, `Rate = 0`, `Emit` bursts reusing `Kit.SMOKE` / `puff` |
| Fringe | 18 parts including the curly wig. `FringeData` supplies 11 meshes, with 15 bones per glove. |
| Light | one PointLight, no shadows. Only the truck body casts one. |
| Dust | 12 particles on low |
| Our script | 1.5 ms a frame, no new Instances while the truck moves |

Targets, to be measured on a real phone: 60 draw calls for truck, set and goods together.

- Moving pieces go through one `workspace:BulkMoveTo` a frame.
- Every part has CanCollide, CanTouch and CanQuery off, Anchored on.
- Built when the results card opens, a slice a frame (`Quality.yieldSlice`), so NEXT has no hitch. Nothing exists outside the evening.
- `Truck.stop()` destroys every clone, light, sound and connection. The frozen mesh templates stay.

## 8. The contract

### Who owns what

| Part | Owner | Files |
|---|---|---|
| (a) Truck mesh | mesh builder | `src/shared/meshes/SupplyTruck.luau`, `tools/blender/supply_truck.py`, `design/art/truck/01` to `04` |
| (b) Cutscene | cutscene builder | new `src/shared/TruckRide.luau`, new `src/client/Truck.luau` |
| (c) Goods and buying | shop builder | new `src/client/TruckShop.luau` |
| (d) Wiring | one integrator, last | every existing file, see below |

(b) and (c) edit no existing file. Other people are working in HUD, HudPause, Shift, OwnerTools and the shop code, so only (d) goes there, and keeps their changes.

### (a) `src/shared/meshes/SupplyTruck.luau`

Studs. Origin on the ground under the middle, +X the way it drives, +Z the serving window. Pieces and fields as written by `tools/blender/supply_truck.py` on 2026-12-31. Read them from the module, never copy them. The data is split over `SupplyTruck.luau` and `SupplyTruck_2.luau`; load it the way the other split meshes are loaded.

| Piece | Copies | Its own origin |
|---|---|---|
| `body` | 1 | truck space |
| `glass` | 1 | truck space |
| `lights` | 1, Neon | truck space |
| `counter` | 1 | truck space, modelled slid IN |
| `wheel` | 4 | middle of the wheel, axle along Z, outside towards +Z |
| `slat` | 10 | its top edge, hangs down -Y |
| `bar` | 1 | middle of its bottom edge |
| `drum` | 1 | its axle, along X |

| Field | Meaning | Value now |
|---|---|---|
| `slots` | six `{x, y, z}`, counter OUT, left to right for the customer | x from -8.95 to -0.95, 1.6 apart, y 5, z 5.15; the right end is Fringe's |
| `slot` | room for one thing `{wide, high, deep}` | {1.54, 3.8, 1.4} |
| `counterOut` | how far the counter moves along +Z | 1.8 |
| `wheels` | four `{x, y, z, flip}`; flip = turn half round Y | |
| `wheelRadius` | | 1.5 |
| `shutter` | `{count, pitch, radius, top, bottom, x, z, bar, travel}` | {10, .47, .78, 9.75, 5, -3.4, 4.55, .35, 4.45} |
| `seller` | middle of Fringe's head | {1.9, 7.4, 4.75}, the same as in `Shared.Fringe` |
| `lamp`, `horn`, `exhaust` | light, dust and sound points | |

**Shutter.** `up` goes from 0 (shut) to 1 (open). With `s` the shutter fields:

```luau
-- a point h studs up the track: straight up to the drum's axle, then round it, inwards
local function track(s, h)
	local a = math.max(0, h - s.top) / s.radius
	return math.min(h, s.top) + s.radius * math.sin(a), s.z - s.radius + s.radius * math.cos(a)
end
-- slat i = 1 (lowest) to s.count
local h = s.bottom + s.bar + i * s.pitch + up * s.travel
local y, z = track(s, h)
local y0, z0 = track(s, h - s.pitch)
local slat = CFrame.new(s.x, y, z) * CFrame.Angles(math.atan2(z - z0, y - y0), 0, 0)
local bar = CFrame.new(s.x, s.bottom + up * s.travel, s.z)
local drum = CFrame.new(s.x, s.top, s.z - s.radius) * CFrame.Angles(-up * s.travel / s.radius, 0, 0)
```

The counter may only move while `up` is over 0.5: shut, the slats stand in its way.

### (b) `src/shared/TruckRide.luau`: numbers only

Must run in the headless checks, so no `game`, `workspace` or `Instance.new`. Takes the mesh's fields as an argument.

```luau
export type Kind = "full" | "short" | "leave"
export type Pose = {
	x: number, z: number,  -- truck origin
	yaw: number, roll: number, steer: number, drift: number,
	nod: number,     -- radians about Z
	shake: number,   -- knock, studs along Z on slats and bar
	up: number,      -- shutter 0..1
	out: number,     -- counter 0..1
	lamp: number,    -- 0..1
	goods: number,   -- seconds since the first thing hopped on, under 0 before
	seller: number,  -- Fringe 0 hidden .. 1 up
}
TruckRide.LENGTH: { full: 4.2, short: 2.0, leave: 1.8 }
TruckRide.stop(mesh): Vector3                                       -- where it parks
TruckRide.pose(mesh, kind: Kind, t: number): Pose
TruckRide.camera(kind: Kind, t: number, aspect: number, across: number): (Vector3, Vector3, number)   -- eye, look, vertical FOV; across = viewport width, pixels
TruckRide.slat(mesh, i: number, up: number): (number, number, number)                 -- y, z, turn about X
TruckRide.cues(kind: Kind): { { at: number, sfx: string } }
TruckRide.set(withHouses: boolean?): { { cf: CFrame, size: Vector3, color: Color3, material: string } }
TruckRide.selfTest(): boolean
```

`selfTest` checks: the pose at the end of `full` equals the end of `short`; the truck never rolls backwards or jumps (under 0.6 studs per 1/60 s); it stands still at 3.3; `up` ends at 1; the counter is in while `up` is under 0.5; all six slots with their room are on screen at browse for 16:9, 19.5:9 and 4:3; the set has 40 parts at most.

### (b) `src/client/Truck.luau`: the thing in the world

```luau
Truck.prepare()                                         -- start building, safe to call twice
Truck.ready(): boolean
Truck.open(kind: "full" | "short" | "still", onOpen: () -> ())   -- onOpen once, at the end or on skip
Truck.leave(onGone: () -> (), cover: ((number) -> ())?) -- seconds left on the 1.8 s exit, onGone once
Truck.update(dt: number)                                -- each frame, after CameraRig and Intro
Truck.isOpen(): boolean                                 -- parked with the shutter up
Truck.stop()                                            -- any time, any number of times
Truck.goods(): Folder                                   -- (c) parents its things here
Truck.slot(i: number): CFrame                           -- world place of slot i, counter out
Truck.goodsTime(): number                               -- Pose.goods
Truck.say(moment: "first" | "again" | "sold" | "empty" | "bye"): string   -- picks the line, plays the murmur, returns the text for the bubble
Truck.lookAt(point: Vector3?)                           -- what is picked: Fringe spares it a look
```

- Sets `CameraType`, `CFrame`, `Focus` and `FieldOfView`. Puts back what it found on stop.
- `update` does nothing while `Upgrade.showing()` or `Intro.active()`. Afterwards it simply takes the camera again.
- Hides the HUD with `Intro.stage(state, true)` during `full` and `short`, and undoes it before `onOpen`.
- `stop` before `onOpen` means `onOpen` is never called.
- Names in the world: Folder `SupplyTruck` in workspace, with `Body`, `Glass`, `Lights`, `Counter`, `Wheel1` to `Wheel4`, `Slat1` to `Slat10`, `Bar`, `Drum`, `Fringe`, Folder `Goods`, Folder `Set`.

### (c) `src/client/TruckShop.luau`: goods and keys

```luau
TruckShop.build(parent: GuiObject, H, hooks: { back: () -> (), next: () -> () })
TruckShop.show(profile)                                 -- from Truck.open's onOpen
TruckShop.stock(profile)                                -- put the things on their slots; call before Truck.open
TruckShop.refresh(profile)                              -- after a purchase; compares by id
TruckShop.waiting(text: string?)                        -- "waiting for 1/3"
TruckShop.update(dt: number)                            -- hops, selection, after Truck.update
TruckShop.hide()
TruckShop.stop()                                        -- hide, destroy goods
TruckShop.selected(): string?                           -- item id
```

- Names in the gui: Frame `TruckShop`, slot buttons named by item id, `Info`, `Buy`, `Back`, `Next`, `Cash`, `Line`.
- Calls only `H.buy(id)` to buy. No server calls, no Marketplace calls.
- After a purchase the pad selection stays on a thing on the counter, or goes to `Next` if none is left.

### (d) Wiring

| File | Change |
|---|---|
| `HudDay.luau` | Page 1 opens: `Truck.prepare()` and `TruckShop.stock`. NEXT: truck if ready, else `supplies()`. DayCard stays enabled but empty with a clear shade, `Truck` attribute and `H.marker("truck")` set at `onOpen`, so the Starter Pack and analytics still fire and never over the cutscene. Skip tour steps 6 and 7. |
| `HUD.luau` | Close and refresh call `TruckShop.stop`/`refresh` and `Truck.stop`; `HUD.ready` and `HUD.dayOpening` feed `TruckShop.waiting`. |
| `init.client.luau` | `Truck.update` and `TruckShop.update` in the render step after `Intro.update`, before `Upgrade.update`. |
| `Save.luau`, `Shift.luau`, `Slots.luau` | `truckSeen`, everywhere `closingSeen` is. |
| `Config.luau` | the seven sound ids |
| `HudPause.luau`, `OwnerTools.luau` | TEST, closing page: TRUCK FIRST VISIT, TRUCK AGAIN |
| `design/Localization.csv` | every new line and key |
| `check.ps1`, `selftest.luau`, `phone.luau`, `controller.luau` | run `TruckRide.selfTest`; the existing page 2 checks run on the paper page and again on the truck |
| `design/ARCHITECTURE.md` | three new modules |

### Order

(a) is under way. (b) and (c) can start together now: `TruckRide` first, since (c) needs only `Truck.slot` and `Truck.goods`, which a plain box can stand in for. Then (d).

### Done when

- Full, short, skip at any second, Reduced Motion, BACK and NEXT again, and the paper fallback all end in a shop that sells.
- Two players: one buys and waits, the other presses NEXT DAY; the day opens for both with the camera back in the salon.
- Nothing named `SupplyTruck` is left in workspace once the day is open.
- Buying works with touch, mouse and controller, including a chair (salon show and back) and a thing you cannot afford.
- Frame time checked on a real phone.

## 9. Open choices for the owner

| Choice | Recommended | Other way |
|---|---|---|
| The seller | Fringe, the talking heap of hair | another name, or an empty truck with signs |
| Light | daytime, like the title | dusk. Prettier light from the window, but the clock has to be changed and put back. |
| Buying a chair or decoration | cut to the salon show at once, as today | save the shows until after NEXT DAY |
| Later visits | 2.0 s | 0 s, truck already parked |
| Sounds | seven new ones, made and uploaded before release | ship silent at first |

## Mesh

Built 2026-12-31 by the mesh builder. Section 8 (a) has the pieces and fields; this adds sizes, costs and warnings.

- Data: `src/shared/meshes/SupplyTruck.luau` and `SupplyTruck_2.luau`, generated by `tools/blender/supply_truck.py`. Its first block holds every measurement. Command: `blender -b --factory-startup --python-exit-code 1 -P tools/blender/supply_truck.py`.
- Pictures: `python design/art/truck/sheet.py` draws `01` to `04` (before the mesh), `python tools/blender/render_supply_truck.py` draws `05` to `07` from the finished module, through the game's decoder and the shutter formula of section 8.

| Size, studs | |
|---|---|
| Body | 23 long (x -11.5 to 11.5), 9 wide, roof at 12, comb teeth at 15.2 |
| With everything on | x -11.9 to 12.1, z -5.6 (mirror) to 6.4 (valance) |
| Opening | x -10 to 3.2, counter top y 5, bar's underside at 9.45 when open |
| Axles | x -7.2 and 7.4, wheel radius 1.5 |

| Piece | Triangles | Copies | Drawn |
|---|---|---|---|
| `body` | 5,382 | 1 | 5,382 |
| `wheel` | 440 | 4 | 1,760 |
| `counter` | 260 | 1 | 260 |
| `slat` | 20 | 10 | 200 |
| `lights` | 184 | 1 | 184 |
| `glass` | 148 | 1 | 148 |
| `drum` | 132 | 1 | 132 |
| `bar` | 92 | 1 | 92 |
| All | 6,658 stored | 20 parts, 8 meshes | 8,158 |

- Vertex colours only, no textures or uploads. SmoothPlastic, `lights` Neon. `glass` is opaque on purpose: no transparent layers on phones.
- The rolled-up shutter hangs down to y 8.9, a little behind the goods. Hence `slot` 3.8 high, not up to the opening's top.
- Goods within `slot` also clear the shut slats and the drum while the counter is in, so they can ride along on it. Fringe cannot be up then: leaning on the counter needs it out.
- Fringe: `tools/blender/fringe.py` makes `src/shared/meshes/FringeData.luau`; `python tools/blender/render_truck_ride.py` draws the poses, `11_fringe_poses.png`.
- The body rocks about (0, 2.5, 0) in the pictures: up to 1.5 degrees back, 2.5 degrees nose down. Wheels stay on the road.
- The inside is painted, not lit. It wants the PointLight at `lamp`.
- "FLOPPY GOODS" on the comb is part of the mesh and is not translated, like the salon's own signs.
