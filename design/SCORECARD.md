# Hill-climb scorecard

Loop: **critics score -> pick the biggest gaps -> fixers change -> verify in Studio -> re-score.** Keep a change
only if it raises a score without lowering another. Commit each kept step. Append every round to the table.

**Goal: every axis at 8 or higher.** Repeat rounds (critics, fix, optimize, verify, re-score) until then or
until the run ends; optimization (frame time, memory) is part of every round.

Score each 0-10. 5 = an average Roblox game. 8 = would stand out on the front page. 10 = people make videos
about it. Evidence required (file:line, screenshot, or computed number); unplayed claims cap at 6.

| Axis | The question |
|---|---|
| Fun | Is touching a customer funny and satisfying in the first 10 seconds? |
| Repeatable | Why does a player start a 2nd, 10th, 100th shift? Is unlock pacing right (numbers)? |
| Intuitive | Can a 10-year-old on a phone finish a first customer with no outside help? |
| Unique | Which moments exist in no other Roblox salon game? |
| UI | Readable, distinctive, not slop, thumb-friendly? |
| Mobile | Controls, frame rate, memory on a mid-range phone? |
| ASMR | Does each tool feel and sound distinct? |
| Shop | Does dirty -> luxury feel earned and beautiful? |
| Stability | Does the whole loop run with a clean console, solo and co-op? |

| Round | Fun | Rep | Intu | Uniq | UI | Mob | ASMR | Shop | Stab | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 (code only) | 4 | 3 | 3 | 5 | 4 | 3 | | 4 | | Loop too close to other barber games (add fight-back); tutorial earns 1 star; phone touch never uses tools |
| 1 (first play) | 6 | 4 | 5 | 6 | 6 | 5 | 6 | 6 | 6 | Played desktop + phone emulator. Squeeze, vacuum, mask, lipstick all show and score; covers have hair; shop/decor/renovation/shift card work. Eyeshadow/moisturiser hard to land (head bobs), tutorial rush pays $0, garage tier drab, co-op and slap knock-offs untested. Shots: design/png/play |
| 2 (played) | 7 | 6 | 7 | 7 | 7 | 6 | 6 | 7 | 7 | Played desktop + iPhone 17 Pro emulator + 3-client Studio test, with a scripted "average player" (380 px/s, 12 px aim noise). Lips 0->100, moisturiser 8->100, eyeshadow 0->100, wash 100, mask 90; tutorial cut 97% in 40 s. Teeth 47->100 in 12 s once both rows count. Weaker: pimples 75, massage about 60% in 20 s. Capped at 6: Mobile (no real phone, no real fingers), ASMR (no sound ids, silent), Repeatable (next-day booking only unit-tested). Shots: design/png/play/r2-* |
| 3 (played) | 7 | 7 | 7 | 8 | 7 | 6 | 6 | 7 | 7 | Self-scored by the builder. Played desktop + iPhone 17 Pro emulator with the scripted player, plus one 3-client co-op run. Rep: pacing sim in selftest (goals and book 9-15% of income, last unlock 90 min great play, 172 average) and Gertrude's two-service race day whose before/after cover stays in the Book. Uniq: that cover wall, slap handprints, pimple splat on the lens, jelly massage. Pimples 75->100, massage 60->100, High Fade + lipstick 100/100 on the phone emulator. Capped at 6: Mobile (no real phone or fingers), ASMR (still silent). No human has played it. Shots: design/png/play/r3-* |

Reviews go in `design/reviews/<lens>-r<round>.md`.
