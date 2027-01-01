"""Two Phones (shared/CallMotion, client/Callers): the gloves and the phones as the player sees them, with the game's own Hands.

    python tools/blender/render_calls.py [moment ...]        -> tools/blender/_out/calls.jpg (draft quality)

Runs on render_hands.py (see there). The customer is only here because that stage needs one: in the game the chair is empty by then.
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_hands as rh
import render_launch as rl

WHO = dict(rh.WHO, style="buzz")


def moment(title, phase, t, size=(1280, 720)):
    return dict(rh.scene(title, [dict(left=True, call=1, pose="grip_post"), dict(left=False, call=2, pose="grip_post")], size=size, phase=phase, t=t, frames=round(t * 60) + 60), customers=[WHO])


MOMENTS = {
    "c_up": moment("Up they come", "ring", .22), "c_ring": moment("Ringing, shut", "ring", .6), "c_left": moment("The left one talks", "ring", .95),
    "c_both": moment("Both wait", "ring", 2.9), "c_smack": moment("SMACK, at the ear", "pick", .3), "c_horror": moment("The other one", "pick", .48),
    "c_wind": moment("Wind-up", "pick", .74), "c_throw": moment("Over the shoulder", "pick", .95), "c_throw2": moment("...past your head", "pick", 1.05), "c_throw3": moment("...past your head", "pick", 1.15), "c_gone": moment("Gone", "pick", 1.3),
    "c_off": moment("Nobody answered", "off", .3), "c_phone": moment("Small phone, 667 x 375", "ring", 2.9, (1334, 750)), "c_43": moment("Tablet", "ring", 2.9, (1024, 768)),
}
rl.SCENES.update(MOMENTS)

# after a second at rest the phase begins; "pick" and "off" start from where "ring" had them
AIM = """
			if g.call then
				local t, phase = math.max(0, (frame - 60) / 60), pl.phase
				if frame <= 60 then t, phase = if pl.phase == "ring" then 0 else 3, "ring" end
				local role = if phase == "pick" then (if g.call == 1 then "ear" else "throw") else nil
				local tall = math.tan(math.rad(camera.FieldOfView) / 2) * CallMotion.DEPTH
				local at, rot3, pose = CallMotion.glove(phase, t, g.call, role, tall, tall * pl.size[1] / pl.size[2], false, 5)
				h.pose, h.keep = pose, 0
				target = camera.CFrame * CF.new(at - (rot3 * Hands.workOffset(h, "Grip"))) * rot3
				h.callAt = { phase = phase, t = t, role = role, i = g.call }
			elseif g.parked or g.fringe then"""
DRAW = """
	for i, g in pl.hands do
		if g.call then
			local c = list[i].callAt
			local cf = PhoneHold(list[i], Hands)
			if c.role == "throw" and c.t >= CallMotion.FREE then
				local at, rot3 = CallMotion.glove("pick", CallMotion.FREE, c.i, "throw", 1.75, 1.75 * pl.size[1] / pl.size[2], false)
				local f = CallMotion.flight(c.t - CallMotion.FREE, c.i, CF.new(at) * rot3 * CF.Angles(0, math.pi, 0))
				cf = f and camera.CFrame * f
			end
			if cf then
				local lid = cf * CF.Angles(math.rad(CallMotion.lid(c.phase, c.t, c.i, c.role)), 0, 0)
				local d = MD.decode(data("PhoneCall"))
				for _, tag in { "body", "lid", "light" } do
					local P, N, C, T, new = {}, {}, {}, {}, {}
					local to = home * (if tag == "body" then cf else lid)
					for _, t in d.tris do
						if d.tags[t[1]] == tag then
							local o = {}
							for k, v in t do
								if not new[v] then
									table.insert(P, to * d.positions[v]) table.insert(N, turned(to, d.normals[v])) table.insert(C, d.colors[v])
									new[v] = #P
								end
								o[k] = new[v]
							end
							table.insert(T, o)
						end
					end
					table.insert(out, { P = P, N = N, C = C, T = T, parts = {}, see = 1 })
				end
			end
		end
	end
	local eye = home * camera.CFrame
"""


def edit(src):
    src = rh.edit(src)
    for a, b in (("	DEFS.clippers.build(nil)\n", "	if not DEFS.clippers then return {}, CF.identity end\n	DEFS.clippers.build(nil)\n"),  # (a mesh by now, and not in this picture)
                 ("\n			if g.parked or g.fringe then", AIM), ("\n	local eye = home * camera.CFrame\n", DRAW),
                 ("local function playing(s)", 'local CallMotion = requireShim(find("shared/CallMotion"))\nlocal PhoneHold = CallMotion.hold\nlocal function playing(s)')):
        assert src.count(a) == 1, a
        src = src.replace(a, b)
    return src


def main():
    names = [n for n in MOMENTS if n in sys.argv[1:]] or list(MOMENTS)
    os.makedirs(rl.OUT, exist_ok=True)
    text = rl.dump(names, ("Hands", "CameraRig", "PoreStream", "ToolDefs", "ToolModels", "Grip", "Input"), edit, ("customers", "gloves", "play"))
    with open(os.path.join(rl.OUT, "launch.json"), "w") as f:
        f.write(text)
    r = subprocess.run([rl.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    from PIL import Image, ImageDraw, ImageFont
    font, W, H, cols = ImageFont.truetype("arialbd.ttf", 20), 560, 420, 3
    big = Image.new("RGB", (cols * W, -(-len(names) // cols) * H), (247, 244, 236))
    d = ImageDraw.Draw(big)
    for i, n in enumerate(names):
        x, y = i % cols * W, i // cols * H
        im = Image.open(os.path.join(rl.OUT, "launch_%s.png" % n)).convert("RGB")
        im.thumbnail((W - 8, H - 32), Image.LANCZOS)
        big.paste(im, (x, y))
        d.text((x + 4, y + H - 28), rl.SCENES[n]["title"], (42, 33, 64), font)
    out = os.path.join(rl.OUT, "calls.jpg")
    big.save(out, quality=88)
    print(out, big.size)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        rl.render([a for a in sys.argv[sys.argv.index("--") + 1:] if a in rl.SCENES], True)
