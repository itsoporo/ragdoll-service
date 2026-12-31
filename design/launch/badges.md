# Badges

Twenty-nine badges, the same twenty-nine that are stamps on the stylist card. The game works without them: a badge whose id is empty in
`Config.BADGES` is skipped and its stamp still shows on the card. Fifteen exist: batch 1 was made on 2026-12-29, batch 2 on
2026-12-30 and batch 6 on 2026-12-31 (ids in `Config.BADGES`). Batches 3 to 5 are still to be made.

Five badges a day (GMT) are free per game; more cost Robux. So make one batch a day.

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
| 3 | On the Board | `on_the_board.png` | You made the leaderboard. Your name is up in lights. | `on_the_board` |
| 3 | Podium Material | `podium.png` | Top three on a leaderboard. | `podium` |
| 3 | Top of the Shop | `number_one.png` | First place on a leaderboard. Take a bow. | `number_one` |
| 3 | Better Together | `better_together.png` | Serve 5 customers with another player. | `better_together` |
| 3 | Salon Pet | `salon_pet.png` | Your salon has a pet now. Please keep it off the chairs. | `salon_pet` |
| 4 | S-Tier Stylist | `s_grade.png` | Get an S grade: a perfect 100%. Now act like it was easy. | `s_grade` |
| 4 | There Was a Fly | `first_slap.png` | Your first slap. There was a fly. It got away. | `first_slap` |
| 4 | Walk-In | `walk_in.png` | You walked in. No appointment, no plan, great hair. Welcome! | `walk_in` |
| 4 | Buzz Kill | `buzz_kill.png` | Score 6 in one round of Fly Swat, after hours. | `buzz_kill` |
| 4 | Slap Happy | `slap_happy.png` | Score 12 in one round of Fly Swat. High five! | `slap_happy` |
| 5 | No Flies on Me | `no_flies.png` | Score 16 in one round of Fly Swat. The customer never noticed. | `no_flies` |
| 5 | Hairborne | `hair_borne.png` | Score 6 in one round of Wig Rescue, after hours. | `hair_borne` |
| 5 | Wig Wrangler | `wig_wrangler.png` | Score 11 in one round of Wig Rescue. Stack them high. | `wig_wrangler` |
| 5 | Big Wig | `big_wig.png` | Score 15 in one round of Wig Rescue. Bow down. | `big_wig` |
| 6 | Wrong Number | `wrong_number.png` | Get through a customer's phone call. Smack it away or wait it out. | `wrong_number` |
| 6 | Sticky Situation | `sticky_situation.png` | Get the gum out of a customer's hair. Soap, pull, rinse. No scissors! | `sticky_situation` |
| 6 | Lost and Found | `lost_and_found.png` | Pull something lost out of a customer's hair. So that's where the remote went. | `lost_and_found` |
| 6 | Hydration Station | `hydration.png` | Give 25 customers a drink of water. Most of it went in. | `hydration` |
| 6 | Keep the Change | `keep_the_change.png` | Earn $500 of salon money in tips. They insisted. | `keep_the_change` |

Batch 6 was made with Open Cloud: `POST /legacy-badges/v1/universes/10793284830/badges`, multipart, the picture as `files`, `paymentSourceType` 2 (group) and
`expectedCost` 0, so that it fails instead of charging.

The pictures are 512x512 and drawn by `tools/card/art.py` (`python tools/card/build_card.py` makes them again, together with the card's own art).
No picture shows a slap: Roblox does not allow violent contact in icons.
