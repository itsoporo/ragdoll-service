"""Cut-out character plates for the v3 thumbnails: the game's own heads, hair, gloves and tools, on a transparent film.

    python design/launch/v3/source/plates.py [scene ...] [--draft]

Reuses the v2 exporter (../../v2/source) and adds what these pictures need: hacked hair, a tall mohawk out of the same strands,
glasses knocked off the nose and loose clippings. Everything is patched in memory; plates go to ../.work (ignored by git).
"""

import argparse
import inspect
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
WORK = HERE.parent / ".work"
sys.path.insert(0, str(HERE.parents[1] / "v2" / "source"))
import render as v2  # noqa: E402  (puts tools/blender on the path)

sys.path.insert(0, str(HERE))
from cast import SCENES  # noqa: E402

r = v2.r
r.SCENES = SCENES
# The commit whose models are drawn. A fixed one: the working tree may be halfway through someone's change.
COMMIT = "a5c9151"
REPO, TREE = Path(r.ROOT), WORK / "tree"
r.ROOT = str(TREE)


def swap(src, old, new):
    if src.count(old) != 1:
        raise RuntimeError(f"Source changed, found {src.count(old)} x: {old[:70]}")
    return src.replace(old, new)


# A comb of locks standing along the middle of the head. Same strands, colours and shading as every other style.
COMB = """
	if style.comb then
		for row = 0, style.comb.rows do
			local u = row / style.comb.rows
			local a = -1.0 + 2.75 * u -- radians from straight up, front hairline to nape
			for k = -1, 1 do
				local want, best, at = Vector3.new(k * style.comb.side, cos(a), sin(a)).Unit, -2, 1
				for v = A + 1, (R + 1) * A do
					local d = g.e[v]:Dot(want)
					if d > best then best, at = d, v end
				end
				local tall = style.comb.tall * (0.62 + 0.38 * sin(pi * min(1, 0.18 + u * 0.95))) * (if k == 0 then 1 else 0.86)
				strand((at - 1) % A + 1, (at - 1) // A, 2, nil, { v = at, tall = tall * rng:NextNumber(0.9, 1.08), lean = Vector3.new(k * 0.2, 0, 0), sweep = 0.42 })
			end
		end
	end
	for _, f in looks and looks.tufts or {} do -- { x, y, z, length, lean x, sweep, width }: what the noob missed
		local want, best, at = Vector3.new(f[1], f[2], f[3]).Unit, -2, 1
		for v = A + 1, (R + 1) * A do
			local d = g.e[v]:Dot(want)
			if d > best then best, at = d, v end
		end
		strand((at - 1) % A + 1, (at - 1) // A, 2, nil, { v = at, tall = f[4], lean = Vector3.new(f[5], 0, 0), sweep = f[6], wide = f[7] })
	end
"""


