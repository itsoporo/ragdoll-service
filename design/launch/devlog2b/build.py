"""Dev log #2, 1080x1920. Run: python build.py (needs ffmpeg). Footage in raw/, output devlog2.mp4."""
import subprocess as sp
from pathlib import Path

ROOT = Path(__file__).parent
RAW, WORK, GAME = ROOT / "raw", ROOT / "work", ROOT.parents[2] / "audio"
WORK.mkdir(exist_ok=True)
END = 40.0
# (second, game sound, volume) punched in on top of the recordings' own audio
FX = [(0.0, "clipper_cut", .9), (3.62, "boing", .8), (4.70, "whoosh", .7), (8.35, "whoosh", .7), (11.32, "gasp", .9),
      (14.85, "pop", .7), (16.90, "pop", 1), (17.75, "pop", .9), (18.60, "brush_teeth", .6), (19.45, "clipper_cut_2", .9),
      (20.34, "whoosh", .7), (23.56, "whoosh", .7), (25.20, "ding", 1), (26.00, "pick", .9), (28.80, "bell", .7),
      (32.90, "whoosh", .6), (35.72, "tooth_sparkle", .9)]

# (ends at, take, in point, crop "w:h:x:y" or None)
SHOTS = [
    (3.62, "haircut", 17.6, None),
    (4.70, "haircut", 22.4, "1000:1778:140:300"),
    (8.35, "tutorial_tiers", 16.0, None),
    (12.33, "montage", 0.5, "1180:2098:50:0"),   # busy salon, then the wig leaves on "THE"
    (13.60, "montage", 10.4, "1180:2098:50:0"),  # years racing past
    (14.85, "montage", 19.2, "1180:2098:50:0"),  # the sign flips on "bringing it back"
    (16.90, "tutorial_tiers", 2.6, None),
    (17.75, "pimple", 8.4, None),
    (18.60, "mud", 4.0, "900:1600:190:300"),
    (19.45, "teeth", 3.0, "1000:1778:0:300"),
    (20.34, "brows", 4.0, "900:1600:190:250"),
    (23.56, "timestone", 5.3, "1000:1778:140:200"),
    (25.00, "tutorial_tiers", 12.6, None),          # the dump...
    (26.00, "decor_gift", 4.0, "760:740:340:0"),    # ...to THIS
    (27.10, "decor_gift", 11.5, "900:440:270:360"), # the gift boxes
    (28.80, "decor_place", 1.6, "1040:1000:0:60"),
    (31.55, "friends", 13.2, "1030:520:205:318"),
    (32.90, "montage", 3.0, "1180:2098:50:0"),      # one poor customer
    (33.90, "friends", 2.2, "478:356:430:400"),
    (35.72, "friends", 14.0, "560:240:666:620"),
    (END, "tutorial_tiers", 19.0, None),
]

