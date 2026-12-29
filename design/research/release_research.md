# Release research: what decides whether ad clicks stay (December 2026)

Research date: 2026-12-29. Builds on [growth.md](growth.md) (discovery signals, benchmarks, store page) and
[gamefeel.md](gamefeel.md) (springs, hitstop, squash) and does not repeat them.

How to read the claims: **[R]** Roblox docs or staff post. **[API]** Roblox public web API, read 2026-12-29 about 05:58 UTC.
**[Dev]** one developer's report on the DevForum. **[3P]** third party. **[Us]** our own inference or proposal, not evidence.

**Limits.** No gameplay was watched or played for this; claims about a competitor's opening come from its store text, badges and
written guides. "Badge share" below is one badge's total awards divided by another's. It is a rough stand-in for a funnel, not
Roblox retention data. Nobody outside a studio can see a competitor's D1 or D7.

---

## Short version

1. **We have a direct competitor, and it is 14 days old.** PorePop! had about 24,300 players on and 9.4M visits. It is pore pulling,
   with friends cleaning the same face together. growth.md does not know about it. Our edge has to be the comedy: floppy hands,
   a whole makeover, a customer who reacts.
2. **Only about 34% of PorePop's players finish the first face.** 80% of Skincare Spa's finished the first customer. A short, finished
   first customer is the clearest gap we can win.
3. **Ads cannot buy 10k CCU.** They buy a test. Ad players are left out of the Home ranking, and Home generally will not show them
   the game again.
4. **Joining by a friend, invite or private server counts for ranking. A typed code that teleports is not on that list.** Codes are
   for streamers; the Invite button has to be the main door.
5. **Two planned passes have problems as described.** A boombox cannot play "any song", and a green glowing "Time Stone" is close
   to Marvel's.

---

## 1. The market today [API]

