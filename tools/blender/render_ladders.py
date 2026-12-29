"""Proof of the shipped cuts, grip transforms and parked copies. Run python tools/blender/render_ladders.py.
Use Blender Cycles with the same backface cull as render_tools. Draw the glove from HandData and the
tool at the actual ToolDefs grip (mirroring the grip frame and the glove, never the tool, for the left hand).
"""
from pathlib import Path
import os
# Matrix products here are 3 columns wide, even for a whole hand. Keep the proof cheap
# enough to run alongside the project's Luau checks.
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ.setdefault("TOOL_WORKERS", "1")
import numpy as np
from PIL import Image, ImageDraw
import render_tools as rt

IDS = ["safetyscissors","scissors","handtrimmer","clippers",
       "hairbrush","fan","leafblower","airblower","cream","maskbrush","extractor","suction"]
NAMES = ["Safety scissors","Kitchen scissors","Hand trimmer","Electric clippers",
         "Paddle brush","Hand fan","Leaf blower","Pressure blower","Face cream","Clay mask","Tweezers","Skin vacuum"]


def transform(path, R, offset, key, scale=1):
    q = dict(np.load(path))
    q["P"] = q["P"] @ R.T * scale + offset
    q["N"] = q["N"] @ R.T
    if np.linalg.det(R) < 0:
        q["T"] = q["T"][:,::-1]
    dest = Path(rt.OUT) / (key+".npz")
    np.savez(dest, **q)
    return str(dest)


def shot(items, eye, px, label):
    P = np.concatenate([np.load(p)["P"] for p in items])
    basis = np.stack(rt.basis(eye))
    projected = P @ basis.T
    center = (projected.max(0)+projected.min(0))*.5 @ basis
    scale = np.ptp(projected,0)[:2].max()*1.15
    return dict(px=px,scale=scale,look=center,eye=eye,ink=False,objs=[dict(npz=p) for p in items],label=label,samples=9)


def row(id, tool, px):
    model = tool["model"] or id
    def pose(action):
        amounts = tool["frames"][action]["amounts"] if tool["frames"] else {}
        if id == "clippers":
            return rt.clippers(tool["joints"],amounts,"guard5")
        return rt.posed(model, amounts or {})
    view = (.64,1.52,.54)
    if id in ("leafblower","airblower","fan"):
        view = (.97,.46,.79) if id != "fan" else (.37,.31,-1)
    if id == "hairbrush":
        view = (.64,-1.4,.54)
    if id in ("extractor","suction"):
        view = (1,.57,.29)
    start = pose(0)
    tools = [start]
    group = [shot(tools,view,px,"Guard 5" if id == "clippers" else "Working end")]
    grip, *axes = tool["grip"]
    G, g = np.array(axes).T,np.array(grip)
    glove = os.path.join(rt.OUT, id+"_glove.npz")
    R, o = rt.glove(tool["pose"],glove)
    for i,(eye,left) in enumerate([((-.44,.94,1),False),((.72,-1,-.64),False),((.82,.58,.97),True)]):
        S = np.diag([-1 if left else 1,1,1])
        toolpath = transform(start if i != 1 else pose(2), S @ R @ G @ S, S @ (R @ g + o),id+str(i))
        hand = transform(glove,S,0,id+"_left") if left else glove
        group.append(shot([hand,toolpath],eye,px,("Right","Under","Left")[i]))
    if id == "suction":
        parked = [rt.posed("skinvac",{}),transform(rt.posed("dock_vacwand",{}),np.eye(3),[0,.117,1.185],"small_wand",.82)]
    elif id == "cream":
        parked = [rt.posed("creamjar", {})]
    else:
        parked = [rt.posed("dock_"+model,{})]
        if id == "maskbrush":
            parked.append(transform(rt.posed("masktub",{}),np.eye(3),[.445,-.09,-.03],"beside"))
    group.append(shot(parked,(.53,.95,1),px,"Counter"))
    return group


def main():
    Path(rt.OUT).mkdir(exist_ok=True,parents=True)
    px = 282
    tools = rt.played()
    rows = [row(id,tools[id],px) for id in IDS]
    shots = [s for group in rows for s in group]
    rt.run(shots)
    for n, family in enumerate(("Cut","Sweep","Skin")):
        sheet = Image.new("RGB",(px*5+48,4*(px+39)+90),"#FFF8ED")
        d = ImageDraw.Draw(sheet)
        d.rectangle((0,0,sheet.width,68),fill="#103E37")
        d.text((16,14),"Salon tools   /   "+family,fill="white",font=rt.font(27,True))
        d.text((sheet.width-18,22),"EXPORTED MESHES    +    HAND DATA",fill="#FFC633",font=rt.font(16,True),anchor="ra")
        for r in range(4):
            i = 4*n+r
            y = 78+r*(px+39)
            d.text((12,y),NAMES[i],fill="#163F37",font=rt.font(19,True))
            for col,s in enumerate(rows[i]):
                x = 8+col*(px+8)
                d.text((x+px-6,y+3),s["label"],fill="#4B6A62",font=rt.font(15,True),anchor="ra")
                paper = "#B4C8CD" if i == 8 else "#E9F1EF" if col == 3 else "#FEFEFD"
                d.rectangle((x,y+29,x+px,y+29+px),fill=paper)
                rt.paste(sheet,s,x,y+29)
        sheet.save(Path(rt.PNG)/("tools_v2_"+family.lower()+".jpg"),quality=93,subsampling=0)


if __name__ == "__main__":
    main()
