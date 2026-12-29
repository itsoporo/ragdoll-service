"""Ragdoll Service #2. Run from any directory. See README.md for audio options."""
from pathlib import Path
import argparse
import hashlib
import json
import math
import subprocess as sp
import wave

from PIL import Image, ImageDraw, ImageFont
import numpy as np

# Resolve user paths before the art module selects the project folder.
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--voice", type=Path, help="One aligned track or a folder with 01.* through 19.*")
parser.add_argument("--output", type=Path)
parser.add_argument("--ads", action="store_true", help="Also render all five 15-second social edits")
parser.add_argument("--art", action="store_true", help="Refresh screenshots and thumbnails from local takes")
parser.add_argument("--rebuild", action="store_true", help="Refresh the unvoiced master even if it exists")
args = parser.parse_args()
voice = args.voice.resolve() if args.voice else None
output = args.output.resolve() if args.output else None
from art import ROOT, ff, art

RAW, WORK = ROOT / "raw", ROOT / "work"
WORK.mkdir(exist_ok=True)
GAME = ROOT.parents[2] / "audio"
MASTER = ROOT / "devlog2_no_vo.mp4"
FONT = "C:/Windows/Fonts/ariblk.ttf"
ENC = ["-c:v", "libx264", "-threads", "3", "-preset", "veryfast", "-crf", "16",
       "-pix_fmt", "yuv420p", "-r", "30", "-video_track_timescale", "30000"]
# The first column is the cut OUT. Times are seconds at 30 fps.
# A number centres a portrait crop. Tuples give x,y,w,h for a crop or a fifth
# value for the width of a full insert floated above the captions.
CLOCK = (0, 140, 1440, 806, 1080)
SAVES = (200, 296, 1040, 556, 1020)
MODES = (690, 432, 514, 146, 946)  # Exclude the entire code column, even in the blur.
EMPTY = (0, 190, 1440, 768, 1060)
LONELY = (348, 501, 748, 180, 970)
DIAL = (840, 414, 168, 246, 624)
KEY = (1088, 930, 160, 86, 692)
FAN = (496, 188, 450, 800)
COVER = (432, 128, 576, 848, 858)
SCORE = (146, 85, 268, 134, 856)
END = "end"
FILM = [
    (1.4, "sunroof", 4.51, 783, "Grandma asked\nfor a trim."),
    (3.0, "sunroof", 5.91, (486, 100, 468, 832), "I gave her\na sunroof."),
    (4.2, "sunroof", 8.23, 734, "So I added undo"),
    (6.0, "open", .02, CLOCK, "to my Roblox salon."),
    (7.6, "open", 2.62, SAVES, "Separate saves."),
    (9.0, "modes", 1.45, MODES, "Co-op.", "freeze"),
    (10.4, "modes", 3.5, MODES, "Competitions.", "freeze"),
    (11.4, "visit", .06, (694, 651, 508, 94, 900), "You can even"),
    (12.1, "visit", 1.76, EMPTY, "watch your\nfriends work."),
    (12.9, "visit", 1.82, LONELY, "watch your\nfriends work."),
    (13.3, "visit", 2.14, LONELY, "Both of mine\nwere busy."),
    (14.6, "salute", 1.72, 575, "Both of mine\nwere busy."),
    (16.6, "meridian", .25, DIAL, "I got a gold watch."),
    (17.9, "glasses", 1.91, (494, 152, 680, 572, 1050), "Now I know"),
    (19.3, "glasses", 3.21, 800, "exactly when\nI messed up."),
    (21.0, "glasses", 3.86, (500, 244, 468, 832), "Right there.", "freeze"),
    (22.6, "glasses", 9.4, KEY, "Hit the Time Stone.", "freeze"),
    (24.5, "glasses", 9.56, 732, "Back 10 seconds."),
    (26.2, "glasses", 11.46, (480, 154, 468, 832), "Her eyebrow’s fine."),
    (27.3, "glasses", 1.33, (483, 153, 468, 832), "Where are"),
    (28.8, "glasses", 11.53, (483, 153, 468, 832), "her glasses?"),
    (30.9, "rating", 1.65, 720, "I got 100%."),
    (32.3, "verdict", .08, SCORE, "For speed."),
    (33.6, "verdict", .38, COVER, ""),
    (35.8, "fan", 1.02, (240, 68, 960, 1024, 915), "I’m on decorating\nduty now."),
    (37.8, "fan", 3.91, FAN, "Still got one fan."),
    (41.5, "open", .09, END, ""),
]