| Game | Created | Playing | Visits | Likes | What it shows |
|---|---|---|---|---|---|
| [PorePop! Removes Blackheads ASMR](https://www.roblox.com/games/77232387362321) | 2026-12-15 | 24.3k | 9.39M | 74% | One face, one action, friends on the same face, 6 per server |
| [Pimple Pop Clinic!](https://www.roblox.com/games/72905171016695) | 2026-10-26 | 2.0k | 9.6M | 76% | Spa with many services; sells heavy multipliers (up to x512 luck, 1,599 R$) |
| Barber Simulator (67 Studio Games) | 2026-10-14 | 164 | 18.7M | 89% | Well liked, and nearly empty 11 weeks after creation |
| [Skincare Spa](https://www.roblox.com/games/85121574456172) | - | 16 | 23.3M | 91% | Same story |
| [Diner Chaos](https://www.roblox.com/games/73993068533278) | - | 1.3k | 8.9M | 93% | Co-op 1-4, day by day, closest to our structure |
| Restaurant Tycoon 3 | - | 5.4k | - | 95% | The sim that lasts: a place you own and decorate |
| Thrift Off! | 2026-11-29 | 115k | - | 95% | Everyone gets the same theme, boards are rated side by side |
| Cut To Fit | - | 18k | - | 65% | Ships a free "CUTE MODE" switch for squeamish players |

What this says:

- **The beauty niche spikes and dies.** Two games with about 90% likes and around 20M visits are close to empty. Likes did not save
  them. Whatever we launch needs a reason to come back in week 2, not only a good first day. [Us]
- **Physics comedy gets clicks but splits opinion.** Newer ragdoll games sit at 57-79% likes (RagDoll Airplane 57%, Half Ragdoll 76%,
  Fight 100 Ragdolls 79%); the much older Hyper Realistic Ragdoll has 92%. The floppy hands must read as funny, never as broken controls. [API for the numbers, Us for the reason]
- **A finished result shown side by side works.** Thrift Off! is the largest of these by far. Rounds are a theme vote, a few minutes
  of building, then everyone rates everyone, and placing last still pays
  ([guide](https://thriftoffguide.wiki/guide/thrift-off-how-to-play), [guide](https://progameguides.com/roblox/complete-thrift-off-beginners-guide/)) [3P].
  That is good support for our Compete mode.

## 2. The first 60 seconds

**Badge shares [API]**

| Game | From | To | Share |
|---|---|---|---|
| Grow an Egg | first badge 14.8M | first hatch 13.8M | 93% |
| Skincare Spa | Welcome 11.17M | First Customer 8.92M | 80% |
| Feed a Million People | Welcome 4.51M | First Bowl 3.60M | 80% |
| Barber Simulator | Three Stars 9.17M | First Hire 3.68M | 40% |
| Barber Simulator | Three Stars 9.17M | Level 10 1.88M | 20% |
| PorePop! | Welcome 5.47M | Fresh Start (first full face with aftercare) 1.86M | 34% |

PorePop's first face is long and includes aftercare, so 34% is partly the length of the task. That is the lesson: **the first
"done" must come early**. [Us]

**How Barber Simulator opens** ([written walkthrough](https://allthings.how/how-to-play-roblox-barber-simulator-cuts-shaves-and-star-ratings/)) [3P]:
the first customer is already waiting. Gold arrows on the floor point at the next thing to do. The first quest is "USE THE SCISSORS",
then a counter runs to 10 customers. The customer shows a reference photo, the job ends in stars, and the next tool arrives at level 3.

**What ad players do.**
- GET OUT's developer reported that 45% of new players never pressed the one button on the first screen, in a week when about 85% of
  new plays came from ads. With ads on, average session was 9-10 minutes against 19-21 without, and D1 about 3% against 5-8%. The
  developer also saw weaker devices ([thread](https://devforum.roblox.com/t/4838351)) [Dev].
- Huss Tackle's developer cut the under-60-second bounce from about 30% to 15% or lower with onboarding work alone
  ([thread](https://devforum.roblox.com/t/4960622)) [Dev].
- Roblox's own advice is to teach only the essentials, get to the fun quickly, set the early thresholds low and end onboarding on a
  deliberate moment of joy ([docs](https://create.roblox.com/docs/production/game-design/onboarding)) [R].

**What it means for us [Us].** The plan now adds a save slot picker, a mode picker, a content switch screen and a title screen before
the first touch. Each one is a place to lose ad players. Proposed first join:

| Time | On screen |
|---|---|
| 0-5 s | Already behind the chair. Slot 1, solo, no slot or mode screen. The customer is talking. |
| 5-10 s | One card: "Pimples and pores?" with two large buttons, *Bring it on* and *No thanks*. The user asked for this before the salon, so it stays, as the only question. |
| 10-20 s | Hands follow the mouse or thumb, and the customer reacts to the first touch. |
| 20-40 s | First payoff: a nose strip or one huge pimple. If switched off, a wild tuft of hair that snaps off. |
| under 3 min | Mirror, stars, tip, before and after card. Then the Invite button, then slots and modes. |

Targets to aim for: 80% finish the first customer, 15% or fewer gone within 60 seconds. Both are numbers another game reached.

## 3. Coming back (D1 and D7)

growth.md has the benchmarks (D1 median 10.3%, D7 median 1.6%). New evidence:

- **Diner Chaos:** Day 1 cleared 1.42M, day 10 reached 202k, so 14% of them got to day 10. Only 28k have the badge for reaching day 10
  solo, so roughly 86% of its day-10 players were not solo [API]. Friends may cause people to stay, or people who stay may bring
  friends; this cannot tell which. Either way our day structure plus co-op is the right shape. [Us]
- **Ad players need their own road back.** "[T]he user acquired through an ad will generally not subsequently see your game in RFY"
  ([Discovery FAQ](https://create.roblox.com/docs/discovery-faq)) [R]. They return through Continue Playing, a friend or a notification.
  We have no notification opt-in in `src/` today (`ExperienceNotificationService` is not used).
- **Our unlocks are slow.** ROADMAP.md puts clippers on day 11, teeth on day 20 and makeup on day 23. If only a small share reach day
  10, most players never see most of the game. Bring one new service into each of the first five days. [Us]

## 4. Friends and invites

- Home ranking counts *intentional co-play*: days someone comes back to play with friends through joins, invites or private servers
  ([docs](https://create.roblox.com/docs/discovery)) [R]. **A code plus `TeleportAsync` is not named there**, so assume it does not
  count. [Us]
- The code can travel inside the normal invite. `ExperienceInviteOptions` takes a prompt message and up to 200 characters of
  `LaunchData`, and `GetJoinData().ReferredByPlayerId` says who sent it
  ([invites](https://create.roblox.com/docs/production/promotion/invite-prompts)) [R]. We call `PromptGameInvite` with no options in
  `HudTitle.luau` and `HudDay.luau`, so a friend who accepts lands with no idea which salon to go to.
- `Player.FollowUserId` names the friend somebody joined through ([staff post](https://devforum.roblox.com/t/5025081)) [R].
- **Do this [Us]:** if `ReferredByPlayerId` or `FollowUserId` points at a player on this server, skip the title and show one card,
  "Join Sam's salon?". The host still accepts. The typed code stays, aimed at streamers.
- Friend joining into reserved servers entered beta on 14 December (same post). We do not need it: our plan already keeps several
  salons in one normal server. Leave free places in each server, or friends cannot join.
- Avoid the words "social hangout" in the title and description. Roblox classes a game that describes itself that way as one, and
  that raises the age limit ([maturity docs](https://create.roblox.com/docs/production/promotion/content-maturity)) [R].

## 5. What players pay for

| Game | What it sells (R$) [API] |
|---|---|
| Barber Simulator | x2 Cash 449, VIP 1,499, Autocash 99, All Tools 149, Night Shift 199, Instant Clean 99, starter pack 49, cash 35-2,799 |
| Diner Chaos | Second Chance 25/49/99, upgrade reroll 19, VIP 199 |
| Thrift Off! | VIP 399, 2x Cash 399, Dye Kit 149, Big Board 99 |
| PorePop! | about 48 single tools at 40-160, Endless Mode 299 (free after 20 patients), Trypophobia Mode 299 (free after enough patients), VIP 499 |

- Our planned prices (149-399) are in the normal range. Under 50 R$ we only have the 25 R$ cash pack. A **starter pack at about 49 R$**
  with something visible in it, such as a watch, a glove colour and some cash, is the better first purchase. Barber Simulator sells one.
- **A rewind is a proven kind of purchase.** Diner Chaos sells second chances, and Crash Down a Hill sells a "Time Machine" pass at
  499 [API]. Selling a single rewind for 25-49 R$ beside the pass is worth a test. [Us]
- **PorePop charges 299 for its phobia switch** unless you earn it. Keep ours free and say so in the description. [Us]

**Rules that affect the plan [R]**

- **Decor rolls** ([docs](https://create.roblox.com/docs/production/monetization/paid-random-items)). Cash can be bought with Robux, so
  every roll is a paid random item. Show every outcome with a percentage that adds up to 100% before the roll, including any luck
  boost. A paid shop refresh counts too. Every result must give the player something, so a duplicate needs a value such as cash back.
  Where `ArePaidRandomItemsRestricted` is true, sell the item directly at its expected price: 10 Robux at 5% odds means 200 Robux.
- **Boombox.** An audio asset can be *Restricted* or *Open Use*, and a restricted one loads only in games its owner allowed
  ([asset privacy](https://create.roblox.com/docs/projects/assets/privacy)). So many typed ids will be silent. Copyright is the
  second risk: Huss Tackle's developer says the first version was taken down over copyrighted music [Dev]. Ship a picked list from the
  Creator Store, keep the id box as an extra, show "This sound isn't shared with our game" when it fails, and give everyone else a
  mute. Do not sell it as "any song".
- **Decor TVs** must not pay players for watching a feed. Roblox moved against games that reward watching short videos in August 2026
  ([report](https://games.slashdot.org/story/26/08/28/0027222/roblox-is-cracking-down-on-games-that-reward-kids-for-doomscrolling)) [3P].
  A passive mood bonus for owning a TV is a different thing. [Us]
- **"Time Stone"** with a green glow matches the Marvel item in name and look. Keep the green warp, change the object and the name: a
  salon egg timer or a wind-up pocket watch, "Rewind Timer". [Us, not legal advice]

## 6. Before spending on ads

**The sum that matters [Us].** Players online = plays per day x minutes per session / 1,440. At 10 minutes a session, 10,000 online
needs 1.44 million plays a day. At Roblox's published average cost per play, $0.0073 to $0.0187 depending on the goal
([staff post, November 2025](https://devforum.roblox.com/t/4084863)) [R], that is **about $10,500 to $27,000 every day**. Home has to
do the lifting; ads tell us whether the game is ready.

**Thumbnail click rate.** Roblox publishes no benchmark that we could find. One third party gives an average of 1.2% and 5% or more for
the top tenth ([BLOXG](https://bloxg.com/statistics/roblox-advertising-benchmarks)) [3P]. Huss Tackle's developer went from 1.8% to
3.1-3.6% after about 50 thumbnails. But one of those ads had 2,536 clicks and 4 reported plays, so **judge an ad on plays and minutes,
not on clicks** [Dev].

**What the thumbnails of these games have in common** (looked at side by side): one face, one tool, one short verb such as "CUT HAIR".
PorePop and Pimple Pop use an extreme close-up of a single pore. Ours should be a silly face with a floppy glove caught in the act.
Roblox bans violent contact, open wounds and gambling images on thumbnails and icons, so no gore and no slot machine for the decor roll
([docs](https://create.roblox.com/docs/production/promotion/thumbnails)) [R].

**Order of work**

1. **Kids and Select gate.** Until it is passed only age-checked players of 16 and over can play. It takes **100 unique plays by highly
   engaged, age-checked players within 60 days** ([docs](https://create.roblox.com/docs/production/publishing/kids-and-select), updated
   18 December) [R]. growth.md left 100 or 500 open; the docs say 100. Progress is under Publish Settings > Manage Audience. An
   expedited review costs a refundable 50,000 R$. Ads Manager has a campaign goal for this gate that stops when it is reached
   ([docs](https://create.roblox.com/docs/production/promotion/ads-manager)) [R].
2. **A real cheap phone.** ROADMAP.md says no one has tested on one.
3. **Pre-roll ads.** Roblox now shows a skippable video ad to some mobile players as they join. Games that need changes to their join
   flow get them from 15 February 2027 ([staff post](https://devforum.roblox.com/t/5032249)) [R]. A timer or a customer that starts on
   join would run behind the ad. Hold both until `Player.Presence` says the player is connected.
4. **Small test campaign.** Up to 25 thumbnails per campaign. Give ad joiners launch data so the funnel can be split by source [R].
5. **Spend more only if ad players reach** [Us, proposed]: 70% finish the first customer, 20% or fewer gone in 60 seconds, 10 minutes
   average session, 8% D1. If not, fix the first three minutes and test again.

`src/server/Analytics.luau` tracks Joined, Pressed play, First cut, First bell, Day 1 closed, Day 2 started. Add *First touch* and *First
payoff* between play and bell, and log *Invite sent* and *Friend joined* as separate events.

## 7. Rewind effect

**What good ones do**

- **Prince of Persia: The Sands of Time** limits the rewind to about 10 seconds and shows what is left on a gauge. A visible, limited
  amount makes it a resource.
- **Braid-style rewinds** wash the colour out, make the screen drift, and replay each sound backwards at the moment it happened. The
  effect gets stronger with rewind speed, and moving things leave trails
  ([build log](https://www.gamedeveloper.com/programming/braid-style-rewind-system-05)).
- **A puzzle developer's playtest** found that rewinding with no visual effect was "a really bad idea": players did not understand why
  they had lost control. The fix was greyscale with one important colour kept, plus a rewind icon. A VHS look was tried and dropped
  because it did not suit the art ([article](https://www.gamedeveloper.com/design/time-manipulation-in-unity---rewinding-time)).

**Recipe for ours [Us; timings are starting values, not tested].** About 1.8 seconds for 10 seconds of history.

| Time | Picture | Sound |
|---|---|---|
| 0-0.15 s | Freeze. Hands lock and the timer pops up in the glove. | Click, then the music ducks |
| 0.15-0.35 s | A green ring grows from the timer across the screen. Inside it the world is already washed out. | Rising whoosh |
| 0.35-1.45 s | History plays backwards at a steady speed: hair flies back on, water runs up. Drained colour with a green tint and a green edge vignette. Ghost copies trail the hands. A ring around the timer empties. | Reversed snips and slaps, ticking that speeds up |
| 1.45-1.8 s | Colour snaps back, small camera punch, customer blinks: "Did we just...?" | Ding, music returns |

- **The hair flying back on is the show.** The screen effect only supports it, so spend the effort on the reversed playback.
- Building blocks: `ColorCorrectionEffect` and a small `BlurEffect` parented to the Camera, so only that player sees them. Roblox has no
  custom shaders, so the vignette and ring are UI images. No flicker: WCAG allows at most three flashes a second
  ([rule](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)). With `ReducedMotionEnabled`, use the tint,
  the ring and a short cross-fade.
- Record on the server what the salon would need to undo, with times. Replaying hand poses is only for looks and can be local.
- Decide two rules before building: in co-op, everyone sees who rewound; in Compete, it is off or both get one. Otherwise it is
  pay to win.

## 8. Upgrade reveal

**What good ones do**

- **Anticipation.** Too little and an action has no weight, too much and it feels slow. **Squash and stretch** should keep the volume:
  flatter means wider ([12 principles for games](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games)).
- **Let people skip.** Clash Royale opens chests at a slow and a fast speed. One reviewer called the fast one "a huge time and anxiety
  saver" after 100 chests ([breakdown](https://discover.therookies.co/2020/02/24/game-design-ux-best-practices-detailed-breakdown-of-clash-royale/)).

No source gave exact timings, so these are ours to tune [Us]:

| Time | What happens | Sound |
|---|---|---|
| 0-0.4 s | Camera glides to the station and stops with the object in the middle third | Soft whoosh |
| 0.4-1.0 s | The old object trembles and fills with white from the bottom up. Specks are pulled in. | Brewing bubble, rising pitch |
| 1.0-1.12 s | Squash: 0.6 height, 1.3 width. Fully white, and **this is where the model is swapped**. | Half a beat of silence |
| 1.12-1.45 s | Springs to 1.15 tall, white drains off, star burst and one flat ring | Pop, then a bright chime |
| 1.45-2.0 s | Settles, a glint sweeps across, name and what it does slide in at the side | Sparkle tail |

- Any press skips to the settled object. From the third upgrade in one visit, use a 0.6 second version with no camera move.
- `Highlight` with a solid white fill does the white-out on any model and needs no new material. Destroy it afterwards: only 255 can
  exist and disabled ones count ([docs](https://create.roblox.com/docs/reference/engine/classes/Highlight)) [R].
- Hold the customer's patience timer while the camera is away. With reduced motion, cut to the station and cross-fade.
- Particles: two to five simple layers (burst, ring, slow sparkles) from drawn textures look better than one dense default emitter.
  The installed `roblox-vfx` skill covers the settings.

---

## 9. The ten changes most likely to matter

Ranked by expected effect on whether a new player stays, and then by cost. The order is our judgement.

1. **One question, then hands on a face.** First join skips slot and mode screens, the payoff comes by 40 seconds and the first customer
   is finished in under 3 minutes. *Why:* bounce is a top Home signal, 45% of one game's ad players never pressed the first button, and
   finishing the first customer is where PorePop (34%) and Skincare Spa (80%) differ most.
2. **Lead with what PorePop cannot copy quickly.** Sell floppy hands, a whole makeover and customers who react, not pore pulling. *Why:*
   the pore niche now has a leader with 24k players; the comedy angle in it looks open.
3. **Make Invite the main door to a shared salon.** Put the salon in the invite's launch data, send a friend straight to the host, and
   offer it right after the first finished customer. *Why:* it counts toward ranking and a code probably does not, and about 86% of Diner
   Chaos' day-10 players were not solo.
4. **Test on a cheap phone and fix what it shows.** Load time, memory, frame rate, thumb reach, and waiting for the pre-roll ad. *Why:*
   ad players had weaker devices, and this has never been tried on real hardware. Nothing else here matters if it stutters.
5. **Something new on each of the first five days.** Pull clippers, teeth and makeup forward, and tease tomorrow's on the day card.
   *Why:* only 14% of Diner Chaos' day-1 players reached day 10, so most of ours would probably never see day 11's clippers.
6. **A reason to come back tomorrow, plus notifications.** A regular who books for the next day, a daily first-shift bonus and an opt-in
   prompt after a good day. *Why:* Home generally will not bring ad players back, and play days are a top signal.
7. **Pass the Kids and Select gate before the big push.** Keep it Mild with cartoon goo, a free phobia switch and a finished questionnaire.
   *Why:* under-16s cannot play until 100 highly engaged players have.
8. **Compete as a short round with a side-by-side reveal.** Same customer, 3 to 4 minutes, both heads turn to camera, others vote,
   everybody gets paid. No bought advantage. *Why:* Thrift Off! has 115k players on that loop, and the reveal is a ready-made clip.
9. **Thumbnails tested in small batches, judged on plays and minutes.** One silly face, one glove, one verb, one final game name. *Why:*
   it decides the cost of every play, and one developer doubled the click rate by testing.
10. **Fix the shop's risks and add a cheap first buy.** Rename the Time Stone, sell the boombox honestly, show decor odds, give duplicates
    a value, add the 49 R$ starter pack. *Why:* a takedown at launch costs more than any pass earns. Selling comes after D1 looks
    healthy.

The upgrade reveal, rewind and new particles are not in the ten by themselves. They make 1, 5 and 8 land better, but none is likely to
keep a player who left in the first minute.

## 10. Not verified

- Nobody watched the first minute of these games. Someone should play PorePop!, Diner Chaos and Thrift Off! for ten minutes each,
  on a phone, before the first-customer rework is final.
- Player counts are one moment in time, in the holiday season.
- That a code join does not count as intentional co-play is our reading of the docs. Roblox does not say it outright.
- The Prince of Persia description is from general references, not a developer source.
- The cost per play is from November 2025. Expect it to differ now.

## Installed skills

- `roblox-ui` from [TabooHarmony/roblox-brain](https://github.com/TabooHarmony/roblox-brain) and `roblox-vfx` from
  [nonlooped/roblox-suite](https://github.com/nonlooped/roblox-suite), both MIT, pinned and unchanged. See each `SOURCE.md` under
  `.claude/skills/` and `.agents/skills/`.
- Considered, not installed: [isaiahagi/roblox-ui-skill](https://github.com/isaiahagi/roblox-ui-skill) has strong advice against
  generic-looking UI, but depends on scripts and an installer.
