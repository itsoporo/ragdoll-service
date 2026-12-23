# Launch kit

The place is "Ragdoll Service" (place 111984968309560, universe 10793284830, group Factorial Studios), private. Its description and
cash products are set through Open Cloud (see "On Roblox now"); the icon and thumbnails below are **not uploaded yet**. Publishing is for the owner.

## Files

| File | Size | Shows |
|---|---|---|
| `icon_512.png` | 512x512 | A glove brings the clippers, the customer stares at them and screams. Plain yellow background, checked at 150 and 64 px. |
| `thumb1_fumble.png` | 1920x1080 | The Studio Salon: both rubber arms in the air, a shocked customer in the striped cape, the title logo |
| `thumb2_glowup.png` | 1920x1080 | The same customer before in the Dump (overgrown, folded arms, dish towel) and after in the Grand Spa (high fade, gold cape, throne) |
| `thumb3_closeup.png` | 1920x1080 | Grand Spa: a buzz cut half done, long hair on the other side |

No picture shows a slap: Roblox does not allow violent contact in icons or thumbnails.

They are posed offline renders, not screenshots: `python tools/blender/render_launch.py`. Faces, strand hair, bodies, capes, chairs, gloves,
clippers and rooms are built by the game's own code and mesh data, in colours customers can have; the logo is the title screen's. Poses, lamps and
the icon's background were set by hand, and the bench behind the stylist was left out because the camera stands there. Render again when a model changes.

## On Roblox now

