# Roadmap and status (read this first when resuming)

**Autonomous run:** started 2026-12-23 ~02:20 local, ends **2026-12-24 02:20 local**. A T3 scheduled task
("Floppy salon heartbeat") wakes the thread; delete it when the run ends or the work is finished.
Use **Opus subagents** for implementation. Commit after every finished piece on branch `salon-game`
(never push). Do not publish the place, upload assets or change permissions without the user.

## The brief (user's words, condensed; every item must end up in the game)
- Two floppy ragdoll hands; skinned-mesh customers you can bump and slap, but they are customers to serve.
- **Soft-body face** (if possible): dents, ripples, pinch and stretch.
- Orders like Papa's Sushiria: haircuts with interesting fades, skincare (suction pores, moisturizer, pop
  pimples, mask), massage, makeup, water when thirsty. Better work = better rating; hitting them lowers it.
- Modelled mouth with teeth that you can do something interesting with.
- Complete makeovers, very satisfying ASMR (ElevenLabs sfx, in `audio/`).
- Station around you; rotate to reach everything (Job Simulator style).
- Upgrade the shop: haircuts first, then pimples, masks, and more services.
- **The building itself progresses from a dirty, run-down shop to a clean, expensive, decorated one**
  (decorations matter).
- Online co-op. PC first, **must be playable on mobile**.
- A technology showcase for Roblox: optimised and surprising.
- References: cartoon-goo close-up skincare game; Job Simulator.
- Process: all-side view, exploded view, key poses before meshes; lean on IK.
- **UI matters. No slop. Make it unique.**
- When it seems finished: **run a council with several AI models** on whether it is fun, repeatable,
  intuitive and unique, and act on the verdict.

## Usage
User (02:35): the session limit reset; put it to full use by 7 AM on 2026-12-23 (limit resets 07:10).
Run many Opus agents in parallel on real work (no padding), each owning separate files; one Studio user at a
time. If the limit is hit, work resumes after 07:10 from this file.

## Decisions
Mild maturity rating (cartoon goo, no blood/needles). Meshes built at runtime with EditableMesh from Blender
exports (no uploads). Contract: `ARCHITECTURE.md`. Rig: `rig.json`. Glove has thumb + 3 fingers.

## Phases
- [x] 1. Research, design sheets, sfx, server/shared, customer view, player side (all committed, unplayed)
- [x] 2. Meshes: HeadData, HandData, MeshData, MeshBuilder (committed; verified in Edit mode, not in play)
  Studio queue after meshes: shop agent -> soft-body test -> integration playtest.
- [x] 2b. Shop progression dirty -> luxury + buyable decor (done, seen in play)
- [x] 3. Integration playtest on PC: whole loop, every tool, every service; fix until clean
- [x] 4. UI redesign: own art direction, mockups first, then build; phone layout included
- [x] 5. Game feel: hands, wobble, camera, ASMR feedback, tool behaviour, first 60 seconds
- [x] 6. Depth and hooks: before/after reveal, teeth play, regulars who remember you, collection book,
      daily goals, leaderboards, hand/tool cosmetics
- [x] 7. Mobile pass (Device Simulator) and performance (MicroProfiler), steady hands default on touch; real phone still open
- [x] 8. Code review: remote validation, co-op sync, data safety (2-client test)
- [x] 8b. Launch kit in `launch/` (research/growth.md): icon + thumbnails from real Studio renders (no thumbnail = no Home
      recommendations), title, description; laugh within 60 s, finished makeover within 3 min
- [x] 9. AI council (several providers): fun / repeatable / intuitive / unique, with screenshots
- [x] 10. Act on council findings, re-test, repeat 9 while time remains and findings are material

## Blocked on the user
Publish the place; allow Mesh/Image APIs; grant asset:read/write + upload folder (then upload `audio/` and
fill `Config.SFX`); click Connect in the Rojo plugin if live sync is wanted (server: port 34878).

