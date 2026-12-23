# How a new Roblox game gets discovered and retained (December 2026)

Research date: 2026-12-23. This covers what Roblox's discovery system rewards now, first-session benchmarks, store-page assets,
social and live-ops features, fair monetization, and the last 12 months of hits. It ends with a ranked action list for the floppy-hands
salon game. Each claim is tagged by source type: **[R]** Roblox docs, DevForum staff post, newsroom or SEC filing; **[3P]** third-party
data or analysis. Third-party numbers are estimates and should be treated as directional.

---

## 1. The discovery system in 2026

### 1.1 What Recommended For You (RFY) ranks on
On 15 June 2026 Roblox rebuilt RFY around a **28-day view of retention**. It removed qualified play-through rate (qPTR) and replaced it
with play-through rate plus first-play bounce rates. Signals are read in three windows: Day 1, Days 2-7 and Days 8-28 [R: DevForum
"RFY Algorithm Improvements That Better Value Long-Term Retention", Newsroom "Optimizing Discovery"]. Roblox gave its reason: weighting
short-term engagement favoured "exciting thumbnails" that "don't deliver long-term value" [R: Newsroom].

The signals as listed in the Discovery docs [R: create.roblox.com/docs/discovery]:

| Tier | Signal | Notes |
|---|---|---|
| Most important | **Play-through rate (PTR)** | Share of RFY impressions that turn into a play |
| Most important | **First-play bounce rate** (negative) | Measured at **under 60 s** and at **61-180 s** |
| Most important | **Play days per user** | Day 1, Days 2-7, Days 8-28 |
| Most important | **Playtime per user** | **Capped at 60 min per user, per game, per day** |
| Important | **Intentional co-play days per user** | Days a user comes back to play with friends via joins, invites or private servers |
| Important | Qualified play sessions per user | Filters out accidental clicks and quick bounces |
| Important | Spend days per user | Days a user spends any Robux in your game |
| Important | Robux spent per user | |

The rules behind those signals:
- **Only organic RFY users count.** Users acquired through ads, search or friend joins are left out. Signals are **per-user averages**,
  so a small game with engaged players is not penalised for being small [R: Discovery docs, FAQ].
- **Being strong in one area is enough.** A game that is strong only on retention, or only on monetization, keeps getting RFY
  impressions [R: Discovery docs]. Roblox says to fix core gameplay and retention first and work on monetization after [R: Discovery FAQ].
- **Explore, then expand.** A new game is tested on small cohorts every day. If they retain, it is shown to more cohorts like them.
  Retrieval needs only "a very low minimum number of plays from any source." "Early signals kick in immediately," and "there is no
  penalty for games that did not perform well at first," because the window moves [R: Discovery FAQ].
- **Competitors set the bar.** If similar games engage players better, your impressions fall even when your own numbers hold steady.
  Home narrows to about 100 games per user [R: FAQ].
- **A PTR dip during growth is normal.** It should stabilise once traffic does [R: Discovery docs].
- **Some metadata gets reduced exposure:** leading with monetary rewards, metadata that does not match the gameplay, and near-copies of
  other games. When two games share content, Roblox credits the one that added it first [R: Discovery docs, FAQ].
- Other 2026 changes: a "deep play-through rate" signal for sustained interest (March), a 7-day qualified-sessions signal and "Not
  interested" feedback (March 26), and ads spread through RFY instead of sitting in one row [R: DevForum "How we are improving Home
  this year"]. Roblox's Q3 letter credits the algorithm updates with partly offsetting weaker monetization among younger US players [R:
  SEC 8-K Q3 2026].
- **New games do get through.** About **40% of the weekly RFY top 100 by impressions were created in the last three months** [R: Q3 2026
  shareholder letter].

