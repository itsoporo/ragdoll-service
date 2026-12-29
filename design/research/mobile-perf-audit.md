# Mobile performance audit, 2026-12-29

Base `f502838`. **The first things to test on a phone are the first customer, four stylists
touching one face, and repeated customer and salon changes.** The clearest issue found offline
was an entire customer retained after each replacement. Idle server ticking was comparatively cheap.

## How to read the measurements

Run `powershell -ExecutionPolicy Bypass -File tools/analysis/check.ps1` and
`python tools/analysis/mobile_perf.py` from the repo root. The latter uses the pose renderer's
Luau 0.751 CLI (`-O2 --codegen`), selftest datatype shims and real data modules. Times below are
elapsed milliseconds on a shared Windows host. Vector3, Color3 and CFrame are tables in this runner.
Engine calls, yields, uploads, rendering and network time are absent. Relative timings are noisy
and **cannot predict phone frame time, FPS, Roblox memory or join time**. Counts are more portable.
The seed is 328, with the selftest RNG and tutorial order. Unless marked otherwise, times are medians.

## Findings checked before and after

* **Customer retention.** `Reactions` kept a weak-key table whose values pointed back to the
  keys. The real module on 100 consecutive test views retained **99 of 99 retired views** after
  two full collections. Keeping the state on the view retired all 99 and preserved the current
  callback. In a real textured view, just the buffers on `Skin` total 1,835,008 bytes
  (512² RGBA and twelve 256² byte planes). That implies **17.5 MiB of buffer capacity per ten
  retained customers**, before any geometry. The test measured reachability, not device memory.
* **Remote gloves.** Six packets arriving during a simulated yielding mesh build made 12 gloves
  and left 10 models undisposed after removal. Now they make two and leave zero. Packets during
  construction update the pending pose. Leaving a crew or salon cancels even a half-built pair.
  The model and the separately owned EditableMesh are destroyed. A second test cancels during the
  right glove build. Normal idle timeout is still 60 seconds.
* **Decode.** Across 68 sets (171,418 vertices, 211,622 triangles, 5,040,928 binary bytes before
  base64), 163,986 vertices carry one full influence. Sharing immutable entries leaves 7,601
  distinct skin records. **491,451 table allocations avoided** if each set is decoded once.
  A one-off comparison to the base matched every bone ID and weight. The game loads subsets,
  and can decode some sets more than once. This total is neither join work nor resident memory.
* **Cutting.** `Hair:hit` used to interpolate every midpoint and even every endpoint per ray.
  `_draw` now records both in ray order. Mid-tier Tilly trades 848 vector slots for 848 fewer
  interpolations per cutting ray. In alternating old/new trials the same mid-tier ray took
  5.69 / 3.64 ms. The check compares a ray against the uncached calculation before and during
  a press, and checks that cropped strands cannot be hit.
* **Server fan-out.** `Room.viewers` scanned every connected viewer and created a list per packet.
  The per-salon frozen list is now replaced only when viewers change. At 1 / 16 / 64 solo
  salons, 50,000 lookups took 9.71 / 18.50 / 52.94 ms before and 1.60 / 1.67 / 1.74 ms after.
  Delivery still scales with the actual audience. The test covers repeated sync, leaving, and
  sending two watchers home while iterating the old list. Leaving also clears the ready flag.

For the comparisons, the old and new functions ran alternately in one VM, 13 trials per
audience size, 25 trials of ten hair rays and 15 fresh-key decodes per set. The heap columns
are independent CLI runs after two collections, with the raw module already loaded.

| Decode | Before / after ms | Before / after KiB retained |
| --- | ---: | ---: |
| Shop1 | 133.7 / 102.2 | 7,319 / 5,313 |
| HeadData | 126.7 / 117.7 | 6,228 / 5,288 |
| PropDataDecor | 402.5 / 368.6 | 19,370 / 14,506 |

## Work on the client

**Arrival.** The Rojo binary build was about 5.86 MiB. Shared and client Luau sources were
10,500,879 bytes, including 6,975,251 bytes under meshes (2,094,376 for jewellery).
These are file sizes. Measure actual replication on a cold client. The server decodes the base
head once. The client caches head, body, cape and right glove data, mirrors the glove and builds
two hands before requesting sync. Shop, prop, tool and jewellery decodes use temporary keys.
The 28,439 triangles of PropDataDecor belong to a set split into pieces, never one editable.

In a separate run, warm-base morphing took 321 ms, Skin.new 469 ms and mid hair 202 ms of
shim work. They run once per build, including on a return from spectating. The 4 ms yield
budget only applies between checkpoints. Initial head, hand, body and cape decodes do not pass
a pause function. MeshBuilder's attribute arrays, face remapping, per-vertex bone assignments,
compaction, freezing and part creation also need device traces. Do not sum these CLI times into
a loading screen estimate.

