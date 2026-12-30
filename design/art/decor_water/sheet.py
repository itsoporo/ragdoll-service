"""Design sheet of the water pieces, drawn BEFORE any mesh:  python design/art/decor_water/sheet.py  ->  design/png/art/decor_water/water.png
Same plate, palette and drawing rules as design/art/decor_more/sheet.py; the drawings are in water.py."""
import json, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "decor_more")]
import importlib.util

spec = importlib.util.spec_from_file_location("sheet_more", HERE.parent / "decor_more/sheet.py")
sheet = importlib.util.module_from_spec(spec)
sys.modules["sheet"] = sheet            # (water.py takes turned() from it)
spec.loader.exec_module(sheet)
sheet.BOOK = [dict(i, category="water") for i in json.loads((HERE.parent / "decor_water.json").read_text(encoding="utf8"))["items"]]
sheet.OUT = sheet.ROOT / "design/png/art/decor_water"
sheet.plate("water")
