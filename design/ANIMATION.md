# Animation plan (customer bust + ragdoll glove)

Poses live in `rig.json > poses`. They are **targets**: the runtime blends pose weights, runs IK on top, then passes every joint through its damped spring and clamps to `limits`. Nothing plays as a long keyed clip.

Per frame: `target = blend(poses) (+ IK correction)`, then `spring(current -> target)`, then `clamp(limits)`, then `Bone.Transform`.

Spring model: `a = w^2 (target - x) - 2 zeta w v`, `w = 2 pi f`. Integrate semi-implicitly at a fixed 60 Hz step. Hits add velocity (an impulse) to the spring and leave the target alone, so every knock settles back by itself.

## Who drives what

| Bones | Driver | Why |
|---|---|---|
| Customer `Root` | rigid | Welded to the chair. |
| `Chest`, `Neck` | spring (1.8 Hz / 0.35, 3.0 Hz / 0.3) | Slaps and knocks are impulses. A low frequency gives the bust its heavy, comic wobble. |
| `Head` | IK look-at + spring 3.5 Hz / 0.35 | Aims at the active hand or tool. Head-snaps come from the spring. |
| `EyeL/R` | IK look-at + spring 14 Hz / 1.0 | Critically damped, so saccades are fast and never overshoot. |
| `Jaw`, lips, mouth corners, lids, brows | pose (jaw 6 Hz / 0.45, lips 8 / 0.5, brows 8 / 0.5) | Expressions are blended pose weights. Talking adds a procedural jaw flap. |
| `CheekL/R`, `Nose`, `EarL/R`, `Tongue1-2` | spring (6 / 0.2, 7 / 0.25, 4 / 0.15, 5-6 / 0.25-0.3) | Pure secondary motion. Low damping keeps them jiggling 3-5 times after a hit. |
| Hand `Forearm` (cuff root) | rigid to the input target, followed through a physics spring of 12 Hz / 0.7 | Tracks the input tightly but has mass, so a fast swipe overshoots slightly. |
| `Wrist` | spring 4 Hz / 0.35 | This is the floppy "ragdoll" lag. The fingers trail the cuff. |
| `Palm` | spring 9 Hz / 0.4 | Small squash and cup on impact. |
| `Thumb1-3`, `Index1-3` | IK (2-bone plus a distal follow at 0.7 of the middle joint), then springs | Contacts must land: pinch point, cream surface, tool trigger. |
| `Middle1-3`, `Ring1-3` | pose curl, plus 0.5 coupling to the Index curl, then springs | Nothing needs their exact tips. A curl weight is cheaper and steadier. |
| Finger springs | proximal 6 Hz / 0.35, middle 7 / 0.3, distal 8 / 0.3 | Distal joints are lighter and faster, so the tips flick last (overlapping action). |

## Customer transitions (times in seconds)

| From -> to | Timing / curve | Reason |
|---|---|---|
| idle loop | Chest X +/-1.5 deg sine at 0.25 Hz. Head counter-moves +/-1 deg, 0.3 s behind. Blink every 2.5-6 s (random): close 0.07 Quad In, hold 0.05, open 0.12 Quad Out | Breathing, with overlap. The blink snaps shut and eases open. |
| idle -> ordering_talking | 0.25 Sine InOut on head and brows. Jaw flaps 6-8 Hz from speech amplitude through the jaw spring | Deliberate rest-to-rest move. The spring rounds off each flap. |
| -> happy_reveal | 0.10 anticipation (brows -0.03, head 3 deg down), then 0.20 Back Out (overshoot 1.2) on brows, cheeks and corners. Hold 0.8, return 0.4 Sine InOut | A small dip makes the pop read. |
| -> annoyed | brows 0.35 Cubic Out, lids 0.25, eye side-glance 0.06 | A slow scowl reads as deliberate. |
| -> surprised | jaw and lids 0.08 Quad Out, brows 0.10 Back Out. Chest gets a back impulse of 40 deg/s | Burst start that coasts out. The body recoils on its spring. |
| slapped_left / right | Contact at frame 0: face pose weight 1 immediately, hold 0.15, release 0.40 Quad Out. Head gets an angular impulse of about 600 deg/s plus 250 on the Neck and 80 on the Chest, aimed away from the hand velocity. Cheek squash comes from a positional cheek impulse | The pose is the reference for the peak. The 3.5 Hz / 0.35 springs overshoot about 30% and settle in about 0.6 s. |
| -> knocked_back | Same as a slap, with 2.5x impulse mostly on the Chest. Dazed eyes hold 0.8, then 0.5 Sine InOut back. Tongue flops on its spring | The big hit transfers to the heavy mass first. The head arrives last. |
| -> relaxed_massage | 0.8 Sine InOut in, lids 0.6. While massaged, the Head spring drops to 1.5 Hz so the head lolls. Out 0.3 | A slow melt in and a quick wake-up out. |
| -> mouth_wide_open | jaw 0.30 Quad Out, close 0.20 Quad In | Opens wide and settles, then shuts quickly. |
| -> drinking | Head IK follows the glass rim (`MouthCenter` attachment). Pucker 0.15 Sine InOut | The glass drives the timing. |
| -> pop_wince | Snap in 0.05 (3 frames) Quad Out, hold 0.25, release 0.5 Cubic Out. Nose gets an impulse | The flinch must feel instantaneous. |

## Hand transitions

| Transition | Timing / curve | Reason |
|---|---|---|
| any grip pose change (rest, hover, point, apply_cream) | 0.12 Sine InOut on pose weights | Fast but never pops. The springs add softness. |
| grab a tool (-> grip_clippers / scissors / suction_wand / hold_glass) | 0.08 Quad In to contact, then weld the tool at `Grip` | Keeps speed into the contact. |
| release | 0.15 Quad Out. The finger springs overshoot open | Flick-open looks floppy. |
| pinch (pimple pop) | close 0.10 Quad In while the IK drives the thumb and index tips together. Hold with 0.03 stud squeeze offset for 0.15. Pop: target jumps open in 0.06 Quad Out, then spring overshoot. The customer plays pop_wince on the same frame | The squeeze builds and the release is explosive. |
| massage_knead loop | 0.6 s cycle: massage_flat <-> massage_knead, 0.3 Sine InOut each way. The palm contact rides the surface through IK | Even, rhythmic, and loopable with no seam. |
| slap / swat | Not keyed. When cuff speed is above 12 studs/s, the Wrist spring drops to 2.5 Hz for 0.3 s and the fingers trail on their springs. On contact, slap_follow_through is blended in over 0.1 s as the spring target, then back to hover over 0.35 | The follow-through comes from physics. The pose only biases the shape. |

## Checks before shipping clips

- Mirrored hand: run the same poses through `meta.mirror_rule` and confirm the thumb stays medial.
- Pinch and two-finger cream: confirm the IK contact distance is 0.15 studs or less. The FK values in rig.json are approximately 0.15 for pinch.
- Slap impulses: confirm Head and Neck stay inside their limits after the clamp, with no flip at +/-60 deg yaw.
