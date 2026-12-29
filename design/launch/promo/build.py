"""Ragdoll Service | Game-page cut. Run from any directory with python build.py."""
from functools import lru_cache
import json
import os
from pathlib import Path
import subprocess as sp
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
os.chdir(HERE)
ROOT = HERE.parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/blender"))
from render_launch import logo  # Same sprite decoder as launch/v2. No Blender process.

WORK = Path(".work")
WORK.mkdir(exist_ok=True)
AUDIO = ROOT / "audio"
RAW = Path("../devlog2/raw")
FIRST = Path("../ragdoll_devlog.mp4")  # Portrait. Picture is free of burnt-in words only for y 165-1325.
RATE, FPS, W, H = 48000, 30, 1920, 1080
BEAT = 15  # music_boogie is exactly 120 bpm, so every shot is a whole number of beats
FONT = os.environ.get("PROMO_FONT", "C:/Windows/Fonts/seguibl.ttf")
OUT, SILENT = Path("ragdoll_service.mp4"), Path("ragdoll_service_no_voice.mp4")
INK, BUTTER, IVORY = "#271c39", "#ffdb53", "#fffdf4"
FULL = (0, 0, W, H)
LEFT, RIGHT = (0, 0, 954, H), (966, 0, 954, H)
THIRDS = [(0, 0, 632, H), (644, 0, 632, H), (1288, 0, 632, H)]
PLAN = []


def ff(*args):
    sp.run(["ffmpeg", "-v", "error", "-nostdin", "-y", *map(str, args)], check=True)


def probe(path):
    return json.loads(sp.check_output(["ffprobe", "-v", "error", "-show_streams", "-of", "json", path]))["streams"]


def layer(source, start, crop, to=FULL, speed=1, beat=0, beats=0, stop=0, tag="", frame=False):
    # crop = x, y, width in source pixels; the height follows from the panel. beat = when the panel lands, beats = how
    # long it lives (0 = to the end). stop = source time where a take turns bad: it sways back and forth from there.
    path = RAW / (source + ".mp4") if isinstance(source, str) else source
    return dict(path=path, start=start, crop=crop, to=to, speed=speed, at=round(beat*BEAT), life=round(beats*BEAT), stop=stop, tag=tag, frame=frame)


def shot(beats, *layers, words="", cues=(), move="punch", title=False):
    # cues = (local seconds, sound, level, optional seconds). move = how the shot comes in.
    PLAN.append(dict(n=round(beats*BEAT), layers=layers, words=words, cues=cues, move=move, title=title, again=False))


def pickup(name, beats, **kw):
    """Cuts in pickups/<name>.mp4 when it has been recorded. False = the fallback runs."""
    p = Path("pickups") / (name + ".mp4")
    if not p.is_file():
        return False
    v = next(s for s in probe(p) if s["codec_type"] == "video")
    if v["height"]*16 != v["width"]*9 or float(v["duration"]) < beats/2 - .001:
        raise ValueError(f"{p} needs a clean 16:9 take of at least {beats/2} seconds")
    shot(beats, layer(p, 0, (0, 0, v["width"])), **kw)
    return True