**Join delays in code.** Save.load normally performs two sequential UpdateAsync calls (account
then slot), plus an adoption write on first migration. Presence, slot contention and retries can
extend that path. Sync waits up to 15 s per attempt with five client attempts. New empty seats
wait at least 3 s from entry, sampled at 0.25 s intervals. An immediate Play then needs the
6.6 s walk, roughly 9.6–9.85 s from entry under ideal scheduling. If already queued at Play,
the walk takes 8.2 s from Play. The skippable 5.2 s camera flight overlaps walking. Skipping
the camera does not skip the server gate. These are configured delays, not measured latency.

**Frame work.** Touch starts at mid, can drop to low after the quiet period and five slow seconds.
Hair geometry and the soft lattice are chosen at construction. A tier drop does not rebuild them.
At 30 FPS a focused head normally runs four 120 Hz steps (caps 8 mid, 5 low). Other mid chairs
trigger after 50 ms accumulated, resetting to zero, so about 15 Hz at a steady 30 FPS, with two
steps and no jelly. Low freezes seated offscreen chairs. Walking and street views have exceptions.

| Workload | Measured in the runner |
| --- | --- |
| Single stool, classic regular build, towel, fixed chest, 300 frames at 30 Hz | Body pose p50/p95 idle 3.37/8.33 ms, annoyed 8.68/25.31 ms. Cloth idle 1.75/4.24 ms, annoyed 0.028/3.37 ms. |
| Cape | 33 nodes, 302 collision samples, 66 links, at most three solve rounds. Awake 226/300 idle frames and 52/300 annoyed. Resting is not always asleep. |
| Jelly, no pore graft | 723 coarse vs 2,959 fine nodes. Both blend 1,868 slots and submit 2,957 positions and 2,957 normals in two batches per active write. Sleep bypasses this. |
| Hands | One stationary pair, 30 rig bones and 10 sleeve links in this pose, p50/p95 2.19/4.75 ms. Up to 24 links per hand, four 120 Hz steps at 30 FPS, plus tool and jewellery work. Four stylists can keep eight hands on one chair. |
| Street | Tier 1 before repairs has 198 parts, two leaves and 40 picture parts. Street.parts took 0.72 ms to generate the list. The 18 sprites have 3,525,504 raw RGBA bytes (2,638,080 without dirt on low). Touch skips optional queue extras. Doors move only when opening or closing. Check the real waiting customer's full simulation, the pole, rebuilds and imagery during the title and reveal. |

| Tilly's hair | Vertices / triangles | Strands / ray samples | Idle update ms | Redraw first 8 cells, entries across 3 batches |
| --- | ---: | ---: | ---: | ---: |
| High | 9,170 / 14,924 | 70 / 1,680 | 0.007 | 273 |
| Mid | 3,969 / 6,084 | 53 / 848 | 0.011 | 135 |
| Low | 1,729 / 2,390 | 45 / 540 | 0.011 | 133 |

Aiming also calls RaycastLocal 2–4 times on the 11,542-triangle query head. The strand scan is
only for cutting tools. A guide change, a press, moving fringe and clipping debris are separate
from idle. Test dirty skin composites and active jelly together, especially while several hands
hold or touch a face.

## Editable headroom

