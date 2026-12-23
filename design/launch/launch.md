# Launch kit

Nothing here has been uploaded or published. Every step below is for the owner of the account.

## Files

| File | Size | Shows |
|---|---|---|
| `icon_512.png` | 512x512 | Screaming customer, clippers in a floppy glove. Checked at 150 and 64 px. |
| `thumb1_foam.png` | 1920x1080 | Pink curls, face half covered in foam |
| `thumb2_haircut.png` | 1920x1080 | Haircut panic, half the hair gone |
| `thumb3_mask.png` | 1920x1080 | Blue hair and moustache, green face mask half painted |
| `spare_slap.png` | 1920x1080 | Slap with a red handprint. **Do not lead with this one:** Roblox does not allow "violent contact" in icons or thumbnails, so moderation may reject it. |

All four thumbnails are real frames of the running game in the top salon, HUD and aiming ring hidden, customers dressed for the shot
(skin, hair and cape colours picked by hand). No paint-over, no text.

**True resolution:** the Studio capture tool gives 1893x1064 at most, as JPG. The thumbnails are that picture enlarged by 1.4 % to
1920x1080; the icon is a 910 px square of one, scaled down. For a pixel-exact set: publish, play on a 1920x1080 or larger screen at graphics quality 10 (free
camera: Shift + P in a Studio solo test), take a full-screen screenshot, crop to 16:9.

## Title options

1. **Floppy Salon** (recommended: short, says what the game is). The title screen now reads "RAGDOLL SERVICE", so change the logo in
   `src/client/HudTitle.luau` first; the store page and the game must show one name.
2. **Ragdoll Service** (matches the title screen as it is, but does not say "salon")
3. **Give Them a Floppy Makeover** (names the action; also needs the logo changed)

Search Roblox for the exact name before you commit to one. Renaming later costs players who search for the old name.

## Short description

> Cut hair, scrub faces and pop pimples with two very floppy hands! Run your own salon and give wobbly customers a makeover, alone or
> with friends. Start in a dump, earn tips, unlock tools and grow it into a grand spa.
>
> - Fades, mohawks, face masks, tooth brushing, massage and makeup
> - Jelly faces you can squish and stretch
> - Regulars who remember you (and hold grudges)
> - PC and mobile

Promotional text, if the form has the field: "Floppy hands. Real customers. Good luck."

## Publish, step by step

1. **Build the file.** In the project folder run `rojo build -o ragdoll-service.rbxlx`, open it in Studio, press Play once.
2. **File > Publish.** Fill in name, description, genre (Simulation), icon and thumbnails. It stays private to you and editors.
3. **Turn on the mesh and image APIs. Without this no customer, hand or haircut can be built outside Studio.** Studio: Experience Settings >
   Security > **Allow Mesh / Image APIs**. Or Creator Dashboard > the game > Configure > Settings > **Enable Mesh / Image APIs**.
   Roblox may ask for age or ID verification.
4. **Players per server:** set it to 3. There are three chairs, and three is the most that was ever tested together.
5. **Upload the sounds** (the game is silent until then): Asset Manager > **Import**, pick the mp3 files in `audio/`. Unverified accounts get
   100 audio imports per 30 days, enough for all of them once. Upload with the account or group that owns the game, or the game has no
   permission to play them.
6. **Enter the ids** in `src/shared/Config.luau`, right after the two `Config.SFX` loops. The name is the file name without `.mp3`; a plain
   number works, and a name left out stays silent (`cash` has no file and is not used):
   ```lua
   for name, id in { clipper_loop = 123456, slap = 234567 } do
       Config.SFX[name] = tostring(id)
   end
   ```
   Build and publish again, then listen for one sound per tool and the music in each shop.
7. **Test on a real phone** while the game is still private. Only the Studio phone emulator has been used so far.
8. **Test the saves** (next section).
9. **Content questionnaire:** answer for cartoon goo (pimples, spinach in teeth) and slapstick slaps; no blood, no needles. The one-question
   short form reaches 16+ only. Everyone else needs the full form, 2FA, ID or age verification, and either 2 months of Roblox Plus/Premium
   or a refundable 1,000 Robux fee, plus Roblox's Kids and Select review.
10. **Go public:** Publish settings > Manage Audience > Manage access. Then Places > the place > Thumbnails > **Home Page** tab: activate all
    three thumbnails and start personalization. Leave it alone for a week.

## Save lock test in a private server

One profile may be open on one server at a time. A server renews its claim every 60 s; a claim nobody renews for 180 s can be taken over.
This has only been tested as plain code, never against live data stores. Use the published game, not Studio.

Setup: turn on private servers (free) for the game, make one, and have a phone and a PC with the **same account**.

| # | Do | Expect |
|---|---|---|
| 1 | Private server: finish a customer, buy something, note the cash. Leave, and join a public server at once. | Same cash and unlocks. At most a short "Your last visit is still being saved. One moment..." |
| 2 | Play in the private server on PC. Join a public server on the phone with the same account. | Roblox disconnects the PC. The phone gets the PC's latest cash, not an older amount. |
| 3 | Earn money, then shut the servers down from the Creator Dashboard while playing. Rejoin. | Nothing lost. |
| 4 | Earn money, then pull the PC's network cable. Wait for the disconnect and rejoin. | Nothing lost. Joining may take up to about 3 minutes, never a fresh $0 salon. |

Stop the launch if any row shows an older amount, an empty salon, or the waiting message for more than 4 minutes. Look at the profile in the
data store `FloppySalon_v1`, key `u_<your user id>`: `lock` and `lockAt` must be gone after a normal leave. The server log (F9 > Server)
shows `[Save]` lines when a load or save fails.

A real server crash cannot be triggered by hand; the 180 s takeover is covered by the headless self-test only.

Sources, read 2026-12-23: create.roblox.com/docs, pages production/publishing/publish-games-and-places, thumbnails, experience-icons,
audio/assets, and reference/engine/classes/EditableMesh.
