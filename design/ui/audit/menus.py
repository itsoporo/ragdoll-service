"""tools/art/preview.py with today's missing stub (client/NosePlugs) added; writes to _work/menus. Same arguments after the folder."""
import subprocess, sys
from pathlib import Path
here = Path(__file__).resolve().parent
root = here.parents[2]
out = here / "_work/menus"
out.mkdir(parents=True, exist_ok=True)
text = (root / "tools/art/preview.py").read_text(encoding="utf-8")
old = '    src["Music"] = '
assert old in text
text = text.replace(old, '    src["HudBoards"] = "return {}"\n    src["NosePlugs"] = "return { price = function() return nil end, buy = function() end, check = function() end, sneezed = function() end }"\n' + old, 1)
text = text.replace("ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))", f"ROOT = {str(root)!r}")
text = text.replace('read("tools", "art", "preview.luau"))', 'read("tools", "art", "preview.luau").replace(\'assert(SOURCES[n.path], "no module " .. n.path)\', \'SOURCES[n.path] or "return {}"\').replace("InputBegan = signal(), InputEnded", "GetFocusedTextBox = function() end, InputBegan = signal(), InputEnded", 1))')
here_ = str(here)
sys.path.insert(0, here_)
import after
args, sys.argv = sys.argv[1:], ["shots.py"]
AFTER = "--after" in args
if AFTER:
    args.remove("--after")
    out = here / "_work/menus_after"
    out.mkdir(exist_ok=True)
    text = text.replace("def run():\n", "def run():\n    plain = globals()['read']\n    read = lambda *p: after.patch(p[-1][:-5], plain(*p))\n", 1)
import shots
def audit_draw(images, im, tree, box, s):
    shots.known.clear()
    shots.known.update(images)
    return shots.Screen(images).draw(im, shots.tidy(tree), box, s)
text = text.replace("Screen(images).draw(im, tree, (0, 0, w * SS, h * SS), SS)", "audit_draw(images, im, tree, (0, 0, w * SS, h * SS), SS)")
sys.argv = ["preview.py", str(out), *args]
exec(compile(text, "preview.py", "exec"), {"__name__": "__main__", "after": after, "audit_draw": audit_draw, "__file__": str(root / "tools/art/preview.py")})
