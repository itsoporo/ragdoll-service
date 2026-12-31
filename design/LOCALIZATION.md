# Salon localization

## Enable in Creator Hub

1. In [Creations](https://create.roblox.com/dashboard/creations), open **Ragdoll Service** (universe `10793284830`) → **Manage Experience** → **Audience** → **Localization**. Under **Languages**, confirm **Source Language** is **English**. Under **Supported Languages** choose **Add Language**. Start with Spanish, Portuguese (Brazil), German and Russian. Add French and Indonesian next if quota permits.
2. In **Settings**, enable **Capture text from experience UI while users play** and **Use Translated Content**. Leave automatic cleanup on.
3. In **Languages**, enable automatic translation of **Experience Strings & Products** for each target. Enable **Experience Information** for the listing too, and check that the title stays **Ragdoll Service**. Quota is per character per language.
4. Seed the cloud table once. In Studio → **Window** → **Localization** → **Cloud Localization Table** → **Download**. Back up that CSV. Merge [Localization.csv](Localization.csv) into it by key or, for unkeyed rows, by source and context. Preserve existing translations and keys, multiline quotes, spacing and braces. Use **Update** → **Confirm**, never a replacement. In **Translate** → **Strings** check that new rows are eligible for automatic translation and unlock any blank locked entries. Automatic capture alone cannot create the scripted keys. Rojo does not upload this CSV.

## Text inventory

| Surface | Source and handling |
| --- | --- |
| Menus and play | `Ui`, `HUD`, `Hud*`, `Phone`, `TouchKeys`, `PadHints`, `Gesture`, `Intro`, `MetaUI`, `StylistCard` and tool controls. Normal labels use Roblox capture. Fixed translated labels scale within their original bounds. Notices translate before pagination and cover reveals count visible graphemes. |
| World | `Kit`, `ShopTiers`, `StreetArt`, `World`, `DecorLife`, `Counter`, `Tools`, `Hands` and customer bubbles in `init.client`. Live signs, tool tags and callouts use Roblox text. Outside English the HAIRCUTS sign pulses as a word and the six sale posters use their live text versions. |
| Messages | `Shift`, `Lobby`, `Meta`, `GiftShop`, `PromoCodes`, `Purchases`, `Boombox`, `Rewind`, saves and other request handlers keep English payloads. Each viewer uses the cloud table for notices, errors, invitations and dialogue. TTS retains its own Roblox localization. |
| Shared copy | `Config`, `MetaConfig`, `Orders`, `BrowCut`, `Patience`, `Modes`, `Stylist`, `Gestures`, `Repairs`, `Furnishings`, `DecorList`, `JewelryList` and `Street` supply names, instructions, dialogue, goals, rewards and sign text. IDs, saves, remote contracts and filtering are unchanged. |

## Limits and checks

- Keep player names, handles, codes, sound IDs, keycaps and brand marks literal. Text capture cannot read Ragdoll Service letter sprites, the sale banner, buy-one-side offer, half-price poster, sale end dates, sandwich board or window paint. The live poster versions omit small print. Card stamps and coin art bake in 7, 100, TIPS and $. Floppy Salon, S ACKS and CLAW! also appear as mesh lettering. Image translation is a separate beta. Platform chat, badges, pass metadata and recorded audio need separate review.
- The CSV contains English sources only. Keep `Salon.*` rows aligned with `Ui.format` and add source templates for new variable messages. Raw inserts preserve names and codes. `:translate` looks up known item or service names. Missing or late translations fall back to English. Rare dialogue combinations may need additional source entries.
- Run `python tools/analysis/phone.py --fonts` for baseline geometry and font checks. After enabling languages, preview each in Studio’s Localization Tools on a small landscape phone and desktop. Check joining, gifting, a long display name, a lesson, a customer bubble, a reveal and the book. Verify names and codes never appear in captured rows. Live capture may take days.

[Roblox setup](https://create.roblox.com/docs/production/localization) · [Automatic translation](https://create.roblox.com/docs/production/localization/automatic-translations) · [CSV updates](https://create.roblox.com/docs/production/localization/add-source-content) · [Parameters](https://create.roblox.com/docs/production/localization/translate-dynamic-content) · [Scripting](https://create.roblox.com/docs/production/localization/localize-with-scripting) · [Image beta](https://create.roblox.com/docs/production/localization/image-translations)