# the voiceover's own word times (ElevenLabs), tags removed
WORDS = """This .08 .24|customer .32 .72|paid .8 .88|me .96 1.2|eighteen 1.28 1.6|dollars 1.76 2.24|to 2.28 2.32|ruin 2.48 2.72|their 2.8 2.96|hair. 3.12 3.48
So 3.76 3.84|I 4 4.04|did. 4.08 4.52
Dev 4.85 4.88|log 4.96 5.12|two! 5.2 5.6|Here's 5.76 6.08|everything 6.16 6.56|new 6.64 6.72|in 6.8 6.88|my 6.96 7.04|Roblox 7.12 7.52|salon. 7.64 8.12
Your 8.46 8.48|salon 8.6 8.88|used 9.04 9.2|to 9.24 9.28|be 9.4 9.52|famous. 9.6 10.36|Then... 10.4 10.92|THE 11.32 11.36|haircut. 11.52 12.28
Now 12.45 12.48|it's 12.52 12.8|rotting, 12.92 13.32|and 13.36 13.52|you're 13.56 13.76|bringing 13.88 14|it 14.08 14.16|back. 14.24 14.8
Every 14.88 15.04|new 15.12 15.28|tool 15.44 15.6|teaches 15.64 15.92|you 16 16.08|how 16.12 16.16|to 16.24 16.32|use 16.4 16.48|it. 16.56 16.88
Pop 17.1 17.12|pimples. 17.16 17.76
Mud 17.81 17.92|masks. 18 18.48
Brush 18.6 18.72|teeth. 18.8 19.28
Slit 19.36 19.52|eyebrows. 19.6 20.32
Messed 20.36 20.56|up? 20.64 21.04
The 21.18 21.2|Time 21.32 21.44|Stone 21.52 21.76|takes 21.84 22|you 22.08 22.24|ten 22.36 22.48|seconds 22.56 22.96|back. 23.12 23.52
Upgrade 23.6 23.92|from 24 24.08|a 24.16 24.24|dump... 24.4 24.8|to 25 25.04|THIS. 25.2 25.92
Open 26.04 26.16|gift 26.24 26.4|boxes 26.48 26.8|and 26.88 26.96|decorate 27.04 27.36|it 27.44 27.52|however 27.76 28|you 28.08 28.16|want. 28.24 28.72
Bring 28.86 28.88|your 28.96 29.04|friends! 29.12 29.76
Four 29.84 29.92|stylists, 30 30.72
eight 30.8 30.88|hands, 30.96 31.52
one 31.6 31.68|poor 31.84 32|customer. 32.08 32.8
Or 33.01 33.04|spectate 33.2 33.68|them... 33.76 34.16
and 34.24 34.32|judge 34.4 34.72|silently. 34.8 35.68
Ragdoll 35.76 36.08|Service, 36.16 36.64|on 36.72 36.8|Roblox. 36.88 37.6
Discord's 37.68 37.96|in 38 38.04|my 38.08 38.16|bio. 38.32 38.8"""


def ff(*args):
    sp.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True, cwd=ROOT)


def clock(t):
    return f"0:{int(t // 60):02d}:{t % 60:05.2f}"


def captions():
    """Up to three words on screen, the spoken one in yellow."""
    chunks = []
    for line in WORDS.splitlines():
        words = [(w, float(a), float(b)) for w, a, b in (x.split() for x in line.split("|"))]
        chunk = []
        for i, word in enumerate(words):
            chunk.append(word)
            if len(chunk) == 3 or word[0][-1] in ".!?," or i == len(words) - 1:
                chunks.append(chunk)
                chunk = []
    events = []
    for n, chunk in enumerate(chunks):
        after = chunks[n + 1][0][1] if n + 1 < len(chunks) else END
        for i, (_, a, b) in enumerate(chunk):
            until = chunk[i + 1][1] if i + 1 < len(chunk) else min(after, b + 0.4)
            text = " ".join("{\\c&H38D8FF&\\fscx112\\fscy112}" + w.upper() + "{\\r}" if j == i else w.upper()
                            for j, (w, _, _) in enumerate(chunk))
            events.append(f"Dialogue: 0,{clock(a)},{clock(until)},Words,,0,0,0,,{text}")
    events.append(f"Dialogue: 1,{clock(0)},{clock(3.6)},Badge,,0,0,0,,DEV LOG #2")
    events.append(f"Dialogue: 1,{clock(35.72)},{clock(END)},Title,,0,0,0,,RAGDOLL\\NSERVICE\\N{{\\fs70\\c&HFFFFFF&}}ON ROBLOX")
    style = "Style: {},Arial Black,{},&H00{},&H00FFFFFF,&H00280A14,&H80000000,-1,0,0,0,100,100,0,0,1,{},3,{},60,110,{},1"
    (WORK / "captions.ass").write_text("\n".join([
        "[Script Info]", "ScriptType: v4.00+", "PlayResX: 1080", "PlayResY: 1920", "WrapStyle: 0", "",
        "[V4+ Styles]",
        "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding",
        style.format("Words", 82, "FFFFFF", 9, 2, 470),
        style.format("Badge", 76, "38D8FF", 10, 8, 230),
        style.format("Title", 140, "38D8FF", 12, 8, 420),
        "", "[Events]", "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text", *events]), encoding="utf-8")


