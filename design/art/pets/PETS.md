# Salon pets · approval sheet

## Character art · v2

Start with the [scaled lineup](v2/00-salon-pets.png). Both rows use **318 pixels per stud** in the original PNG. Each height runs from the floor to the highest point of the standing silhouette, including tails and headwear. These are proposed art dimensions. The individual sheets enlarge each animal for inspection.

| Rarity | Four paws | Studs | Two wings | Studs |
|---|---|---:|---|---:|
| Common | [Biscuit](v2/01-biscuit.png) | 1.42 | [Suds](v2/06-suds.png) | 0.91 |
| Uncommon | [Miso](v2/02-miso.png) | 1.12 | [Pip](v2/07-pip.png) | 0.61 |
| Rare | [Bristle](v2/03-bristle.png) | 1.54 | [Mousse](v2/08-mousse.png) | 0.81 |
| Epic | [Truffle](v2/04-truffle.png) | 1.49 | [Velvet](v2/09-velvet.png) | 1.09 |
| Legendary | [Prism](v2/05-prism.png) | 1.61 | [Gala](v2/10-gala.png) | 1.74 |

Biscuit sets the proportions and finish. Use small animal eyes, a natural muzzle or bill, broad sculpted locks or feather groups and restrained wear. Keep the accessory centred. The swatches specify base colours before lighting. The first four PNGs outside v2 are archived drafts.

### Reading a sheet

- **A** shows the standing three-quarter, front, left-facing, right-facing, back and overhead views. Profiles mirror one another. Use the straight profiles for proportions and the front and top views for width.
- **B and C** pair each separated piece with its number. Teal rings mark proposed pivots in side projection. The ring on 01 is the body origin. Other pieces attach to 01. Dotted leaders indicate assembly direction. Pieces are spaced and enlarged independently for clarity.
- Part 02 includes the head, neck and accessory, including Truffle’s and Pip’s bows. On quadrupeds 03 and 04 are forelegs, 05 and 06 are hindlegs and 07 is the tail. On birds 03 and 04 are wings and 05 and 06 include the whole lower leg and foot. The tail stays on 01, including Gala’s closed train. In left-facing profile the animal’s right limbs are farthest away.
- **D and E** show walk keys at frames 00, 04 and 08, then one idle concept. The darker limbs are on the far side. Swap sides at 12 for the return passing pose. Treat foot contact, joint clearances and the deepest head dips as pose targets to check during rigging.

The design target is 2,500 triangles or fewer per pet, with seven rigid parts for quadrupeds or six for birds. These drawings establish silhouettes and splits. They do not measure a finished model. See the [art prompts](PROMPTS.md) for the reference sequence.

## Earning and opening a pet gift

> Changed 2026-12-30: pets come only from the Pet Box, sold for salon cash (`Pets.BOX.price`), never for Stamps, and never twice. The rest of this section is the earlier plan.

**Free after every 3 Stamps earned through play.** Count awards separately so players keep their decor Stamps. Show progress in Gifts → Pets. In co-op the host earns and opens the salon’s gifts, matching the shared till. Guests keep their own collections. No trading, cash value or gameplay bonus.

Show **Odds** before **Open**. Reuse the Ribbon Box distribution in `shared/Furnishings`, with a separate pet list and equal chances within each pair. Give `HudGifts` and `HudReel` that list and pet portraits in place of decor lookups. Save the gift ID and result together on the server before the reveal. Reopening a pending gift shows the saved pet. Keep Skip and reduced motion, then offer **Equip** or **Keep**.

| Rarity | Four paws | Two wings | Tier | Each pet |
|---|---|---|---:|---:|
| Common | Biscuit | Suds | 50% | 25% |
| Uncommon | Miso | Pip | 30% | 15% |
| Rare | Bristle | Mousse | 16% | 8% |
| Epic | Truffle | Velvet | 3% | 1.5% |
| Legendary | Prism | Gala | 1% | 0.5% |

Mark owned pets **+1 paw print** in Odds. Four duplicate prints let the owner pick any missing pet. Stop awarding pet gifts when the set is complete. The owner can swap or put away the active pet between services.

## Movement and phone budget

Walk short loops along either window wall. Check the full route against `Furnishings.blocked.floor`, fixed spots and placed decor, padded by the pet’s turning radius. Recheck after edits. Stay outside chair, bench, door and customer lanes. Rest at a clear endpoint if blocked, hide if none is safe. Fade out over the active customer or tool area and during build mode. Disable collision, touch and queries.

Target ≤1.8 studs tall, ≤7 rigid parts, 6 joints and 2,500 triangles. Anchor the torso and drive child [Motor6D transforms](https://create.roblox.com/docs/reference/engine/classes/Motor6D#Transform) locally in PreSimulation. Send only pet and route changes. Advance the 16-frame stride by distance, hold planted feet, then ease into a nose dip or wing fluff. No animation uploads. Target 24 updates/s nearby, 8 at distance and zero offscreen. Verify under 0.5 ms per frame on a low-end phone.

**Paid-item boundary.** Salon cash is Robux-buyable. [Roblox’s policy](https://create.roblox.com/docs/production/monetization/paid-random-items) covers both currencies. Paid random items must be unavailable when `PolicyService:GetPolicyInfoForPlayerAsync()` returns `ArePaidRandomItemsRestricted` as true. Keep them unavailable on errors or pending checks. Before payment disclose every possible final result and its actual percentage, totaling 100%, including any player-specific changes. Keep this feature earned-only.

**Decisions for approval** — Keep all ten designs and two rigs? Accept the three-Stamp milestone and four-print choice? Share one host pet or allow guest pets too?
