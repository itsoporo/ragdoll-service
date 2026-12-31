# Release push (started 2026-12-28)

Every agent reads this first. The bar the user set: feels like a real game, ready to pour ads into, aiming at 10k CCU
(an aim, not a promise). Real critiques wanted.

## The brief, in the user's words
> I want you to start figuring out how we can get multiple in to the same salon, so in the beginning you should be able to
> select from different save slots incase you want to have one solo play and another with friends (this can be prefaced in a
> little text label at the top for people that don't know) and then switching between slots should be relatively simple, I
> think in the settings would make most sense, and then at the bottom where we have the friends button we can have an invite
> button, and then it would have a code that you can have the other person join, but then I want to have it where they can
> compete so they have the same customer and they see who gets the better one, and a co op one where 4-8 hands work on the
> same person, and the one generating the code can generate new ones like incase they are a streamer and then they still have
> to accept the person, im thinking we can use memorystoreservice for the code part and then in the save files just use a
> regular file in like profile store or whatever. all make 5 badges and then name them convenient things, make them work, and
> then I think when multiple people are in the server, you can visit there salon (spectate) so we can do that optimize it so
> we only render or care if we actually spectate. and then also add a gamepass for like a timestone that they can use to reset
> time back like 10 seconds (which they can buy with regular money too it would just be like the most expensive item in the
> game) also before they salon I think we should add two buttons to remove the pimple popping and the pore nose pulling
> because some people have phobias but some people are really in to it (they can turn it back on in settings). then also when
> you upgrade I want to the camera to go in the position thats upgrading and then like the object thats being upgraded turns
> white and then squashes and turns in to the new thing with like a brewing sound effect like a shiny thing, use elevenlabs for
> that (also we need music so make a couple and then make them toggleble in the settings, like a list of all of them at the
> bottom and if they don't like it they can disable them, then a gamepass for a boombox which will allow any song to be
> played (sound id)). then I want new models the current ones could still use work I think we can make use of wiggle bones in
> like towels for example use astra for reference sheet and then use blender to make it, then also the effects are the default
> ones, download whatever program you need to draw some up and put it in astra or claude whichever does better rate it and put
> it in im thinking stars for the slap makes sense and maybe swirls but the default particles look low quality. and then also
> I want a creation system where they have the option to roll for an inventory item they can put in and decorate their salon
> with, with rarities, and it like upgrades mood obviously so it does something, like block tv's, big tvs, fans, air purifier,
> candles, everything come up with like a 100 and then categorize and rarity them, use astra for image sheet and if they have
> joints then an exploded view, claude makes them in blender and rigs them to be animated like a fan has moving blades etc, a
> tv turns on with a show. the placement system should be intuitive and easy to control in mobile. also when your hands
> collide with each other I don't think it should like pop them off it makes it really finicky and annoying, same with like
> holding their head, because right now its really annoying to reach the top of their head and the bottom of their face, I was
> thinking we can put billboard guis with eyes to like change the level of the player maybe actually on the side so it doesn't
> obstruct the main view (like a vertical bar with a slider). then moving A should rotate left around the person and D should
> rotate right, while W moves upwards so you can see the head and S should go down so you can see the chin, then mobile they
> use their joystick or the buttons on the right, and that way we can remove the need to rotate the chair buttons, and then the
> station instead of being like a rotate the player left it will just be a toggle to switch stations to select your next item
> and it will be on like a countertop like how it is now, I think that can be redone as well so astra model sheet and then
> claude blender, its really annoying when your cutting their hair and accidentally select the towel even though your not even
> facing the counter top, and then the notifications at the top are really annoying on mobile because it blocks the players
> face so push that to the right of their face with a more transparent background if not completely transparent, and also add
> dev products for the money, and then another gamepass for more slots I think on default 4 is generous, then 8 with the pass.
> and then the time gamepass should be really cool animation like glowing green the screen vignette and then like a timewarp
> effect idk something deep research on effects like that, and then also I think being able to customize your hands to a
> different color and like wrist watches for example would be really really cool. have like 50 different accessories, rings,
> watches, bracelets, etc and then a gamepass for more or maybe to equip more at a time im not sure what do you think. and then
> obviously like a skincolor one. and yeah I don't want to constantly be touching their face so if im not vigorously shaking my
> mouse I shouldn't be slapping them the entire time, and I don't want to accidentally slap them when I have the cloth and wash
> for example. and then also the buttons on the left are phenomenal its still unclear whether washing is necessary because its
> unlocked at the early start, and then also try and figure out how to make this work on xbox too with their controls. [...]
> remember we have astra so put that big boy on anything art related first and then yall can put your minds together to make
> something great, then if you ever feel like your done judge yourself [...] install any repo that you need and also for ui and
> vfx try and install a roblox skill for both to do better

## Decisions (orchestrator; tell the user, do not re-litigate)
- **Salons.** One server hosts several salons (sessions). Every player starts alone in their own salon on their chosen save
  slot. A friend enters it with the host's code (MemoryStore code -> server + host; other server = TeleportAsync with
  `ServerInstanceId`), and the host accepts or declines. The host can make a new code; the old one stops working.
- **Modes**, picked by the host: *Co-op* (up to 4 players = 8 hands on one customer), *Compete* (each player gets an identical
  customer, same seed and order, scores compared). The shared shop is gone (2026-12-29): a guest makes a salon Co-op,
  alone it is your own again.
