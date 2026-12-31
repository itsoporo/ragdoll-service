-- Logo: the RAGDOLL SERVICE title logo. Glove-rubber letters (the last L is the glove itself) over the salon's clippers,
-- modelled and rendered offline by tools/logo into LogoData, one sprite per letter so each one can flop on its own.
-- Logo.new({Parent, Position, width, ZIndex}) -> frame. Cleans up after itself; plain text if the images fail.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Data = require(script.Parent:WaitForChild("LogoData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local Logo = {}

-- data = a module written by tools/logo/sprites.py. Returns next() -> the pixels of its next sprite as an RGBA buffer.
function Logo.unpack(data): () -> buffer
	local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(data.data)), Enum.CompressionAlgorithm.Zstd)
	local i, at = 0, 0
	return function()
		i += 1
		local s = data.sprites[i]
		local palette = table.create(256)
		for c = 0, 255 do
			palette[c + 1] = buffer.readu32(raw, at + c * 4)
		end
		at += 1024
		local n = s.w * s.h
		local px = buffer.create(n * 4)
		for k = 0, n - 1 do
			buffer.writeu32(px, k * 4, palette[buffer.readu8(raw, at + k) + 1])
		end
		at += n
		return px
	end
end

local function plainText(holder: Instance, k: number)
	Ui.text({ Parent = holder, Size = UDim2.fromScale(1, 0.6), Text = "RAGDOLL", FontFace = F.rubber, TextSize = 138 * k, TextColor3 = C.glove }, { Ui.outline(math.max(1.5, 4 * k)) })
	Ui.text({ Parent = holder, Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromScale(1, 0.4), Text = "SERVICE", FontFace = F.rubber, TextSize = 100 * k, TextColor3 = C.star }, { Ui.outline(math.max(1.5, 4 * k)) })
end

function Logo.new(p)
	local k = p.width / Data.w -- screen px per sprite px
	local holder = Ui.frame({ Name = "Logo", AutoLocalize = false, Parent = p.Parent, Position = p.Position, Size = UDim2.fromOffset(p.width, Data.h * k), ZIndex = p.ZIndex })
	local images, parts = {}, {}
	local alive = true
	local conn
	holder.Destroying:Connect(function()
		alive = false
		if conn then
			conn:Disconnect()
		end
		for _, img in images do
			img:Destroy()
		end
	end)

	local function sprite(i: number, content: Content)
		local s = Data.sprites[i]
		local rest = UDim2.fromOffset((s.x + s.w / 2) * k, (s.y + s.h / 2) * k)
		local function label(z: number, off: number, props)
			props.Parent, props.ZIndex, props.ImageContent = holder, z, content
			props.AnchorPoint, props.Position = Vector2.new(0.5, 0.5), rest + UDim2.fromOffset(off, off)
			props.Size, props.BackgroundTransparency = UDim2.fromOffset(s.w * k, s.h * k), 1
			return Ui.new("ImageLabel", props)
		end
		-- the kit's hard shadow is the same sprite in ink, under every letter
		local shadow = label(1, 9 * k, { Name = "Shadow", ImageColor3 = C.ink, ImageTransparency = 0.55 })
		table.insert(parts, { face = label(2, 0, { Name = s.name }), shadow = shadow, clippers = s.name == "S", rest = rest })
	end

	task.spawn(function() -- freeze() yields
		local ok, err = pcall(function()
			local pixels = Logo.unpack(Data)
			for i, s in Data.sprites do
				local px = pixels()
				local size = Vector2.new(s.w, s.h)
				local img = AssetService:CreateEditableImage({ Size = size })
				assert(img, "no image memory")
				images[i] = img
				img:WritePixelsBuffer(Vector2.zero, size, px)
				local content = Content.fromObject(img)
				local frozen = MeshBuilder.freeze(content) -- gives the editable budget back to the customers
				if not alive then
					img:Destroy() -- the title went away meanwhile
					return
				end
				if frozen then
					img:Destroy()
					images[i] = nil
				end
				sprite(i, frozen or content)
			end
		end)
		if not ok and alive then
			warn("[Logo] sprites failed, using text:", err)
			table.clear(parts)
			holder:ClearAllChildren()
			plainText(holder, p.width / 780)
		end
		if alive then
			holder:SetAttribute("Drawn", true) -- (client/Boot)
		end
	end)

	if not GuiService.ReducedMotionEnabled then
		-- a lazy wave runs through the letters; the clippers barely move, then buzz for a moment
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock()
			for i, part in parts do
				local r = if part.clippers then 0.5 * math.sin(t * 1.1) else 2 * math.sin(t * 1.9 - i * 0.75)
				part.face.Rotation, part.shadow.Rotation = r, r
				if part.clippers then
					local buzz = if t % 6 < 0.5 then 2 * k * math.sin(t * 95) else 0
					part.face.Position = part.rest + UDim2.fromOffset(buzz, 0)
				end
			end
		end)
	end
	return holder
end

return Logo
