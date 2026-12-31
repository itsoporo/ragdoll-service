"""Offline workload sample. Run python tools/analysis/mobile_perf.py after check.ps1."""
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent / "blender"))
import luau_body  # same datatype shims and Luau CLI as the pose and cloth checks


def main():
    src = ROOT / "src"
    script = ["local modules = {"]
    for module in ("server/Room", "client/Hands", "client/Variety", "client/Skin", "client/Hair", "client/SoftBody"):
        path = src / (module + ".luau")
        script.append(f"{path.stem} = [====[{path.read_text(encoding='utf-8')}]====],")
    script.append("}")
    quality = (src / "client/Quality.luau").read_text(encoding="utf-8")
    grids = re.findall(r"hairGrid\s*=\s*(\{[\d.,\s]+\})", quality)
    assert len(grids) == 3, "check Quality.KNOBS"
    grids += re.findall(r"hairFar\s*=\s*(\{[\d.,\s]+\})", quality)  # last: the chairs the player is not at
    script.append("local grids = {" + ",".join(grids) + "}")
    script.append(Path(__file__).with_suffix(".luau").read_text(encoding="utf-8"))
    print("Luau CLI, table-based datatype shims and fake engine calls. Times and heap sizes apply only to this runner.")
    for line in luau_body.dump("\n".join(script)):
        print(line)


if __name__ == "__main__":
    main()
