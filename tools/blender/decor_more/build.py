"""make.py runs this inside Blender: builds the pieces named after "--" (ids, categories or all)."""
import importlib, json, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit

want = sys.argv[sys.argv.index("--") + 1:]
for item in json.loads((kit.ROOT / "design/art/decor_more.json").read_text(encoding="utf8"))["items"]:
    name = kit.key(item["name"])
    if name in want or item["category"] in want or "all" in want:
        draw = getattr(importlib.import_module(item["category"]), name, None)
        if draw:
            g = kit.Piece(name)
            draw(g)
            kit.export(g, item)
        else:
            print(name, "is not modelled yet")
