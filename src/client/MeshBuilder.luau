-- MeshBuilder: turns MeshData.decode output into a skinned EditableMesh MeshPart (client only).
-- Contract (design/ARCHITECTURE.md):
--   MeshBuilder.build(decoded, {name, colorOverride=function(vertexIndex, tag) -> Color3?, tris={ {a,b,c} }?, rigid=bool?, static=bool?})
--   -> {part, mesh, bones={[name]=Bone}, vertexId={[i]=id}, normalId=, colorId=, decoded, pivot(cf), center} | nil
--   tris = build only these triangles (and their vertices); rigid = no skeleton; static = never edited again (mesh = nil).
-- Editing one vertex of a mesh with skin weights makes the renderer redo all of it (28-46 ms for the head on a desktop);
-- without weights it is about 2 ms. So: skinned meshes are static, and whatever moves its vertices is rigid.
-- The MeshPart is centred on its bounding box, so `pivot(cf)` places the data origin at cf (PivotOffset is set too,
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
-- costs a fraction. Frees the original; returns it unchanged if the copy fails.
function MeshBuilder.compact(em: EditableMesh): EditableMesh
	local ok, fixed = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(em))
	if ok and fixed then
		em:Destroy()
		return fixed
	end
	return em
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
	return MeshBuilder.compact(em), index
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
	if not content then
		em = MeshBuilder.compact(em)
	end
	local okPart, part = pcall(AssetService.CreateMeshPartAsync, AssetService, content or Content.fromObject(em), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	if not okPart or not part then
		warn("[MeshBuilder] CreateMeshPartAsync failed:", part)
		em:Destroy()
		return nil
	end
	if content then
		em:Destroy()
	end
	local center = (lo + hi) * 0.5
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