def edit():
    # Hook. Whole customer, both gloves, the clippers and the salon from the first frame. Bald by 1.7 s.
    shot(2, layer("sunroof", 1.2, (0, 168, 1440), speed=1.8), words="JUST A TRIM?", move="",
         cues=[(0, "clipper_loop", .2, 2.4)])
    shot(2, layer("sunroof", 3.62, (0, 168, 1440)), words="JUST A TRIM?",
         cues=[(.15, "clipper_cut", .3), (.6, "clipper_cut_2", .28)])
    shot(2, layer("sunroof", 4.62, (150, 100, 1140)), words="OOPS", cues=[(0, "drop", .3), (.3, "boing", .2)])
    shot(2, layer("slip", 1.33, (0, 168, 1440)), cues=[(.1, "slap", .2), (.3, "gasp", .3)], move="whip")

    # Zero.
    pickup("day-one", 4, words="DAY 1", move="whip")
    shot(4, layer(FIRST, 7.2, (35, 172, 1010), LEFT, .75, beats=2.5), layer(FIRST, 8.22, (35, 172, 1010), RIGHT, beat=1),
         layer(FIRST, 9.72, (35, 172, 1010), LEFT, beat=2), words="DAY 1: SAFETY SCISSORS",
         cues=[(.02, "bell", .24), (.55, "scissors", .32), (1, "scissors_2", .28), (1.5, "scissors_3", .3)])

    # To hero: the same job in three shops.
    shot(5, layer(FIRST, 5.0, (120, 172, 668), THIRDS[0], .7, tag="DAY 1"),
         layer("granny", 1.35, (440, 70, 510), THIRDS[1], beat=1, tag="DAY 4"),
         layer("brow", 1.75, (430, 60, 590), THIRDS[2], beat=2, tag="DAY 28"),
         cues=[(0, "pop", .28), (.5, "pop_2", .28), (1, "pop_3", .28), (1.1, "clipper_cut_3", .2)])
    pickup("upgrade", 5, words="UPGRADE THE SHOP", cues=[(0, "upgrade_brew", .2, 2.5)])

    # Services.
    for name, sound in [("face-wash", "foam_loop"), ("mask", "mask_spread"), ("teeth", "brush_teeth"), ("eyeshadow", "powder")]:
        pickup(name, 2, cues=[(0, sound, .22, .98)])
    shot(4, layer(FIRST, 12.72, (205, 172, 668), THIRDS[0], tag="STEAM"),
         layer(FIRST, 17.45, (412, 172, 668), THIRDS[1], 1.1, beat=1, tag="PEEL"),
         layer(FIRST, 25.02, (178, 172, 668), THIRDS[2], beat=2, tag="SHAPE"),
         cues=[(0, "spray", .26, .9), (.5, "peel_long", .3, 1.4), (1.05, "clipper_cut", .22)])

    # The customers react to the player's free hand signs.
    shot(2, layer("wave", 3.95, (0, 168, 1440)), words="THEY REACT", cues=[(.1, "pop_2", .26), (.35, "giggle", .22)], move="whip")
    shot(2, layer("peace", .42, (0, 105, 1440)), words="THEY REACT", cues=[(.15, "pop", .26)])

    # Reward, style, shop.
    shot(3, layer("salute", .95, (0, 168, 1440)), layer(FIRST, 35.5, (40, 225, 970), (1240, 60, 620, 700), beat=.5, frame=True),
         words="MAKE THE COVER", cues=[(.25, "whoosh", .2), (.5, "tooth_sparkle", .24), (1, "ding", .24)], move="whip")
    pickup("payday", 4, words="EARN TIPS", cues=[(.12, "register", .32)])
    shot(3, layer("brow", 3.85, (0, 105, 1440)),
         layer("meridian", .17, (838, 412, 168), (1370, 90, 440, 640), beat=.5, frame=True),
         words="WEAR THE BLING", cues=[(.25, "pick", .26), (.6, "tooth_sparkle", .2)])
    pickup("earned-gift", 6)
    if not pickup("builder", 6, words="DECORATE"):
        shot(2, layer("fan", 1.33, (112, 180, 1216), speed=1.6, beats=1), layer("fan", 3.52, (112, 180, 1216), beat=1), words="DECORATE",
             cues=[(.05, "pick", .23), (.4, "pick", .23), (.75, "pick", .22)], move="whip")

    # Multiplayer only ever comes from a real session.
    pickup("shared-shop", 4, words="SHARE A SHOP")
    pickup("coop", 6, words="CO-OP", cues=[(0, "pick", .21)])
    pickup("spectate", 4, words="SPECTATE")
    pickup("compete", 6, words="COMPETE", cues=[(0, "pick", .21)])
    pickup("results", 4, cues=[(0, "ding", .21)])

    # Payoff, then the ending the user liked: heart, laugh, grin, title.
    shot(5, layer("finish", .36, (0, 60, 1440), speed=1.12), words="FLOPPY GRAND SPA",
         cues=[(.05, "whoosh", .24), (1, "chandelier_chime", .2)], move="whip")
    shot(6, layer("salute", 5.98, (0, 144, 1440), stop=7.92), title=True, cues=[(.38, "pop", .23), (.83, "tooth_sparkle", .22)])


