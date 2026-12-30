"""Build, check, render and lay out pieces of the second decoration collection (system Python).

    python tools/blender/decor_more/make.py coconut_shy little_wave -o look     build these, then a sheet with five views of each
    python tools/blender/decor_more/make.py trees -o trees                      a whole category
    python tools/blender/decor_more/make.py all --hero -o contact               one view each; --only-render skips the build, --only-build the pictures

The sheet is tools/blender/_out/decor_more/<-o>.jpg, the single views lie beside it. Needs Blender 4.4 and tools/analysis/bin/luau.exe.
The design sheet comes first: design/art/decor_more/sheet.py."""
import argparse, json, re, subprocess, sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE.parent / "_out/decor_more"
MODULES = ROOT / "src/shared/meshes/decor"
BLENDER = r"C:\Program Files\Blender Foundation\Blender 4.4\blender.exe"
VIEWS = ("hero", "front", "side", "back", "top")


def key(name):
    return re.sub("[^a-z0-9]+", "_", name.lower()).strip("_")


def blender(script, *args):
    out = subprocess.run([BLENDER, "-b", "--factory-startup", "--python-exit-code", "1", "-P", str(HERE / script), "--", *args],
                         capture_output=True, text=True, encoding="utf8", errors="replace")
    if out.returncode:
        sys.exit(out.stdout[-1500:] + "\n" + out.stderr[-3000:])
    if script == "build.py":
        print("\n".join(l for l in out.stdout.splitlines() if " tris " in l or "not modelled" in l))


def check(names):
    """The game's own decoder reads every module: winding, tags, collapsed triangles (decor810/decode.luau)."""
    shims = (ROOT / "tools/analysis/selftest.luau").read_text(encoding="utf8").split("-- CFrame (position")[0]
    code = [shims, "local Vector3, Vector2, Color3 = V3, V2, C3", "local print = function() end", "local MeshData = (function()",
            (ROOT / "src/shared/MeshData.luau").read_text(encoding="utf8"), "end)()", "local items = {}", "local ids = {" + ", ".join(json.dumps(n) for n in names) + "}"]
    for n in names:
        code += [f"items.{n} = (function()", (MODULES / (n + ".luau")).read_text(encoding="utf8"), "end)()"]
    code.append((HERE.parent / "decor810/decode.luau").read_text(encoding="utf8"))
    path = OUT / f"check_{names[0]}.gen.luau"
    path.write_text("\n".join(code), encoding="utf8")
    got = subprocess.run([ROOT / "tools/analysis/bin/luau.exe", path], capture_output=True, text=True)
    path.unlink()
    if got.returncode:
        sys.exit("The game's decoder refuses it:\n" + (got.stderr or got.stdout)[-1500:])


def sheet(names, path, hero):
    views = VIEWS[:1] if hero else VIEWS
    big, small = (420, 0) if hero else (460, 300)
    w, h = big + small * (len(views) - 1) + 10, big + 34
    columns = min(7, len(names)) if hero else 1
    page = Image.new("RGB", (w * columns, h * -(-len(names) // columns)), "#FFFAEF")
    d = ImageDraw.Draw(page)
    for i, n in enumerate(names):
        x, y = i % columns * w, i // columns * h
        for k, v in enumerate(views):
            s = small if k else big
            at = (x + big + (k - 1) * small + 4, y + (big - small) // 2) if k else (x, y)
            page.paste(Image.open(OUT / f"{n}_{v}.png").convert("RGB").resize((s, s), Image.LANCZOS), at)
        text = (MODULES / (n + ".luau")).read_text(encoding="utf8")
        size = re.search(r"\tsize = \{([^}]*)\}", text)
        d.text((x + 8, y + big + 4), f"{n}   {re.search(' t = ([0-9]+)', text)[1]} tris" + (f"   {size[1].replace(', ', ' x ')}" if size else ""), "#142E2C", ImageFont.truetype("segoeuib.ttf", 17))
    page.save(path, quality=92)
    print(path)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("names", nargs="+")
    a.add_argument("-o", default="look")
    for flag in ("--hero", "--only-render", "--only-build"):
        a.add_argument(flag, action="store_true")
    a = a.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if not a.only_render:
        blender("build.py", *a.names)
    items = [(key(i["name"]), i["category"]) for i in json.loads((ROOT / "design/art/decor_more.json").read_text(encoding="utf8"))["items"]]
    names = [n for n, c in items if ({n, c, "all"} & set(a.names)) and (MODULES / (n + ".luau")).exists()]
    if names:
        check(names)
    names = names or a.names                        # a piece of the first collection, to compare with
    if not a.only_build:
        blender("render.py", "hero" if a.hero else ",".join(VIEWS), *names)
        sheet(names, OUT / (a.o + ".jpg"), a.hero)
