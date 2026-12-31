"""blender -b -t 4 -P tools/blender/pets/build.py -- biscuit  (or all)"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import HEIGHTS, Pet
import paws

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :]
    for key in HEIGHTS:
        if key in args or "all" in args:
            group = paws
            if key in ("suds", "pip", "mousse", "velvet", "gala"):
                import birds

                group = birds
            pet = Pet(key)
            getattr(group, key)(pet)
            pet.export()