- **Spectate** another salon on the same server: nothing of it is sent or rendered until someone watches.
- **Save slots:** 4 free, 8 with the pass. Slot 1 is today's data key. Settings, purchase receipts and pass-like things are
  per account, progress is per slot. Keep the current DataStore + session lock code (no new save library).
- **Gamepasses** (prices can change later): Time Stone 399 R$ (or $10,000 salon cash, the most expensive item), Boombox
  199 R$, More Save Slots 149 R$, Jewelry Box 149 R$ (equip more at once; all 50 accessories stay earnable without it).
- Cash dev products already exist (`Config.CASH_PACKS`).
- **Decor rolls cost Stamps, a token earned only by playing** (serving customers, goals, closing a shift). Stamps can never be
  bought with Robux or with anything Robux buys, so rolls are not paid random items. Show each rarity's chance anyway.
- **Content switches** (pimples, pore pulling): asked before the first salon, changeable in settings, and an order never asks
  for a service somebody in that salon switched off.
- Maturity stays Mild.

## Rules for agents
- Work only in your own worktree; commit there when done (no push). Report branch and commit SHA.
- Do not touch Roblox Studio, publish, upload assets, create passes/badges/products or spend anything unless your task says so.
  The orchestrator does uploads and creation and fills ids into `Config`; ship code that works with empty ids.
- Put new features in new modules; keep edits to `init.client.luau`, `HUD.luau` and `Shift.luau` small, others edit them too.
- Never bind arrow keys. PC first, phone must work, gamepad (Xbox) must work.
- Read `design/ARCHITECTURE.md` (contract) and update it for what you change.
- Checks: `powershell -ExecutionPolicy Bypass -File tools/analysis/check.ps1` (about 5 minutes; copy
  `C:/Users/Itsou/Documents/GithubRepos/ragdoll-service/tools/analysis/bin` and `globalTypes.d.luau` into your worktree
  first so it does not download). All checks must pass before you commit.
- Blender: `C:/Program Files/Blender Foundation/Blender 4.4/blender.exe`. Meshes are built at runtime from data modules
  (see the contract); no mesh uploads. Design sheet (all sides, exploded view for jointed things) before any mesh.
- Roblox APIs change: call the roblox-studio `get_best_practices` tool if you have it before using engine APIs.

## Waves
1. Salons/slots/codes/modes/spectate; controls and feel; content switches + music; VFX; skills and research; Astra art
   (station and tools, hand accessories, 100 decor items, VFX and UI mockups).
2. Passes + time stone + boombox; accessories and skin colours; decor rolls, placement and models; station/tool/towel models;
   upgrade animation.
3. Integration play test, then a council judges it (fun, repeatable, intuitive, unique, would an ad click stick) and we act.

## Cut off in the first message
"also when your hands collide with each other I don't..." was completed by the second message.

## Publishing (the user does this; steps in design/launch/launch.md)
- **Restart all servers right after publishing** (Creator Dashboard). Older servers rebuild save records from a fixed field
  list, so any save they write erases the new fields: co-op slot Robux cash, pets, daily claims, the staff gift and the playtime gift
  (`stay`, `stayDay`: without the restart an old server wipes the mark, and somebody can open the same day's gift twice).
- **Do not roll back.** An older version causes the same loss. Fix forward: publish a fixed build and restart again.

## Created on Roblox (2026-12-28)
On sale since 2026-12-29 (user's call): Time Stone, Boombox, More Save Slots, Jewelry Box. Fancy Hand Signs stays off sale until a publish carries its code.
50% off since 2026-12-30 (user's call), live Robux prices; the list below is the full price. Passes: Time Stone 199, Boombox 99,
More Save Slots 74, Jewelry Box 74 (Fancy Hand Signs still 99). Pass gifts: same as the passes, Fancy Hand Signs gift 49.
Cash packs and cash gifts: 175 (was 350), 75 (150), 30 (60), 12 (25).
Game passes: Time Stone 2134932821 (399 R$), Boombox 2134633291 (199), More Save Slots 2134531492 (149),
Jewelry Box 2134805089 (149), Fancy Hand Signs 2135204371 (99, made 2026-12-29). All are wired up (2026-12-29); not yet tried in a published game. Badges: not yet (waiting on the user sharing the repo folder for uploads).

## Added by the user 2026-12-29
- Fix clipping (cloth with hands/body; customer hands into knees when impatient).
- A patience timer with green, yellow and red zones; customers never walk out without paying.

## Badges
The user declined the Open Cloud permission that creating badges needs (it is named as a Robux-spending scope). Do not ask
again. They can create them on the Creator Dashboard (design/launch/badges.md) and the ids go in `Config.BADGES`.
- Research (design/research/release_research.md): wave 2 also takes its items 1 (first customer done in under 3 minutes),
  5 (something new each of the first five days), 6 (reason to come back tomorrow) and 8 (compete ends on a side-by-side reveal).
  Rename of the "Time Stone" pass (Marvel likeness) is the user's call.
- Accessories: the user rejected cartoon-toy designs. They want real, shop-quality jewellery and watches (gold, silver,
  chains, stones, pearls). Show the user art sheets (accessories, station, decor) before any modelling from them.
- Art style (all props, tools, decor, jewellery): "don't make it super cartoony, we can roughen up the sides a little bit".
  Real objects slightly stylized: harder edges, some wear, less gloss.
