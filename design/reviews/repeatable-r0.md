# Repeatable review, round 0 (economy simulation)

Lens: why does a player start a 2nd, 10th, 100th shift? Source: `Config.luau` (UNLOCKS, SHOP_TIERS, DECOR),
`Orders.luau` (generate, score), `Shift.luau` (tick, finish, buy), `Save.luau`, as of 2026-12-23 morning.
Method: Monte Carlo of `Orders.generate` + `Orders.score` with three player models, greedy buying, 40 runs
each, medians reported. Script (not in repo): scratchpad `econ.py`, `python econ.py` / `python econ.py retuned`.

**Unplayed.** Service times and accuracy are guesses, so the numbers show the shape of the curve, not exact
minutes. Re-fit the three models from the first real playtest (time per service, accuracy, slaps).

| Model | Haircut | Skin step | Accuracy | Slaps/customer | Mistake pts | Misses water |
|---|---|---|---|---|---|---|
| bad | 95 s | 20-42 s | 55 +-15 | 0.8 | 6 | 30% |
| average | 60 s | 14-30 s | 76 +-10 | 0.25 | 3 | 8% |
| great | 35 s | 9-19 s | 92 +-4 | 0.03 | 0.5 | 0% |
Overhead per customer: walk 4 + reveal 6 + empty chair 3 = 13 s (`Shift.luau:14-16`). Solo = 1 chair.

## Scores (0-10)

| Sub-axis | Score | Why (numbers below) |
|---|---|---|
| First session (0-15 min) | 3 | Average player buys 3-4 haircut styles and nothing else. The shop stays The Dump until minute 41. |
| Mid pacing (15 min-3 h) | 5 | Each step stays reachable, but the first skincare comes at 58 min and pimples (the hook) at 101 min. |
| Income growth | 2 | Prices rise 43x ($30 to $1300). Income rises 14% (21.7 to 24.7 $/min). Hair styles lower it. |
| Endgame / 100th shift | 1 | Nothing left to buy at 6.6 h (average) or 3.0 h (great). After that there are no sinks, goals or shift structure. |
| Fairness (patience, penalties) | 4 | The full-marks wait window is shorter than an average haircut. Bad players average 1.5 stars. There is no fail state. |
| Co-op economy | 3 | Every present player gets the full payout from every chair (`Shift.luau:292-298`), so 3 players earn 3x. |
| **Repeatable overall** | **3** | No reason to start a second shift beyond the next haircut style. |

## Current numbers

### Time to each unlock (median minutes, unlocks bought as soon as affordable, decor after)
| Unlock (price) | bad | average | great |
|---|---|---|---|
| taper (30) | 5 | 2.4 | 0.8 |
| highfade (60) | 13 | 4.8 | 2.3 |
| mohawk (100) | 25 | 9.6 | 4.3 |
| burstfade (150) | 47 | 17 | 7.5 |
| curtains (210) | 79 | 28 | 12.5 |
| cooler (280) -> **Tier 2** | 120 | **41** | 18 |
| wash (360), first skincare | 166 | **58** | 26 |
| pores (460) -> **Tier 3** | 224 | 78 | 35 |
| pimples (580) | 290 | **101** | 46 |
| mask (720) | 370 | 131 | 59 |
| massage (880) -> **Tier 4** | 467 | 166 | 75 |
| teeth (1060) | 582 | 209 | 95 |
| makeup (1300) | >600 | 262 | 118 |
| all 11 decor ($4245) | >>600 | **396** | **182** |
Total sink: $6190 of unlocks + $4245 of decor = $10,435. Co-op (3 average players, each paid in full):
everything bought at **135 min**.

### Income per minute by unlock stage (solo)
| After | bad $/min | avg $/min | great $/min | avg s/customer | avg stars |
|---|---|---|---|---|---|
| starter | 7.8 | 21.7 | 46.1 | 71 | 3.42 |
| all 7 styles | 7.2 | 21.3 | 48.3 | 84 | 3.00 |
| wash | 8.1 | 22.4 | 49.3 | 85 | 3.24 |
| pimples | 9.1 | 25.2 | 56.5 | 104 | 3.28 |
| everything | 9.0 | 24.7 | 54.7 | 110 | 3.28 |
| everything + all decor (designed tips) | 13.6 | 38.9 | 77.1 | | |
Each unlock makes customers longer about as much as it makes them pricier, so buying adds variety but
almost no income. Harder styles pay +$9-10 for about 30% more time, so they lower $/min.

