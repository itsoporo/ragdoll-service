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

Reviews go in `design/reviews/<lens>-r<round>.md`.
