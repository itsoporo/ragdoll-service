"""Read all frames, create chronological frame sheets and check the encoded deliverables."""
import argparse
import json
import re
import subprocess as sp
from pathlib import Path

import numpy as np
from art import ff

def inspect(video, seconds=None):
    root = Path("work")/video.stem
    root.mkdir(parents=True, exist_ok=True)
    metadata = json.loads(sp.check_output(["ffprobe","-v","error","-show_streams","-of","json",video]))
    v = metadata["streams"][0]
    n = int(v["nb_frames"])
    if seconds:
        a = metadata["streams"][1]
        assert n == round(30*seconds) and v["r_frame_rate"] == "30/1"
        assert (v["width"],v["height"],v["codec_name"]) == (1080,1920,"h264")
        assert (a["codec_name"],a["sample_rate"],a["channels"]) == ("aac","48000",2)
        assert all(abs(float(s["duration"])-seconds)<.015 for s in (a,v))
        log = sp.run(["ffmpeg","-nostdin","-hide_banner","-i",video,"-vn","-filter:a",
                      "ebur128=peak=true","-f","null","-"],stderr=sp.PIPE,text=True,check=True).stderr
        meters = log.split("Summary:")[-1]
        (root/"levels.txt").write_text(meters)
        assert float(re.search(r"Peak:\s+([-\d.]+)",meters)[1]) < -.5
        print(video, n, "frames", re.search(r"I:\s+([-\d.]+)",meters)[1], "LUFS", flush=True)
    else:
        print(video, n, "frames", flush=True)
    # Work at two sizes. No temporal sampling. Full-size frames stay in the original.
    w,h = (108,192) if seconds else (180,138)
    ff("-threads",2,"-i",video,"-vf",f"scale={w}:{h},settb=1/30,setpts=N,tile=10x10:padding=1",
       "-fps_mode","passthrough","-q:v",3,root/"sheet-%03d.jpg")
    proc = sp.Popen(["ffmpeg","-v","error","-xerror","-nostdin","-threads","2","-i",video,
                     "-an","-vf",f"scale={w}:{h},format=gray,settb=1/30,setpts=N","-fps_mode","passthrough",
                     "-enc_time_base","1:30","-f","rawvideo","-"],stdout=sp.PIPE)
    seq = []
    with (root/"frames.csv").open("w") as f:
        f.write("frame,mean,detail,change,single_frame_flash\n")
        for i in range(n):
            p = np.frombuffer(proc.stdout.read(w*h),np.uint8).astype(np.int16)
            assert p.size==w*h and p.std()>6, (video,i,"blank or corrupt frame")
            seq.append(p)
            if len(seq)>3: seq.pop(0)
            diff = np.abs(p-seq[-2]).mean() if i else 0
            pop = 0
            if i >= 2:
                pop = min(diff,np.abs(seq[-2]-seq[0]).mean())-np.abs(p-seq[0]).mean()
                if pop > 12:
                    print("Review single-frame excursion",video,i-1,round(pop,1))
            f.write(f"{i},{p.mean():.1f},{p.std():.1f},{diff:.1f},{pop:.1f}\n")
        assert not proc.stdout.read() and proc.wait()==0
    assert len(list(root.glob("sheet-*.jpg"))) == (n+99)//100
    if seconds:
        ff("-threads",2,"-i",video,"-vf","fps=1,scale=144:256,tile=7x6:padding=2",
           "-frames:v",1,"-q:v",2,root/"phone.jpg")

def contact():
    items = [*sorted(Path("thumbnails").glob("*.png")), *sorted(Path("ads").glob("*.png"))]
    assert len(items)==10
    files, filters = [], []
    for i,p in enumerate(items):
        files.extend(["-i",p])
        filters.append(f"[{i}:v]scale=240:{135 if i<5 else 426},setsar=1[o{i}]")
    filters += ["[o0][o1][o2][o3][o4]hstack=5[t]", "[o5][o6][o7][o8][o9]hstack=5[b]",
                "[t][b]vstack=2[out]"]
    ff(*files, "-filter_complex",";".join(filters),"-map","[out]","-frames:v",1,"phone.png")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--takes",action="store_true")
    parser.add_argument("--only",type=Path)
    args = parser.parse_args()
    if args.only:
        inspect(args.only,15 if args.only.parent.name=="ads" else 41.5)
    else:
        inspect(Path("devlog2_no_vo.mp4"),41.5)
        for ad in sorted(Path("ads").glob("*.mp4")):
            inspect(ad,15)
        if args.takes:
            for take in sorted(Path("raw").glob("*.mp4")):
                inspect(take)
        contact()
