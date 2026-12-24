# The shop building: dump to grand spa

The room the player works in is the progress bar. It is rebuilt from Parts on the server whenever the
**shop tier** changes, behind a cloud of renovation dust. Code: `src/server/World.luau` (shell, chairs,
benches, lighting, renovation), `ShopTiers.luau` (per-tier dressing), `Decor.luau` (buyable decor),
`Kit.luau` (part helpers). Data: `Config.SHOP_TIERS`, `Config.DECOR`, `Config.tierFor(unlocked)`.

## Rules
- Tier = highest `SHOP_TIERS` entry whose `from` unlock is owned. In co-op the room shows the union of the
  present players (same rule as services), so the best shop in the server is the one everyone works in.
- Decor: bought once per player with cash, needs the tier, shown while any owner is present. Every shown
  piece adds its `tip` to every tip, and there is one only from 4 stars (`Orders.TIP_STARS`).
- Fixed station views decide placement. Per bay (chair x = -20, 0, 20; stylist at z = -3.2):
  - **front** (looks +Z): customer, mirror wall z = 10. Mirror centred on the chair; neon decor above it.
  - **left/right** (looks +-X): partition face (x = +-10, z -9..10) or outer wall (x = +-34). The bench hides
    everything below y ~ 1.5, so features sit at y 2..7. Tier feature centred z = 2, decor art at z = -5.
  - **back** (looks -Z): back bench, then the waiting area and front wall z = -20 (door at x = 0).
  - Keep clear: customer walk lines (door -> aisles x = 6.5, -13.5, 13.5 -> z = 3.5 behind the chairs).
- Budget: <= 2,500 parts per tier (target ~1,500), all anchored, no collision on props, `CastShadow`
  off for anything smaller than 1.5 studs. Shadows only from the three work lights.

## Tiers and color script
| # | Tier (unlock that opens it) | Walls / floor | Accents | Light |
|---|---|---|---|---|
| 1 | **The Dump** (starter) | one brick wall under plaster, painted nicotine yellow over green; brick where the plaster fell off, graffiti everywhere; bare slab with a few tiles left | rust, duct-tape grey, cardboard | sickly green tubes, one flickering, dusty haze, desaturated |
| 2 | **Corner Shop** (Pore Suction) | fresh mint over white subway tile, light oak planks | cherry red barber chairs, chrome, white | bright neutral daylight panels |
| 3 | **Studio Salon** (Mask + Moisturizer) | terracotta mirror wall, cream walls, walnut slats, terrazzo | dusty rose velvet, black metal, brass, plants | warm 2700K pendants, pink neon, soft bloom |
| 4 | **Floppy Grand Spa** (Makeup) | white marble, emerald velvet panels, black/cream marble checker | gold mouldings, crystal, palms | warm chandeliers, aquarium cyan, rich bloom |
The cape (teal) and gloves (lilac) must pop: yellow and terracotta are their complements; marble is neutral.

## Landmarks per view
| View | Dump | Corner Shop | Studio Salon | Grand Spa |
|---|---|---|---|---|
| front | cracked mirror with tape, peeling paint, bare bulb, bucket under a ceiling leak (bay 1), stains | white-framed mirror, product shelf, wall clock | pill-shaped brass mirror, globe sconces, slats | gold pill mirror with crest, crystal sconces, velvet panel |
| left/right | plywood partition, cardboard patch + marker note, boarded window | white panel, hairstyle chart, clean blinds | walnut slats, round mirror shelf, sheer arched windows | built-in aquarium with fish and bubbles, emerald drapes |
| back | hand-painted crooked sign, neon HAIRCUTS with dead letters, saggy taped sofa, CRT TV, vending machine (out of order), trash with flies | mint sign + awning, barber pole, oak bench, reception | pink neon script, boucle sofa, arc lamp, lit product wall | gold letters, chesterfield, chandeliers, rope stanchions, marble desk |