## Studio
Only the instance holding this project (local `ragdoll-service.rbxlx` or the user's new place). Never touch
other open places. One agent uses Studio at a time.

## Log
- Security review committed (f9c8918). BEFORE ANY RELEASE: confirm the playtest's DEBUG_Salon hook is gone
  from Shift.luau. Open: no cross-server session lock.
- 02:58 Shop tiers, services, hands, meta, reactions, economy, soft body committed. Running: integration
  playtest (owns Studio), UI build, customer variety.
- Soft-body face built (client/SoftBody.luau), unplayed. Integration: run the probe at the end of the file
  FIRST (do vertex edits show on a skinned mesh?); sync stretch/poke to co-op players.
- Meta layer built (regulars, book, goals, boards, cosmetics), unplayed. Integration: show cosmetics on
  other players' hands (MetaEquip attribute); remember regulars who walk out.
- Fight-back reactions built (unplayed). Integration: merge its grudge list with Meta regulars; add a sneeze sfx.
- Economy retune done. Franchise reset does not trigger the renovation yet (integration pass).
- Perf research (research/mobile-perf.md): possible cap on runtime meshes per client (unconfirmed, TEST);
  full editable head only on the chair in view, static elsewhere; pcall create calls in Hair/Skin; quality
  tiers. Do as its own pass once CustomerView stops being edited.
- Audio: 75 files (41 new music/jingles/voices). For integration: wire jingles and voice variants to events.
- 02:20 Plan written; mesh agent resumed after a server restart.
- 02:35 Static integration review done (startup crash, finish-drops-strokes and others fixed). For phase 3:
  accidental slaps after turn/Tab; touch drag + USE; reach upper teeth; chair seat does not rotate visibly;
  co-op tool unlocks use only your own purchases.
- 04:25-07:22 Run paused on the usage limit, then resumed.
- Round 1 playtest (desktop + iPhone emulator): the whole loop runs (title, tutorial, customers, results cover,
  catalogue, decor, renovation, shift card). Fixed: toothbrush could not reach the mouth, blackheads hidden under
  the nose, fist hid fine work (ghost glove), washed-out low tier, cover lost its hair at the memory cap, till
  showed menu price and summed stars, catalogue off-screen, phone HUD overlaps (rail/BOOK, note on the face,
  Tools row on the ticket, combs over SPIN, long ticket over TURN, wheel cut off), swatches 6-7 untappable.
  Open: eyeshadow/moisturiser rarely land, rushed tutorial pays $0, garage tier drab, transient washout during
  massage, phone catalogue unverified (MCP cannot tap under the top bar), co-op and slap knock-offs untested.
  Score row 1 in SCORECARD.
- Round 2 fixes (played; row 2 in SCORECARD, contract notes at the end of ARCHITECTURE): every service completable, work visible,
  washout explained (engine quality drop) and re-lit, clay hair, capes, live title, gated tutorial, till shows the next unlock,
  guided first use, Gertrude third + bookings, one touch scheme, phone HUD slimmed, BOOK usable on phones, three chairs fit the
  phone mesh budget, slaps connect, soft-body face confirmed (real vertex edits, 0.52 stud nose pull), first co-op test (3 clients;
  fixed a late joiner missing a chair). Open: council item E (two-service finale kept in the Book), real phone + real fingers,
  sound (needs uploads), next-day booking in play, two-thumb layout and phone catalogue not looked at, mouth-corner slivers,
  early goals pay a lot ($340 after one perfect Gertrude visit: check pacing).
- Round 3 (played; row 3 in SCORECARD, contract notes at the end of ARCHITECTURE): Gertrude's two-service finale with a before/after
  cover wall in the Book; goals pay by shop tier and later unlocks cost more (pacing sim in selftest); eyeshadow in the swatch's
  colour with glasses off; pimples and massage reach 100 and pay off (lens splat, jelly, handprints); clean lips, moustaches and
  masks; clay hair without lone thorns; two-row tool tray; no gloves on the title and cover. Code review fixes: Tilly always
  finishable, op sequence for late joiners (3 clients, identical state), profile session lock, server-side work caps, co-op bell rule.
  Open: real phone + real fingers, sound (needs uploads), live DataStore session lock, a flopped finale in play, co-op saving of the
  finale cover, tiny white slivers at closed lid corners.
- 09:45 Rounds 1-3 and two council reviews done. Still open: 7 (MicroProfiler pass), 8b (launch kit), 9/10 (council on round 3, act on it).
- Performance: touching a face cost 51 ms a frame, now 17 ms (desktop, 3 chairs; head split into still skinned parts and a jelly shell).
  iPhone 17 Pro emulator, top salon: 18 ms average, render CPU 5.8 ms. Round 3 council findings fixed and seen in play (hair, covers,
  third-place finale, eyeshadow, glasses, book, HUD overlaps, pimple pop). Launch kit written: `launch/launch.md`. Open: title screen says
  RAGDOLL SERVICE while the kit suggests Floppy Salon (owner decides), real phone, sound ids, save lock on live data stores.
- 10:35 Performance (about 50 ms -> 16.7 ms desktop, 3 chairs), server fixes (d9e8e77) and launch kit (launch/) done at 153107a. Running final council on this state. Owner decision open: name (RAGDOLL SERVICE vs Floppy Salon).
- Final council round, seen in Studio: a save that fails on exit keeps trying while the server lives, and a live server never falls back
  to memory only; phones short of mesh memory draw one chair, then stand-in parts, then stop seating (failures forced); white foam;
  launch.md corrected; new icon and three thumbnails; co-op bell rule told up front; HUD fits narrow windows; moustaches sit on the skin.
  Franchise neighbourhoods merged (800c798) and played at level 1; customers whose order the new salon cannot do now leave. The economy
  sim does not cover the franchise tip rules (at most about 1.7x the usual pay). Open: real phone and fingers, sound, live data stores,
  a device really out of memory, name (owner decides).
- Art pass, seen in Studio: hair is one sculpted cartoon shape per style (sheet `png/06_hair.png`) instead of blobs, cuts and scoring as
  before; full beards bend with the jaw; the phone slip with six services stays above the turn keys; new launch pictures and `png/play/r6-*`.
  Desktop, 3 chairs: still 16.7 ms a frame, a hair build 16.0 -> 14.6 ms, one clipper stroke 0.08 -> 0.18 ms, about 6600 triangles a head
  (was 2700 to 5000). All styles built at every tier without a failure. Open: the new hair on a real phone and in co-op.
- Merged the pre-publish fixes (c00ed15: save lease, leaderboards, orders, co-op bell rule) and checked in Studio: clean boot, two whole shifts,
  the longer bell toast fits on the phone emulator.
- Last polish, seen in Studio (shots `png/play/r7-*`): two phones short of memory at different chairs both count as stuck (selftest); a head rub
  reaches in from above, not across the face; the results cover takes off foam and mask, score unchanged; phone HUD: labels and stamp off the
  drawings, tool tray along the bottom, chips only for the other chairs. New icon with clippers and new thumbnails. Not a bug: quotes that did
  not match the ticket and the odd bell toasts in the r6 shots came from forced test orders (25,200 generated orders, no mismatch).
- Autonomous run closed 2026-12-23. Every phase done, last code review had no must-fix. Left for the owner: play it, publish (launch/launch.md), audio upload, save test on a private server, real phone, name. Scores below 8 (fun, visuals, thumbnail appeal) need a human playtest before more work.
- Round 8, owner feedback (2026-12-23): UI blur fixed (tilted paper and small outlined text), logo, brighter garage, mouth, hair as strands, customer
  voices merged; then a tool panel with keys, a picture-first order slip that shows the tools and which is next, clickable guard cards, a hand that
  rests with the cursor, no hair smear at shaved edges. Seen in Studio; the slip only with made-up orders, because the open place has mesh editing
  off (no customers there until Allow Mesh / Image APIs is on). Open: one whole customer with the new slip, real phone, how the voices sound.

## Paused 2026-12-24 (pick up here)
The user stopped work for now. Code is committed through 7ec540f and saved to Roblox (version 61). Not published.
- **Needs the user:** restart Studio (Play stuck on "Start play hasn't finished yet"), publish with Alt+P, set server size to 3
  (three chairs).
- **Not yet tried in play:** grab on click, glove see-through over pimples, brush, sweep lesson after the cut, side-swing damping,
  W/S tilt, cordless clippers, ticket-only tool panel, arm fade, co-op, touch and gamepad.
- **Unanswered:** the end of "theres still no..."; whether "the class is too close to the face" meant the glove.
- **Council round 1 (Opus + Fable), not done:** real cheap phone and the publishing/Mesh API requirements (release blocker to
  check); a hook in the first 60 seconds (pimple or nose strip on the first customer); unlock ladder earlier (clippers day 11,
  makeup 23, teeth 20); two players on one head; a recordable reveal moment; a payoff for slapping; daily return and
  notifications; Robux cosmetics (user approves products first); cut same-job rungs; one name; in-engine thumbnails;
  goal/streak payouts missing from the card; leaderboards trust the client.
