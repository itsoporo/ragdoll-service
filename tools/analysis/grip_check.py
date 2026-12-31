"""How deep a held tool, the glove, the sleeve and the customer's head sink into each other, in studs, on the shipped meshes.

    python tools/analysis/grip_check.py [tool ...]

Aims both hands at spots all over the head with the game's own Hands (tools/blender/hands_dump.luau), hovering and working, joints at rest
and at the end of their stroke. Fingers are soft and lie on the tool: a few hundredths in is contact. Needs numpy and numba.
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(os.path.dirname(HERE), "blender")]
import numpy as np
from clip_check import depth
import render_hands as rh

SPOTS = {"brow": ([-.45, .4, -1], 0), "cheek": ([-.45, -.15, -1], 0), "far cheek": ([.6, -.1, -.9], 0), "chin": ([-.1, -.6, -1], 0), "top": ([-.55, .75, -.6], 0),
         "crown": ([0, 1, 0], 0), "side": ([1, .25, -.55], 60), "back": ([.3, .5, 1], 165)}


def inside(Q, P, T):
    A, B, C = (P[T[:, i]] for i in range(3))
    return depth(Q, A, B, C, P.min(0), P.max(0))


def main():
    tools = sys.argv[1:] or ["proscissors", "foam", "spray", "rinse"]
    for tool in tools:
        names = []
        for spot, (at, orbit) in SPOTS.items():
            for left in (False, True):
                for using in (False, True):
                    n = "%s, %s%s" % (spot, "left" if left else "right", ", working" if using else "")
                    aim = [-at[0], *at[1:]] if left and not orbit else at
                    rh.rl.SCENES[n] = rh.scene(n, [dict(left=left, at=aim, tool=tool, **(dict(stroke=1) if using else {}))], using=using, orbit=orbit)
                    names.append(n)
        d = json.loads(rh.rl.dump(names, ("Hands", "CameraRig", "PoreStream", "ToolDefs", "ToolModels", "Grip", "Input"), rh.edit, ("customers", "gloves", "play")))
        scenes = [s for s in d["raw"] if "gloves" in s]
        assert len(scenes) == len(names)
        worst = {}
        for n, s in zip(names, scenes):
            g, t = s["gloves"]
            P, T, k = np.array(g["P"], float), np.array(g["T"]) - 1, g["hand"]
            hand, sleeve = T[(T < k).all(1)], T[(T >= k).all(1)]
            TP, TT = np.array(t["P"], float), np.array(t["T"]) - 1
            h = s["customers"][0]["head"]
            HP, HT = np.array(h["P"], float), np.array(h["T"]) - 1
            HT = HT[~np.isin(h["tags"], ["torso", "collar"])[HT].any(1)]
            for what, v in (("tool in glove", inside(TP, P, hand)), ("glove in tool", inside(P[:k], TP, TT)), ("tool in sleeve", inside(TP, P, sleeve)),
                            ("sleeve in tool", inside(P[k:], TP, TT)), ("tool in head", inside(TP, HP, HT)), ("glove in head", inside(P[:k], HP, HT)), ("sleeve in head", inside(P[k:], HP, HT))):
                worst.setdefault(what, []).append((round(float(v.max()), 3), int((v > .02).sum()), n))
        print(tool)
        for what, v in worst.items():
            print("  %-15s" % what, " | ".join("%.3f (%d) %s" % x for x in sorted(v, reverse=True)[:3]))


if __name__ == "__main__":
    main()