### 1.2 Hard gates a new game must clear
1. **A custom thumbnail is required.** Since 19 Oct 2026, games with only the default thumbnail get **no** Home recommendation
   impressions. Use 16:9, ideally 1920x1080, and upload up to 5 [R: DevForum "Homepage Recommendation Eligibility Now Requires a Custom
   Thumbnail"].
2. **The Kids and Select audience gate.** Since 16 Jun 2026 every account under 16 is a Roblox Kids account (ages 5-8, Minimal or Mild
   content only) or a Roblox Select account (ages 9-15, up to Moderate). A new all-ages game starts in a **trial phase visible only to
   age-checked users 16+**. It becomes eligible for Kids and Select once enough "highly engaged players" have played it. A highly engaged
   player is an age-checked account with tenure, playtime in your game, and some Robux purchase anywhere on Roblox in the last 60 days.
   **Sources disagree on the threshold.** The docs say 100 unique plays by highly engaged players in 60 days. The July DevForum post
   says 500 to enter and 25 to stay. Check the Audience Reach tab in Creator Hub for the live number. The creator needs an age check, ID
   verification, 2-Step Verification, and either a refundable fee or 2 months of Roblox Plus or Premium. An optional expedited review costs
   a refundable **100,000 Robux** (the docs say 50,000) and takes about 48 h. Ads Manager has an "Engagement" objective in beta that
   targets players who count toward the threshold [R: Kids & Select docs, DevForum global-launch post]. The Kids and Select catalogs hold
   "the vast majority of playtime on Roblox" [R: same post]. **For a cozy comedy whose natural audience is under 16, this gate is the
   first growth milestone.**
3. **Community Standards and the content questionnaire.** Icons may not show "violent contact," gore, disturbing characters and similar
   imagery [R: Game icons docs]. The game's slapping and bumping should be framed as slapstick, kept out of the icon, and rated honestly so
   the game stays at Mild or Moderate.

### 1.3 Other ways in
- **Standout Games** (Home sort, curated daily). It is for "novel" games: unusual mechanics, a distinctive visual style, or an
  underrepresented genre. Nominate through a survey. Gameplay video is strongly encouraged, as are localization and mobile or console
  optimization. Reskins are a "hard sell" [R: Standout Games docs]. Standout Games now leads with video previews [R: Home post].
- **Gameplay video on RFY** has been live since 29 Jul 2026. Games with video saw **up to +39% playtime from RFY**, and Standout tests
  showed +47% quality plays. Upload under Place settings > Videos. Each upload is reviewed, limit 3 per month. Footage must be real
  gameplay with no voice-over and no lyrical music [R: Home post, Thumbnails docs].
- **Moments** is a short gameplay-clip feed with a one-tap Join button. It became a main tab for all US users at RDC (Sept 2026), with Post
  Insights that report join conversion. Age gating is 16+ per the July newsroom post (13+ in the 2025 beta). Roblox published the
  Moments source and capture APIs so games can build their own sharing [R: Newsroom Jul 2026, RDC 2025 DevForum; 3P RDC 2026 live
  coverage].
- **Browser play.** Roblox said every game would be playable in a web browser by the end of 2026, with no install needed. That removes
  friction from links shared outside Roblox [3P RDC 2026 coverage; R: Q3 letter lists Web Play].
- **Ads.** Roblox's own figures for a typical campaign: +150% impressions, +24% plays, +16% playtime. Ad users do not feed RFY signals
  and do not penalise them. Someone acquired through an ad may not be shown the game again in RFY [R: Ads Manager docs, FAQ].
- **Creator Rewards.** You earn a 35% share of the first $100 of Robux purchases by new or returning users who come through a direct
  link or search and play 10+ minutes [R: Monetization docs]. That pays you to drive off-platform links.

---

## 2. First session and retention benchmarks

**Benchmarks: GameAnalytics 2026 Roblox report** (Aug 2025-Jul 2026, 500+ games with 1M+ MAU) [3P]:

| Metric (per game) | p25 | Median | p75 | p90 | p95 | p99 |
|---|---|---|---|---|---|---|
| D1 retention | 8.4% | **10.3%** | - | - | - | **22.2%** |
| D7 retention | 1.0% | **1.6%** | - | - | - | **9.1%** |
| D30 retention | 0.3% | 0.5% | - | - | - | 4.7% |
| Avg session length | 7.3 min | **9.8 min** | 12.0 | 14.7 | 16.6 | 21.1 |
| Sessions per user per day | 1.34 | 1.56 | 2.07 | 3.22 | 4.06 | 8.30 |
| ARPPU (USD) | 0.32 | 0.70 | 1.25 | 2.33 | 4.80 | 55.31 |

Payer conversion is 3.8%, down from 4.2% two years earlier. Device mix among tracked players: mobile + PC 44%, PC only 40.8%, mobile
only 11.6%. The 2023 report put median D1 at 12-15%, so retention across the platform has fallen [3P: GameAnalytics; Mellow summary].
ROLearn estimates median minutes per visit at 16.8 for Simulation, 15.7 for Roleplay and 12.0 for Party/casual [3P].

**Targets for this game.** Aim for D1 of 15% or more (above p75) and 20% or more for a breakout. Aim for D7 of 4% or more and sessions of
15 min or more. Roblox's own Creator Hub benchmark compares you with the p50-p90 range of similar games once you have 100+ DAU [R:
Analytics docs via ROLearn]. Because playtime is capped at 60 min per day, the goal is **coming back on more days, not marathon
sessions**.