## Room shells (design/maps)
`t<N>_*_plan.png` and `_look.png` are the concept, `_views.png` and `_map.png` the built meshes. Violet boxes are placeholders for
props (positions and sizes: `design/maps/placeholders.json`, floor-centred).
| Tier | Personality | Signature |
|---|---|---|
| 1 | A one-car garage with a salon licence taped over the oil stain | parking bay round each chair, roll-up door, bare brick, shattered mirror |
| 2 | The friendly barber on the corner | striped awnings, metro tile, streamlined partitions, checker mats |
| 3 | Terracotta arches at golden hour | mirror alcoves, fluted walnut, arched steel windows, terrazzo |
| 4 | A Roman bath that won the lottery | shell-crowned mirrors on tufted velvet, columns, aquarium walls, star medallions |

| Tier | Meshes | Parts | Triangles stored / drawn | Largest editable while building | Frozen mesh memory |
|---|---|---|---|---|---|
| 1 (with both states of every repair) | 34 | 130 | 5,468 / 14,924 | 148 KB | 337 KB |
| 2 | 15 | 78 | 2,587 / 16,368 | 149 KB | 141 KB |
| 3 | 13 | 57 | 2,625 / 9,011 | 153 KB | 135 KB |
| 4 | 23 | 148 | 5,202 / 20,317 | 254 KB | 310 KB |

Memory is an estimate (formula in build_shop.py); Roblox publishes no figures.

Shell + props + every decor of the tier, drawn (printed by the selftest): 236 mesh parts and 50,825 triangles, 199 and 60,558,
215 and 65,465, 332 and 100,468.
Server parts still drawn under them, with three thrones (133 parts each): 552, 568, 531, 586 of 1,228, 1,291, 1,824, 2,146.

## Repairs (Shared.Repairs)
The Dump starts broken and filthy, outside and in. Each fix takes away its own damage (sheet: `design/png/31_repairs.jpg`), costs little, is kept until a
franchise, and makes customers wait 1% longer. Sold when the shop is closed, the cheapest first. A renovation does the ones it covers for free (no patience for
those). What tier 2 does not cover stays visible in the Corner Shop until it is fixed or the Studio Salon opens.

| Repair | Price | Done by tier | Takes away |
|---|---|---|---|
| Deep Clean | 8 | 3 | hair, litter, trash and flies, dye splats, cobwebs, roaches |
| Fix the Wiring | 10 | 2 | dead and flickering light tubes, the buzz, loose wires by the mirrors, dead letters in the neon sign, the hiccups of the barber pole |
| Fill Potholes | 14 | 3 | potholes out front (a patch stays) |
| Patch Holes | 18 | 2 | bare brick in the walls, boards, cardboard, foil |
| Fix the Pipes | 22 | 3 | puddles out front, the sludge by the door, the taped burst pipe by each mirror |
| Cover Graffiti | 25 | 2 | FLOP, SNIP!, bad hair day and the one with the tongue: partitions, walls, shop front |
| New Mirrors | 28 | 2 | cracks, tape, WASH ME |
| Fresh Paint | 35 | 2 | nicotine yellow, flaking green, peeling paint, handprints, scratched doors |
| Fix the Roof | 40 | 3 | ceiling leak, stains, bucket, wet floor sign, the drip |
| New Floor | 45 | 2 | oil-stained slab, broken tiles, grime |
| New Windows | 50 | 3 | cracked, taped and boarded panes, outside and in |
| Kill the Mold | 55 | 3 | mold inside, green grime and drips outside |

Pacing sim: an average player who also puts every spare dollar into repairs gets Pore Care at minute 26, the same as with chairs and capes alone, and the last
unlock at 285 instead of 288; the repairs push the first wooden chair from minute 26 to 35 and the first cape from 6 to 26.

