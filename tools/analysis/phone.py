"""Run the Luau phone and laptop HUD checks. Add --fonts for approximate phone text measurements."""
from pathlib import Path
import subprocess
import sys

here = Path(__file__).resolve().parent
root = here.parents[1]
modules = {
    "client": "Ui Phone PadLayout HUD HudIcons HudTools ToolIcon HudBoombox HudPause Input Intro Montage Puppet LapseFx HudArt HudBoards HudTitle HudTour HudDay HudCash HudShop HudCover PageTurn HudLobby HudPores HudSlip ViewPad TouchKeys MetaUI StylistCard Gesture",
    "shared": "Chairs Street Config Repairs Modes Codes MetaConfig JewelryList Patience Reading Stylist Gestures Lapse BodyPose Motion Orders",
}
# Camera points are counted from the device-safe corner: drawn on a ScreenInsets.None canvas they are off by the cutout of a notched phone.
for path in (root / "src").rglob("*.luau"):
    code = path.read_text(encoding="utf-8")
    if "WorldToViewportPoint" in code and "ScreenInsets.None" in code:
        raise SystemExit(f"{path.name}: a camera point next to a ScreenInsets.None canvas, use DeviceSafeInsets")
out = here / ".gen" / "phone.gen.luau"
modules["client"] += " HudBuild HudGifts HudReel Station HudGift HudCodes HudStaff HudNews CardTrim HudStarter"
modules["client"] += " HudDaily HudAfter HudNap HudDry HudVip Reward NosePlugs HudPlugs HudStay DrinkGauge CashPrompt HudCall"
modules["shared"] += " Daily AfterHours NapRaid CardStyle Taste Furnishings DecorList Pets SalonEvents Vip ReactionRules Callers CallMotion"
out.parent.mkdir(exist_ok=True)
measure = "--fonts" in sys.argv
with out.open("w", encoding="utf-8") as run:
    run.write(f"local MEASURE = {str(measure).lower()}\n")
    run.write("local SOURCES = {\n")
    for folder, names in modules.items():
        for name in names.split():
            src = (root / "src" / folder / (name + ".luau")).read_text(encoding="utf-8")
            run.write(f'{name} = [====[{src}]====],\n')
    loading = (root / "src/first/Loading.client.luau").read_text(encoding="utf-8")
    run.write(f"Loading = [====[{loading}]====],\n")
    art = (root / "src/first/LoadingArt.luau").read_text(encoding="utf-8")
    run.write(f"LoadingArt = [====[{art}]====],\n")
    run.write("}\n")
    types = (here / "selftest.luau").read_text(encoding="utf-8")
    run.write("local REAL = (function()\n" + types[:types.index("local function typeofShim")] + "return { Vector3 = V3, CFrame = CF, Random = RandomShim }\nend)()\n")
    preview = (root / "tools/art/preview.luau").read_text(encoding="utf-8")
    run.write(preview[:preview.index("for _, shot in SHOTS do")])
    run.write((here / "phone.luau").read_text(encoding="utf-8"))
result = subprocess.run([here / "bin/luau.exe", out], check=True, stdout=subprocess.PIPE, encoding="utf-8")
if not measure:
    print(result.stdout, end="")
    sys.exit()

sys.path.insert(0, str(root / "tools/art"))
import preview

if not preview.FONTS:
    raise SystemExit("--fonts needs the installed Roblox fonts")
seen = set()
for line in result.stdout.split("\n"):
    if not line:
        continue
    if not line.startswith("label\t"):
        print(line)
        continue
    _, screen, face, px, width, height, kind, wrapping, label = line.split("\t")
    w, h = float(width), float(height)
    key = (face, label, px, round(w, 2), round(h, 2), kind, wrapping)
    if key in seen:
        continue
    seen.add(key)
    font = preview.font([face], round(4 * float(px)))
    lines = []
    for paragraph in label.split("\f"):
        if wrapping == "single":
            lines.append(paragraph)
            continue
        lines.append("")
        for word in paragraph.split():
            candidate = (lines[-1] + " " + word).strip()
            if lines[-1] and font.getlength(candidate) > 4 * w:
                lines.append(word)
            else:
                lines[-1] = candidate
    # Preserve the full line-box test for keys. For copy use visible ink plus line spacing.
    line_height = sum(font.getmetrics()) / 4
    required = len(lines) * line_height
    if kind == "copy":
        ink = [font.getbbox(s) for s in lines]
        required = (max(b[3] for b in ink) - min(b[1] for b in ink)) / 4 + (len(lines) - 1) * float(px) * 1.15
    if max(map(font.getlength, lines)) / 4 > w + 0.5 or required > h * 1.035:
        raise SystemExit(f"{screen} label {label!r} exceeds {w:.1f} x {h:.1f}")
print(len(seen), "label and size combinations")
