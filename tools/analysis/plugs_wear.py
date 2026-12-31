"""client/PlugsWear without Studio: the golden plugs sit in both nostrils of every nose of Shared.Faces, whatever the face and the jelly do, pop in
when they are bought during a visit, and go when the time runs out.

    python tools/analysis/plugs_wear.py
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "blender"))
import render_faces

TEST = r"""
local left, now, moves, live = 0, 100, 0, 0
services.GuiService = { ReducedMotionEnabled = false }
services.Workspace.BulkMoveTo = function(_, parts, cfs)
	moves += 1
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end
env.os, env.task = { clock = function() return now end }, { spawn = function(f) f() end }
loaded["client/NosePlugs"] = { left = function() return left end }
loaded["client/PlugsWear"] = nil
local SIZE, broken = V3.new(1, 2, 1), true
loaded["client/MeshBuilder"] = { build = function(d, opts)
	assert(opts.static and opts.rigid and #d.tris < 800, "one frozen mesh, light enough for a phone")
	if broken then
		return nil
	end
	local part = { Size = SIZE }
	function part.Clone()
		live += 1
		return { Size = SIZE, CanQuery = part.CanQuery, CanTouch = part.CanTouch, Destroy = function(self)
			self.Parent = nil
			live -= 1
		end }
	end
	return { part = part, center = V3.zero }
end }
local PlugsWear = requireShim(find("client/PlugsWear"))

local deep, rim = { {}, {} }, { {}, {} } -- the walls and the edge of either nostril (build_head.py nostR)
for v, p in head.positions do
	local q = V3.new((math.abs(p.X) - 0.085) / 0.05, (p.Y - 2.6) / 0.04, (p.Z + 1.07) / 0.05)
	if q.Magnitude < 1.02 and head.tags[v] == "nose" then
		table.insert(deep[if p.X < 0 then 1 else 2], v)
	elseif q.Magnitude < 1.25 and p.Y < 2.605 and (head.tags[v] == "nose" or head.tags[v] == "lip") then
		table.insert(rim[if p.X < 0 then 1 else 2], v)
	end
end
assert(#deep[1] > 20 and #deep[2] > 20, "where are the nostrils?")

local LIMITS = { Head = 60, Nose = 15, Jaw = 34 } -- degrees (CustomerView RIG_BONES)
local SLIDES = { -- studs, one way and the other
	Nose = { V3.new(-0.05, -0.03, -0.03), V3.new(0.05, 0.06, 0.06) }, LipUpper = { V3.new(-0.05, -0.02, 0.02), V3.new(0.05, 0.08, -0.1) },
	CheekL = { V3.new(-0.1, -0.05, -0.05), V3.new(0.1, 0.1, 0.12) }, CheekR = { V3.new(-0.1, -0.05, -0.05), V3.new(0.1, 0.1, 0.12) },
}
local cases, last = 0, nil
for i, no in allNoses do
	table.clear(NOSES)
	NOSES[1] = no
	for seed = 1, 6 do
		local c = C3.fromRGB
		local wide = 0.92 + 0.03 * (seed % 5)
		local look = { skin = c(240, 195, 150), hair = c(90, 55, 30), eyes = c(70, 45, 25), shirt = c(255, 90, 90), scale = V3.new(wide, 2 - wide, 1) }
		local d = Variety.morph(head, seed * 37 + i, look, "Somebody " .. seed)
		local view = { decoded = d, bones = {}, cf = CF.new(3, 1, 2) * CF.Angles(0, 1, 0), model = {} }
		local wear = PlugsWear.new(view)
		for pose = -1, 1 do -- (-1 and 1: every bone at its limit at once, which play never reaches; the walls shear past the edge there)
			local index, at = {}, {}
			for b, bone in d.bones do
				index[bone.name] = b
				local a, parent = math.rad(LIMITS[bone.name] or 0) * pose, bone.parent and index[bone.parent]
				at[b] = (if parent then at[parent] * CF.new(bone.position - d.bones[parent].position) else CF.new(bone.position))
					* CF.new(if pose ~= 0 and SLIDES[bone.name] then SLIDES[bone.name][if pose < 0 then 1 else 2] else V3.zero) * CF.Angles(-math.abs(a), if bone.name == "Jaw" then 0 else a, 0)
				view.bones[b] = { dl = at[b] * CF.new(-bone.position) }
			end
			local push = V3.new(0.1, -0.05, 0.08) * pose
			view.soft = { shown = pose ~= 0, offset = function() return push end }
			for side, cf in wear:frames() do
				local k = wear.scale[side]
				local function middle(of)
					local sum = V3.zero
					for _, v in of do
						for j, b in d.skin[v].ids do
							sum += view.bones[b].dl * (d.positions[v] + push) * d.skin[v].weights[j]
						end
					end
					return cf:PointToObjectSpace(sum / #of)
				end
				local edge, inside = middle(rim[side]), middle(deep[side])
				local where = string.format("%s, seed %d, pose %d, side %d: edge %s, inside %s, size %.2f", no.name, seed, pose, side, tostring(edge), tostring(inside), k)
				assert(k > 0.5 and k <= 1.6, "size: " .. where)
				assert(edge.Magnitude < 0.035 * math.max(k, 1), "not in the nostril: " .. where)
				assert(math.abs(inside.X) < 0.08 * math.max(k, 1) and math.abs(inside.Z) < 0.08 * math.max(k, 1) and inside.Y > -0.02, "it points out of the nose: " .. where)
				cases += 1
			end
			local two = wear:frames()
			assert((two[1].Position - two[2].Position).Magnitude > 0.1 * wear.scale[1], "the plugs run into each other: " .. no.name)
		end
		last = view
	end
end

local wear = PlugsWear.new(last)
wear:update()
assert(not wear.parts and moves == 0, "no plugs, nothing drawn")
left = 1800
wear:update()
assert(not wear.parts, "no memory for the mesh: no plugs, no error")
broken = false
wear:update()
assert(not wear.parts, "it does not try again every frame")
now += 4
wear:update() -- the mesh is made now
wear:update()
local one, two = wear.parts[1], wear.parts[2]
assert(one.Parent == last.model and one.CanQuery == false and one.CanTouch == false, "in the customer's model (gone when it goes), and in nobody's way")
local function size(part, side)
	return part.Size.X / (SIZE.X * wear.scale[side])
end
assert(size(one, 1) < 0.1 and size(two, 2) < 0.1, "bought during the visit: they start small")
local most, wait1, wait2 = 0, nil, nil
for step = 1, 40 do
	now += 1 / 60
	wear:update()
	most = math.max(most, size(one, 1))
	wait1, wait2 = wait1 or (size(one, 1) > 1 and step or nil), wait2 or (size(two, 2) > 1 and step or nil)
end
assert(most > 1.2 and wait2 > wait1, "a pop, one after the other")
assert(math.abs(size(one, 1) - 1) < 1e-3 and math.abs(size(two, 2) - 1) < 1e-3, "and then they are as big as the nostril")
assert((one.CFrame.Position - (last.cf * wear:frames()[1]).Position).Magnitude < 1e-4, "where the nostril is")
local late = PlugsWear.new(last)
late:update()
assert(math.abs(late.parts[1].Size.X - SIZE.X * late.scale[1]) < 1e-6, "who comes in with them has them at once")
left = 0
wear:update()
late:update()
assert(not wear.parts and live == 0, "out of time: gone")
left = 1800
wear:update()
now += 5 -- one long hitch in the middle of the pop
wear:update()
assert(math.abs(wear.parts[2].Size.X - SIZE.X * wear.scale[2]) < 1e-6, "a hitch left them half grown")
print("PLUGS OK", cases, "nostrils")
"""

out = open(render_faces.dump([], script=TEST, name="plugs_wear")).read()
print(out.strip())
sys.exit(0 if "PLUGS OK" in out else 1)