### Isolated $/min per service (average player)
haircut 26.0, wash 29.4, pores 35.3, pimples 39.3, mask 26.5, moisturize 37.9, teeth 31.8, makeup 29.4,
massage 30.9. Haircut and mask underpay for their time, and moisturize overpays. Players cannot pick orders,
so this only matters for whether an unlock feels like it raised their pay.

### Patience fairness (`Orders.luau:193,328`)
P = 60 + 25 per service. The wait score is full up to 0.5P and zero at 1.5P.
| Services | P | full marks within | bad (time, wait score) | average | great |
|---|---|---|---|---|---|
| 1 (haircut) | 85 | 42 s | 103 s, 29 | 64 s, 75 | 36 s, 100 |
| 3 | 135 | 67 s | 171 s, 23 | 108 s, 70 | 63 s, 100 |
| 5 | 185 | 92 s | 240 s, 20 | 152 s, 68 | 90 s, 100 |
- The flat 25 s per service ignores that a haircut takes about 3x as long as a skin step. An average
  player loses about 25% of the wait score on a lone haircut.
- When the bar runs out (1.5P) nothing happens. The customer waits forever, so there is no tension and no
  failure to recover from.
- Bad player: 0.8 x 55 + 0.2 x 30 - 8 (slaps) - 6 = 36, which is 1 star. Average 1.5 stars, mostly 1-star
  reveals. A 10-year-old on a phone gets told "WHAT DID YOU DO TO MY HEAD" on most customers.
- Slaps (-10 each, plus a mood hit) are fair as a cost. The first accidental slap after a turn or Tab (logged in
  ROADMAP phase 3) should cost less.

### Things that are designed but not in the code
- Decor tips: `Orders.score:344` adds a flat +2 with no decor term, and `Shift.finish` passes no decor.
- Decor is not saved: `Save.sanitize` keeps only cash, stars, served and unlocked. There is no `buy` path
  for decor in `Shift.onRequest`, and `World.setShop` is not called from Shift.
- Decor return on investment as designed: a plant pays for itself after about 50 customers (75 min), the
  statue after 240 customers (about 7 h). That is after the player has nothing else to buy, so decor tips
  will not feel like an investment. Treat decor as a style goal. The tip is a bonus.

## Retuned table (simulated: `econ.py retuned`)

### Unlock order and prices
Skincare (the goo hook) is spread through the hair styles. Each shop tier opens on a skincare unlock.
| # | Unlock | Price | Tier it opens | avg min (now -> new) | bad min (new) |
|---|---|---|---|---|---|
| 1 | Starter (buzz, low fade) | 0 | 1 The Dump | 0 | 0 |
| 2 | Face Wash + Towel | 60 | | 58 -> **3.5** | 9 |
| 3 | Taper | 90 | | | |
| 4 | Pore Suction | 160 | **2 Corner Shop** | 78 -> **15** | 35 |
| 5 | Water Cooler | 200 | | 41 -> 21 | 54 |
| 6 | High Fade | 260 | | | |
| 7 | Pimple Popping | 340 | | 101 -> **42** | 109 |
| 8 | Mohawk | 420 | | | |
| 9 | Mask + Moisturizer | 520 | **3 Studio Salon** | 131 -> 72 | 190 |
| 10 | Teeth Cleaning | 650 | | 209 -> 91 | 241 |
| 11 | Burst Fade | 780 | | | |
| 12 | Head Massage | 920 | | 166 -> 142 | 378 |
| 13 | Makeup | 1100 | **4 Floppy Grand Spa** | 262 -> 175 | 464 |
| 14 | Curtains | 1300 | | | |
Total $6800. Change `Config.SHOP_TIERS` `from` to starter / pores / mask / makeup.