def reader(la, n):
    """Yields every frame of a layer, at the panel's size."""
    x, y, w = la["crop"]
    tw, th = la["to"][2:]
    h = round(w*th/tw)
    v = next(s for s in probe(la["path"]) if s["codec_type"] == "video")
    assert x+w <= v["width"] and y+h <= v["height"], f"{la['path']} crop {x},{y},{w}x{h} leaves the picture"
    graph = f"crop={w}:{h}:{x}:{y},scale={tw}:{th}:flags=lanczos,setsar=1,setpts=(PTS-STARTPTS)/{la['speed']},fps=30"
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-ss", str(la["start"]), "-i", str(la["path"]), "-an",
           "-vf", graph, "-frames:v", str(n), "-pix_fmt", "rgb24", "-f", "rawvideo", "-"]
    pipe = sp.Popen(cmd, stdout=sp.PIPE)
    live = round((la["stop"]-la["start"])*FPS) if la["stop"] else n
    tail = []
    try:
        for i in range(n):
            if i >= live:
                k = (i-live) % 16
                yield tail[-2-k if k < 8 else k-17]
                continue
            raw = pipe.stdout.read(tw*th*3)
            if len(raw) < tw*th*3:
                # A frozen tail is exactly what this cut must not have. The last frame of a slowed take may round away.
                assert n-i <= 2, f"{la['path']} from {la['start']} is {n-i} frames short"
                yield last
                continue
            last = Image.frombuffer("RGB", (tw, th), raw)
            if la["stop"]:
                tail = [*tail[-8:], last]
            yield last
    finally:
        pipe.kill()  # a swaying take leaves frames unread
        pipe.stdout.close()
        pipe.wait()


