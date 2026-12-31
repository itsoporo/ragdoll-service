"""audit_sheet.png and one before/after picture per finding, from the renders of shots.py and menus.py."""
from pathlib import Path
from PIL import Image, ImageDraw
import sys
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here), str(here.parents[2] / "tools/art")]
argv, sys.argv = sys.argv, sys.argv[:1]
import preview
W = here / "_work"
ITEMS = [  # title, what is wrong, what to do, [(folder, picture, crop, shown width)]
    ("1. Order ticket", "Tells you two ways to do one thing, on two lines, all game long.", "Tap it!   /   Click to grab   /   Ring it!      Remove \"Just these 4 jobs.\" and \"No need for: ...\"",
     [("desktop", "play_order", (0, .1, .25, .58), 460), ("phone", "foam", (0, 0, .29, .66), 400)]),
    ("2. Phone buttons", "Nine keys, three styles: Rewind, Hold hair, Let go, DROP, Tools. Plus a 4-line note over the view.", "HEAD and HAIR light up while held. Rewind is an arrow. All caps. Note: \"Help out first!\"",
     [("phone", "proscissors_2", (.62, 0, 1, 1), 660)]),
    ("3. Shop catalogue", "Each row: number, name, joke, plus-line, price, reason. 8 rows a spread. Nobody reads that.", "Picture, name, one benefit, price. The padlock already says \"later\". Stamp says OWNED.",
     [("menus", "catalogue_laptop", (.04, .02, .98, .98), 900)]),
    ("4. Supply truck", "\"+ PIMPLE POPPING orders Earn more money!\" in tiny green type, a sticker, and a footer.", "NEW!  New job!  +10% patience  +$1 tips.  No footer.",
     [("menus", "truck_phone", (0, 0, 1, 1), 900)]),
    ("5. Invite friends", "Seven keys and four help lines on one card.", "YOUR CODE.  CO-OP: same customer.  END CO-OP.  No grey help lines.",
     [("phone", "invite", (.08, 0, .92, 1), 900)]),
    ("6. Join a salon", "A \"How it works\" essay beside one text box.", "Friend's code.  JOIN.  \"Money goes to your friend. Your salons are safe.\"",
     [("phone", "join", (.08, 0, .92, 1), 900)]),
    ("7. Choose a save", "Two big red DELETE keys shout louder than OPEN, and a paragraph explains the tabs above it.", "Small red bin (it still asks first). No paragraph. No \"Empty slot\".",
     [("menus", "slots_laptop", (.2, .14, .8, .84), 900)]),
    ("8. Salon Life book", "Full sentences for a streak, a reset time and a prize.", "TODAY · 20h.   Streak 0 · finish all 3 for +$25.   All: $200 + Regulars' Gold.   One wrist piece, one ring.",
     [("desktop", "book_GOALS", (.255, .15, .755, .85), 640), ("desktop", "book_WRIST", (.255, .15, .755, .85), 640)]),
    ("9. Before you open", "The first card a new player sees has five lines of small print.", "GROSS BITS.  Pimples ON/OFF.  Pores ON/OFF.  OPEN.",
     [("menus", "skin_laptop", (.35, .24, .65, .72), 640)]),
    ("10. Cheat sheet (PC)", "Eight entries; four of those keys are already printed on the buttons.", "Keep only what has no button: turn, up / down, zoom, hold head. No title, no footnote.",
     [("desktop", "play_order", (.02, .7, .27, 1), 640)]),
]
INK, PAPER, RED, TEAL = (42, 33, 64), (247, 244, 236), (190, 50, 70), (22, 125, 115)
font = lambda px, bold=True: preview.font(["BuilderSansExtraBold" if bold else "BuilderSans"], px)


def crop(folder, name, box, wide):
    im = Image.open(W / folder / f"{name}.png").convert("RGB")
    im = im.crop(tuple(round(v * s) for v, s in zip(box, im.size * 2)))
    return im.resize((wide, round(im.height * wide / im.width)), Image.LANCZOS)


WIDE, HALF = 1920, 930
strips = []
for i, (title, bad, good, pics) in enumerate(ITEMS, 1):
    col = [[crop(f + s, n, b, w) for f, n, b, w in pics] for s in ("", "_after")]
    for c in col:                                             # two pictures of one side: next to each other if they fit
        c.append(sum(p.width for p in c) + 10 * (len(c) - 1) <= HALF)
    def size(c):
        *p, beside = c
        return max(q.height for q in p) if beside else sum(q.height + 10 for q in p) - 10
    tall = max(map(size, col))
    im = Image.new("RGB", (WIDE, tall + 190), PAPER)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, WIDE, 4), fill=INK)
    d.text((20, 16), title, font=font(40), fill=INK)
    d.text((20, 68), "Now: " + bad, font=font(27, False), fill=RED)
    d.text((20, 104), "New: " + good, font=font(27, False), fill=TEAL)
    for x, name, c in ((20, "BEFORE", col[0]), (970, "AFTER (mockup)", col[1])):
        d.text((x, 144), name, font=font(24), fill=INK)
        *p, beside = c
        px, py = x, 176
        for q in p:
            im.paste(q, (px, py))
            px, py = (px + q.width + 10, py) if beside else (px, py + q.height + 10)
    for line in (bad, good):
        assert font(27, False).getlength("Now: " + line) < WIDE - 30, line
    im.save(here / f"{i:02d}_{title.split('. ')[1].split(' (')[0].lower().replace(' ', '_')}.png")
    strips.append(im)
sheet = Image.new("RGB", (WIDE, sum(s.height for s in strips) + 100), PAPER)
ImageDraw.Draw(sheet).text((20, 22), "UI audit: ten wordiest screens, worst first (drawn from the real client code)", font=font(44), fill=INK)
y = 100
for s in strips:
    sheet.paste(s, (0, y))
    y += s.height
sheet.save(here / "audit_sheet.png")
print(sheet.size)
