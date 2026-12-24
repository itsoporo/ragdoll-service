-- CatalogueArt: the drawn pictures of the catalogue, the supply truck and the review. Made offline by tools/art into
-- CatalogueData1-3 and CatalogueDataRepairs, turned into images here (nothing is uploaded). Pictures are made when something shows them, one a frame, and
-- the last few are kept, so a page that is drawn again shows them at once.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local UserInputService = game:GetService("UserInputService")

local Data1 = require(script.Parent:WaitForChild("CatalogueData1"))
local Data2 = require(script.Parent:WaitForChild("CatalogueData2"))
local Data3 = require(script.Parent:WaitForChild("CatalogueData3"))
local DataRepairs = require(script.Parent:WaitForChild("CatalogueDataRepairs"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local function packed(id: string): string?
	return Data1[id] or Data2[id] or DataRepairs[id]
end

local W, H = 248, 224 -- as tools/art/scene.py draws them
local TOUCH = UserInputService.TouchEnabled
local KEEP = if TOUCH then 10 else 26 -- pictures, up to 222 KB each: three spreads, or a phone page with its neighbours

local Art = {}
local function data(id: string): string?
	return Data1[id] or Data2[id] or Data3[id] or DataRepairs[id]
end
local cache = {} -- "id/shrink/grey" -> Content, or false when it could not be made
local recent = {} -- cache keys, the latest last
local jobs = {} -- not started yet: {key, id, shrink, grey, waiting = {callbacks}}
local pending = {} -- key -> its job, until the picture is there
local working = false

-- The picture as RGBA pixels, every shrink x shrink block averaged: images made at run time have no mip levels.
local function pixels(id: string, shrink: number, grey: boolean): (buffer, Vector2)
	local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(data(id) :: string)), Enum.CompressionAlgorithm.Zstd)
	local first = buffer.len(raw) - W * H -- the palette comes before the pixels
	if grey then -- a pencil drawing on the catalogue's darker paper
		for c = 0, first - 4, 4 do
			local v = (0.3 * buffer.readu8(raw, c) + 0.59 * buffer.readu8(raw, c + 1) + 0.11 * buffer.readu8(raw, c + 2)) / 255
			v = 0.35 + 0.65 * v
			buffer.writeu8(raw, c, math.round(233 * v))
			buffer.writeu8(raw, c + 1, math.round(225 * v))
			buffer.writeu8(raw, c + 2, math.round(208 * v))
		end
	end
	local w, h = W // shrink, H // shrink
	local out = buffer.create(w * h * 4)
	if shrink == 1 then
		for k = 0, W * H - 1 do
			buffer.writeu32(out, k * 4, buffer.readu32(raw, buffer.readu8(raw, first + k) * 4))
		end
		return out, Vector2.new(w, h)
	end
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local r, g, b = 0, 0, 0
			for j = 0, shrink - 1 do
				for i = 0, shrink - 1 do
					local c = buffer.readu8(raw, first + (y * shrink + j) * W + x * shrink + i) * 4
					r += buffer.readu8(raw, c)
					g += buffer.readu8(raw, c + 1)
					b += buffer.readu8(raw, c + 2)
				end
			end
			local n, at = shrink * shrink, (y * w + x) * 4
			buffer.writeu8(out, at, r // n)
			buffer.writeu8(out, at + 1, g // n)
			buffer.writeu8(out, at + 2, b // n)
			buffer.writeu8(out, at + 3, 255)
		end
	end
	return out, Vector2.new(w, h)
end

local function make(id: string, shrink: number, grey: boolean): Content
	local px, size = pixels(id, shrink, grey)
	local img = AssetService:CreateEditableImage({ Size = size })
	assert(img, "no image memory")
	img:WritePixelsBuffer(Vector2.zero, size, px)
	local content = Content.fromObject(img)
	local frozen = MeshBuilder.freeze(content) -- gives the editable budget back to the customers
	if frozen then
		img:Destroy()
	end
	return frozen or content
end

local function touch(key: string)
	local i = table.find(recent, key)
	if i then
		table.remove(recent, i)
	end
	table.insert(recent, key)
	if #recent > KEEP then
		cache[table.remove(recent, 1) :: string] = nil -- labels that still show it keep it alive
	end
end

local function run(job)
	local ok, content = pcall(make, job.id, job.shrink, job.grey)
	if not ok then
		warn("[CatalogueArt]", job.id, content)
	end
	cache[job.key] = if ok then content else false
	pending[job.key] = nil
	touch(job.key)
	for _, done in job.waiting do
		done(cache[job.key])
	end
end

local function work()
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #jobs > 0 do
			local pick = 1
			for i, job in jobs do
				if #job.waiting > 0 then -- somebody is looking at the empty box
					pick = i
					break
				end
			end
			task.spawn(run, table.remove(jobs, pick))
			task.wait()
		end
		working = false
	end)
end

local function keyOf(id: string, shrink: number, grey: boolean): string
	return id .. "/" .. shrink .. (if grey then "/grey" else "")
end

local function request(id: string, shrink: number, grey: boolean, done: ((any) -> ())?)
	local key = keyOf(id, shrink, grey)
	local job = pending[key]
	if not job then
		job = { key = key, id = id, shrink = shrink, grey = grey, waiting = {} }
		pending[key] = job
		table.insert(jobs, job)
	end
	table.insert(job.waiting, done)
	work()
end

-- How much smaller the picture may be for a box `px` wide.
local function shrinkFor(px: number): number
	px *= if TOUCH then 2 else 1 -- phones put two or three real pixels in one
	return if px >= W / 2.1 then 1 elseif px >= W / 4.2 then 2 else 4
end

-- Fills `box` (already in the tree) with the picture of an item, grey = not for sale yet; plain() draws something else if there is none.
function Art.show(box: GuiObject, id: string, z: number, grey: boolean, plain: () -> ())
	if not data(id) then
		plain()
		return
	end
	local shrink = shrinkFor(box.AbsoluteSize.X)
	local key = keyOf(id, shrink, grey)
	local function put(content, late: boolean?)
		if not box.Parent then
			return -- the page was drawn again meanwhile
		elseif not content then
			plain()
			return
		end
		local label = Ui.new("ImageLabel", { Name = "Picture", Parent = box, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageContent = content, ImageTransparency = if late then 1 else 0, ZIndex = z }, { Ui.corner(4) })
		if late then
			Ui.tw(label, 0.12, { ImageTransparency = 0 })
		end
	end
	if cache[key] ~= nil then
		touch(key)
		put(cache[key])
	else
		request(id, shrink, grey, function(content)
			put(content, true)
		end)
	end
end

-- Makes a picture ahead for a box `px` wide, so the next page has it when it is turned.
function Art.prepare(id: string, px: number, grey: boolean)
	local shrink = shrinkFor(px)
	if data(id) and cache[keyOf(id, shrink, grey)] == nil then
		request(id, shrink, grey)
	end
end

return Art
