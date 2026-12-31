-- MeshBuilder: turns MeshData.decode output into a skinned EditableMesh MeshPart (client only).
-- Contract (design/ARCHITECTURE.md):
--   MeshBuilder.build(decoded, {name, colorOverride=function(vertexIndex, tag) -> Color3?, tris={ {a,b,c} }?, rigid=bool?, static=bool?})
--   -> {part, mesh, bones={[name]=Bone}, vertexId={[i]=id}, normalId=, colorId=, decoded, pivot(cf), center} | nil
--   tris = build only these triangles (and their vertices); rigid = no skeleton; static = never edited again (mesh = nil).
-- Editing one vertex of a mesh with skin weights makes the renderer redo all of it (28-46 ms for the head on a desktop);
-- without weights it is about 2 ms. So: skinned meshes are static, and whatever moves its vertices is rigid.
-- The engine draws vertices from the part's own middle and does not centre them: a rigid mesh is centred here (the shop floated half
-- its height up, with sky below the walls); a skinned one follows its bones. So `pivot(cf)` places the data origin at cf (PivotOffset too,
-- so part:PivotTo(cf) is equivalent). Bones have identity bind rotation; Bone instances are nested like the rig.
local AssetService = game:GetService("AssetService")

local MeshBuilder = {}

local function batchOk(em)
	return pcall(function()
		return em.BatchAdd
	end)
end

-- An editable you can add to reserves a lot of memory: seven filled a phone's budget and the third customer never
-- appeared. A fixed-size copy keeps every id (vertices, normals, colours, UVs, bones), can still be edited in place and
-- costs a fraction. Always frees the original: kept, the growing one would block every mesh after it. nil = no memory for the copy.
function MeshBuilder.compact(em: EditableMesh): EditableMesh?
	local ok, fixed = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(em))
	em:Destroy()
	return if ok then fixed else nil
end

-- A mesh or image that will never change again, as immutable content: costs no editable budget at all. nil on failure.
function MeshBuilder.freeze(content: Content): Content?
	local ok, result, frozen = pcall(AssetService.CreateDataModelContentAsync, AssetService, content)
	return if ok and result == Enum.CreateContentResult.Success then frozen else nil
end

