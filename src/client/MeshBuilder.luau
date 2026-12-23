-- MeshBuilder: turns MeshData.decode output into a skinned EditableMesh MeshPart (client only).
-- Contract (design/ARCHITECTURE.md):
--   MeshBuilder.build(decoded, {name, colorOverride=function(vertexIndex, tag) -> Color3?, include=function(tag) -> bool?})
--   -> {part, mesh, bones={[name]=Bone}, vertexId={[i]=id}, colorId={[i]=id}, decoded, pivot(cf), center} | nil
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

function MeshBuilder.build(decoded, opts)
	opts = opts or {}
	local P, N, UV, COL, T, TAGS, SKIN = decoded.positions, decoded.normals, decoded.uvs, decoded.colors, decoded.tris,
		decoded.tags, decoded.skin
	local include, override = opts.include, opts.colorOverride

	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return nil -- memory budget
	end

	-- which vertices to keep
	local keep = table.create(#P, true)
	if include then
		for i, tag in TAGS do
			keep[i] = include(tag) ~= false
		end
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

	local vertexId, colorId = {}, {}
	local faces = {}
	for _, t in T do
		if keep[t[1]] and keep[t[2]] and keep[t[3]] then
			table.insert(faces, t)
		end
	end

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

	-- skeleton (parents are listed before children)
	local boneId, boneIndex = {}, {}
	for bi, b in decoded.bones do
		boneId[bi] = em:AddBone({
			Name = b.name,
			ParentId = b.parent and boneId[boneIndex[b.parent]] or nil,
			CFrame = CFrame.new(b.position),
			Virtual = false,
		})
		boneIndex[b.name] = bi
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

	em = MeshBuilder.compact(em)
	local okPart, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(em), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	if not okPart or not part then
		warn("[MeshBuilder] CreateMeshPartAsync failed:", part)
		em:Destroy()
		return nil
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
		local bone = Instance.new("Bone")
		bone.Name = b.name
		local parent = b.parent and decoded.bones[boneIndex[b.parent]]
		bone.CFrame = CFrame.new(if parent then b.position - parent.position else b.position - center)
		bone.Parent = if parent then bones[parent.name] else part
		bones[b.name] = bone
	end

	return {
		part = part, mesh = em, bones = bones, vertexId = vertexId, colorId = colorId, decoded = decoded,
		center = center,
		pivot = function(cf: CFrame)
			part.CFrame = cf * CFrame.new(center)
		end,
	}
end

return MeshBuilder
