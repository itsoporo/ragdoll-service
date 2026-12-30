"""One palette for the second decoration collection: the design sheets and the meshes both read it, so a colour keeps its name.
The first block is the salon's own (design/art/salon_plates.py)."""

PAINT = dict(
    ink="2E2934", slate="565865", steel="C9CBD0", cream="FFEBC4", white="FFF9EB", gold="EBB72D", brass="CC8731", oak="E9A65B",
    clay="EB6540", cherry="D32638", coral="FF7852", pink="FF97AB", lilac="B19BF1", iris="7743A8", blue="216ABD", pool="39C2E3",
    teal="159C8B", mint="6FE6B7", jade="238654", leaf="4BB450", lime="A1D84E", cocoa="85492E", night="193054", lemon="FFD04B",
    amber="FF9E21", spruce="125E46", shadow="4F3024", copper="A04D25",
    # foliage: deep, body, tip and rib of each family
    palm_lo="1E7A45", palm="3FA651", palm_hi="93CF55", pine_lo="1C5B40", pine="3A8A50", pine_hi="7DBB5A",
    waxy_lo="14533F", waxy="24804F", waxy_hi="5DB765", rib="C4E28A", olive_lo="566B45", olive="809A5F", olive_hi="B7C990",
    burgundy="6E2540", wine="A03C58", blossom_lo="E8628F", blossom="FF9CBD", blossom_hi="FFD3E0", straw="D9B667",
    # wood and earth
    bark_lo="5B3526", bark="8A5638", bark_hi="B98355", ash_lo="77685C", ash="A08D7B", walnut_lo="4C2A20", walnut="7A4630", walnut_hi="A5683F",
    birch="EBCB97", soil="4A2F28", terracotta="D7693F", terracotta_hi="F08D5C", basket="D9A35C", basket_lo="A9713A", stone="B9B4AA", stone_lo="8D8983", moss="7FA33D",
    # cloth and leather
    velvet_lo="0F5B57", velvet="178077", velvet_hi="37AA98", oxblood_lo="6A1E22", oxblood="98302C", oxblood_hi="C65440", tan_lo="9C5A2E", tan="CC7F42", tan_hi="EBA867",
    boucle_lo="D8C6A4", boucle="F6E8CC", mustard_lo="C98618", mustard="F0AE2E", rose_lo="C9566F", rose="EE8696", rose_hi="FFB9BC", denim_lo="2F4F86", denim="4A74B4", denim_hi="7DA4DB",
    plum_lo="4A2C6B", plum="6F479C", sage_lo="6F8F73", sage="9DBB98", charcoal="3B3846", charcoal_hi="5C5969", paper="FBF0D6", paper_lo="DCC9A0",
    # screens and lights (glow)
    screen="1C2350", screen_hi="3B4FA8", neon_pink="FF5FA2", neon_blue="55D6FF", neon_green="7BF08A", neon_yellow="FFE15A", bulb="FFF0B8",
)


def rgb(name):
    """0..1, sRGB, from a name or a hex code."""
    code = PAINT.get(name, name)
    return tuple(int(code[i:i + 2], 16) / 255 for i in (0, 2, 4))