- **Description**: the text under "Description" below.
- **Developer products** (`Config.CASH_PACKS`; change a price on the Creator Dashboard, an amount of cash in Config **and** the product's name):

  | Product | Robux | Id |
  |---|---|---|
  | Tip Jar ($250) | 25 | 3750922411 |
  | Cash Envelope ($700) | 60 | 3750922448 |
  | Full Till ($2,000) | 150 | 3750922470 |
  | Salon Safe ($5,000) | 350 | 3750922485 |

  They cannot be deleted, only taken off sale. **Publish a build with `server/Purchases` before anybody else can join**: a server without it lets
  Roblox take the Robux and pays out nothing.

## Title options

1. **Floppy Salon** (recommended: short, says what the game is). The title screen now reads "RAGDOLL SERVICE", so change the logo in
   `src/client/HudTitle.luau` first; the store page and the game must show one name.
2. **Ragdoll Service** (matches the title screen as it is, but does not say "salon")
3. **Give Them a Floppy Makeover** (names the action; also needs the logo changed)

Search Roblox for the exact name before you commit to one. Renaming later costs players who search for the old name.

## Description

> Two floppy hands. One run-down salon. Customers who really should have booked somewhere else.
>
> Cut hair, scrub faces, pop pimples, brush teeth and shave eyebrows (carefully!) while your arms flop around with a mind of their own.
> Do well and they tip. Mess up and they will remember it.
>
> - ✂️ Fades, mohawks, face masks, massage and makeup
> - 🫠 Squishy faces that wobble and stretch
> - 💵 Start in a dump, earn tips and grow it into a grand spa
> - 🪑 New tools, chairs and capes from the supply catalogue
> - 📖 Regulars who come back, grudges included
> - 🤝 Work alone or share the salon with friends
>
> Plays on PC and mobile. Everything in the salon can be earned by playing. Salon cash is also sold for Robux, and you never need it.

Promotional text, if the form has the field: "Floppy hands. Real customers. Good luck."

## Publish, step by step

Nobody but you, editors and testers you invite can play a new game until step 10.

1. **Build the file.** In the project folder run `rojo build -o ragdoll-service.rbxlx`, open it in Studio, press Play once.
2. **First time: File > Publish.** Fill in name, description, genre (Simulation), icon and thumbnails. This creates the game.
   **Every later build: File > Publish As**, click the tile of the same game, choose its start place, **Overwrite**. A freshly built file does not
   know which game it belongs to: publishing it as a new game starts with empty saves, and "Add as a new place" leaves players on the old version.
   If the game is live, restart its servers afterwards (Creator Dashboard).
3. **Turn on the mesh and image APIs. Without this no customer, hand or haircut can be built outside Studio.** Studio: Experience Settings >
   Security > **Allow Mesh / Image APIs**. Or Creator Dashboard > the game > Configure > Settings > **Enable Mesh / Image APIs**.
   Roblox may ask for age or ID verification.
4. **Players per server:** set it to 3 (it is 50 now). There are three chairs, and three is the most that was ever tested together.
5. **Upload the sounds** (until then the game is silent except for customers, who use Roblox text-to-speech): Asset Manager > **Import**, pick the mp3 files in `audio/`. Unverified accounts get
   100 audio imports per 30 days, but there are 117: leave 17 for the next month. Upload each customer voice (14 files: `gruff_*` and so on) whole or not at all. Then:
   - **Wait for moderation.** Each file goes through a review queue; until it passes, only you can see it and it does not play in the game.
     Check Creator Dashboard > Development Items > Audio before going on. A rejected file needs a new upload and a new id.
   - **Let the game use them.** Uploaded audio is restricted. If the account or group that owns the game uploaded it, it should just work. If
     another account did, or a sound stays silent: Creator Dashboard > the game > Configurations > **Permissions**, paste all the audio ids
     separated by commas, Add, Save Changes. A grant to a game cannot be taken back.
6. **Enter the ids** in `src/shared/Config.luau`, right after the two `Config.SFX` loops. The name is the file name without `.mp3`; a plain
   number works, and a name left out stays silent (`cash` has no file and is not used):
   ```lua
   for name, id in { clipper_loop = 123456, slap = 234567 } do
       Config.SFX[name] = tostring(id)
   end
   ```
   Build and overwrite again (step 2).
7. **Listen as somebody else.** Your own account may hear a sound the game has no permission for. Invite a second account that is not an editor
   (File > **Invite early testers**, up to 10 friends) and have it join the game from the Roblox app: one sound per tool, the voices, and the music in
   each shop. F9 shows an error for a sound that failed to load.
8. **Test on a real phone** while the game is still private, the oldest one you can find. Only the Studio phone emulator has been used so far. A
   phone short of memory draws one customer at a time and, below that, simpler ones made of balls and discs; that is meant to happen. "This
   device is out of memory for customers" means even that did not fit.
9. **Test the saves** (next section), before anybody else can play.
10. **Choose who can play:** Creator Dashboard > the game > Publish settings > **Manage Audience** > **Manage access**.
    - *Playtest* tab: early testers, and **Playtesters** (accounts with Playtest access).
    - *Public* tab: with **Friends** on, only your friends and testers; with it off, everybody the next section allows.
11. **After it is public:** Places > the place > Thumbnails > **Home Page** tab: activate all three thumbnails and start personalization. Leave it
    alone for a week. Private servers can only be switched on now (Audience > Advanced Settings > Allow private servers).

## Who will be able to play

From Roblox's docs as they stand on 2026-12-23. The rules changed this year, so read the two pages again on the day.

| Audience | What Roblox asks for |
|---|---|
| Age-checked players 16 and over, plus your Trusted Friends | Account in good standing and at least 2 days old, your own age check, and the first question of the content questionnaire. Free. Rating: "Content May Vary". |
| Everyone under 16 (**Roblox Kids** 5 to 8, **Roblox Select** 9 to 15) | All of the above, plus: ID (18 and over) or facial age check, 2-step verification, the **whole** questionnaire, and either 2 months of Roblox Plus/Premium in a row or a refundable 1,000 Robux fee. Then the game must pass an evaluation. |

- **The evaluation needs players first.** The game starts with 16+ only. It becomes eligible after 100 unique plays by "highly engaged" age-checked players
  within 60 days, plus a safety review. Progress is shown under Manage Audience. Paying 50,000 Robux (refundable) speeds up the review.
- **So plan for a 16+ launch.** This game is likely to appeal most to younger players, and they cannot see it on day one.
- **Rating:** Kids needs Minimal or Mild; Select also takes Moderate. Answer the questionnaire for cartoon goo (pimples, dirty teeth) and
  slapstick slaps; no blood, no needles. The rating is Roblox's decision, not checked here.

## Save test, before the game is public

One profile may be open on one server at a time. A server saves and renews its claim every 60 s. Another server takes a claim over only when it
is 180 s old **and** the new server has watched it for 75 s without a renewal, with the data store answering. All of this has only run as plain code against a fake data store, never against Roblox's. Private servers cannot be used for the test:
Roblox only allows them once a game is public.

**Setup**
1. Publish a second, separate game, "Salon staging" (File > Publish with the same file; its saves are its own). Turn on the mesh and image APIs
   there too, and set **players per server to 1**, so every further join opens another server.
2. Have a PC and a phone on **your** account, and a second account (an early tester) to fill a server.
3. To see which server you are on: F9 > Log > **Server**, and in the command bar at the bottom type `print(game.JobId)`. You need edit access.
4. To see the save: Creator Dashboard > the staging game > Configurations > **Data stores manager** > `FloppySalon_v1` > key `u_<your user id>`. It shows
   the value and its version history.

| # | Do | Expect |
|---|---|---|
| 1 | PC: join, note the JobId. Finish a customer, buy something, note the cash. Wait a minute and open the key. | `cash` matches; `lock` has a value and `lockAt` moves on about every 60 s. |
| 2 | Leave normally, then open the key. | The last cash is there; `lock` and `lockAt` are **gone**. |
| 3 | Join with the second account first (it takes the old server), then with yours. | Another JobId, the same cash and unlocks. |
| 4 | Still playing on the PC, join on the phone with the same account. Compare JobIds. | Two different servers. Roblox disconnects the PC; the phone shows the PC's latest cash, after at most a short "Your last visit is still being saved". |
| 5 | Earn money and shut the servers down from the Creator Dashboard while playing. Rejoin. | Nothing lost. |
| 6 | Earn money, pull the PC's network cable, wait for the disconnect, rejoin. | Nothing lost. Joining can take up to about 3 minutes, never a fresh $0 salon. |

If row 3 or 4 shows the same JobId twice, it was not a test of two servers: do it again.

Stop the launch if any row shows an older amount, an empty salon, or the waiting message for more than 4 minutes. The server log (F9 > Log > Server)
has a `[Save]` line for every load or save that failed.

**What can still be lost**
- **A server crash** loses whatever changed since that server's last write: up to about 60 s of play, more if saves were failing. The player then
  waits for the dead server's claim: up to 3 minutes right after the crash, about 75 s any time later. A real crash cannot be triggered by hand.
- **A data store outage for everyone** loses nothing while the old server lives: its last save is tried again every 5 s, also after the player left. A
  player who rejoins on another server gets no salon until the store is back, and that server then gives the old one 75 s to save first.
  If Roblox shuts the old server down during the outage there are about 25 s left; if saving still fails then, changes since the last good write are gone.
- **An outage that only the old server has** (it cannot save, the new server can): a player who leaves it and rejoins elsewhere gets the last good
  write once that is 3 minutes old. Everything they did on the old server after that write (cash, purchases, stars, regulars) is gone for good, because
  the old server's late save is then refused. Both versions cannot be kept: the newer session wins, so nothing done since the rejoin is undone.
  Staying on the old server, or rejoining only after its save got through, loses nothing.

Sources, read 2026-12-23: create.roblox.com/docs, pages production/publishing/publish-games-and-places, kids-and-select, thumbnails and
experience-icons, production/monetization/private-servers, cloud-services/data-stores/data-stores-manager, projects/assets/privacy, audio/assets,
studio/developer-console and reference/engine/classes/EditableMesh.