@lru_cache(None)
def lettering(words, size):
    # Ivory type, butter accent on the last word, the dark plum keyline of the game's HUD.
    font = ImageFont.truetype(FONT, size)
    pad = size//4
    w = round(font.getlength(words))
    im = Image.new("RGBA", (w+pad*2, round(size*1.5)))
    d = ImageDraw.Draw(im)
    bits = words.rsplit(" ", 1)
    for drop in (size//11, 0):
        x = pad
        for i, bit in enumerate(bits):
            fill = INK if drop else BUTTER if i == len(bits)-1 else IVORY
            d.text((x, im.height//2+drop), bit, font=font, fill=fill, anchor="lm", stroke_width=size//9, stroke_fill=INK)
            x += font.getlength(bit+" ")
    return im


@lru_cache(None)
def title_logo():
    return logo(612)


def pop(i):
    """0 to 1 with one overshoot, settled after 8 frames."""
    return 1 if i >= 8 else 1 - (1-i/8)**2 * np.cos(i*.75)


def stamp(im, art, cx, cy, i):
    if i < 0:
        return
    k = max(.05, .55 + .45*pop(i+1))
    if k != 1:
        art = art.resize((round(art.width*k), round(art.height*k)), Image.BICUBIC)
    im.paste(art, (round(cx-art.width/2), round(cy-art.height/2)), art)


def smear(im, amount):
    """Horizontal motion blur, for the whip pans."""
    if amount < 2:
        return im
    return im.resize((max(8, W//amount), H), Image.BOX).resize((W, H), Image.BICUBIC)


def compose(spec, before):
    n = spec["n"]
    feeds = [reader(la, la["life"] or n-la["at"]) for la in spec["layers"]]
    for i in range(n):
        im = before.copy() if before else Image.new("RGB", (W, H), INK)
        for la, feed in zip(spec["layers"], feeds):
            j = i - la["at"]
            if j < 0 or la["life"] and j >= la["life"]:
                continue
            pic = next(feed)
            x, y, w, h = la["to"]
            rise = 0 if la["to"] == FULL else round((1-pop(j+1))*h*.9)  # panels jump up from below
            if la["frame"]:
                ImageDraw.Draw(im).rounded_rectangle((x-12, y+rise-12, x+w+11, y+rise+h+11), 26, fill=INK)
            elif la["to"] != FULL:
                im.paste(INK, (max(0, x-12), max(0, y+rise-12), min(W, x+w+12), H))
            im.paste(pic, (x, y+rise))
            if la["tag"]:
                stamp(im, lettering(la["tag"], 84), x+w/2, 965, j-3)
        if spec["move"] == "punch" and i < 5 and spec["layers"][0]["to"] == FULL:
            k = 1 + .09*(1-i/5)**2
            cw, ch = W/k, H/k
            im = im.resize((W, H), Image.BICUBIC, box=((W-cw)/2, (H-ch)/2, (W+cw)/2, (H+ch)/2))
        if spec["move"] == "whip" and i < 6 and before:
            # Old picture leaves left while the new one follows it in.
            t = 1-(1-(i+1)/6)**2
            slide, fast = round(W*t), round(60*(1-t))
            both = Image.new("RGB", (W, H))
            both.paste(smear(before, fast), (-slide, 0))
            both.paste(smear(im, fast), (W-slide, 0))
            im = both
        clean = im.copy()  # what the next shot comes in over, without the words
        if spec["words"]:
            stamp(im, lettering(spec["words"], 118), W/2, 950, 99 if spec["again"] else i-2)
        if spec["title"]:
            art = title_logo()
            stamp(im, art, 72+art.width/2, 140+art.height/2, i-4)
        yield im, clean
    for feed in feeds:
        feed.close()


@lru_cache(None)
def audio(name):
    file = AUDIO / (name + (".ogg" if name == "music_boogie" else ".mp3"))
    raw = sp.check_output(["ffmpeg", "-v", "error", "-i", file, "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"])
    a = np.frombuffer(raw, "<f4").reshape(-1, 2)
    return a / max(.001, np.max(np.abs(a)))


def soundtrack(seconds, cues):
    count = round(RATE*seconds)
    music = audio("music_boogie")[:32*RATE]
    mix = np.tile(music, (1+count//len(music), 1))[:count] * .24
    # The band drops out on OOPS and leaves the last beats to the title sting.
    t = np.arange(count)/RATE
    mix *= np.interp(t, [0, .02, 1.95, 2, 2.95, 3, seconds-2.6, seconds-2, seconds], [0, 1, 1, .1, .1, 1, 1, 0, 0])[:, None]
    for when, effect, level, *duration in cues + [(seconds-2.15, "jingle_unlock", .26)]:
        a = audio(effect)
        i = round(when*RATE)
        n = min(count-i, len(a), round(duration[0]*RATE) if duration else count)
        a = a[:n].copy()
        edge = min(n//2, 750)
        a[:edge] *= np.linspace(0, 1, edge)[:, None]
        a[-edge:] *= np.linspace(1, 0, edge)[:, None]
        mix[i:i+n] += level*a
    mix[-7200:] *= np.linspace(1, 0, 7200)[:, None]
    mix.astype("<f4").tofile(WORK/"mix.raw")


def build():
    edit()
    for a, b in zip(PLAN, PLAN[1:]):
        b["again"] = b["words"] and a["words"] == b["words"]  # a caption that stays up does not pop twice
    enc = sp.Popen(["ffmpeg", "-v", "error", "-nostdin", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                    "-r", str(FPS), "-i", "-", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-maxrate", "14M", "-bufsize", "20M",
                    "-color_range", "tv", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
                    "-movflags", "+faststart", str(WORK/SILENT)], stdin=sp.PIPE)
    cues, total, before = [], 0, None
    for spec in PLAN:
        print(f"{total/FPS:05.2f}  {spec['words'] or '-':18} " + ", ".join(f"{la['path'].stem}@{la['start']}" for la in spec["layers"]), flush=True)
        cues += [(total/FPS+t, *a) for t, *a in spec["cues"]]
        for im, clean in compose(spec, before):
            enc.stdin.write(im.tobytes())
        before = clean
        total += spec["n"]
    enc.stdin.close()
    assert enc.wait() == 0
    seconds = total/FPS
    assert seconds < 60, "Roblox takes 60 seconds at most"
    soundtrack(seconds, cues)
    ff("-i", WORK/SILENT, "-f", "f32le", "-ar", RATE, "-ac", 2, "-i", WORK/"mix.raw", "-map", "0:v", "-map", "1:a",
       "-c:v", "copy", "-af", "loudnorm=I=-16:TP=-2:LRA=8,aresample=48000", "-c:a", "aac", "-b:a", "192k",
       "-movflags", "+faststart", WORK/OUT)
    for p in (OUT, SILENT):
        streams = probe(WORK/p)
        v = streams[0]
        assert len(streams) == (2 if p == OUT else 1)
        assert int(v["nb_frames"]) == total and v["r_frame_rate"] == "30/1"
        assert (v["codec_name"], v["width"], v["height"]) == ("h264", W, H)
        assert all(abs(float(s["duration"])-seconds) < .03 for s in streams)
        assert (WORK/p).stat().st_size < 100_000_000
    for old in WORK.glob("check-*.jpg"):
        old.unlink()
    ff("-i", WORK/OUT, "-vf", "fps=4,scale=480:270,tile=4x6:padding=2", "-fps_mode", "passthrough", "-q:v", 2, WORK/"check-%02d.jpg")
    for p in (OUT, SILENT):
        (WORK/p).replace(p)
    print(f"Verified {total} frames, {seconds:.2f}s. Review .work/check-*.jpg.")


if __name__ == "__main__":
    build()