# Local game cues. Studio's capture has no audio stream. Leave the soundtrack
# out, preserve the motor and snips, and let the room fall quiet on the joke.
def rewind(t):
    return [(t,"suction_pop",.21,.78), (t+.02,"whoosh",.28,.82),
            (t+.37,"tooth_sparkle",.13,1.35), (t+.39,"ding",.085,1.4)]

def buzz(t, length):
    return [(t,"clipper_loop",.15,1,length), (t+.05,"clipper_cut",.18),
            (t+.34,"clipper_cut_2",.17), (t+.6,"clipper_cut_3",.13)]

FX = [*buzz(0,1.22), (1.45,"boing",.12), *rewind(3.26), (5.89,"pick",.13),
      (7.85,"pick",.13), (9.18,"pick",.13), (11.39,"pick",.12), (14.6,"tooth_sparkle",.12),
      (16.65,"grab",.12), *buzz(17.86,1.38), (18.56,"gasp",.23), (19.32,"drop",.15),
      (21.05,"pick",.12), *rewind(23.05), (23.62,"squeaky_gasp",.17),
      (26.56,"boop",.12), (27.33,"pop",.15), (28.8,"bell",.15), (29.03,"whoosh",.12),
      (30.96,"ding",.15), (32.3,"grumble",.20), (33.66,"pick",.14),
      (34.32,"pick",.12), (35.0,"pick",.12), (35.87,"boop",.14), (37.83,"bell",.17)]

