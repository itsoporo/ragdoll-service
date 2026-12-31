-- HudArt: the drawn pictures of the HUD and the title. Made offline by tools/hud into HudData1-3, turned into images here
-- (nothing is uploaded) when something first shows them, one a frame. What cannot be made leaves its words standing.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local Faces = require(Shared:WaitForChild("Faces"))
local Looks = require(Shared:WaitForChild("Looks"))

local Data1 = require(script.Parent:WaitForChild("HudData1"))
local Data2 = require(script.Parent:WaitForChild("HudData2"))
local Data3 = require(script.Parent:WaitForChild("HudData3"))
local Plugs = require(script.Parent:WaitForChild("PlugsData")) -- (tools/hud/plugs.py)
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C = Ui.C
local COLOURS, FACE = 64, 224 -- as in tools/hud/pack.py
local MID, ROUND = Vector2.new(0.5, 0.5), UDim.new(0.5, 0)

local Art = {}
local cache = {} -- name -> Content, or false when it could not be made
local waiting = {} -- name -> {callbacks} until then
local queue = {}
local working = false

local function make(name: string): Content
	local d = Data1[name] or Data2[name] or Data3[name] or Plugs[name]
	if not d then
		return false :: any -- no picture of this one: the caller's plain drawing
	end
	local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(d.data)), Enum.CompressionAlgorithm.Zstd)
	local out = buffer.create(d.w * d.h * 4)
	for k = 0, d.w * d.h - 1 do
		buffer.writeu32(out, k * 4, buffer.readu32(raw, buffer.readu8(raw, COLOURS * 4 + k) * 4))
	end
	local size = Vector2.new(d.w, d.h)
	local img = AssetService:CreateEditableImage({ Size = size })
	assert(img, "no image memory")
	img:WritePixelsBuffer(Vector2.zero, size, out)
	local content = Content.fromObject(img)
	local frozen = MeshBuilder.freeze(content) -- gives the editable budget back to the customers
	if frozen then
		img:Destroy()
	end
	return frozen or content
end

local function work()
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			local name = table.remove(queue, 1) :: string
			task.spawn(function()
				local ok, content = pcall(make, name)
				if not ok then
					warn("[HudArt]", name, content)
				end
				cache[name] = if ok then content else false
				local list = waiting[name]
				waiting[name] = nil
				for _, done in list do
					done(cache[name])
				end
			end)
			task.wait()
		end
		working = false
	end)
end

local function get(name: string, done: (any) -> ())
	if cache[name] ~= nil then
		done(cache[name])
	elseif waiting[name] then
		table.insert(waiting[name], done)
	else
		waiting[name] = { done }
		table.insert(queue, name)
		work()
	end
end

-- Is every picture asked for so far up, or given up on? (client/Boot)
function Art.idle(): boolean
	return next(waiting) == nil
end

