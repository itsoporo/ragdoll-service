# What brings players back: market and rules (read 2027-01-01)

Adds to [growth.md](growth.md) and [release_research.md](release_research.md); only what is new or changed is here.
**[R]** Roblox or PEGI page. **[API]** Roblox's public game and badge counts, read 2027-01-01 07:17 UTC. **[3P]** third party.
**[Us]** our own numbers or our reading. Nobody outside a studio can see a rival's D1 or D7, and no rival was played for this:
"why it works" is our reading. Badge shares are one badge's total divided by another's, a rough stand-in for a funnel.
Cost: **S** = reuses a system we have. **M** = new rules, a screen and tests. **L** = a new system, or content for ever.

## Short version
1. **We have most of the usual hooks already**: punch card, playtime gift, doorstep presents, daily and weekly goals, a daily event, a daily VIP,
   regulars with bookings, badges, boards, pets, decor, franchise. More daily rewards will add little.
2. **What is thin is variety and a reason that involves somebody else.** The best toys come late, customers differ mostly in looks, no one can
   compare a haircut with a friend's, and nothing outside the game calls a player back.
3. **Three rating traps** sit close to ideas we might like: galleries of players' work, gift boxes paid with cash, and streaks that break.

## 1. What Roblox's Home rewards now [R]
| Weight | Signal | What it means here |
|---|---|---|
| Most | Play-through rate; first-play bounce under 60 s and at 61-180 s | 12% of our first visits end in 1 minute, 38% in 3 [Us] |
| Most | **Play days per user**: day 1, days 2-7, days 8-28 | Ten minutes on four days beats one long evening |
| Most | Playtime per user, at most 60 minutes a day | No reason to build for marathons |
| Next | **Intentional co-play days** (joins, invites, private servers), qualified sessions, spend days, Robux spent | Coming back *with a friend* counts separately |

- Qualified play-through rate is gone since June 2026, replaced by the first row. There is no single "D7" signal: they average days played.
- Only players who arrive through Home count. Players from ads never do, even when they return through Home. Nearly all of ours came from ads
  [Us], so Home has hardly judged us yet. Signals are a moving window, and a weak start is not held against a game.
- Roblox's own advice: D1 comes from the core loop, the first session and performance; D7 from progression, clear goals and **variety**; D30 from new content and social play.