[EditableMesh](https://create.roblox.com/docs/reference/engine/classes/EditableMesh) limits one
mesh to 60,000 vertices and 20,000 triangles. [AssetService](https://create.roblox.com/docs/reference/engine/classes/AssetService)
can return nil on device-specific budget exhaustion. The old anecdotal eight-object figure is
not a supported capacity estimate. [EditableImage](https://create.roblox.com/docs/reference/engine/classes/EditableImage)
can display only one image update per frame. Studio's unrestricted editable budget cannot validate a phone.

**Estimated steady live objects** assuming successful compact and freeze, no transient builds,
ordinary brows, no leavers, and fully modelled gloves. Count two editable gloves per stylist seen
(local pair retained even as a spectator), plus three meshes per full customer (query, jelly,
hair) and one 512² image. The rendered skull, resting face, cape, body and sleeves normally freeze.

| Scenario | Meshes | Skin images |
| --- | ---: | ---: |
| Solo tutorial including glow | 6 | 1 |
| Four players, co-op, one ordinary customer | 11 | 1 |
| Four players, shop, three ordinary customers | 17 | 3 |
| Spectator of the last case, own pair retained | 19 | 3 |

Add up to two live brow meshes per customer. During compaction both copies can coexist, failed
freezes can retain editables, and temporary art, prop and tool builds overlap. The first failed
customer build can free extras and leavers, then limit rendering to one chair and finally omit
jelly and use part substitutes for skin or hair. The query head is still required. Log each failure
and verify the fourth-attempt stuck path, especially with partners still consuming glove memory.

**Lifetime review.** Salon entry destroys both seated and departing views. A customer build
finishing against obsolete info also destroys its result. CustomerView disconnects PreSimulation
and releases its skin, hair/glow, brows, query and editable pieces. World and its listeners are
session-wide. Body templates reset at 12 shapes, skin scratch buffers at 32 sizes (at most
64 KiB each), and jewellery templates persist by design and side. The latter can keep a live
editable after a failed freeze. Check memory after cycling through *different* jewellery as
well as repeating the same set. The reachability tests do not exercise engine-owned references,
async freeze failures or delayed replication.

## Server scaling

One-off test with the selftest virtual scheduler, real Shift, Room and Reactions, replacing the
stub head with decoded HeadData. Joined and pressed Play, advanced 15 seconds, cleared fake
outboxes, measured 120 idle simulation seconds, cleared outboxes, quit everybody and advanced
15 more seconds. Three runs after warm-up. Heap excludes the already loaded head. Fake players
and scheduler overhead are included. No rendering, network serialization, real saves or backend calls.

| Players / salons / seats | Above warm baseline at 15 s | Median ms per simulated second | After quit and collection |
| --- | ---: | ---: | ---: |
| 1 / 1 / 1 | 198–199 KiB | 0.037 | 2 KiB |
| 4 / 1 / 3 | 597–598 KiB | 0.064 | 2–3 KiB |
| 16 / 16 / 16 | 3,165–3,166 KiB | 0.236 | 6–7 KiB |
| 64 / 64 / 64 | 12,658–12,662 KiB | 0.794 | 20–24 KiB |

For a separate ten-second active run, each player sent 20 fake 46-byte hand buffers and five
single-cell cuts per second to chair 1. Median elapsed ms per simulated second over three runs
were **0.190** for one solo player, **0.874** for four in one shop, **2.107** for 16 solo and
**14.493** for 64 solo. This includes the test driver, coroutine dispatch and recording messages.
The shared shop delivered 2,400 hand relays and 800 op echoes in ten seconds. The 64 solo rooms
delivered zero hand relays and 3,200 op echoes. Client prediction still sends packets when alone.

The separately sampled tutorial state averaged 184.7 KiB per occupied chair. State.new took
15.67 ms, snapshot 0.019 ms, restore 13.98 ms, score 0.099 ms in the shims. Empty solo
player plus salon cost about 6–7 KiB in the fake server. Scale tests are synthetic, not a
recommendation for server capacity. Tick scans three slots per salon at 4 Hz. Reactions scans
occupied chairs at 10 Hz unless paused. Mood sends roughly once per occupied chair per second.
Save renewal is every 60 s per player, with a five-second badge check.

Two-hand payload is 46 bytes, or 52 with a hold. At the 20 Hz **upper bound** that is 920–1,040
bytes/s per sending player, before transport, user ID and other remotes. Four moving players
generate up to 80 incoming and 240 outgoing hand packets/s without watchers (11,040–12,480
outgoing payload bytes/s). Each watcher adds up to 80 deliveries/s. Unchanged poses are suppressed
except for grip refreshes. The client resets the send accumulator, so 30 FPS normally gives 15 Hz.
Ops have separate validation, a 40/s token refill per player and an echo to the sender.

## Phone and published-server pass

1. On a 3–4 GB Android and a mid-range control, repeat cold and warm joins. Record connection,
   sync, enter, title, Play, walk, first visible customer and first accepted cut separately.
   Capture 90-frame MicroProfiler windows at arrival and at the busiest strokes. Report p50,
   p95 and worst frame, CPU/GPU split, memory peak and time above 33.3 ms.
2. Compare idle, annoyed, held face, foam, cutting, fringe, blowing and a full reveal. Use the
   existing CustomerView and SoftBody scopes. In a profiling build split BodyPose, Cloth,
   Hair.hit/refresh, Skin bake/composite, Hands, decode and mesh creation. Track GPU wait,
   draw calls, shadows and upload latency separately.
3. Compare one chair, three chairs, four-player co-op and spectating. Count create, compact,
   freeze, nil, fallback and destroy events by kind. Switch salons mid-build. Repeat 30
   customers and 20 watch/return cycles and compare settled heap, unparented models, active
   connections and live editable counts to the warmed baseline. Check the phone after thermal soak.
4. On a published test server capture simultaneous arrivals, sustained cuts and hand traffic,
   watcher fan-out and the renewal minute. Check actual bytes/s, server frame spikes, request
   budgets, throttles and lock wait time. No live test or publishing was done for this audit.