-- Pictures nobody needs for now (the title's): what still shows them keeps them alive.
function Art.forget(names: { string })
	for _, name in names do
		cache[name] = nil
	end
end

-- An ImageLabel with the picture, filled in as soon as it is there. plain(label) draws something else if it cannot be made.
function Art.put(props, name: string, plain: ((ImageLabel) -> ())?): ImageLabel
	props.BackgroundTransparency, props.ScaleType = 1, Enum.ScaleType.Fit
	props.Name = props.Name or name
	local label = Ui.new("ImageLabel", props)
	get(name, function(content)
		if content then
			label.ImageContent = content
		elseif plain and label.Parent then
			plain(label)
		end
	end)
	return label
end

-- A drawn thing you press: it grows under the cursor and gives when pressed. p: Name, Parent, Size, Position, AnchorPoint, ZIndex,
-- art, text (stands in for a missing picture), textSize, onClick
function Art.button(p)
	local b = Ui.new("TextButton", { Name = p.Name, Parent = p.Parent, Size = p.Size, Position = p.Position, AnchorPoint = p.AnchorPoint, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = p.ZIndex })
	local pic = Art.put({ Parent = b, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = p.ZIndex }, p.art, function(label)
		Ui.frame({ Parent = label, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.glove, ZIndex = p.ZIndex }, { Ui.corner(12), Ui.stroke(3) })
		Ui.text({ Parent = label, Size = UDim2.fromScale(1, 1), Text = p.text, FontFace = Ui.F.key, TextSize = p.textSize or 14, ZIndex = p.ZIndex + 1 })
	end)
	local scale = Ui.scaleOf(pic)
	for signal, to in { MouseEnter = 1.12, MouseLeave = 1, MouseButton1Down = 0.88, MouseButton1Up = 1 } do
		b[signal]:Connect(function()
			Ui.tw(scale, 0.12, { Scale = to }, Ui.BACK)
		end)
	end
	b.Activated:Connect(function()
		Ui.sfx("grab", 0.25, 1.5)
		if p.onClick then
			p.onClick()
		end
	end)
	return { button = b, picture = pic }
end

-- A picture instead of words on a Ui.key; the words come up when somebody asks (Ui.tip).
function Art.on(k, name: string, size: number, title: string, body: string?, side: string?, fallback: string?)
	k.label.Text = ""
	Art.put({ Parent = k.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = k.face.ZIndex + 6 }, name, function()
		k.label.Text, k.label.TextScaled = fallback or title, true
	end)
	Ui.tip(k.button, title, body, side)
	return k
end

-- How many of something: its picture and the number. Hovered, focused or tapped it says what they are and how to get them.
-- The pill is PILL high in the middle of what can be pressed. p: Name, Parent, Position, Size, art, text, title, body, side, ZIndex
local PILL = 44
function Art.count(p)
	local h, z = PILL, p.ZIndex or 5
	local b = Ui.new("TextButton", { Name = p.Name, Parent = p.Parent, Position = p.Position, AnchorPoint = p.AnchorPoint, Size = p.Size, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = z })
	local pill = Ui.frame({ Parent = b, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.wax, ZIndex = z }, { Ui.corner(ROUND), Ui.stroke(2) })
	Art.put({ Parent = pill, AnchorPoint = MID, Position = UDim2.new(0, h / 2 + 2, 0.5, 0), Size = UDim2.fromOffset(h - 14, h - 14), ZIndex = z + 1 }, p.art)
	local label = Ui.text({ Name = "Label", Parent = pill, Position = UDim2.fromOffset(h, 0), Size = UDim2.new(1, -h - 8, 1, 0), Text = p.text, FontFace = Ui.F.key, TextSize = math.floor(h * (if #p.text > 7 then 0.3 else 0.4)), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z + 1 })
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		Ui.fitLabel(label)
	end
	local show = Ui.tip(b, p.title, p.body, p.side)
	b.Activated:Connect(function()
		if not b:GetAttribute("Held") then
			if p.art == "coin" and Art.cash then -- every till's coins open the order form (HUD.cash)
				Art.cash()
				return
			end
			show(5)
		end
	end)
	return b, label
end

----------------------------------------------------------------------------------------------------
-- The customer drawn from layers in their own colours. The box is square; a layer covers only its part of it.
local function layer(box: Instance, name: string, color: Color3?, z: number, plain: (() -> ())?)
	local d = Data1[name] or Data2[name] or Data3[name]
	Art.put({ Parent = box, Position = UDim2.fromScale(d.x / FACE, d.y / FACE), Size = UDim2.fromScale(d.w / FACE, d.h / FACE), ImageColor3 = color or C.white, ZIndex = z }, name, plain and function()
		plain()
	end)
end

local PATCH = { goatee = true, full = true, chinstrap = true } -- on the chin; with a moustache of its own over it, but for the strap

-- The levels of each haircut (all of Orders.GUARD_STEPS) and where they go on the portrait: {level, x, y}.
Art.PINS = {
	trim = { { 3, 0.5, 0.25 } },
	buzz = { { 2, 0.5, 0.27 } },
	lowfade = { { 1, 0.23, 0.69 }, { 2, 0.17, 0.5 }, { 3, 0.83, 0.5 }, { 4, 0.5, 0.24 } },
	taper = { { 2, 0.23, 0.69 }, { 3, 0.17, 0.5 } },
	highfade = { { 1, 0.17, 0.56 }, { 2, 0.23, 0.34 }, { 3, 0.77, 0.34 }, { 4, 0.5, 0.24 } },
	mohawk = { { 1, 0.17, 0.57 }, { 2, 0.25, 0.37 }, { 3, 0.75, 0.37 }, { 4, 0.5, 0.24 } },
	burstfade = { { 1, 0.17, 0.54 }, { 2, 0.23, 0.33 }, { 3, 0.77, 0.33 }, { 4, 0.5, 0.24 } },
	curtains = { { 2, 0.23, 0.69 }, { 3, 0.17, 0.5 }, { 4, 0.5, 0.24 } },
}

-- The goal: their face (seed: it has their beard and glasses) with the ordered haircut and its levels (nil = the hair they came with) and
-- make-up (paint = {lips, blush, shadow = Color3}).
function Art.face(box: Instance, order, seed: number, style: string?, paint, z: number, plain: () -> ())
	local look = order.look
	local skin = look.skin
	local traits = Faces.traits(Looks.get(seed), look, order.name)
	local beard = traits.beard
	layer(box, "skin_front", skin, z, plain)
	if beard == "stubble" or PATCH[beard] then
		layer(box, "beard_" .. beard .. "_front", look.hair, z + 1)
	end
	if paint.shadow then
		layer(box, "lids_front", paint.shadow, z + 1)
	end
	layer(box, "eyes_front", nil, z + 1)
	layer(box, "iris_front", look.eyes, z + 2)
	for _, x in { 0.394, 0.594 } do -- a light in each eye
		Ui.frame({ Parent = box, AnchorPoint = MID, Position = UDim2.fromScale(x, 0.487), Size = UDim2.fromScale(0.016, 0.016), BackgroundColor3 = C.white, ZIndex = z + 2 }, { Ui.corner(ROUND) })
	end
	layer(box, "lips_front", paint.lips or skin:Lerp(Color3.fromRGB(190, 60, 80), 0.45), z + 1)
	if paint.blush then
		for _, x in { 0.337, 0.663 } do
			Ui.frame({ Parent = box, AnchorPoint = MID, Position = UDim2.fromScale(x, 0.608), Size = UDim2.fromScale(0.11, 0.07), BackgroundColor3 = paint.blush, BackgroundTransparency = 0.25, ZIndex = z + 1 }, { Ui.corner(ROUND) })
		end
	end
	if beard and beard ~= "stubble" and beard ~= "chinstrap" and not paint.lips then -- as in Accessories: no moustache over ordered lipstick
		layer(box, if beard == "handlebar" then "beard_handlebar_front" else "beard_moustache_front", look.hair, z + 2)
	end
	if traits.glasses and not paint.shadow then -- as in Accessories: off for the eyes. Under the hair: the arms go behind it
		layer(box, "glasses_" .. traits.glasses.kind .. "_front", traits.glasses.color, z + 2)
	end
	layer(box, (if style and style ~= "taper" then "hair_" .. style else "own_" .. traits.hair) .. "_front", look.hair, z + 2)
	layer(box, "brow_front", look.hair:Lerp(Color3.new(), 0.25), z + 3) -- over any fringe: they make the expression
	local px = math.max(15, math.floor(box.Size.X.Offset * 0.14))
	for _, p in Art.PINS[style] or {} do
		local pin = Ui.circle(box, px, Ui.GUARD[p[1]], UDim2.fromScale(p[2], p[3]), if px > 26 then 2 else 1, z + 4)
		pin.Name = "Level" .. p[1]
		Ui.comic({ AutoLocalize = false, Parent = pin, Size = UDim2.fromScale(1, 1), Text = tostring(p[1]), TextSize = math.floor(px * 0.8), ZIndex = z + 5 }, if px > 26 then 3 else 2)
	end
end

return Art