-- The whole bind-pose surface for RaycastLocal only, never drawn or edited: an edit makes the next ray rebuild its search
-- tree (2.8 ms; 0.003 ms without). Returns the mesh and {[vertexId] = vertex index}, or nil (memory budget).
function MeshBuilder.query(decoded): (EditableMesh?, { [number]: number })
	local index = {}
	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return nil, index
	end
	local ids = em:BatchAdd(Enum.MeshAttribute.Vertex, decoded.positions)
	local faces = table.create(#decoded.tris)
	for f, t in decoded.tris do
		faces[f] = { ids[t[1]], ids[t[2]], ids[t[3]] }
	end
	em:BatchAdd(Enum.MeshAttribute.Face, faces)
	for i, id in ids do
		index[id] = i
	end
	local fixed = MeshBuilder.compact(em)
	return fixed, index
end

local ROUND = { scalp = true, neck = true }
local BULGE = 0.7 -- how far a new vertex moves out to the curve through its neighbours (Hair rounds its grid by the same share)

-- A copy of `decoded` in which every scalp and neck triangle of `tris` is four, bent to follow the normals, and the new list of
-- triangles. Only for a mesh that is drawn: cells, scores and rays keep the vertices of `decoded`, which come first and do not
-- move. An edge shared with any other triangle stays straight, so nothing opens up beside the face, the ears or the body.
function MeshBuilder.rounded(decoded, tris)
	local P, N, T = decoded.positions, decoded.normals, decoded.tags
	local first, at = {}, {} -- both sides of a UV seam count as one vertex
	for v, p in P do
		local key = (math.floor(p.X * 2000 + 0.5) * 65536 + math.floor(p.Y * 2000 + 0.5)) * 65536 + math.floor(p.Z * 2000 + 0.5)
		at[key] = at[key] or v
		first[v] = at[key]
	end
	local function edge(a: number, b: number): number
		return math.min(a, b) * 65536 + math.max(a, b)
	end
	local straight = {}
	for _, t in decoded.tris do
		if not (ROUND[T[t[1]]] and ROUND[T[t[2]]] and ROUND[T[t[3]]]) then
			for k = 1, 3 do
				straight[edge(first[t[k]], first[t[k % 3 + 1]])] = true
			end
		end
	end
	local out = {
		positions = table.clone(P), normals = table.clone(N), uvs = table.clone(decoded.uvs), colors = table.clone(decoded.colors),
		tags = table.clone(T), skin = table.clone(decoded.skin), bones = decoded.bones,
	}
	local middles = {}
	local function middle(a: number, b: number): number
		local key = edge(a, b)
		if not middles[key] then
			local p = (P[a] + P[b]) * 0.5
			if not straight[edge(first[a], first[b])] then
				p -= (N[a] * (p - P[a]):Dot(N[a]) + N[b] * (p - P[b]):Dot(N[b])) * 0.5 * BULGE
			end
			local v = #out.positions + 1
			out.positions[v], out.normals[v], out.tags[v] = p, (N[a] + N[b]).Unit, T[a]
			out.uvs[v], out.colors[v] = (out.uvs[a] + out.uvs[b]) * 0.5, out.colors[a]:Lerp(out.colors[b], 0.5)
			local share, ids, sum = {}, {}, 0
			for _, s in { decoded.skin[a], decoded.skin[b] } do
				for i, bone in s.ids do
					if not share[bone] then
						table.insert(ids, bone)
					end
					share[bone] = (share[bone] or 0) + s.weights[i]
				end
			end
			table.sort(ids, function(x, y)
				return share[x] > share[y]
			end)
			local weights = {}
			for i = 1, math.min(4, #ids) do -- (the engine takes four)
				weights[i] = share[ids[i]]
				sum += weights[i]
			end
			for i, w in weights do
				weights[i] = w / sum
			end
			out.skin[v] = { ids = table.move(ids, 1, #weights, 1, {}), weights = weights }
			middles[key] = v
		end
		return middles[key]
	end
	local list = {}
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		if ROUND[T[a]] and ROUND[T[b]] and ROUND[T[c]] then
			local ab, bc, ca = middle(a, b), middle(b, c), middle(c, a)
			for _, small in { { a, ab, ca }, { ab, b, bc }, { ca, bc, c }, { ab, bc, ca } } do
				table.insert(list, small)
			end
		else
			table.insert(list, t)
		end
	end
	out.tris = list
	return out, list
end

function MeshBuilder.build(decoded, opts)
	opts = opts or {}
	local P, N, UV, COL, T, TAGS, SKIN = decoded.positions, decoded.normals, decoded.uvs, decoded.colors, decoded.tris,
		decoded.tags, decoded.skin
	local override = opts.colorOverride
	if opts.tris then
		T = opts.tris
	end
	if opts.rigid then
		SKIN = nil
	end

	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return nil -- memory budget
	end

	-- which vertices to keep
	local keep = table.create(#P, opts.tris == nil)
	for _, t in opts.tris or {} do
		keep[t[1]], keep[t[2]], keep[t[3]] = true, true, true
	end
	local order = {}
	for i = 1, #P do
		if keep[i] then
			table.insert(order, i)
		end
	end

	local pos, nrm, uvs, cols, alphas = {}, {}, {}, {}, {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for k, i in order do
		local p = P[i]
		pos[k], nrm[k], uvs[k] = p, N[i], UV[i]
		cols[k] = (override and override(i, TAGS[i])) or COL[i]
		alphas[k] = 1
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local center = (lo + hi) * 0.5
	if not SKIN then
		for k, p in pos do
			pos[k] = p - center
		end
	end

	local vertexId, normalId, colorId = {}, {}, {}
	local faces = T

	local hasBatch = batchOk(em)
	local vIds, nIds, uIds, cIds
	if hasBatch then
		vIds = em:BatchAdd(Enum.MeshAttribute.Vertex, pos)
		nIds = em:BatchAdd(Enum.MeshAttribute.Normal, nrm)
		uIds = em:BatchAdd(Enum.MeshAttribute.UV, uvs)
		cIds = em:BatchAdd(Enum.MeshAttribute.Color, cols, alphas)
	else
		vIds, nIds, uIds, cIds = {}, {}, {}, {}
		for k = 1, #pos do
			vIds[k] = em:AddVertex(pos[k])
			nIds[k] = em:AddNormal(nrm[k])
			uIds[k] = em:AddUV(uvs[k])
			cIds[k] = em:AddColor(cols[k], 1)
		end
	end
	local slot = {}
	for k, i in order do
		slot[i] = k
		vertexId[i] = vIds[k]
		normalId[i] = nIds[k]
		colorId[i] = cIds[k]
	end

	local fv, fn, fu, fc = table.create(#faces), table.create(#faces), table.create(#faces), table.create(#faces)
	for f, t in faces do
		local a, b, c = slot[t[1]], slot[t[2]], slot[t[3]]
		fv[f] = { vIds[a], vIds[b], vIds[c] }
		fn[f] = { nIds[a], nIds[b], nIds[c] }
		fu[f] = { uIds[a], uIds[b], uIds[c] }
		fc[f] = { cIds[a], cIds[b], cIds[c] }
	end
	if hasBatch then
		local fIds = em:BatchAdd(Enum.MeshAttribute.Face, fv)
		em:BatchSetFaceAttributes(fIds, fn)
		em:BatchSetFaceAttributes(fIds, fu)
		em:BatchSetFaceAttributes(fIds, fc)
	else
		for f, v in fv do
			local id = em:AddTriangle(v[1], v[2], v[3])
			em:SetFaceNormals(id, fn[f])
			em:SetFaceUVs(id, fu[f])
			em:SetFaceColors(id, fc[f])
		end
	end

	-- skeleton (parents are listed before children): only bones that carry a kept vertex, and their parents
	local boneId, boneIndex, used = {}, {}, {}
	for bi, b in decoded.bones do
		boneIndex[b.name] = bi
	end
	for _, i in if SKIN then order else {} do
		for _, id in SKIN[i] and SKIN[i].ids or {} do
			local bi = id
			while bi and not used[bi] do
				used[bi] = true
				bi = boneIndex[decoded.bones[bi].parent]
			end
		end
	end
	for bi, b in decoded.bones do
		if not used[bi] then
			continue
		end
		boneId[bi] = em:AddBone({
			Name = b.name,
			ParentId = b.parent and boneId[boneIndex[b.parent]] or nil,
			CFrame = CFrame.new(b.position),
			Virtual = false,
		})
	end
	if SKIN then
		for k, i in order do
			local s = SKIN[i]
			if s and #s.ids > 0 then
				local ids = table.create(#s.ids)
				for j, b in s.ids do
					ids[j] = boneId[b]
				end
				em:SetVertexBones(vIds[k], ids)
				em:SetVertexBoneWeights(vIds[k], s.weights)
			end
		end
	end

	local content: Content?
	if opts.static then
		content = MeshBuilder.freeze(Content.fromObject(em))
	end
	if content then
		em:Destroy() -- before the yield below: a growing mesh is not held a moment longer than it must be
	else
		em = MeshBuilder.compact(em)
		if not em then
			warn("[MeshBuilder] no memory for", opts.name or "Mesh")
			return nil
		end
	end
	local okPart, part = pcall(AssetService.CreateMeshPartAsync, AssetService, content or Content.fromObject(em), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	if not okPart or not part then
		warn("[MeshBuilder] CreateMeshPartAsync failed:", part)
		if not content then
			em:Destroy()
		end
		return nil
	end
	part.Name = opts.name or "Mesh"
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1) -- vertex colours (and any texture) multiply the part colour
	part.PivotOffset = CFrame.new(-center)

	local bones = {}
	for bi, b in decoded.bones do
		if not used[bi] then
			continue
		end
		local bone = Instance.new("Bone")
		bone.Name = b.name
		local parent = b.parent and decoded.bones[boneIndex[b.parent]]
		bone.CFrame = CFrame.new(if parent then b.position - parent.position else b.position - center)
		bone.Parent = if parent then bones[parent.name] else part
		bones[b.name] = bone
	end

	return {
		part = part, mesh = if content then nil else em, bones = bones, vertexId = vertexId, normalId = normalId, colorId = colorId, decoded = decoded,
		center = center,
		pivot = function(cf: CFrame)
			part.CFrame = cf * CFrame.new(center)
		end,
	}
end

return MeshBuilder