### Pay and scoring
| Knob | Now | New | Effect |
|---|---|---|---|
| PRICE | haircut 15, wash 6, pores 8, pimples 8, mask 9, moist 6, teeth 9, makeup 6, massage 7 | haircut 14, wash 8, pores 10, pimples 10, mask 11, moist 6, teeth 11, makeup 6, massage 7 | Skin steps pay in line with their time |
| STYLE_EXTRA | 0/3/4/6/8/9/10 | buzz 0, lowfade 4, taper 5, highfade 8, mohawk 11, burst 14, curtains 12 | Harder styles stop lowering $/min (not re-simulated) |
| Shop-tier price multiplier | none | x1.0 / 1.15 / 1.3 / 1.5 on `order.price` | A nicer shop means richer customers. Avg $/min goes 21 -> 34 (+62%) instead of +14% |
| Patience | 60 + 25 per service | 45 + 55 per haircut + 22 per skin step + 12 per makeup part | Lone-haircut wait score: average 75 -> 86, bad 29 -> 47 |
| Patience out (1.5P) | nothing | customer storms out at 1.5P with a funny line, pays 0, no star | Tension and a failure to recover from. Never happens to average players (max 0.8P) |
| Star thresholds | 90/75/60/40 | 88/72/55/35 | Bad player average 1.5 -> 2.0 stars, average 3.3 -> 3.7, great unchanged |
| First slap per customer | -10 | -6 (later slaps still -10) | Forgives the accidental turn/Tab slap |
| Co-op pay | 100% of every chair to every player | 100% to players who sent ops to that chair, 30% to other present players | Ends the 3x farm. Co-op still pays more than solo |

### Decor
| id | Tier | Price now -> new | Tip |
|---|---|---|---|
| plant | 1 | 45 -> 40 | +1 |
| lavalamp | 1 | 70 | +1 |
| luckycat | 1 | 110 | +1 |
| art | 2 | 160 -> 180 | +2 |
| neon | 2 | 240 | +2 |
| claw | 2 | 280 -> 300 | +2 |
| jukebox | 2 | 300 -> 360 | +2 |
| disco | 3 | 420 -> 480 | +3 |
| fountain | 3 | 520 -> 600 | +3 |
| piano | 4 | 900 -> 950 | +4 |
| statue | 4 | 1200 -> 1400 | +5 |
In the shop UI, suggest one decor piece whenever the next unlock is more than 2 customers away. With the
mixed policy, the first decor piece comes at minute 18 (average) instead of 263.

### Retuned outcome (median minutes)
| Milestone | bad | average | great |
|---|---|---|---|
| first skincare | 9 | 3.5 | 1.6 |
| Tier 2 | 35 | 15 | 7 |
| pimples | 109 | 42 | 20 |
| Tier 3 | 190 | 72 | 34 |
| Tier 4 | 464 | 175 | 81 |
| nothing left to buy | ~10 h | 5.2 h | 2.4 h |
The tail is still finite. The goals below have to cover the 10th and 100th shift.

## Top retention fixes (in order)
1. **Add a shift structure.** At the moment the game is an endless stream with no start, end or summary.
   Make a shift 8 customers. End it with a report card: cash, average stars, best customer before/after,
   goal progress. Give each shift a target that scales with tier ($150 / $300 / $500 / $800). Hitting it
   pays +25% and starts the next shift with one tap.
2. **Apply the unlock reorder above.** Wash in the first 4 minutes, pores and Tier 2 by minute 15, pimples
   by minute 42. Today an average player's whole first session is 4 haircut styles in The Dump.
3. **Tie income to the shop tier** (x1.15/1.3/1.5) so buying feels like growth. Today a $1300 purchase
   raises pay by roughly nothing.
4. **Add daily goals**, 3 a day, rerolled at 00:00 UTC, each pays about 1 shift of cash. Examples: "Pop 15
   pimples", "3 customers in a row with no slap", "5-star a Burst Fade", "Water a thirsty customer within
   3 s". Add a login streak with +5% pay per day, capped at +25%.
5. **Add sinks for after hour 5:** hand and glove cosmetics, tool skins, chair upgrades, a collection book
   (every style x personality x 5 stars), and regulars who return and remember your last cut. Add a
   "franchise" prestige: reset tier and unlocks for a permanent +10% pay and a new building theme.
6. **Fix co-op pay** (shares above) and log `served` per player. Today a newcomer in a maxed server earns
   3x and uses every service without buying anything (union unlocks). Keep union unlocks for fun, but
   don't let them speed up the newcomer's own progress.
7. **Patience fairness:** weight patience per service, have the customer walk out at 1.5P, lower the star
   bands. A bad player should see mostly 2-3 star reveals, not 1-star screams.
8. **Wire decor end to end:** score term, save field, buy request, `World.setShop` call. Otherwise half
   the "dirty to luxury" fantasy is only on paper.
