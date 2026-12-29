"""Export real Studio frames. FFmpeg does all cropping. No synthetic elements."""
from pathlib import Path
import os
import subprocess as sp

ROOT = Path(__file__).resolve().parent
os.chdir(ROOT)
SHOTS = {
    # Original 1440 x 1104 capture, seconds, title-safe crop (x, y, w, h)
    "01_granny": ("glasses", 10.66, (400, 276, 784, 442)),
    "02_the_trim": ("glasses", 3.19, (305, 143, 976, 550)),
    "03_high_five": ("salute", 2.42, (166, 122, 1152, 648)),
    "04_sunroof": ("sunroof", 5.61, (286, 136, 1024, 576)),
    "05_thumbs_up": ("heart", 4.9, (72, 89, 1248, 702)),
    "06_punch_in": ("open", 0.28, None),
    "07_the_fan": ("fan", 4.6, None),
    "08_glossip": ("verdict", 1.0, None),
    "09_time_stone": ("sunroof", 8.71, None),
}

def ff(*cmd):
    sp.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y",
            "-filter_threads", "1", "-filter_complex_threads", "1", *map(str, cmd)], check=True)

def art():
    for d in ["screenshots", "thumbnails", "work", "ads"]:
        Path(d).mkdir(exist_ok=True)
    for key, (take, sec, region) in SHOTS.items():
        photo = f"screenshots/{key}.png"
        # The pre-fix redhead insert is framed above the tool tray.
        filt = "crop=1440:810:0:24" if key == "05_thumbs_up" else "null"
        ff("-ss", sec, "-i", f"raw/{take}.mp4", "-vf", filt, "-frames:v", 1, photo)
        if region:
            x, y, w, h = region
            if key == "05_thumbs_up":
                y -= 24
            ff("-i", photo, "-vf", f"crop={w}:{h}:{x}:{y},scale=1920:1080:flags=lanczos,"
               "setsar=1,unsharp=5:5:0.42", "-frames:v", 1, f"thumbnails/{key}.png")

if __name__ == "__main__":
    art()
