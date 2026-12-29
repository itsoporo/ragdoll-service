# Hold the ad budget

**Verdict — 29 December 2026, build `f502838`.** I'd fund a phone playtest. I wouldn't buy traffic at scale. There is a game worth coming back for here. “You hold Granny still, I'll give her a mohawk. Last time I messed up and she came back asking me to fix it.” The opening sells that much fun, then spends three customers teaching the same trim. Even following the first lesson can cost you the tip.

Three imagined reactions, based on the evidence below. I used a ten-year-old to judge clarity. Verify [Roblox Select access](https://create.roblox.com/docs/production/publishing/kids-and-select) and [ad audience eligibility](https://create.roblox.com/docs/production/promotion/ads-manager) before assuming that audience can arrive this way.

| Who | Decision |
| --- | --- |
| Ten-year-old on a phone, fresh off the ad | “I want to see what happens when I mess up his hair. Poking the nose is funny. Why are you telling me to ring if the ticket still says scissors? Wait, I have to do the whole head again?” I'd leave at the second trim. |
| Returning on the third real day | “Did the stunt granny come back with the haircut I gave her? Can I pick what she gets this time?” I'd check the appointment. Another receipt and a brush won't keep me for a shift. |
| Studio lead | The first ad could sell a lot of clicks. I see no evidence those clicks become a second voluntary haircut, a friend joining the chair or a purchase that still feels good tomorrow. I'd test those three outcomes before commissioning another room. |

## Where I expect to lose the most people

Ordered by how many starters encounter the problem and how likely it is to make them leave. Earlier problems affect almost everyone. Later ones affect smaller groups or potential return visits. These are bets to test, with no measured exit rates.

### 1. The first touch that matters comes too late

The [icon](../launch/icon_512.png) reads instantly at small size. One glove, one screaming face, one dangerous-looking haircut. The [fumble](../launch/thumb1_fumble.png) is the best ad because the two rubber arms explain the joke even with the sound off. “Ragdoll Service” alone could be a physics sandbox.

A fresh solo player can use the default save and room. They still hit [PUNCH IN, two treatment choices and OPEN THE SALON](../../src/client/HudTitle.luau#L228). In my queued start it took another **8.2 seconds** from the server's play request until work was allowed. The skippable fly-in overlaps [the walk](../../src/server/Shift.luau#L491). Then [six skippable notes](../../src/client/HUD.luau#L269) teach nose, bench, scissors, movement, matching and bell. The phone says to rub the red hair while the [aim moves up to 56 pixels above the dragging finger](../../src/client/Input.luau#L149). Whether kids compensate is an open question.

**Smallest fix.** Seat Tilly during the first title. Keep both choices and the nose joke. If players then stall at Tools, borrow the [desktop scissors shortcut](../../src/client/HUD.luau#L1012) for this phone lesson. Watch where the first three swipes land and time the first visible clump falling.

### 2. The tutorial tells a careful player to settle for three stars

[The lesson says ring at 60](../../src/client/HUD.luau#L540). [The server accepts it](../../src/server/Shift.luau#L946). [The ticket](../../src/shared/Orders.luau#L453) still wants scissors until at most a fifth of the relevant hair is long. Here's a headless run of [the actual scoring code](../../src/shared/Orders.luau#L751) on Tilly, seed 328. I cut nonempty scalp cells in order to exactly 0.4, with no slaps or time penalty. Amounts precede extra rewards.

| Cells cut of 478 | Accuracy | Ticket | Overall | Stars | Base + tip |
| ---: | ---: | --- | ---: | ---: | ---: |
| 285 | 60% | Still cutting | 68 | 3 | $11 + $0 |
| 385 | 81% | Done | 85 | 4 | $15 + $15 |
| 404 | 85% | Done | 88 | 5 | $15 + $15 |

**Smallest fix.** Make Tilly's bell hint use the ticket's actual completion check. Keep the early finish and timeout as escape routes. If that makes the lesson too long, start her with one conspicuous overgrown patch. Test that the first prompted finish clears the ticket and earns a tip on a clean run.

### 3. The second customer gives away how repetitive the job is

On the normal fresh solo path I got Tilly, a walk-in and Granny Gertrude. Three trims. The faces change and [squirming becomes possible](../../src/shared/ReactionRules.luau#L9), but the hand still does the same work. The [close-up](../launch/thumb3_closeup.png) sells a decisive sweep with electric clippers. Even with unlimited cash, [stock and shift sizes](../../src/shared/Config.luau#L386) put those clippers after shift 11, **54 customers**. The [glow-up](../launch/thumb2_glowup.png) sells a throne and a transformed business. The first room upgrade takes at least 14 customers on this path.

Default first three closing offers are pimples, mohawk, brush. With both skin options off they're mohawk, no new kit, brush. The first face wash is 30 customers away either way. A player can reasonably conclude this is a game about rubbing red away.

**Smallest fix.** Give customer two a one-visit loan of the existing clippers for one obvious strip. Let the player keep the photo. Label the loan and when it returns. Test that against the current second trim with both treatment settings. Count completed second jobs and third starts.

### 4. NEXT CUSTOMER doesn't bring the next customer

The [reveal](../../src/client/init.client.luau#L914) and GLOSSIP are the reward. Keep them. But [NEXT only dismisses the cover](../../src/client/HUD.luau#L1165). Solo, I measured about **13.7 seconds** from bell to the next workable head, including the reveal. That's [six seconds to release the chair, a one-second gap](../../src/server/Shift.luau#L31) and [6.6 seconds to walk in](../../src/shared/Motion.luau#L25). Rush through and you wait. Linger over SAVE COVER and [patience can already be draining](../../src/server/Shift.luau#L783) behind it.

**Smallest fix.** Solo only, let NEXT finish the transition immediately. Start patience once the next chair is usable and the cover is closed. Test both an instant dismissal and a 30-second look.

### 5. Leaving on the last cover can cost the day advance, bonus and shop visit

In the [server test harness](../../tools/analysis/selftest.luau#L2072) I finished three perfect solo trims, quit and put the resulting profile into a fresh room. **Four seconds after the last bell** I kept all three served and the customer pay, but came back on day 1 without the bonus. **Seven seconds after** I kept the bonus and advanced to day 2. [Payment happens at the bell](../../src/server/Shift.luau#L637), [day credit when the chair clears](../../src/server/Shift.luau#L347). In both cases I left before buying. Both new rooms started a full shift and rejected my first kit purchase until closing. That's another three trims for someone who came back for a new tool.

**Smallest fix.** Settle the final solo job and day together, exactly once. Persist “truck waiting” until NEXT DAY. Repeat both quits and a quit just after buying on a real save. Require the same day, no duplicate bonus and immediate access to any pending shop.

### 6. On day three there's a great character buried under two calendars

[Granny remembers](../../src/server/Meta.luau#L328) a bad cut, can demand a repair and grows back the actual hair you left. That's the strongest idea in the game. Yet [the closing card](../../src/client/HudDay.luau#L210) uses tomorrow for both a tool available in seconds and an appointment tied to the next UTC date. At one good visit per real day, on day three you get the goose anecdote. The race cover comes at visit six at the earliest. Of [eight regulars](../../src/shared/MetaConfig.luau#L26), only Granny has that finale. [SAVE COVER](../../src/client/HudCover.luau#L337) is a device capture, so it doesn't build a personal in-game album.

**Smallest fix.** Change the card to “Next shift — Mohawk” and “Granny returns in 9h” using the real reset. Tease the race with an empty frame in the Book. Ask returning players who they came back for.

### 7. The players who need encouragement get the least

The [economy simulation](../../tools/analysis/selftest.luau#L3500) passed. Its no-gear runs still printed **0%** of shift goals reached for the clumsy model, 87% for baseline and 100% for great. Median minutes to clippers were 194, 109 and 72 respectively. These are scripted assumptions, rounded results and no evidence of human completion times. A 25% bonus for hitting the target repeatedly widens that gap.

**Smallest fix.** Make the first goal three paid customers. Keep the cash target as a distinction. Check slow phone players see a win and can afford their first supply without buying currency.

### 8. I have an invite button before I have a reason to invite

[FRIENDS and INVITE](../../src/client/HudTitle.luau#L115) lead to different flows. The [default shop](../../src/shared/Modes.luau#L6) gives us separate chairs when possible. The good story is one of us holding a moving head while the other cuts. [That teamwork already pays](../../src/server/Reactions.luau#L69). A brand-new partner can delay squirming, so don't promise an immediate fight. Compete gives us the same customer, then [compares scores](../../src/client/HudLobby.luau#L451) when we want to laugh at the two heads.

**Smallest fix.** After the first squirm, put “Help me hold the next one” on the host's cover. Open the existing invite with Co-op selected for confirmation. Measure pairs who both help and stay for another customer. In Compete show both finished heads before the numbers.

### 9. I can buy cash, but I can't buy the thing I just saw

[The smallest pack](../../src/shared/Config.luau#L507) is $250 in salon cash. The first default kit is $20. Cash can't bring the truck early. The more credible purchase is wearing my own watch and bracelets while I work. [Jewelry Box](../../src/shared/MetaConfig.luau#L781) adds a second wrist and finger slot, but [the gloves disappear](../../src/client/init.client.luau#L774) for the photo I'd share. [Planned passes](../RELEASE.md#L101) get no credit here for live sales.

**Smallest fix.** Show both wrists with and without the extra piece when I try to equip it. Let everyone pose their own gloves in a corner of the cover. Keep the face clear. Check that a player can explain what changes before opening a purchase prompt.

## What the pictures and competitors tell me

In the [front view](style/game-salon-front.jpg) the chunky blond locks, eyes and bell read beautifully. My eye then has to choose between the goal portrait, current strip, job list and duplicate tool pictures. In the [side view](style/game-salon-side.jpg) a squirm message crosses the hair I'm trying to fix. The newer code moves some of that clutter. Test the current phone build with only the next action emphasized. The [older phone cover](../png/play/r7-phone-cover.jpg) spends most of its space on the after shot. Try the [Book's paired framing](../png/play/r3-book-cover-wall.jpg) for one beat so I can see what I did. The [launch art](../launch/launch.md) is posed offline. Test the fumble against a genuine opening-room snip with safety scissors and a reaction. Judge by paid first haircuts per thousand impressions.

The [Roblox chart snapshot](https://www.roblox.com/charts?country=all&device=high_end_tablet) I checked on 29 December showed Thrift Off!, Hyper Realistic Ragdoll and PorePop! in Top Playing Now across devices, and Dress To Impress in Top Earning. Rankings change. Public descriptions and guides tell us the pitch, without revealing why people stay or spend.

* [PorePop!](https://www.roblox.com/games/77232387362321/PorePop-Remove-Blackheads-ASMR) already offers close-up treatments, tool unlocks and two people cleaning one face. [Hyper Realistic Ragdoll](https://www.roblox.com/games/101277003916102/Hyper-Realistic-Ragdoll) makes a different physical reaction the reward for trying something silly. Our advantage is continuity. Show the mishap, then the same customer returning for repairs in the next shot.
* [Thrift Off!](https://progameguides.com/roblox/complete-thrift-off-beginners-guide/) lets players interpret a theme and judge the resulting boards. [Dress To Impress](https://www.roblox.com/games/15101393044/Dress-To-Impress) gives outfits a runway, poses and an audience. Here two perfect players are trying to make identical hair. Try one “you pick” visit where Granny accepts either of two owned styles. Give two stylists a photo worth arguing over.

## What would change my vote

1. **Watch ten uncoached first starts on real phones**, including low-memory devices. My minimum to try a small campaign is eight paid first covers inside three minutes from join and six players voluntarily working on customer two. This is a usability screen. Also test two accounts joining across servers, both logout timings above, capture, purchases and save recovery. Stop for lost progress, missing purchases or an unusable head.
2. **Count the right outcomes.** [Joined](../../src/server/Shift.luau#L1338) comes after load, [First bell](../../src/server/Shift.luau#L955) precedes settlement, and [Day 2 started](../../src/server/Analytics.luau#L6) can happen in the first session. [Roblox funnels fill skipped steps](https://create.roblox.com/docs/production/analytics/funnel-events#skipped-steps). Reconcile platform starts against separate first paid job, second job worked, shift closed, first purchase with earned cash and two-player repeat events.
3. **Separate paid and organic starters by device.** Use the [team's provisional screens](release_research.md#L188) of 70% first finishes, at most 20% gone in 60 seconds, ten-minute sessions and 8% next-day return. Require actual D1 and D7 cohorts and net earnings per acquired player that cover acquisition costs over a declared payback period before scaling. [Roblox excludes ad-acquired engagement from Recommended For You ranking](https://create.roblox.com/docs/discovery-faq#ads-questions). Sustaining **10,000 average concurrent players** takes 14.4 million player-minutes a day, or 1.44 million ten-minute sessions. A brief peak is a different goal.

**Evidence limits.** I traced the checkout and inspected stored images. I ran the repository checks, a scoring and stock probe, and a virtual-clock solo server probe with simulated services, a fixture head and in-memory profile transfer. No live DataStore, device handling, frame rate, audio, multiplayer session, checkout or ad results were observed. The delays are server timings. Confusion, enthusiasm, willingness to buy and the order of likely exits are my inferences. Recheck against the integrated build, especially the [planned opening, return and competition changes](../RELEASE.md#L110).