def title(path, lines):
    # Transparent type plates in the first devlog's Arial Black and plum outline.
    im = Image.new("RGBA", (1080,1920))
    d = ImageDraw.Draw(im)
    for words,y,size,color in lines:
        while True:
            font = ImageFont.truetype(FONT, size)
            if max(d.textlength(s, font=font) for s in words.split("\n")) <= 886:
                break
            size -= 2
        d.multiline_text((526,y), words, font=font, anchor="mm", align="center",
                         fill=color, stroke_width=max(6,size//9), stroke_fill="#140a28", spacing=12)
    im.save(path)

def bg():
    ff("-i","screenshots/06_punch_in.png","-vf",
       "crop=620:1104,scale=270:480,boxblur=10:2,eq=brightness=-0.19:saturation=0.8,"
       "scale=1080:1920,setsar=1","-frames:v",1,"work/blur.png")

def shot(row, start, ad):
    end, take, at, frame, caption, *flags = row
    count = round((end-start)*30)
    assert count > 0
    key = hashlib.sha256(json.dumps([row,count,ad,Path(__file__).stat().st_mtime_ns,
                                      (RAW/(take+".mp4")).stat().st_mtime_ns]).encode()).hexdigest()[:16]
    clip = WORK/(key+".mp4")
    if clip.exists() and clip.stat().st_size:
        return clip
    tab = WORK/"type.png"
    if frame == END:
        words = [("RAGDOLL\nSERVICE",1008,125,"#ffd640"), ("ON ROBLOX",1245,85,"#ffffff")]
        if not ad:
            words.append(("DISCORD IN BIO",1458,78,"#ffffff"))
        title(tab, words)
        inp = ["-i","work/blur.png","-i","thumbnails/01_granny.png"]
        filt = ("[1:v]scale=864:486:flags=lanczos,pad=880:502:8:8:color=0xffd640,"
                "pad=896:518:8:8:color=0x140a28[card];[0:v][card]overlay=92:260[base]")
    else:
        title(tab, [(caption,1396,78,"white")] if caption else [])
        inp = ["-threads",2,"-ss",at,"-t",.12 if flags else count/30+.25,"-i",RAW/(take+".mp4"),
               "-i","work/blur.png"]
        if isinstance(frame, int):
            frame = (frame-310,0,620,1104)
        x,y,w,h,*width = frame
        filt = f"[0:v]setpts=PTS-STARTPTS,crop={w}:{h}:{x}:{y},setsar=1"
        if width:
            # The footage is the timebase. A frozen background must not freeze the menu.
            pix = width[0]
            tall = 2*round(pix*h/w/2)
            top = max(106,round(800-tall/2))
            if frame == COVER: top = 222
            filt += (f",scale={pix}:{tall}:flags=lanczos,setsar=1[insert];"
                     f"[1:v]loop=loop=-1:size=1:start=0,fps=30[bg];"
                     f"[bg][insert]overlay=(W-w)/2:{top}:shortest=1[base]")
        else:
            filt += ",scale=1080:1920:flags=lanczos,setsar=1,unsharp=5:5:0.42[base]"
    if flags or frame == END:
        # Explicit still frame for the airborne glasses and end card.
        filt += ";[base]trim=end_frame=1,setpts=PTS-STARTPTS[still]"
        source = "still"
    else:
        source = "base"
    filt += (f";[{source}]tpad=stop_mode=clone:stop_duration={count/30+1},fps=30,"
             f"trim=end_frame={count},setpts=N/(30*TB)[timed];"
             "[timed][2:v]overlay=0:0,format=yuv420p[out]")
    ff(*inp,"-i",tab,"-filter_complex",filt,"-map","[out]","-frames:v",count,"-an",*ENC,WORK/"tmp.mp4")
    n = int(sp.check_output(["ffprobe","-v","error","-show_entries","stream=nb_frames","-of","csv=p=0",WORK/"tmp.mp4"]))
    assert n==count, (take,n,count)
    (WORK/"tmp.mp4").replace(clip)
    return clip

RATE = 48000
def sound(path, speed=1):
    data = sp.check_output(["ffmpeg","-loglevel","error","-i",path,"-vn","-ac","2",
        "-af",f"aresample={RATE},asetrate={round(RATE*speed)},aresample={RATE}","-f","f32le","-"])
    return np.frombuffer(data, dtype="<f4").reshape(-1,2).copy()

def add(dst,t,src,peak,seconds=None):
    start = round(t*RATE)
    n = min(len(src),len(dst)-start,round(seconds*RATE) if seconds else len(src))
    if n<=0: return
    src = src[:n]
    edge = min(n//2,1000)
    src[:edge] *= np.linspace(0,1,edge)[:,None]
    src[-edge:] *= np.linspace(1,0,edge)[:,None]
    dst[start:start+n] += src * (peak / max(.001,float(np.max(abs(src)))))

def wave_file(data):
    path = WORK/"mix.wav"
    with wave.open(str(path),"wb") as f:
        f.setparams((2,2,RATE,0,"NONE",""))
        f.writeframes((np.clip(data,-.99,.99)*32767).astype("<i2").tobytes())
    return path

def mux(movie,track,out,level):
    ff("-i",movie,"-i",track,"-map","0:v:0","-map","1:a:0","-c:v","copy","-af",
       f"loudnorm=I={level}:LRA=9:TP=-2,aresample=48000","-c:a","aac","-ac",2,
       "-b:a","192k","-movflags","+faststart",out)

def build(rows,effects,out,ad=False):
    parts = []
    t = 0
    for row in rows:
        print(f"{out.name} {t:05.1f}  {row[1]}",flush=True)
        parts.append(shot(row,t,ad))
        t = row[0]
    (WORK/"list.txt").write_text("".join(f"file '{p.name}'\n" for p in parts))
    ff("-f","concat","-safe",0,"-i",WORK/"list.txt","-c","copy",WORK/"body.mp4")
    mix = np.zeros((round(t*RATE),2),np.float32)
    room = sound(GAME/"ambience.mp3")
    add(mix,0,np.tile(room,(math.ceil(len(mix)/len(room)),1)),.03)
    for at,effect,peak,*opts in effects:
        speed = opts[0] if opts else 1
        seconds = opts[1] if len(opts)>1 else None
        add(mix,at,sound(GAME/(effect+".mp3"),speed),peak,seconds)
    mux(WORK/"body.mp4",wave_file(mix),out,-19)

def dub(folder,out):
    if MASTER.resolve()==out.resolve():
        raise ValueError("Keep the original game sound master for revisions")
    mix = sound(MASTER)[:round(41.5*RATE)] * .38
    if folder.is_dir():
        for row in (ROOT/"voice.tsv").read_text(encoding="utf-8").splitlines():
            k,a,b,_ = row.split("\t")
            pick = [p for p in folder.glob(k+".*") if p.suffix.lower() in {".mp3",".m4a",".wav",".flac",".ogg"}]
            if len(pick)!=1: raise ValueError(f"Expected one audio file for {k}, got {pick}")
            src = sound(pick[0])
            dur = float(b)-float(a)
            if len(src)/RATE > dur+.001:
                raise ValueError(f"{k} is {len(src)/RATE:.3f}s. Fit it into {dur:.2f}s before mixing.")
            add(mix,float(a),src,.64)
    else:
        src = sound(folder)
        if len(src)>len(mix)+RATE//20:
            raise ValueError("The aligned VO extends past 41.5s.")
        add(mix,0,src,.67)
    mux(MASTER,wave_file(mix),out,-14)

if __name__ == "__main__":
    if args.art:
        art()
        from posters import posters
        posters()
    if not voice or args.rebuild or args.ads:
        bg()
        if not voice or args.rebuild:
            build(FILM,FX,MASTER)
    if args.ads:
        from ads_edit import campaigns
        for name,cuts,cues in campaigns(globals()):
            build(cuts,cues,ROOT/"ads"/(name+".mp4"),True)
    if voice:
        dub(voice,output or ROOT/"devlog2.mp4")
