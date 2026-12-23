"""Cut lead-in from one-shot SFX so the hit lands within ~30 ms of the trigger. Usage: python tools/trim_onsets.py"""
import array, json, os, subprocess

ROOT = os.path.join(os.path.dirname(__file__), "..", "audio")
RATE = 44100
manifest = json.load(open(os.path.join(ROOT, "manifest.json"), encoding="utf-8"))

for name, info in manifest.items():
    # loops, music, jingles and voices are meant to ramp in
    if info.get("loop") or name.startswith(("mask_peel", "peel_long", "music_", "jingle_", "gruff_", "nasal_", "bubbly_", "squeaky_")):
        continue
    path = os.path.join(ROOT, os.path.basename(info["file"]))
    pcm = array.array("h", subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"],
        capture_output=True, check=True).stdout)
    peak = max(map(abs, pcm), default=0)
    onset = next((i for i, v in enumerate(pcm) if abs(v) > peak * 0.25), 0) / RATE
    if onset <= 0.06:
        continue
    tmp = path + ".tmp.mp3"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{onset - 0.02:.3f}", "-i", path,
                    "-af", "afade=t=in:d=0.005", "-b:a", "192k", tmp], check=True)
    os.replace(tmp, path)
    info["seconds"] = round(len(pcm) / RATE - onset + 0.02, 2)
    print(f"{name}: cut {round((onset - 0.02) * 1000)} ms, now {info['seconds']} s")

json.dump(manifest, open(os.path.join(ROOT, "manifest.json"), "w", encoding="utf-8"), indent=2)