**What Roblox says about onboarding** [R: Onboarding docs, Recommended strategies]:
- Show what makes the game fun "within the first few minutes." Keep tutorials short, contextual and interactive. Track a **funnel event
  for each step** (`AnalyticsService:LogOnboardingFunnelStepEvent`) and A/B test steps with Experiments and Configs.
- Give early levels low XP thresholds, hand out starter currency, and show short, mid and long-term goals. End onboarding with a
  deliberate moment of joy.
- Don't block friends from playing together. Separate server instances count as a barrier.
- Bounce is measured at 60 s and 180 s, so loading, spawn and controls must be fast. Dubit's rule of thumb is about 30 s to win a player
  [3P].
- **Pre-roll ads** began rolling out on mobile on 15 Dec 2026: skippable after 5 s, 70% revenue share. Games should hold arriving
  players in a neutral state with the new `Player.Presence` property and test the flow in Studio's PlayerEmulator. Games whose join
  flow needs changes are exempt until 15 Feb 2027 [3P PocketGamer.biz; Roblox best-practices index lists "Player.Presence and pre-roll
  ads (wait for players to load)"]. Don't start shifts or tutorials on `PlayerAdded` before the player can actually see the game.

---

## 3. Icon, thumbnails, title

- **Thumbnails:** 16:9 at 1920x1080. Show real gameplay, keep text minimal and descriptive, and don't use offers like "Free UGC!". Keep
  key elements away from the bottom edge, where the player count covers them. Use colour to signal tone: bright and comical fits this
  game [R: Thumbnails docs].
- **Thumbnail personalization:** activate 2-5 thumbnails and Home picks the best one for each user. More than 8,000 games use it, with an
  average **+12%** play-through lift and up to +56%. Wait at least 7 days between changes. Make the variants **meaningfully different**
  by targeting different motivations: chaos and comedy, satisfying makeover, co-op with friends, shop progression. Refresh with each
  update [R: DevForum "5 Tips from Roblox Staff"; Thumbnails docs]. Roblox is testing personalization against PTR instead of qPTR [R: RFY
  post]. There is now an Open Cloud API for testing thumbnails programmatically [R: DevForum, Aug 2026].
- **Icon:** square, at least 512x512, readable at about 150x150. One per locale. It must express theme and tone, and may not show violent
  contact [R: Game icons docs].
- **Video:** up to 3 per month, real footage, no narration [R].
- **Title:** among new hits, the title names **one simple action**: "Throw Food For Animals," "Throw a Seed," "Kick a Lucky Block,"
  "Hyper Realistic Ragdoll" [3P ROLearn]. Roblox warns that titles or thumbnails nearly identical to other games reduce discoverability,
  and misleading metadata increases bounce [R: FAQ]. A clear title that names the verb and the fantasy, with no spammy brackets, is both
  safe and on trend.

---

## 4. Social and co-op features that drive growth

- **Intentional co-play is a ranked signal.** It counts days a player returns to play with friends through invites, joins or private
  servers. From 14 Dec 2026, friend joins into **reserved servers** also count (beta, sign-up form) [R: Discovery docs; DevForum "[Beta]
  Let Players Join Friends in Reserved Servers"]. Roblox's opening line there is "People come to Roblox to play with friends."
- **Invite prompts** (`SocialService:PromptGameInvite`): games that use them saw **6x more users sending invites** [R: 2023 Roblox figure
  via invite-prompt docs]. The **Friend Invite Reward System** reads the referrer from join data and supports one-time rewards for both
  inviter and invitee, with anti-abuse cooldowns [R: Referral docs].
- **Party API** (`Player.PartyId`, server-only; `SocialService:GetPlayersByPartyId`) lets you keep a party together and seat a party in
  one salon. Studio has a Party Simulator for testing [R: DevForum].
- **Chat and voice are growing.** DAUs who chat or use voice rose 24% quarter over quarter in Q3, and a Friends tab inside the chat window
  lets players invite without leaving the game [R: Q3 letter; 3P RDC coverage]. Roblox is testing a "viral growth detection" system that
  credits games for engagement from invited friends [3P RDC coverage].
- **Experience Notifications** go to opted-in users aged 13+, at most **one per user per day**. They must be personalised and actionable,
  for example "your salon got a 5-star review" or "a friend beat your record." Prompt opt-in with
  `ExperienceNotificationService:PromptOptIn` (you can re-prompt every 30 days). Never make notifications a requirement to play. CTR is
  reported in the dashboard [R: Experience notifications docs].
- **Update cadence.** Roblox's guidance is minor content every 1-2 weeks, major systems every 2-3 months, and a 6-12 month roadmap.
  Update announcements are limited to 60 characters, once every 3 days. **Experience Events** support up to 10 at once with RSVP, and
  1,000+ RSVPs get you into the Trending Events chart. Events can be featured off-platform on the app stores if submitted 7+ days ahead
  [R: Recommended strategies; Experience events docs]. Fish It! credited a weekly Sunday update cadence. Grow a Garden ran weekly updates,
  and its developer later said "weekly events were just too hard to keep fresh" and moved to deeper systems [3P].
- **Design for streamers:** shareable moments and hidden secrets [R: Recommended strategies]. Physics-comedy clips are exactly the kind of
  content the Moments feed promotes.

---

## 5. Fair monetization for a cozy or comedy sim

What the RFY signals reward: **spend days per user** (many small purchases spread over time) and Robux per user. A game strong on
retention alone still gets impressions, so monetization should not cost retention [R].

- **Formats.** Developer products, which can be bought repeatedly, generally earn more than game passes. Offer multiple price points and
  a starter pack. Subscriptions are monthly, auto-renewing and priced in local currency. You keep 70% of in-game Robux spend [R:
  Monetization docs, Recommended strategies].
- **Managed Pricing** (since Jun 2026) runs regional pricing and price testing automatically, and new games are enrolled automatically.
  Regional pricing gave +4-10% Robux spend and +1-6% players and playtime. Price optimization gave +4% earnings on average and over 15%
  for Slap Battles. **Don't hard-code prices in UI.** Read them from MarketplaceService [R: DevForum "Managed Pricing"].
- **Rewarded video** has been open to all ads-eligible creators since 18 Feb 2026 and is used by 1,200+ games. Roblox's tip: if players
  watch fewer than about 4 per day, you can offer more. Creators report earning roughly R$1 per view, and one saw a 95% revenue drop
  after replacing a R$19 product with an ad. **Use ads for optional boosts, not to replace products** [R + 3P comments on DevForum
  post].
- **Paid random items** need odds shown as percentages that sum to 100%, kept up to date when boosts apply. Some regions require
  restrictions through `PolicyService` [R: Paid random items docs, updated 15 Oct 2026]. For a cozy game, **sell items directly and skip
  random boxes**.
- **Roblox Plus** subscribers average 2.1x playtime and up to 7x spend. Plus users and Paid Access games skip pre-roll ads [3P RDC
  coverage; PocketGamer].
- **A warning from the fishing genre:** Fisch players "fled" to Fish It! after aggressive microtransactions were added, and Fish It!'s
  growth came from algorithmic discovery and word of mouth [3P RoWatcher]. Dress to Impress, a cozy fashion game, earns mainly from
  cosmetics and seasonal content (third-party estimate of about $0.8M per month) [3P].

**What fits this game:** cosmetic glove skins and hand trails, salon decor themes, customer outfit packs, a one-time VIP pass, a monthly
"Salon Club" subscription paying a daily stipend plus an exclusive decor set, cheap optional products such as a tip-jar boost or a
golden-scissors flourish, and rewarded video for a one-shift double-tips boost. Every shop tier and service must stay earnable through
play.

---

## 6. Case studies from the last 12 months

| Game | What happened | Lesson for us |
|---|---|---|
| **Steal An Egg** (launched 25 Jul 2026) | Peaked at 14M+ concurrent on 19 Sep, about 8 weeks after launch. #1 by peak CCU in Roblox Replay 2026 [R/3P Beebom]. Averaged 1.33M in Oct and 791k in Nov [3P ROLearn] | Fast social loop (take from others), but steep decay after the peak |
| **Physics-sandbox and ragdoll wave** (Sep-Nov 2026) | Combined CCU rose from 97k in May-Jun to **616k in Nov** (6.3x); 89% of it in games made since May. New game names containing "ragdoll" went from 1 in Aug to 258 in Nov [3P ROLearn] | Demand for ragdoll comedy is proven and the space is crowded. We need a twist (a job to do, customers to serve) |
| **Hyper Realistic Ragdoll** (created 29 Oct 2026) | Averaged 90k concurrent in Nov, 15% of the genre. Shoot, grab and throw dummies, disasters, a body-scan X-ray. Separate multiplayer place for 6. Reported under review in Nov and briefly missing in Dec [3P ROLearn, games.gg, RoStats] | Readable physics reactions sell. **Violent framing risks moderation and the Kids/Select gate.** Ours is non-violent slapstick |
| **Throw Food For Animals** (Sep 2026) and **Throw a Seed** (Nov 2026) | Rose from 53k to 221k average CCU (#5 overall in Nov). Throw a Seed peaked at 279k [3P ROLearn] | A one-verb title plus a satisfying physics action plus a cute target |
| **Fish It!** | About 50k CCU in Aug 2025, over 1M by Dec 2025, 2.7M all-time peak. Weekly Sunday updates. Players took it as the fair alternative to Fisch [3P RoWatcher] | Cozy "satisfying" loop, steady updates, fair monetization as a selling point |
| **Grow a Garden** (2025) | First Roblox game over 5M concurrent. Weekly updates on a schedule. Developer later pivoted because weekly events went stale [3P Fortune, PC Gamer, Gameranx] | Scheduled update days build habits, but plan systems, not just reskinned events |
| **Break and Steal an Egg**, **Huss Valley** | Built almost entirely with AI and reached the top 20 by CCU [R: Q3 letter] | Speed of iteration matters. Roblox also says it wants "human spark" in what it surfaces [R: Baszucki interview Nov 2026] |
| **Sub-genre risers** (May to Nov) | Colouring and drawing up 3.0x, showcase and hangout 19.7x, sports 2.3x, simulation's share from 31.5% to 41.7% [3P ROLearn] | Creative, cosmetic, "make it pretty" loops are growing, which suits makeovers |

Decay: of 714 games that reached 10k CCU, the median kept 61% of its peak after 7 days, 34% after 14 days and 8% after 30 days. The
median breakout kept 26% of its launch-day players after 30 days [3P ROLearn]. **Launch spikes fade. Days 8-28 retention decides
whether the game keeps its distribution.**

---

## 7. Ranked action list for the floppy-hands salon

Ranked by expected effect on RFY signals per unit of work. Items 1-4 are gates or most-important signals.

1. **Make the first 60 seconds a laugh, and the first 3 minutes a finished makeover.** Spawn straight into the chair view. Within about 10
   s the first customer wobbles in, and the first prop flops when touched. The first order is the simplest: a haircut guided by a ghost
   hand, with no text walls. End the first customer with a big payoff moment (reveal, star rating, tip shower, ASMR sting). Log a funnel
   event for every step (load, first touch, first tool, first customer done, second customer, first purchase) and A/B the tutorial with
   Experiments. *(Most-important signal: first-play bounce at 60 s and 180 s.)*
2. **Hit the trial-to-all-ages gate early.** Fill in the full content questionnaire aiming for **Mild**: slapstick bumps, no blood, no
   "hurt" sounds. Keep slaps out of the icon. Meet the creator requirements (ID, 2-Step Verification, Plus or fee) before launch. Track
   highly engaged players in Audience Reach. A soft launch to 16+ players, or a small Ads Manager "Engagement" campaign, clears the
   threshold. Without this the game cannot reach under-16 players at all.
3. **Ship store-page assets before going public.** A square icon readable at 150 px: one goofy customer face plus a floppy glove,
   bright and comical. Four meaningfully different 16:9 thumbnails (Dump-to-Grand-Spa before/after; co-op chaos with 3 friends; gooey
   skincare close-up; a hand mid-flop with a hair fade). Turn on personalization and leave it alone for at least 7 days. Add a 15-30 s
   **gameplay video**, which is worth up to +39% RFY playtime. Use a one-verb title along the lines of "Floppy Salon" or "Wobbly Makeover
   Salon," with no brackets spam.
4. **Make tomorrow worth coming back for. Play days in Days 2-7 and 8-28 are the most important signals.** A daily first-shift bonus. A
   shop-tier goal that is visible but takes 3+ sessions to reach. Regular customers who remember the player. A daily "special order."
   Async results ("your decor earned 120 tips overnight"), each paired with a personalised Experience Notification (at most one a day,
   opt-in prompted after the first finished makeover).
5. **Make co-op the default.** An invite button on the HUD after customer 1 (`PromptGameInvite`). Friend referral rewards for both sides
   (a decor piece). Party API so a party lands in one salon. If private or reserved salons exist, enrol in the friend-joins-reserved-servers
   beta so friend joins count as **intentional co-play**. Add co-op-only orders, such as one player holds the head while the other cuts.
6. **Mobile and load performance.** About 57% of tracked players use mobile at least some of the time, and the web client is opening to
   every game. Keep the part budget, target fast loads on low-memory phones, put touch controls on `UserInputService.PreferredInput`, and
   handle pre-roll ads with `Player.Presence`, so no shift timer runs while a player is still watching an ad.
7. **Fair monetization, added after D1 looks healthy.** Cosmetic glove skins, decor themes, customer outfit packs, a one-time VIP pass, a
   "Salon Club" subscription, and optional rewarded video for one double-tips shift. No random boxes, no pay-to-skip on core
   progression. Read prices from Managed Pricing, never hard-code them. Aim for many small spend days rather than whale bundles.
8. **Make it clip-worthy.** A one-button "replay last 15 s" or photo-booth before/after card. Funny physics moments ready-made for
   Moments and TikTok. Hidden secrets, such as a celebrity customer once per hour. These feed Moments, which converts with a one-tap Join.
9. **Run a live-ops schedule.** Small content (a new customer type, hairstyle or decor) every 1-2 weeks on a fixed day. A new service or
   shop tier every 2-3 months. Announce each one (60 characters, at most once every 3 days) and run seasonal **Experience Events** with
   RSVP. Plan systems such as reputation, staff and rival salons, not only reskinned events (the Grow a Garden lesson).
10. **Nominate for Standout Games** once the core is polished. First-person two-handed physics in a job sim is a mechanic Roblox doesn't
    have yet. Include the gameplay video, add localization (at least Spanish, Portuguese and Indonesian), and keep the art distinct from
    the typical Roblox look.
11. **Run paid acquisition only to learn.** A small Sponsored campaign tests the thumbnails and the onboarding funnel. Ad users don't
    affect RFY, but they do show where the funnel leaks. Spend earned Robux rather than bought Robux.

---

## Sources

**Roblox primary**
- Discovery docs: https://create.roblox.com/docs/discovery
- Discovery FAQ: https://create.roblox.com/docs/discovery-faq
- RFY algorithm improvements, 15 Jun 2026: https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575
- Newsroom, Optimizing Discovery, 15 Jun 2026: https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox
- How we are improving Home this year (Mar-Jul 2026): https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571
- Custom thumbnail required, 19 Oct 2026: https://devforum.roblox.com/t/homepage-recommendation-eligibility-now-requires-a-custom-thumbnail/4945086
- Thumbnails docs: https://create.roblox.com/docs/production/publishing/thumbnails
- Game icons docs: https://create.roblox.com/docs/production/promotion/game-icons
- 5 tips for thumbnail personalization: https://devforum.roblox.com/t/5-tips-from-roblox-staff-to-get-the-most-out-of-thumbnail-personalization/3471689
- Kids and Select docs: https://create.roblox.com/docs/production/publishing/kids-and-select
- Kids and Select global launch: https://devforum.roblox.com/t/roblox-kids-and-select-global-launch-upcoming-updates-to-eligibility-ads-manager-and-expedited-review/4685717
- Standout Games: https://create.roblox.com/docs/creator-programs/standout-games
- Onboarding: https://create.roblox.com/docs/production/game-design/onboarding
- Recommended strategies: https://create.roblox.com/docs/get-started/strategies
- Funnel events: https://create.roblox.com/docs/production/analytics/funnel-events
- Experience notifications: https://create.roblox.com/docs/production/promotion/experience-notifications
- Experience events: https://create.roblox.com/docs/production/promotion/experience-events
- Invite prompts: https://create.roblox.com/docs/production/promotion/invite-prompts
- Friend invite rewards: https://create.roblox.com/docs/production/promotion/referral-system
- Party API: https://devforum.roblox.com/t/party-api-is-here-enable-connected-player-experiences-and-drive-deeper-engagement/3676068
- Friend joins in reserved servers, 9 Dec 2026: https://devforum.roblox.com/t/beta-let-players-join-friends-in-reserved-servers/5025081
- Monetization overview: https://create.roblox.com/docs/get-started/monetization
- Managed Pricing, 15 Jun 2026: https://devforum.roblox.com/t/managed-pricing-one-system-for-better-pricing-and-earnings-growth/4684738
- Rewarded video enhancements, 20 May 2026: https://devforum.roblox.com/t/boost-your-game-earnings-with-rewarded-video-enhancements/4645335
- Paid random items: https://create.roblox.com/docs/production/monetization/paid-random-items
- Ads Manager: https://create.roblox.com/docs/production/promotion/ads-manager
- Moments / new homepage, 28 Jul 2026: https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all
- Q3 2026 shareholder letter (SEC): https://www.sec.gov/Archives/edgar/data/0001315098/000162828026068235/ex991-q32026earningsshar.htm
- Baszucki with Bloxy News, Nov 2026: https://about.roblox.com/newsroom/2026/11/david-baszucki-sits-down-with-bloxy-news

**Third-party data and analysis**
- GameAnalytics 2026 Roblox Benchmark Report: https://www.gameanalytics.com/reports/2026-roblox-report
- Mellow / GameDev Reports summary: https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox
- ROLearn market report Nov 2026: https://rolearn.dev/trend-reports/roblox-market-report-2026-11/
- ROLearn emerging genres 2026: https://rolearn.dev/trend-reports/emerging-roblox-game-genres-q2-2026/
- ROLearn retention guidance: https://rolearn.dev/guidance/first-week-retention-optimization/
- Roblox Replay 2026 (Beebom): https://beebom.com/roblox-2026-replay-stats-revealed/
- Dubit, What makes a new Roblox game take off: https://dubit.io/library/what-makes-a-new-roblox-game-take-off
- RDC 2026 live coverage (DeuSens): https://deusens.com/en/blog/roblox-developers-conference-2026-live-coverage
- Pre-roll ads on mobile (PocketGamer.biz, 15 Dec 2026): https://www.pocketgamer.biz/roblox-begins-rolling-out-pre-roll-video-ads-on-mobile/
- Fish It! analysis (RoWatcher): https://rowatcher.com/news/fish-it-reels-in-270k-players-inside-roblox-s-most-addictive-casual-game-of-2026
- Hyper Realistic Ragdoll guide (games.gg): https://games.gg/roblox/guides/hyper-realistic-ragdoll-guide-multiplayer-controls-and-what-happened/
- Grow a Garden coverage: https://fortune.com/2025/07/30/roblox-video-game-grow-a-garden-viral-summer-hit/ and https://www.pcgamer.com/games/survival-crafting/robloxs-top-experience-grow-a-garden-is-shifting-into-a-new-era-and-promises-deeper-farming-after-a-series-of-disappointing-updates-i-hope-the-community-can-see-this-change-as-a-positive-attempt-to-keep-the-game-fresh-and-enjoyable-for-everyone

**Not verified:** the GamesBeat interview with Grow a Garden's developer (blocked, 403); exact signal weights (Roblox shows them only as an image
in Creator Analytics); the live highly-engaged-player threshold (the docs say 100, DevForum says 500 to enter); whether browser play
actually reached every game by year end.