def probe(path):
    out = sp.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", str(path)])
    return tuple(map(int, out.decode().strip().split(",")[:2]))


def segment(n, start, row):
    until, take, at, crop = row
    path = RAW / f"{take}.mp4"
    frames = round(until * 30) - round(start * 30)
    seconds = frames / 30
    w, h = probe(path)
    cut = f"crop={crop}," if crop else ""
    cw, ch = map(int, crop.split(":")[:2]) if crop else (w, h)
    if ch > cw:  # portrait: fill the phone
        video = (f"[0:v]{cut}scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,"
                 f"scale=w='trunc(540*(1+0.07*t/{seconds}))*2':h=-2:eval=frame,crop=1080:1920[v0]")  # slow push-in
    else:  # a menu or a wide shot: a card over its own blur
        video = (f"[0:v]split[a][b];[a]scale=-2:1920,crop=1080:1920,boxblur=24:2,eq=brightness=-0.15[bg];"
                 f"[b]{cut}scale=1040:-2[card];[bg][card]overlay=20:(H-h)/2-160[v0]")
    out = WORK / f"{n:02d}.mp4"
    ff("-ss", at, "-i", path, "-filter_complex",
       f"{video};[v0]fps=30,tpad=stop_mode=clone:stop_duration={seconds + 1},trim=end_frame={frames},setpts=PTS-STARTPTS,setsar=1,format=yuv420p[v];"
       f"[0:a]aresample=48000,apad,atrim=duration={seconds},asetpts=PTS-STARTPTS[a]",
       "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "veryfast", "-crf", "17", "-c:a", "pcm_s16le", "-ac", "2",
       out.with_suffix(".mkv"))
    return out.with_suffix(".mkv")


def main():
    captions()
    parts, t = [], 0
    for n, row in enumerate(SHOTS):
        parts.append(segment(n, t, row))
        t = row[0]
    (WORK / "list.txt").write_text("".join(f"file '{p.name}'\n" for p in parts))
    ff("-f", "concat", "-safe", 0, "-i", "work/list.txt", "-c", "copy", "work/body.mkv")
    extra, chain, tags = [], "", ""
    for i, (at, name, vol) in enumerate(FX):
        extra += ["-i", GAME / f"{name}.mp3"]
        ms = round(at * 1000)
        chain += f"[{i + 3}:a]aresample=48000,aformat=channel_layouts=stereo,volume={vol},adelay={ms}|{ms}[f{i}];"
        tags += f"[f{i}]"
    ff("-i", "work/body.mkv", "-i", "raw/vo.mp3", "-stream_loop", -1, "-i", GAME / "music_boogie.ogg", *extra, "-filter_complex",
       chain + "[0:v]ass=work/captions.ass[v];"
       "[1:a]aresample=48000,volume=1.6,apad,asplit[vo][key];"
       f"[0:a]volume=0.8[g0];[2:a]aresample=48000,volume=0.16,atrim=duration={END}[music];"
       f"[g0]{tags}amix=inputs={len(FX) + 1}:normalize=0:duration=first[game];"
       "[game][music]amix=inputs=2:normalize=0[bed];[bed][key]sidechaincompress=threshold=0.04:ratio=5:release=250[ducked];"
       f"[ducked][vo]amix=inputs=2:normalize=0,atrim=duration={END},loudnorm=I=-14:TP=-1.5:LRA=9,aresample=48000[a]",
       "-map", "[v]", "-map", "[a]", "-t", END, "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
       "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "devlog2.mp4")
    print("devlog2.mp4")


if __name__ == "__main__":
    main()