Sources: [Discovery](https://create.roblox.com/docs/discovery), [FAQ](https://create.roblox.com/docs/discovery-faq), [staff Q&A](https://create.roblox.com/docs/videos/recommended-for-you-algorithm-q-a), [Retention](https://create.roblox.com/docs/production/analytics/retention).

## 2. The neighbours today [API]
| Game | Made | Playing | Likes | What to notice |
|---|---|---|---|---|
| [Salon Empire!](https://www.roblox.com/games/118817051223627) | 23 Dec | 14.9k | 99% | **New direct rival, 9 days old.** 89% post a first video, 82% hire a stylist, 32% reach 10 happy customers, 24% the second salon |
| [Barber Empire](https://www.roblox.com/games/129516203408961) | 31 Oct | 6.8k | 77% | Followers, hired barbers, special customers, pass, co-op |
| [PorePop!](https://www.roblox.com/games/77232387362321) | 15 Dec | 19.2k | 72% | Still 34% finish the first face |
| [Thrift Off!](https://www.roblox.com/games/111608858745844) | 29 Nov | 106k | 95% | Same theme for all, then rate each other. Two contests a week |
| [Restaurant Tycoon 3](https://www.roblox.com/games/119048529960596) | Jan 2025 | 4.1k | 95% | Lasts: new dishes on a named date, odd customers, offline income |
| [Diner Chaos](https://www.roblox.com/games/73993068533278) | 24 Sep | 1.0k | 93% | 14% of day-1 clearers reach day 10; 17% have cleared a day as four |
| [Barber Simulator](https://www.roblox.com/games/134026357772960) | 14 Oct | 136 | 89% | Well liked and empty. So is Skincare Spa: 91% and 15 playing |

Likes do not keep a beauty game alive. The median game that reached 10,000 players keeps 61% of its peak after 7 days and 8% after 30
([ROLearn](https://rolearn.dev/guidance/first-week-retention-optimization/) [3P]; these are player counts, not retention).

## 3. The patterns
| Pattern | Who uses it | Why it works | What we have / what is missing | Cost | Phone, 7 minutes |
|---|---|---|---|---|---|
| **A new toy each visit** | Diner Chaos (team picks an upgrade each day), Salon Empire | Curiosity is the cheapest reason to open a game again | `Taste` lends one late tool **once**. Clay mask is for sale on salon day 11, brows 17, teeth 18, makeup 21, massage 23 | S | Yes |
| **Customers who change the job** | RT3 (rude, runaway and guest-star customers), Diner Chaos (midnight regulars), Salon Empire (VIPs, celebrities) | One twist times every service we own gives many new haircuts | 5 personalities, 3 surprises, VIP, grudges. Few change *how you work* | S-M each | Yes: one rule, seen at once |
| **Something is waiting for you** | Grow a Garden (grows while away), RT3, adult shop sims | An open question pulls harder than a prize | Regulars book for tomorrow and have five-part stories. **No notifications at all** | S-M, plus dashboard steps by the owner | Yes |
| **Same task for everyone, compare** | Thrift Off!, [Beauty Studio Royale](https://www.roblox.com/games/130059126560606) (same client for all, daily), [Barber Showdown](https://www.roblox.com/games/72073966858317) | A new reason daily without new content, and friends give it meaning | The Daily VIP is already the same person everywhere. No score is kept | M | Yes: one customer |
| **The shop earns while you are out** | Salon Empire, Barber Empire, RT3, [Run a Restaurant!](https://www.roblox.com/games/77843161404023) | Every return starts with a present | Nothing. The owner does not want helpers who cut hair; side chores are fine | M | Yes |
| **Better with a friend** | Diner Chaos, Barber Showdown (+10% per friend), PorePop | Friends bring each other back, and Home counts it | Co-op, crew goal, Compete. 85 opened an invite, 8 friends arrived [Us] | S-M | Yes, if joining is one tap |
| **Empty slots to fill** | RT3, Thrift Off! (Finds book), Bee Swarm | People remember what is unfinished | Book covers regulars, styles, kinds, moods. Surprises leave no trace there | S | Yes |
| **A fixed day for news** | RT3 (names the date of the next dishes), Thrift Off! (Thursday and Saturday contests) | Turns updates into a habit | Updates come, but on no announced day. Nine events rotate | S to build, L to keep up | Yes |
| **A fame number that jumps** | Salon Empire, Barber Empire, ASMR Spa Empire, Fresh Fades | Every customer moves something visible | Rank exists but hides on the card. Four rivals tell it as "go viral", so we would look like a copy | S-M | Yes; later, as magazine readers |
| Monthly pass | Barber Empire, Barber Showdown | Goals for a month | Needs players who already stay a week | L | Later |
| Voting on pictures of others' work | Thrift Off! | Judging is fun and pays | **Rating trap, section 4** | L | No |
| Trading | Murder Mystery 2, Adopt Me! | Things gain value | Scams, paid-item trading rules, children | L | No |

**The Grow a Garden warning:** its developer gave up weekly events because they were "just too hard to keep fresh" and moved to deeper
systems ([PC Gamer](https://www.pcgamer.com/games/survival-crafting/robloxs-top-experience-grow-a-garden-is-shifting-into-a-new-era-and-promises-deeper-farming-after-a-series-of-disappointing-updates-i-hope-the-community-can-see-this-change-as-a-positive-attempt-to-keep-the-game-fresh-and-enjoyable-for-everyone/) [3P]).
Prefer parts that combine (twist x service x customer) over one-off events.

## 4. Rules that limit the ideas
- **No gallery of players' work.** "Media sharing" means tools in the game that let others see videos, images, text or 3D models from
  somebody's gameplay, and it makes a game **16+** [[R](https://create.roblox.com/docs/production/promotion/content-ratings)]. Compare **scores and names**, never pictures of haircuts. Two people seeing
  each other's customer live in one salon looks like ordinary play [Us]. SAVE COVER saves to the player's own gallery, which is not covered.
  Check one thing: guests can see the host's cover wall. It is drawn from data, but it is the closest thing we have to sharing.
- **No free drawing**, including pixel grids and drawings that vanish: 16+ [R, same page]. Any new tool must fill a fixed shape.
- **No feed.** A feed that plays by itself and rewards watching is barred from Kids and Select [[R](https://devforum.roblox.com/t/roblox-kids-and-select-new-restrictions-on-reward-driven-media-feeds/4829188)]. A "viral" idea stays one number.
- **Gift boxes bought with cash** are paid random items, because cash is sold for Robux: show every chance, adding up to 100%, and obey
  `ArePaidRandomItemsRestricted` [[R](https://create.roblox.com/docs/production/monetization/paid-random-items)]. PEGI makes them **PEGI 16** [[R](https://pegi.info/what-do-the-labels-mean)]. Roblox says regional ratings also decide
  who can play, so the boxes may cost us under-16s in PEGI countries even at Minimal. That is our reading: **look at the questionnaire's
  Preview page, which lists closed regions.** Selling pets directly, or for earned Stamps only, would remove the question.
- **Daily rewards are fine; punishing absence is not.** PEGI 7 for rewarding return visits, PEGI 12 when players lose rewards or status
  by staying away [R, same PEGI page]. The punch card only pauses: good. **The goal streak drops to 0 after one missed day**
  (`MetaConfig.updateStreak`, `streakNow`): make it pause too. PEGI 16 hides this today, but it would matter once the boxes go.
- **Offers with a deadline or limited stock** are PEGI 12 [R, same PEGI page]. Keep prices plain, without countdowns.
- Roblox's creator terms also require following laws on "dark patterns, or other potentially addictive features" (quoted in a [forum thread](https://devforum.roblox.com/t/updates-to-the-roblox-terms-of-use-april-2026/4548394?page=2); the terms themselves were not read). We found no Roblox rule against streaks as such.
- **Notifications**: opted-in players aged 13+, one a day per game, personal and about something they can do now. No false hurry, no adverts, never
  required to play [[R](https://create.roblox.com/docs/production/promotion/experience-notifications)].
- **Stay at Minimal:** slaps occasional and cartoonish. Repeated mild violence, or jokes about burps and farts, moves us to Mild. Mild still
  reaches all ages, but Minimal is the owner's rule.

## 5. The eight most worth using here, ranked
Order = expected effect on days played, then cost. The order is our judgement. Measure each against players who joined after the publish.

1. **A borrowed toy every salon day of the first week (S).** Let `Taste` lend a different late tool each day instead of one once: mask, teeth,
   lipstick, cream, then brows and massage. The closing card shows tomorrow's. Half of our new players never close day 1 and only 2 had reached
   salon day 7 when we looked [Us], so almost nobody meets the best parts. Still sell them later: borrowing is the advert.
2. **Customers with a twist (S-M each, start with four).** One plain rule each: the sleeper (work softly or they wake), the one who changes
   their mind halfway, twins who must match, the one in a hurry who tips for speed. Each works with every service, which adds the most
   replay per piece of art. Show the twist as one picture on the ticket.
3. **"Somebody is waiting" (S-M, owner needed).** Regulars already book for tomorrow. End their visit on a question, ask for notifications
   right after a happy booking, and send one line when they are due. The owner creates the texts on the dashboard; the server needs a key
   or Roblox's Open Cloud package. Ad players rarely see us on Home again, so this is one of few roads back to them.
4. **Today's VIP, same head for everybody (M).** Keep each player's first score of the day and show it against friends, then everyone:
   names and numbers only. Reuse the weekly board's store with a daily scope. First try counts, so nobody has to grind.
5. **A reason to bring one friend (S-M).** One job that is funnier with two (one holds the wriggler, one cuts), and a small matching item for
   both when an invited friend finishes a customer. Roblox supports [invite rewards with a banner](https://create.roblox.com/docs/production/promotion/referral-system). First find out why 77 of 85 invites led nowhere.
6. **The salon earns a little while closed (M).** A tip jar or vending machine fills for a few hours, then stops, never spoils, and pours out
   on return. Nobody else cuts hair. Keep it under one good customer's pay, or it replaces playing and shrinks the cash packs.
7. **A Lost and Found shelf (S).** Everything pulled out of hair gets a slot in the Book, with silhouettes for what is missing and one silly line
   each. It gives the surprises, which the owner calls "very fun", a memory. Every new lost object is then a small, cheap update.
8. **One fixed day for news (S to start).** Every second Saturday: one twist, one lost object, one regular's chapter. Two to four weeks is
   Roblox's own pace for small updates, and the same day each time makes the habit. Prepare three drops before announcing the first.

**Above all of these:** the first session. 27% leave between picking up a tool and finishing the haircut, and 33% between customers one and
two [Us]. Those players never see any of the eight. Number 1 and a twist on customer two help there as well.

**Not now:** more login rewards, a monthly pass, trading, picture voting, hired cutters, a follower count told the rivals' way.

## 6. Not verified
- Nobody played the rivals. Somebody should play Salon Empire! for ten minutes on a phone: it is the closest game to ours and the best liked.
- Player counts are one moment on New Year's Day, in school holidays. Salon Empire! is too young to show whether it lasts.
- Our own figures are from the vault's notes of 30-31 December, mostly ad players, before the newest build.
- Genre tables for D1 and D7 on third-party sites contradict each other (tycoon D7 from 12% to 18%) and ROLearn withdrew its own as
  untraceable. Use the benchmark in Creator Hub.
- Whether PEGI 16 closes the game to under-16s in Europe, and whether our cover wall counts as media sharing: only the questionnaire can tell.
