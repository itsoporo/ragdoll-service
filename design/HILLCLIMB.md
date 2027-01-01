# Hill climb, night of 2026-12-31

Goal (owner): keep players coming back, add replayable content, build the best three so they can be played on return. Nothing published.

Evidence: `research/hillclimb_diagnosis.md`, `research/hillclimb_market.md`, `research/hillclimb_ideas.md` (35 ideas).
Headline: about 4% come back next day (typical for the genre 7.3%); 39% leave before serving one customer, 60% before a second; the
surprises the owner likes are seen by about 10%.

## Picked

| # | Build | Job | Why this one | Status |
|---|---|---|---|---|
| A | **Two Phones** (+ Tilly's Sandwich) | First 5 minutes | Lands where a third leave (customer 2); the player chooses; needs both hands. The sandwich lands inside the first haircut, the biggest hole | built and on (`Config.CALLS`, `Config.SANDWICH`), checked headlessly, never run in Studio |
| B | **Lost & Found** | Come back tomorrow | Turns a joke that vanishes into something you own, with a named person coming tomorrow | not started, after A |
| C | **Nap Raid** | Again and again | One button, real tension, free retries; reuses the minigame shell and the hair pull | built and on (`Config.AFTER.nap`), checked headlessly, not yet played |

Specs: section 4 of `research/hillclimb_ideas.md`. The three feed each other: callers leave things, the shelf keeps them, Nap Raid adds more.

Also in: the goal streak pauses instead of resetting (PEGI reads losing progress as 12+); each feature logs an analytics event;
each gets an entry in pause → TEST.

Passed over: Sneeze Bowling (swap in if Nap Raid is not fun), Plant It (needs the shelf first), more login rewards (already plenty).

## Decisions made without the owner (easy to change)

- Nap Raid retries are free and unlimited, score and medals only.
- Day 1's second customer gets the phone call instead of the clay mask loan; the loan moves to days 2 and 3.

## For the owner

- Salon Empire! (a new rival, about 14,900 playing on 2027-01-01) is worth 10 minutes of your time.
- Gift boxes bought with cash count as paid random items: check the questionnaire's Preview page for closed regions.
- Publishing Lost & Found saves new fields: restart all servers at once and never roll back.

## Order of work

1. Finish the day's reward cards, full check, one Studio pass over the day's changes.
2. Backup ref of the tree (`refs/backup/`), no commits.
3. A and C in parallel, then B.
4. Playtest in Studio, fix, repeat. Then the morning report.