def patch(path, src):
    if path.endswith("Accessories.luau"):  # the frame a little thicker, and a glare on lenses in the air: they must read at 384 px
        src = swap(src, "if shades then 0.028 else 0.022", "if shades then 0.03 else 0.036")
        src = swap(src, "tube(m, arm, false, 0.018", "tube(m, arm, false, 0.028")
        return swap(src, "		if shades then\n			disc(", "		if g.lens then disc(m, c, lensLoop(c, rx, ry, square), V(0, 0, -1), Color3.fromRGB(214, 238, 255)) end\n		if shades then\n			disc(")
    if not path.endswith("Hair.luau"):
        return src
    src = swap(
        src,
        "STYLES.crown = STYLES.classic",
        """STYLES.crown = STYLES.classic
STYLES.comb = {
	vol = function(_) return 0.2 end, close = function(_) return 0.5 end, hang = function(_) return 0.05 end,
	sway = 0, away = 0.2, n = 5, wide = 0.42, even = 0.95, lift = 0, taper = 1.7, comb = { rows = 9, side = 0.15, tall = 1.5 },
}""",
    )
    src = swap(src, "local function strand(j: number, row0: number, tier: number, tail: number?)", "local function strand(j: number, row0: number, tier: number, tail: number?, up)")
    src = swap(
        src,
        "		for i = row0, R do\n			local v = i * A + j\n			add(",
        """		if up then
			local o = out[up.v]
			local face = Vector3.new(0, -o.Z, o.Y)
			face = (if face.Z > 0 then -face else face).Unit
			for k = 0, 14 do
				local t = k / 14
				local q = base[up.v] + (o + up.lean * t) * up.tall * t + Vector3.new(0, 0.05, up.sweep) * up.tall * t * t
				add(q, q, face, up.v)
			end
			st.blunt, st.tuft, st.L, st.only, st.wide = up.wide and 6, 0.3, arc, g.cells[up.v][1], up.wide or st.wide
			table.insert(self.strands, st)
			return
		end
		for i = row0, R do
			local v = i * A + j
			add(""",
    )
    src = swap(src, "	for t, share in TIERS do\n		local count", COMB + "	for t, share in if style.comb then {} else TIERS do\n		local count")
    src = swap(src, "	local hair, sum, low = self.state.hair, 0, 1\n", "	if st.only then return st.L, 1 end\n	local hair, sum, low = self.state.hair, 0, 1\n")
    src = swap(src, "local coil = if len > KNEE then", "local coil = if len > KNEE and not st.only then")
    src = swap(src, "local blunt = style.taper + 5 * (1 - run / st.L)", "local blunt = st.blunt or style.taper + 5 * (1 - run / st.L)")
    return swap(src, "	for _, st in self.strands do\n		if #st.cells == 0 then", "	for _, st in self.strands do\n		if st.only then st.cells = { st.only } end\n		if #st.cells == 0 then")


def edit(src):
    src = v2.edit(src)
    src = swap(
        src,
        "if not who.glasses then d.looks.glasses = nil end",
        """d.looks.glasses = who.glasses and { kind = who.glasses.kind, color = c(table.unpack(who.glasses.color)), lens = who.glasses.lens }
	if who.tips then d.looks.tips = c(table.unpack(who.tips)) end
	d.looks.tufts = who.tufts
	local lo, hi = V3.one * 99, V3.one * -99
	for _, v in state.scalp do lo, hi = lo:Min(headD.positions[v]), hi:Max(headD.positions[v]) end
	local mid = V3.new(0, hi.Y - (hi.X - lo.X) * 0.5, (lo.Z + hi.Z) * 0.5)""",
    )
    # hack = { x, y, z, degrees, length }: patches in order, x to the customer's right (screen left), z < 0 to the front.
    src = swap(
        src,
        "	local skin = Skin.new(d, state",
        """	for cell, v in state.scalp do
		local e = (headD.positions[v] - mid).Unit
		if who.strip then state.hair[cell] = if math.abs(e.X) < who.strip and e.Y > -0.35 then 1 else 0.07 end
		for _, h in who.hack or {} do
			if e:Dot(V3.new(h[1], h[2], h[3]).Unit) > math.cos(math.rad(h[4])) then state.hair[cell] = h[5] end
		end
	end
	local skin = Skin.new(d, state""",
    )
    src = swap(src, "Hair.new(d, state, look, RandomShim.new(who.seed), false)", "Hair.new(d, state, look, RandomShim.new(who.locks or who.seed), false)")
    return swap(
        src,
        "table.insert(out.extras, moved(rawget(pc.part, \"em\"), bind[pc.bone] * pc.offset))",
        """local cf = bind[pc.bone] * pc.offset
		if pc.kind == "glasses" and who.fly then
			cf = CF.new(vec(who.fly.at) - cf * V3.zero) * cf * rot(who.fly.rot)
		elseif pc.kind == "glasses" then
			cf *= CF.new(0, 0.02, -0.13) -- clear of this nose
		end
		table.insert(out.extras, moved(rawget(pc.part, "em"), cf))""",
    )


