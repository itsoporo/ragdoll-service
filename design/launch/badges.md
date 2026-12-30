# Badges

Ten badges, the same ten that are stamps on the stylist card. The game works without them: a badge whose id is empty in
`Config.BADGES` is skipped and its stamp still shows on the card. All ten exist: batch 1 was made on 2026-12-29, batch 2 on
2026-12-30 (ids in `Config.BADGES`).

Five badges a day (GMT) are free per game; more cost Robux. So make batch 1 on one day and batch 2 on the next.

Creator Dashboard > the game > Engagement > Badges > Create a Badge: picture, name and description from the table. If the page shows a price, stop
and go on the next day. Then copy the badge's id into `badge = ""` of its line in `src/shared/Config.luau`, e.g. `badge = "2141234567"`.
Players who earned the stamp before get the badge on their next visit.

| Batch | Name | Picture (`badges/`) | Description | Line in `Config.BADGES` |
|---|---|---|---|---|
| 1 | First Snip | `first_snip.png` | Serve your very first customer. They walked out with a haircut. Mostly. | `first_snip` |
| 1 | Five Alive | `five_alive.png` | Get a five-star review with your own two floppy hands. | `five_alive` |
| 1 | Week One | `week_one.png` | Keep the salon open for 7 days. | `week_one` |
| 1 | My Hand Slipped | `hand_slipped.png` | 25 slaps. All accidents, of course. | `hand_slipped` |
| 1 | Pop Star | `pop_star.png` | Pop 100 pimples. Encore! | `pop_star` |
| 2 | A Hundred Heads | `hundred_heads.png` | Serve 100 customers. | `hundred_heads` |
| 2 | Best Buds | `best_buds.png` | Make a regular your best friend. | `best_buds` |
| 2 | Till Tycoon | `till_tycoon.png` | Earn $10,000 of salon money in total. | `till_tycoon` |
| 2 | Grand Opening | `grand_opening.png` | Grow the Dump into the Grand Spa. | `grand_opening` |
| 2 | Chain Reaction | `chain_reaction.png` | Open a second salon: buy a franchise licence. | `chain_reaction` |

The pictures are 512x512 and drawn by `tools/card/art.py` (`python tools/card/build_card.py` makes them again, together with the card's own art).
No picture shows a slap: Roblox does not allow violent contact in icons.
