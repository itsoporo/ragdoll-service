"""montage.py out.png columns width file..."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
out, cols, wide = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ims = []
for f in sys.argv[4:]:
    im = Image.open(f).convert("RGB")
    im = im.resize((wide, im.height * wide // im.width), Image.LANCZOS)
    ImageDraw.Draw(im).text((4, 2), Path(f).stem, fill=(255, 0, 0))
    ims.append(im)
rows = [ims[i:i + cols] for i in range(0, len(ims), cols)]
sheet = Image.new("RGB", (cols * (wide + 6), sum(max(i.height for i in r) + 6 for r in rows)), "white")
y = 0
for r in rows:
    for x, im in enumerate(r):
        sheet.paste(im, (x * (wide + 6), y))
    y += max(i.height for i in r) + 6
sheet.save(out)
