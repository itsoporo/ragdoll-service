-- review.py supplies the real Shared.MeshData, item modules and the analysis shims.
-- Send the decoded values to the renderer so the review never uses the source meshes.
for _, key in ids do
	local raw = items[key]
	local d = MeshData.decode(raw)
	assert(raw.t <= 1500 and #d.tris == raw.t and #d.positions == raw.n, key)
	assert(raw.tags[1] == "body" and #raw.tags == (if raw.motion then 2 else 1), key)
	local m = raw.motion
	print(key, raw.n, raw.t)
	if m then
		assert(m.piece == raw.tags[2] and m.speed > 0, key)
		print(m.piece, m.kind, m.speed, m.amplitude or 0, if m.slide then 1 else 0,
			m.axis[1], m.axis[2], m.axis[3], m.pivot[1], m.pivot[2], m.pivot[3])
	else
		print("fixed")
	end
	local counts = {}
	for i, p in d.positions do
		local n, c, tag = d.normals[i], d.colors[i], d.tags[i]
		assert(math.abs(n.Magnitude - 1) < 1e-5 and c and tag, key)
		assert(d.skin[i].ids[1] == 1 and d.skin[i].weights[1] == 1, key)
		local group = assert(table.find(raw.tags, tag))
		counts[group] = (counts[group] or 0) + 1
		print(p.X, p.Y, p.Z, n.X, n.Y, n.Z, c.R, c.G, c.B, group)
	end
	assert(counts[1] and (not m or counts[2]), key)
	for i, face in d.tris do
		local a, b, c = table.unpack(face)
		assert(d.tags[a] == d.tags[b] and d.tags[b] == d.tags[c], key .. " split triangle")
		local cross = (d.positions[b] - d.positions[a]):Cross(d.positions[c] - d.positions[a])
		assert(cross.Magnitude > 1e-12, key .. " collapsed triangle " .. i)
		assert(cross:Dot(d.normals[a] + d.normals[b] + d.normals[c]) > 0, key .. " winding " .. i)
		print(a - 1, b - 1, c - 1)
	end
end
