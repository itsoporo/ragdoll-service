# Game feel research: tactile satisfaction and funny clumsiness (mouse + touch)

Written 2026-12-23 for roadmap phase 5 ("Game feel"). Part 1 collects sourced findings. Part 2 measures the current
code and audio. Part 3 is the juice sheet: one row per tool, with values mapped to files. Confidence tags:
**[P]** checked at a primary source (docs, source code, paper, developer's own write-up), **[S]** secondary source,
**[U]** unverified or practitioner opinion. Spring maths uses mass 1, ω = 2πf, k = ω², c = 2ζω.

---

## Part 1. Findings

### 1.1 Timing and latency budgets
| Finding | Number | Src |
|---|---|---|
| "Instant" threshold for a response | 100 ms; 1 s keeps flow; 10 s loses attention | [P] Nielsen |
| Dragging performance on touch degrades above | ~25 ms end-to-end (commercial devices measured up to 125 ms) | [S] Jota et al. CHI 2013 |
| Drag JND against a 1 ms reference | 2.4–11.4 ms, mean 6 ms (taps tolerate far more, ~69 ms) | [S] Ng et al. UIST 2012 |
| Action-to-sound JND | ~49 ms; players tolerate ~40 ± 20 ms AV offset | [P] Regensburg JND paper; AES |
| Sound must start with the visual; slow pick-up sounds "felt laggy" (Unpacking pick-up animation is 1 frame) | keep transient < 30–50 ms after the visual | [P] Unpacking GDC 2022 write-up |
| Material motion durations | 50–200 ms small, 250–400 ms medium; >400 ms feels slow; mobile ~300 ms, enter 225 / exit 195 ms | [P] Material 1 + 3 |

**Rule that falls out:** anticipation must never sit between input and effect. Put it in the *hover*
(highlight, hover pose, tool lifts), and put the payoff on the same frame as the click/touch.

### 1.2 Hitstop, shake, squash (impact grammar)
| Finding | Number | Src |
|---|---|---|
| Smash Ultimate hitstop | frames = ⌊(dmg×0.65+6)×mult⌋, so a 10% hit gets 12 f (200 ms); cap 30 f (500 ms) | [P] SmashWiki datamine |
| Hitstop is a "body vibrates in place" moment, not a dead freeze: grounded victims shake sideways, airborne vertically; 4 f blend into hurt pose | — | [S] Sakurai Famitsu col. 490 (fan translation) |
| Juicy Breakout (Jonasson & Purho) freeze slider | 0–320 ms freeze, 0–160 ms fade in/out, time scale 0–1 during freeze | [P] grapefrukt/juicy-breakout source |
| Juicy Breakout jelly on hit | scale to 1.2 in 50 ms, elastic back over 600 ms, Y axis delayed 50 ms | [P] same |
| Juicy Breakout stretch | +30% along motion, −20% across, clamp 0.85–1.35 | [P] same |
| Juicy Breakout particle counts | impact 5 (90° cone), shatter 5 (45°), paddle 20 confetti, trail 30 | [P] same |
| Trauma camera shake (Eiserloh GDC 2016) | trauma 0–1, shake = trauma² (or ³), offset = max × shake × **noise**(t), not random per frame | [S] via Bevy/Godot implementations |
| Bevy reference values | +0.4 trauma/hit, decay 0.5/s, max 10°, max 20 px, noise speed 20 | [P] Bevy example |
| Godot recipe | decay 0.8/s, max roll 0.1 rad, power 2–3 | [P] KidsCanCode |

### 1.3 Springs (wobble that reads as "alive" vs "sloppy")
| Reference | Values | ≈ f / ζ | Src |
|---|---|---|---|
| SwiftUI `.spring()` | response 0.5, damping 0.825 | 2 Hz / 0.83 | [P] Apple |
| SwiftUI default (iOS 17) | response 0.55, damping 1.0 | 1.8 Hz / 1.0 | [P] Apple |
| react-spring default | tension 170, friction 26 | 2.1 Hz / 1.0 | [P] react-spring |
| Material 3 spatial | stiffness 700 (fast 1400, slow 300), damping 0.9 | 4.2 Hz / 0.9 | [P] MDC Android |
| Holden "Spring-It-On" | damping = 4 ln2 / halflife; critically damped lag = halflife/ln2 | — | [P] theorangeduck |
| t3ssel8r second-order dynamics | f, ζ, r; r < 0 gives anticipation (moves backwards first), r > 1 overshoots | — | [P] |

UI springs sit at ζ 0.8–1.0. Comedy wobble lives at ζ 0.15–0.4, but only on **secondary** bones, never on the point the player steers.

### 1.4 Physics comedy: funny, not frustrating
1. **The input must be crisp; the body can be floppy.** Octodad made the controlled foot faster and lighter and let
   the rest of the body follow through. It also added assists: grab snapping, size-aware targeting, a target that stays
   locked until grabbed, and invisible forces that free stuck legs. [P] Young Horses postmortem + dev blog
2. **Failure must be cheap and quick to recover from.** Human: Fall Flat has no game-over or reload screen. Untitled
   Goose villagers reset props so a failed prank can be retried for free. Octodad's postmortem says punishment was its
   core mistake; 3 stealth/precision levels were replaced with slapstick. [P]
3. **Experts mis-tune.** Octodad's team, being experts, tuned difficulty to themselves ("a critical mistake"). Job
   Simulator treats a tester as "almost useless" after one play; watch new players for hesitation. [P]
4. **Consistent, learnable controls, never random.** Bossa: awkward but deterministic; players reached 13 s heart
   transplants. [P] Goose: "1 percent QWOP", just enough to make simple actions physical. [P]
5. **The world looks silly, the player stays competent.** Goose keeps the world mundane so the chaos reads as the
   player's doing. Human: Fall Flat plays a serious score against slapstick ("part of the comedy is contrast").
   Owlchemy's cartoony bots make players comfortable goofing around. [P]
6. **Keep the funny bugs, fix the breaking ones** (Goat Simulator). [S]
7. **Hand presence.** Owlchemy: hide or tone down the hand while it holds a tool ("tomato presence"); use slightly
   oversized glove hands. Players underestimated playtime about 4x. Every object a player reaches for should do
   something, and each interaction gets about 5 candidate ideas tested. [P]
8. **Grabbing.** Objects with an obvious grip snap to it. Release velocity is averaged over recent frames. When a
   physical hand snags in Surgeon Sim VR, a ghost hand keeps tracking so it never feels like broken input. [P] Meta
   design patterns
9. **Active ragdoll craft.** Per-limb spring values. Move limbs one after another (staggered), because "jerky
   movements look robotic, not ragdoll." Briefly boost mass during a hit so the body leans into it. Keep vertical drag
   separate, or falls look like "swimming in honey." [P] Game Developer articles

### 1.5 Satisfaction, ASMR and "oddly satisfying"
| Finding | Number | Src |
|---|---|---|
| Top ASMR triggers (N=475) | whispering 75%, personal attention 69%, **crisp sounds 64%**, slow movements 53%, repetitive 36% | [P] Barratt & Davis 2015 |
| Triggers (N=813 ASMR-experiencers) | soft speaking 74%, **hair play/brushing 73%**, close attention 65%, tapping 51% | [P] Poerio 2018 |
| Physiology | HR −3.4 bpm, skin conductance +0.30 µS (relaxed + aroused) | [P] Poerio 2018 |
| Acoustics | **low-pitched, dark-timbre** sounds trigger best; peak tingles ~2 s after the acoustic change | [S] Koumura (bioRxiv) |
| Pimple-video fans | more pleasure and less disgust, but disgust is still present; "benign masochism" predicts enjoyment | [S] Graz fMRI 2021; follow-up N=104 |
| "Oddly satisfying" = completion / "just right" | theory only, no controlled study | [U] |
| PowerWash | instant visible result per spray; layered dirt toughness; no timers in main mode; part-complete chime at ~99% | [P] Kotaku/Axios; 99% [U] |
| Unpacking | ~14,000 foley files; softest material decides the sound; base + "sweetener" layers; shake loudness scales with mouse speed | [P] |

### 1.6 Audio craft
- **Pitch jitter.** A semitone is ×1.059. Use about ±1 semitone (×0.944–1.059) on frequent sounds; wide ranges
  "sound silly". [U] Give 3 variants, round-robin with no immediate repeat. [U] Do **not** randomise confirmation
  cues, because recognition is the point. [U]
- **Escalating pitch for chains.** Candy Crush raises each cascade step by 1 semitone. [S] Peggle's peg ping rises
  per hit within a shot. [S]
- **Layers.** Audiokinetic Impacter splits sounds into transient + body. [P] Loops get start/loop/stop segments
  (Pixel Washer). [S] Players can adjust volume and filter of the constant spray loop in PowerWash because a constant
  loop tires the ear. [S]

### 1.7 Haptics
- **Roblox `HapticEffect`.** Properties: `Type` (`Enum.HapticEffectType`, including `Custom` and
  `GameplayExplosion`), `Looped`, `Position`, `Radius`. Methods: `Play()`, `Stop()`,
  `SetWaveformKeys({FloatCurveKey})`; keys use **time in ms** and **value 0–1**. Event: `Ended`. [P] Creator docs.
  - Phones with haptic hardware and gamepads only. [S]
  - Values below ~0.1 may not fire. [S]
  - Haptics are inconsistent on iPhone in voice-chat places. [S]
  - GuiButtons have `HoverHaptic` and `ClickHaptic`. [S] DevForum release post
- **Android primitive targets** [P] AOSP:

  | Primitive | Target duration |
  |---|---|
  | TICK | 5 ms |
  | CLICK | 12 ms |
  | QUICK_FALL | 100 ms |
  | THUD | 300 ms |

  Repeated ticks add up, so keep texture ticks subtle.
- **Apple HIG.** Match intensity and sharpness to the visual. "Soft" style suits flexible objects (skin, hair).
  Don't overuse haptics, and make them optional. [P]
- **Haptics as juice.** Embellishments that reinforce the visual measurably raised enjoyment and immersion.
  [P] Singhal & Schneider CHI 2021

### 1.8 Touch
- **Target sizes:** 44×44 pt (Apple) and 48×48 dp ≈ 9 mm with 8 dp spacing (Material). [P]
- **Finger occlusion.** Shift (Vogel & Baudisch 2007) cut error rates from 35% (direct touch) to about 10% by showing
  the occluded spot offset above the finger. [S] The ~22 mm offset figure is [U].
- **Strokes must run locally.** Never wait for the server on a stroke (see the 25 ms drag figure). [P]
- **Genre complaint.** Barber VR reviewers "fought the cutting mechanics the whole time". [S]
- **Roblox Barber Simulator** shows a cursor ring sized to the cut radius. [S]
- **Pinch-to-pop** with two fingers was praised as "almost like real life". [S]

---

## Part 2. What the code does today (measured)

| System | File:line | Current | Reading |
|---|---|---|---|
| Hand position spring | `Hands.luau:344-345` | 3.4 Hz, ζ 0.36 (steady 5.5 Hz, ζ 0.8) | 30% overshoot, ~0.52 s settle, 34 ms velocity lag. Good for comedy, but the tool tip itself overshoots, which breaks rule 1.4.1 |
| Finger bones | `Hands.luau:365` | k 300, c 15 → 2.8 Hz, ζ 0.43 | fine |
| Wrist flop | `Hands.luau:377` | k 140, c 7 → 1.9 Hz, ζ 0.30 | fine, this is where floppiness belongs |
| Tool tilt lag | `Hands.luau:431` | k 160, c 9 → 2.0 Hz, ζ 0.36 | fine |
| Camera 90° turn | `CameraRig.luau:113` | k 120, c 17 → 1.7 Hz, ζ 0.78 | ~470 ms settle; turns are constant, so this is >400 ms "slow" |
| Shake | `CameraRig.luau:124-128` | `shake²×0.06` rad, **math.random per frame**, decay 2.5/s | slap 0.7 → 1.7°, 280 ms; jitter depends on frame rate (noisier at 144 Hz) |
| Zoom | `CameraRig.luau:131,138` | lerp 6/s (τ 167 ms), FOV 70 → 45 | fine |
| Customer springs | `CustomerView.luau:28-52` | Head 3.5 Hz ζ .35, Ears 4 Hz ζ .15, Cheeks 6 Hz ζ .2 | good: secondary jiggle on the world, not the player |
| Hitstop | — | **none anywhere** | biggest missing piece for pop and slap |
| Haptics | — | **none** (`CameraRig.bob` is a camera stand-in) | add for touch/gamepad |
| Pitch jitter | `Tools.luau` | ×0.9–1.1 (±1.65 st) on most one-shots | slightly wide; one file per sound, so repeats are audible |
| Stroke sounds | `Tools.luau:970,990,1029` | 1.5–1.9 s one-shots retriggered every 0.3 s | 5–6 overlapping copies smear; should be speed-driven loops |
| Particle bits | `Tools.luau:574` | physics Parts, cap 60 live, 1.2 s | OK on PC; heavy on phones |
| Slap | `Tools.luau:1190,1216` | in-speed > 20 studs/s, 0.6 s cooldown, 20 stars, shake 0.7, −10 | spring overshoot after Tab/turn can cross 20 (roadmap note) |
| Touch targets | `HUD.luau:476-484, 508` | 60×44 to 130×130 px, then UIScale 0.55–1.25 | at 0.55: Chair 33×24, Swap/Drop 44×30, toolbar icons 18 px. All under 44 pt |

**Audio onset audit** (ffmpeg decode, time for the file to reach 50% of its peak):

| File | Reaches 50% peak | Peak at | Problem |
|---|---|---|---|
| pop | 75 ms | 76 ms | over the 30–50 ms budget; trim 65 ms |
| suction_pop | 103 ms | 129 ms | trim ~95 ms |
| register | 513 ms | 525 ms | trim ~420 ms |
| clipper_cut | 126 ms | 814 ms | the loud bite comes late, and it is retriggered every 100 ms |
| spray | 2 ms | 736 ms | hiss swells late; the particles burst at 0 ms |
| lipstick / mask_peel | 938 / 1148 ms | — | fine only if used as scrubbed loops |
| slap, scissors, drop, pick, ding, boing | 10–40 ms | — | OK |

Trim command: `ffmpeg -i pop.mp3 -af "atrim=start=0.060,afade=t=in:d=0.003" pop_t.mp3`. Do this before upload.

---

## Part 3. Juice sheet

### 3.0 Shared machinery (new `src/client/Feel.luau` + small hooks)
1. **Hitstop** `Feel.hitstop(ms, scale=0.05)`.
   - In the `init.client.luau` render loop, compute `simDt = dt * (hitstop > 0 and 0.05 or 1)` and pass it to
     `Hands.step` and `CustomerView:update`.
   - `Input.update`, `CameraRig.update` and sound keep the real `dt`, so input is never dropped.
   - During the stop, add a 2-frame side-to-side tremble of ±0.02 studs to the struck head (Sakurai).
   - Ease out of the stop over 40 ms (Juicy Breakout "fade out").
2. **Shake v2** in `CameraRig.luau`.
   - Replace `math.random` with `math.noise(t*15, seed)` on each axis.
   - Rotation = `trauma² × 3°` (0.052 rad) per axis, decay 1.8/s, trauma capped at 1.
   - First person on a precision task, so max 3° rather than Bevy's 10°.
3. **Turn spring** `CameraRig.luau:113`: k 220, c 26 (2.4 Hz, ζ 0.88). That gives ~310 ms settle and 0.4% overshoot.
4. **Firm grip** `Hands.step(h, dt, steady, firm)`.
   - While a tool is `touching`, blend the position spring toward 7 Hz, ζ 0.7 (lag 32 ms, 4.6% overshoot) over 80 ms.
     Release back to 3.4 Hz / 0.36 over 250 ms.
   - Wrist, finger and tool-tilt springs stay floppy: crisp at the working point, floppy in the chain (1.4.1).
   - On touch, use firm at all times for tools.
5. **Sound layering** in `Sfx.play`.
   - Default jitter ×0.944–1.059 and volume ×0.85–1.0. Pass `pitch=1` to skip jitter for ding, register and
     happy/vocals.
   - Add `Sfx.variant(name, n)`: round-robin `name_1..name_3` with no immediate repeat. Generate the variants with
     ElevenLabs for scissors, clipper_cut, pop, slap and squeeze.
6. **Combo ladder** `Feel.combo(key)`. Each success within 2.5 s of the last raises the pitch by
   `2^(n/12)`, capped at +7 semitones. It resets after 2.5 s idle and applies to pops, blackheads and zone-complete
   dings (Candy Crush, Peggle).
7. **Stroke loops**. Convert cream_rub, mask_spread, brush_teeth, lipstick and powder into loops via `Sfx.loop`.
   - Volume = `clamp(tipSpeed/6, 0, 1)` in studs/s, with 30 ms attack and 120 ms release.
   - PlaybackSpeed = 0.95 + 0.1 × speed01.
   - This follows Unpacking's speed-scaled shake system and gives the ASMR "repetitive + slow movements" trigger a
     direct dial.
8. **Haptics** `Feel.haptic(recipe)`.
   - Implementation:
     - Create one `HapticEffect` per recipe under `SoundService` with `Type = Custom` and call
       `SetWaveformKeys{FloatCurveKey.new(ms, v, Linear)}`.
     - Play only when `PreferredInput` is Touch or Gamepad.
     - Add a settings toggle (Apple HIG: optional).
     - Keep every value ≥ 0.15 (the 0.1 floor).
   - On mouse, `CameraRig.bob` stays the stand-in.
   - Recipes (ms→value):

     | Recipe | Waveform | Modelled on |
     |---|---|---|
     | `tick` | 0→0.35, 12→0.35, 13→0 | Android CLICK |
     | `soft` | 0→0.3, 30→0.15, 45→0 | Apple soft |
     | `grab` | 0→0.5, 20→0.25, 35→0 | — |
     | `pop` | 0→0.6, 40→0 | — |
     | `popPerfect` | 0→1, 25→0.6, 90→0 | — |
     | `slap` | 0→1, 40→0.8, 160→0 | — |
     | `thud` | 0→0.7, 300→0 | Android THUD; for reveal and register |

9. **Zone complete** (PowerWash). When a Skin coverage layer for an order zone passes 97%, play ding (combo
   pitch), emit 12 sparkles in a ring at the zone centroid and fire `tick`. Once per zone.
10. **Grace windows**.
    - For 400 ms after a turn, Tab swap or grab, the slap check also requires the *target* velocity, not the spring
      velocity, to exceed 20 studs/s. Spring overshoot can no longer slap (`Tools.luau:1216`).
    - Bumps below the slap threshold never cost rating (already true; keep it).
11. **Touch offset** `Input.luau:118`. While a finger is down on the world, aim at `touch − (0, 56 px × UIScale)` so
    the tool tip shows above the fingertip (Shift).
    - Show a cursor ring at the true work point, sized to the tool radius, as in Roblox Barber Simulator.
    - Stroke tools start on touch-down with no slop. Grabbing a bench tool uses touch-down plus ≤ 10 px movement.
12. **Touch targets** `HUD.luau:508`. After scaling, enforce min 48 px (`math.max(size, 48/scale)`) for every touch
    button and toolbar icon.

### 3.1 Per tool
Column key: **Anticipation** = hover / before contact (no added latency). **Contact** = the frame of the input.
**Reward** = success payoff. **Sound** = transient + body + tail. **Cam** = `CameraRig`. **Hap** = haptic recipe.

#### Clippers (`Tools.luau:843-867`)
- **Trigger:** LMB / touch held on scalp or neck.
- **Anticipation:** in hover, the motor loop runs at 0.35 volume and pitch 1.0 (exists). Add: on pickup, the LED
  blinks and the clipper body buzzes ±0.01 studs.
- **Contact:**
  - Loop bogs down to pitch 0.88 and volume 0.9 (exists; real clippers bog under load).
  - Tool jitter 0.035 (exists).
  - Hair bits: `min(4, cells)` → use ParticleEmitter clumps of 3–5 per 100 ms, with lifetime 0.6–1.0 s and gravity −20.
- **Reward:**
  - When the current fade band hits guard length, a soft tick.
  - Band complete: zone-complete ding and a 300 ms flash of the guard number on the HUD.
- **Sound:**
  - Body: loop.
  - Transient: `clipper_cut` **trimmed to its bite** (peak at 814 ms today). Retrigger every 100–130 ms with ±1 st jitter.
  - Tail: none.
  - Add an AudioEqualizer high-band cut of −4 dB while idle ("dark timbre", Koumura). Open it to 0 dB while cutting.
- **Cam:** `bob(0.006)` per cut (exists). Zoom 0.2 while cutting near ears.
- **Hap:** `tick` every 2nd cut (≈ 4–5 Hz). Never a continuous loop (Meta: avoid long effects).

#### Scissors (`Tools.luau:868-884`)
- **Trigger:** hold to snip at 220 ms cadence (exists).
- **Anticipation:** blades open over 60 ms before each snip. The open is the anticipation and the close is the hit.
  `snip` decays at 6/s now → close in ≤ 40 ms, re-open over 140 ms.
- **Contact:**
  - Blade close and sfx on the same frame.
  - On a cut: 1-frame (16 ms) hitstop on the hand only, plus 5–6 bits (exists).
- **Reward:** tuft falls with a slow 0.5 s spin. Every 5th consecutive cutting snip gets +1 semitone up to +4, then
  resets ("rhythm" as repetitive trigger).
- **Sound:**
  - Transient: `scissors` (23 ms onset, OK) as 3 variants, ±1 st.
  - Body: none.
  - Tail: a faint hair-fall rustle at −12 dB, 80 ms later (optional).
- **Cam:** none (precision).
- **Hap:** `tick` per cutting snip; nothing on air snips.

#### Spray bottle (`Tools.luau:920-932`)
- **Trigger:** press.
- **Anticipation:** trigger finger squeezes (`h.squeeze` 0 → 1 over the press frame, back over 120 ms).
- **Contact:** 14 water particles (exists) on frame 0. Bottle squash 0.9 along the trigger axis, elastic back over
  250 ms.
- **Reward:** hair darkens where it is wet (Skin tint 15%) and the customer flinches (exists for face hits).
- **Sound:** `spray` hiss swells late (peak 736 ms) → trim to ≤ 300 ms with a 2 ms fade-in, or regenerate as a short
  "psst". Gasp at pitch 1.2 for face hits (exists).
- **Cam:** `bob(0.01)` (exists).
- **Hap:** `soft`.

#### Towel (`Tools.luau:885-890`)
- **Trigger:** rub on face or scalp.
- **Anticipation:** hover lowers the towel 0.05 studs.
- **Contact:** towel scale wobble ±6% per rub direction change; 3 foam puffs (exists).
- **Reward:** relaxed face (exists). After 1.5 s of accumulated rubbing, the skin "squeak-clean" glint: 4 sparkles.
- **Sound:** convert to a speed-scaled loop (3.0.7). The fabric rustle is a body layer only, so it needs no transient.
- **Cam:** none.
- **Hap:** `soft` per direction change, max 4/s.

#### Foam (`Tools.luau:891-902`)
- **Trigger:** hold on face.
- **Anticipation:** nozzle bubble swells to 1.3× in hover.
- **Contact:** coverage paints locally (exists). 2 foam particles per frame (exists) → cap at 30/s on mobile.
- **Reward:** zone complete at 97% → ding plus combo.
- **Sound:** `foam_loop` volume driven by tip speed (3.0.7); dark-EQ the loop.
- **Cam:** zoom 0.45 on face detail (exists).
- **Hap:** `tick` at 3 Hz while painting new cells only.

#### Rinse (`Tools.luau:903-919`)
- **Trigger:** hold.
- **Anticipation:** a 120 ms dribble before the full stream. This is fine here because the stream itself is the
  feedback.
- **Contact:** 3 water particles/frame (exists); foam cells fade in a 0.3 stud radius where the stream lands
  (progressive, instead of all at 1.2 s).
- **Reward:** at clear, a `happy` vocal (exists, unjittered) and the face shine sweep: a 0.4 s specular band.
- **Sound:** `rinse_loop`. Pitch 0.97 when hitting skin, 1.03 in air (surface-dependent, Unpacking).
- **Cam:** none.
- **Hap:** none (long loop).

#### Pore vacuum and extractor (`Tools.luau:933-964`, `CustomerView.luau:739-749`)
- **Trigger:** hold on a blackhead.
- **Anticipation (the build):**
  - Hold for 550 ms (vacuum) or 300 ms (extractor), as now.
  - Ramp the loop pitch 1.0 → 1.25 across the hold (now a fixed 1.15).
  - Jitter 0.01 + t×0.03 (exists).
  - Plug visibly stretches 0 → 0.08 studs out of the pore.
- **Contact (release):** on the frame of release, together:
  - 40 ms hitstop.
  - `suction_pop` **trimmed by 95 ms**.
  - Plug burst (currently delayed 300 ms → move it to 0–30 ms; AV offset ≤ 50 ms).
  - 6 sparkles (exists).
- **Reward:**
  - Combo ladder +1 st per extraction within 2.5 s.
  - A pore-count HUD tick.
  - At the last blackhead: a 300 ms 15° nose wiggle on the customer (`Nose` bone impulse).
- **Sound:** transient = suction_pop (variants); body = loop; tail = tiny glass "tink" as the plug hits the
  chamber, 100 ms later, at −10 dB.
- **Cam:** `bob(0.02)` (exists) plus shake trauma 0.1.
- **Hap:** `pop` on release. During the build, a `tick` every 150 ms with value rising 0.2 → 0.5.

#### Bare hand: pimple pop (`Tools.luau:1068-1111`, `CustomerView.luau:579-608, 729-738`)
- **Trigger:** hold on a pimple.
- **Anticipation (core tension):**
  - Pressure rises at 0.5 ± 0.25/s with a 7 rad/s wobble (exists), so the sweet spot arrives around 1.1–1.5 s: a
    good tension length.
  - Pimple scale 1 + 0.9p with a 5 Hz tremble (exists).
  - Add a whitening of the tip that tracks p.
  - Squeeze sfx pitch rises 0.8 → 1.4 (exists, the escalating-pitch cue).
  - Squash the fingers inward (`h.squeeze`, exists).
  - Put the meter beside the finger: on touch it is currently 150 px right of centre (`HUD.luau:267`) and can sit
    under the thumb.
- **Contact (release):**

  | | Perfect (q > 0.8) | Normal |
  |---|---|---|
  | Hitstop | **70 ms**, hand and customer | 25 ms |
  | Sparkles | 18 (exists) | 6 (exists) |
  | Goo burst | 10 + 16q ≤ 26 (exists) | same formula |
  | Shake trauma | 0.35 (exists) → 0.45 on new shake | 0.2 |
  | Pimple scale | punch to 1.4 then vanish in 160 ms (exists) | same |

- **Reward (perfect):**
  - "PERFECT POP!" text (exists) with a scale punch of 0 → 1.25 in 80 ms, settling to 1.0 by 250 ms
    (`Back` ease, as in HUD 0.35 s).
  - Combo ladder.
  - Customer wince → happy (exists).
- **Sound:**
  - Transient: `pop` **trimmed by 65 ms**, pitch 0.8 + 0.4q (exists), 3 variants.
  - Body: squelch, using `squeeze` at pitch 0.6 and volume 0.35 at +0 ms.
  - Tail: perfect pops get a `ding` at combo pitch, +180 ms, unjittered.
  - The customer vocal goes ≥ 150 ms after the pop so it doesn't mask the transient.
- **Over-squeeze** (p = 1, exists):
  - Comedy, not punishment: a bigger goo splat, the "Too hard!" toast, a −0.15 quality pop.
  - **No hitstop**, so the fail moment feels smaller than success.
- **Cam:** zoom 0.45 (exists).
- **Hap:** while squeezing, `tick` every 100 ms with value 0.15 + 0.5p². Release fires `popPerfect` or `pop`.
- **Touch alternative:** two-finger pinch on the pimple, with pressure = 1 − (finger distance / start distance).
  Players liked this in mobile pimple games.

#### Mask brush and moisturizer (`Tools.luau:965-977`)
- **Trigger:** stroke on face.
- **Anticipation:** brush bristles splay 10° in the stroke direction (tool-tilt spring, exists).
- **Contact:** local paint (exists); the stroke loop is speed-driven (3.0.7).
- **Reward:** zone complete (97%) → ding + sparkle ring; the mask gloss settles over 0.5 s.
- **Sound:** mask_spread / cream_rub as loops, dark EQ. Hair/skin brushing is the #2 ASMR trigger (73%), so this is
  the flagship ASMR moment. Make it the quietest, closest, lowest-pitched sound in the game.
- **Cam:** zoom 0.45; a slow 2° yaw drift toward the stroke side (an attentive lean).
- **Hap:** `tick` at 3 Hz while new cells are painted.

#### Mask peel (bare hand, `Tools.luau:1112-1122`)
- **Trigger:** pinch-drag across the masked face.
- **Anticipation:** a 300 ms edge-lift as the first 0.2 studs of drag lift a flap.
- **Contact:** make the peel **progressive** instead of completing at 0.9 studs. Peel area follows drag distance.
  Scrub `mask_peel` (peak at 1148 ms): seek `TimePosition` = drag progress × length, and gate volume by drag speed.
- **Reward:** at 100%, "SHHHLURP" (exists), 30 ms hitstop, the mask flops off as a floppy sheet with 1 s of
  gravity, and relaxed face (exists).
- **Cam:** trauma 0.1.
- **Hap:** `tick` every 0.1 studs of drag, then `pop` at completion.

#### Bare-hand massage (`Tools.luau:1123-1149`)
- **Trigger:** circling on scalp or face; 1.5 rad accumulated per pulse (exists).
- **Anticipation:** hover pose (exists).
- **Contact:** the customer head rocks with the circle (push 0.25 × k, exists). Eyes close progressively (lids
  −78° at full).
- **Reward:**
  - Hum every 2.5 s (exists).
  - After 6 s of continuous massage: a snore (unused sfx) and a z-z-z popText. This is the "personal attention"
    trigger (69%).
- **Sound:** a skin-rub loop at volume tracking circle speed (reuse cream_rub at pitch 0.8).
- **Cam:** breathing amplitude ×1.5 while massaging (`CameraRig.luau:121`).
- **Hap:** `soft` each pulse.

#### Toothbrush (`Tools.luau:978-1015`)
- **Trigger:** near mouth → open wide (exists); hold on teeth.
- **Anticipation:** the mouth opens at 0.8 studs (exists). Teeth glint under the cursor.
- **Contact:** jitter 0.015 (exists). Foam 2 per 0.3 s (exists) → raise to 3 per 0.15 s while moving.
- **Reward:**
  - A tooth turns white with a 1-frame flash.
  - Spinach evicted: a spinach leaf flies out on an arc (exists, bits) and "Spinach evicted!" (exists). Add 50 ms
    hitstop and a `chomp` from the customer at +200 ms.
- **Sound:** brush_teeth as a speed-scaled loop.
- **Cam:** zoom 0.6 on mouth.
- **Hap:** `tick` per tooth finished; `pop` on spinach.

#### Lipstick, blush, eyeshadow (`Tools.luau:1016-1037`)
- **Trigger:** stroke on zone.
- **Anticipation:** the colour swatch pulses 1.0 → 1.1 at 2 Hz in hover over a valid zone.
- **Contact:** local paint (exists). Blush: 1 sparkle/frame (exists) → cap 15/s.
- **Reward:** zone complete chime; on reveal, makeup counts as "the after" in the before/after.
- **Sound:**
  - lipstick: loop the waxy glide (the 938 ms section), dropping the cap pop at the head of the file. Play the cap
    pop once at grab instead.
  - powder: a 34 ms-onset one-shot, OK as a dab per direction change.
- **Cam:** zoom 0.6.
- **Hap:** `tick` per zone-complete only (makeup should feel delicate).

#### Water cup (`Tools.luau:1038-1056`)
- **Trigger:** hold the cup at the mouth for 0.8 s.
- **Anticipation:** the cup tilts 0 → 35° over the 0.8 s; the water surface drops (scale Y).
- **Contact:** gulp (peak 610 ms → trim 500 ms or schedule early).
- **Reward:** "Ahh, refreshing!" (exists), happy face, a 1 s cheek flush.
- **Cam:** none.
- **Hap:** `thud` at the gulp.

#### Grab and drop (`Tools.luau:504-565`)
- **Grab:**
  - Hand `squeeze` pulse 1 → 0 over 120 ms.
  - Tool scale punch 1.12 → 1 over 150 ms.
  - `grab` sfx (peak 137 ms; trim 100 ms).
  - `bob(0.03)` (exists).
  - Hap `grab`.
  - Owlchemy "tomato presence": fade the glove's fingers to 50% transparency only if they visibly clip through the
    tool. Otherwise keep them.
- **Drop:** hop 0.35 s × 0.8 studs (exists). Add a landing squash of 0.85/1.1 over 120 ms and play `drop` *at
  landing*, not at release (now at release).

#### Slap (bare hand, `Tools.luau:1199-1229`, `CustomerView.luau:761-770`)
This is the comedy centrepiece. The world reacts, the player stays readable.
- **Trigger:** bare hand, inbound speed > 20 studs/s, plus the grace rule (3.0.10).
  - Mouse: also require input aim speed > 1800 px/s.
  - Touch: a swipe ≥ 80 px at ≥ 1200 px/s across the face. [U] Starting values; playtest.
- **Anticipation:** none on input. Swat pose at |v| > 14 (exists) gives the wind-up read.
- **Contact:**
  - **90 ms hitstop.** Customer cheek compresses 0.1 studs and the head trembles sideways (Sakurai).
  - Then the release impulse (×1.3, exists), staggered: chest at 0 ms, neck at +16 ms, head at +33 ms (staggered
    limbs read as ragdoll, not robot).
  - Ears (4 Hz, ζ 0.15) carry the follow-through.
- **Reward (for onlookers):**
  - 20 stars (exists), "SLAP!" (exists), red handprint mark (exists).
  - Customer: slapped pose → annoyed (exists). Add a 250 ms blank "take" hold before annoyed (craft heuristic, [U]).
- **Sound:**
  - Transient: `slap` (28 ms onset, OK), 3 variants, pitch by speed (0.9 + 0.2 × clamp((v−20)/30)).
  - Body: `boing` at +80 ms (exists), pitch inversely tied to customer size.
  - Tail: a customer gasp/grumble at +300 ms.
  - Duck the ambience and loops −6 dB for 300 ms.
- **Cam:** trauma 0.6 (≈ 1.1°, 330 ms on shake v2).
- **Hap:** `slap`.
- **Cost:** keep −10 and the toast, but make bumps (v < 20) always free. Octodad's lesson: punishment kills slapstick.
  The slap should cost about the same as one sloppy zone, so it is a choice and not a run-ender.

#### Turn, chair spin, reveal (`CameraRig.luau`, `init.client.luau:335-337`)
- **Turn:** new spring (3.0.3); `bob(-0.05)` (exists); a `whoosh` (unused sfx) at volume 0.25 and ±1 st on each 90° turn.
- **Reveal (3.2 s orbit, exists):**
  - Stars land one at a time, 180 ms apart.
  - Each star: `ding` at +0/+3/+7 semitones (major triad), unjittered, a 0 → 1.3 → 1.0 scale punch, and Hap `tick`.
  - On 3 stars: `register` (trimmed 420 ms) + `thud`.
  - Total reveal-to-money ≤ 4 s, so the loop stays brisk.

### 3.2 Mobile performance caps (phase 7)
- **Particles:**

  | Kind | Mobile budget |
  |---|---|
  | Particle Parts (`bits`) | max 20 live (PC 60) |
  | Emitter bursts | ≤ 26 per event (Juicy Breakout uses 5–20) |
  | Continuous emitters | ≤ 30/s total |

- **Haptics:** at most 1 effect at a time, minimum 60 ms between transients (Android: stacked ticks add up).
- **Audio:** ≤ 12 concurrent one-shots. Stroke loops replace retriggered one-shots, which also removes 5–6 overlapping
  voices per stroke tool.

---

## Sources
- Nielsen, response times: https://www.nngroup.com/articles/response-times-3-important-limits/
- Material motion: https://m1.material.io/motion/duration-easing.html ; https://github.com/material-components/material-components-android/blob/master/docs/theming/Motion.md
- Jota et al. 2013: https://dblp.uni-trier.de/rec/conf/chi/JotaNDW13.html ; latency survey https://webdocs.cs.ualberta.ca/~wfb/publications/C-2014-SIGCHI-Latency.pdf
- Audio latency JND: https://epub.uni-regensburg.de/59003/1/JND_Audio_Latency.pdf ; https://aes2.org/publications/elibrary-page/?id=12881
- SmashWiki hitlag: https://ssbwiki.com/Hitlag ; Sakurai column: https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/
- Juicy Breakout source: https://github.com/grapefrukt/juicy-breakout
- Eiserloh GDC 2016: https://gdcvault.com/play/1023146/Math-for-Game-Programmers-Juicing ; Bevy: https://bevy.org/examples/camera/2d-screen-shake/ ; Godot: https://kidscancode.org/godot_recipes/3.x/2d/screen_shake/
- Springs: https://developer.apple.com/documentation/swiftui/spring ; https://react-spring.dev/common/configs ; https://theorangeduck.com/page/spring-roll-call ; https://chemicalcrux.github.io/vrc-docs/docs/code/best.crux.animator-dynamics/sources/second-order-dynamics
- Octodad: https://gamedeveloper.com/design/octodad-dadliest-catch-post-mortem-pt-3-design ; https://younghorsesgames.com/?p=1613
- Untitled Goose Game: https://gamedeveloper.com/design/behind-the-honk-an-i-untitled-goose-game-i-q-a
- Bossa: https://gamedeveloper.com/design/designing-controls-for-a-living-piece-of-bread ; https://gamedeveloper.com/business/the-blissfully-awkward-controls-of-i-surgeon-simulator-2013-i-
- Foddy: https://www.gamedeveloper.com/design/designer-interview-the-aesthetics-of-frustration-in-i-getting-over-it-i- ; https://jesperjuul.net/handmadepixels/interviews/foddy.html
- Human: Fall Flat: https://www.thegamer.com/human-fall-flat-interview-tomas-sakalauskas/ ; https://www.pcgamesinsider.biz/success-story/66739/
- Landfall / ragdolls: https://gamedeveloper.com/design/how-landfall-games-finds-the-fun-in-physics-engines ; https://gamedeveloper.com/design/ragdoll-physics-la-goonya-fighter ; https://gamedeveloper.com/design/8-tips-for-animating-active-ragdolls
- Owlchemy: https://voicesofvr.com/315-job-simulator-and-the-magic-of-hand-presence/ ; https://www.gamedeveloper.com/design/q-a-serious-vr-design-lurks-just-beneath-i-job-simulator-i-s-goofy-premise ; https://developers.meta.com/horizon/blog/owlchemy-labs-case-study-lessons-learned-from-job-to-vacation/ ; https://developers.meta.com/vr/blog/lessons-from-the-frontlines-modern-vr-design-patterns/
- Unpacking audio: https://www.gamedeveloper.com/marketing/auditory-tales-from-the-making-of-zen-puzzler-unpacking ; https://www.audiokinetic.com/en/blog/unpacking-the-fun-behind-the-foley
- PowerWash: https://kotaku.com/powerwash-sim-devs-on-making-cleaning-fun-advanced-cro-1847319502 ; https://www.axios.com/2021/06/04/futurlab-power-wash-simulator-game
- ASMR: https://pmc.ncbi.nlm.nih.gov/articles/PMC4380153 ; https://pmc.ncbi.nlm.nih.gov/articles/PMC6010208 ; https://www.biorxiv.org/content/10.1101/2019.12.28.889907v1
- Pimple videos: https://theconversation.com/pimple-popping-videos-can-be-disgusting-and-strangely-satisfying-294938 ; https://link.springer.com/article/10.1007/s44202-024-00260-0
- Pitch: https://gamedeveloper.com/audio/the-power-of-pitch-shifting ; https://www.gamedeveloper.com/audio/why-candy-crush-saga-is-so-engaging-an-audio-breakdown ; https://www.asoundeffect.com/game-audio-immersion/ ; https://audiokinetic.com/impacter-launch-blog
- Haptics: https://create.roblox.com/docs/reference/engine/classes/HapticEffect ; https://devforum.roblox.com/t/full-release-you-can-now-publish-haptic-effects-in-your-experience/3660577 ; https://source.android.com/docs/core/interaction/haptics/haptics-constants-primitives ; https://developer.apple.com/design/human-interface-guidelines/playing-haptics ; https://uwaterloo.ca/haptic-experience-lab/references/juicy-haptic-design-vibrotactile-embellishments-can-improve
- Touch: https://support.google.com/accessibility/android/answer/7101858 ; https://projects.csail.mit.edu/hci-reading/papers/chi2007-vogel.pdf
- Genre: https://allthings.how/how-to-play-roblox-barber-simulator-cuts-shaves-and-star-ratings/ ; https://i.flipline.com/games/papaspizzeria/faq.html ; https://gamebrain.co/game/barbershop-simulator-vr