LOCKS = '''
        for x, y, z, length, wide, rx, ry, rz, tone in S.get("locks", []):   # Hair.luau lockTemplate, the piece that falls off
            P, N, T, s_, m_ = [], [], [], 10, 8
            for k in range(s_ + 1):
                t = k / s_
                w_ = .5 * max(.02, 1 - t ** 3) ** .75 * min(1, .35 + t * 2.4)
                for m in range(m_ + 1):
                    q = m / m_ * 2 - 1
                    P.append([q * w_ * wide, (.5 * (1 - q * q) * w_ * 2 - .6 * (2 * t - 1) ** 2) * wide * .9, (.5 - t) * length])
                    n_ = A([q, 1, 0])
                    N.append(n_ / np.linalg.norm(n_))
            for k in range(s_):
                for m in range(m_):
                    a = k * (m_ + 1) + m
                    T += [[a, a + 1, a + m_ + 1], [a + 1, a + m_ + 2, a + m_ + 1]]
            R = turn(ry, rx, rz)
            mesh(A(P) @ R.T + A([x, y, z]) + SEAT, A(N) @ R.T, T, material("hair"), np.tile(A(tone) / 255, (len(P), 1)))

        def aimed('''


def run(names, draft):
    if not TREE.exists():
        TREE.mkdir(parents=True)
        subprocess.run(["git", "archive", "-o", str(WORK / "tree.tar"), COMMIT, "src", "tools/analysis", "tools/blender", "design/rig.json"], cwd=REPO, check=True)
        subprocess.run(["tar", "-xf", "tree.tar", "-C", "tree"], cwd=WORK, check=True)
    dump = swap(inspect.getsource(r.dump), 'os.path.join(ROOT, "tools", "analysis", ".gen", "launch.gen.luau")', "GEN")
    dump = swap(dump, 'os.path.join(ROOT, "tools", "analysis", "bin", "luau.exe")', "LUAU")
    dump = swap(dump, "read(p)) for p in paths", "PATCH(p, read(p))) for p in paths")
    space = {**vars(r), "GEN": str(WORK / "launch.gen.luau"), "PATCH": patch, "LUAU": str(REPO / "tools/analysis/bin/luau.exe")}
    exec(dump, space)
    raw = space["dump"](names, edit=edit)
    out = WORK / ("draft" if draft else "full")
    out.mkdir(exist_ok=True)
    (out / "launch.json").write_text(raw, encoding="utf8")

    script = inspect.getsource(r.render)
    script = swap(script, "\n        def aimed(", LOCKS)
    script = swap(script, "24 if draft else 128, True, 5", "16 if draft else 160, True, 5")
    script = swap(script, '"backdrop" in S', "True")
    # The same lamps as v2, plus a brighter rim: the sticker edge needs a clean silhouette.
    script = script.replace("450, 3.5", "520, 4.5").replace("260, 5", "330, 5").replace("240, 2.5", "420, 3")
    script = swap(
        script,
        '        sc.view_settings.view_transform = "Standard"',
        """        sc.view_settings.view_transform = "Standard"
        prefs = bpy.context.preferences.addons["cycles"].preferences
        try:
            prefs.compute_device_type = "HIP"
            prefs.refresh_devices()
            for d in prefs.devices:
                d.use = d.type == "HIP" and "RX" in d.name
            sc.cycles.device = "GPU" if any(d.use for d in prefs.devices) else "CPU"
        except (AttributeError, TypeError, RuntimeError):
            sc.cycles.device = "CPU"
""",
    )
    head = f"import bpy, json, math, os\nOUT = {str(out)!r}\nSCENES = { {n: SCENES[n] for n in names}!r}\n"
    (out / "blender.py").write_text(head + script + f"\nrender({names!r}, {draft!r})\n", encoding="utf8")
    with open(out / "log.txt", "w") as log:
        done = subprocess.run(
            [v2.BLENDER, "-b", "--factory-startup", "--python-exit-code", "1", "-P", str(out / "blender.py")], stdout=log, stderr=log
        )
    if done.returncode:
        raise SystemExit((out / "log.txt").read_text()[-2500:])
    print("rendered", *names)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--draft", action="store_true")
    parser.add_argument("names", nargs="*", choices=[*SCENES, []])
    options = parser.parse_args()
    run(options.names or list(SCENES), options.draft)