## Decor (Config.DECOR)
| id | Name | Tier | Price | Tip | Where |
|---|---|---|---|---|---|
| plant | Monstera Plants | 1 | 45 | +1 | partition ends + front corners |
| lavalamp | Lava Lamps | 1 | 70 | +1 | left bench, right end (each station) |
| luckycat | Lucky Cats | 1 | 110 | +1 | left bench, right of the tools (each station) |
| art | Framed Prints | 2 | 160 | +2 | side surfaces, z = -5 (each bay) |
| neon | Neon Scissors | 2 | 240 | +2 | above each mirror |
| claw | Claw Machine | 2 | 280 | +2 | front wall x = -19 |
| jukebox | Jukebox | 2 | 300 | +2 | front wall x = 25 |
| disco | Disco Balls | 3 | 420 | +3 | ceiling over each back view |
| fountain | Wall Fountain | 3 | 520 | +3 | front wall x = 8.5 |
| piano | Grand Piano | 4 | 900 | +4 | corner x = -27 |
| statue | Golden Glove Statue | 4 | 1200 | +5 | corner x = 27 |

## Supply truck (Config.UNLOCKS, `day`)
New tools and services are only sold between days: the truck carries an unlock from the close of its `day` on, one after the other
(`Config.inStock`, `Config.supplies`). Decor, chairs and capes are also in the catalogue at any time. Bought on = median evening in the
pacing sim (selftest.luau), without chairs and capes.

| Unlock | On the truck after day | Price | Bought on, great / average / clumsy |
|---|---|---|---|
| Face Wash + Towel | 1 | 40 | 1 / 1 / 1 |
| Taper | 2 | 90 | 2 / 2 / 3 |
| Pore Suction (Corner Shop) | 3 | 160 | 3 / 3 / 5 |
| Water Cooler | 4 | 200 | 4 / 4 / 7 |
| High Fade | 5 | 260 | 5 / 5 / 9 |
| Pimple Popping | 6 | 380 | 6 / 6 / 11 |
| Mohawk | 7 | 480 | 7 / 7 / 14 |
| Eyebrow Slits | 8 | 560 | 8 / 9 / 17 |
| Mask + Moisturizer (Studio Salon) | 9 | 640 | 9 / 10 / 20 |
| Teeth Cleaning | 11 | 850 | 11 / 12 / 25 |
| Burst Fade | 13 | 1050 | 13 / 14 / 30 |
| Head Massage | 15 | 1300 | 15 / 16 / 37 |
| Makeup (Grand Spa) | 17 | 1600 | 17 / 20 / 45 |
| Curtains | 19 | 1900 | 19 / 23 / 54 |

## Chairs and capes (Config.GEAR)
Two ladders on the COMFY pages, bought in order, each rung replacing the last. Kept through a franchise, like decor. No tier needed: price
sets the pace. The room uses the best chair and the best cape among present players, for looks and gains alike.

| Chair | Price | Patience | Cape | Price | Tip (4+ stars) |
|---|---|---|---|---|---|
| stool | start | +0% | towel | start | +0 |
| wood | 110 | +10% | cotton | 70 | +1 |
| salon | 340 | +20% | striped | 230 | +3 |
| barber | 950 | +30% | silk | 660 | +6 |
| throne | 2800 | +40% | gold | 2200 | +10 |

Pacing sim (always buying the cheapest next thing, no decor): last unlock at minute 233 instead of 205 for the average player, 116 instead of 115
for a great one; the throne comes at 302 and 138. The chairs in the room are stand-ins (`buildSeat` in World), no longer coloured by tier.

## Renovation moment
Tier change: server bursts dust from the walls and ceiling (~1 s), swaps the room at peak dust, tweens the
Lighting to the new tier, then sparkles; clients get `Shop("renovate", tier, name)` and play
`whoosh` -> `ding` + `happy` with a toast. New decor drops in with a sparkle; clients get
`Shop("decor", id, position)` and play `ding`.
