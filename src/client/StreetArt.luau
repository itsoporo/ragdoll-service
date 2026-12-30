-- StreetArt: the pictures on the shop front (dirt, damage and SALE posters, drawn offline by tools/street/art.py into StreetData),
-- hung where shared/Street says. Each is one small frozen image (3.5 MB for all of them, no editable budget kept) on an unseen
-- part's front face. Posters are plain paper with the words typed on until their picture is in, and stay that way if it will not load.
-- StreetArt.new(data) = the same for another set of pictures (Filth).
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")

local Logo = require(script.Parent:WaitForChild("Logo"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local DEEP = 0.04

local function new(Data)
	local StreetArt = {}
	local pictures = {} -- art name -> Content
	local hung = {} -- [part] = art name, those still without their picture
	local dropped = false

	local function dress(p: Part, content: Content)
		p:ClearAllChildren()
		p.Transparency = 1
		local d = Instance.new("Decal")
		d.Face, d.ColorMapContent = Enum.NormalId.Front, content
		d.Parent = p
	end

	-- a = an entry of Street.art. Returns its part; the caller places it (its CFrame = the picture's).
	function StreetArt.hang(parent: Instance, a): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = "Art", Vector3.new(a.size.X, a.size.Y, DEEP), Color3.fromRGB(247, 240, 220), Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = if a.text then 0 else 1
		-- Keep the existing live text on posters when the baked English art would replace it.
		local translated = a.text and string.sub(Players.LocalPlayer.LocaleId, 1, 2) ~= "en"
		if pictures[a.art] and not translated then
			dress(p, pictures[a.art])
		else
			if a.text then
				local gui = Instance.new("SurfaceGui")
				gui.Face, gui.LightInfluence, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, 1, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
				local label = Instance.new("TextLabel")
				label.Size, label.BackgroundTransparency, label.Text, label.TextScaled = UDim2.fromScale(1, 1), 1, a.text, true
				label.Font, label.TextColor3 = Enum.Font.PermanentMarker, Color3.fromRGB(216, 50, 60)
				label.Parent = gui
				gui.Parent = p
			end
			if not translated then
				hung[p] = a.art
				p.Destroying:Once(function()
					hung[p] = nil
				end)
			end
		end
		p.Parent = parent
		return p
	end

	-- Makes the pictures one by one and puts them up; the posters come first. Yields.
	function StreetArt.load()
		dropped = false
		local ok, err = pcall(function()
			local pixels = Logo.unpack(Data)
			for _, s in Data.sprites do
				if dropped or (s.dirt and Quality.tier == "low") then
					return
				end
				local size = Vector2.new(s.w, s.h)
				local px = pixels()
				local img = AssetService:CreateEditableImage({ Size = size })
				assert(img, "no image memory")
				img:WritePixelsBuffer(Vector2.zero, size, px)
				local content = MeshBuilder.freeze(Content.fromObject(img)) -- yields
				img:Destroy()
				assert(content, "could not freeze " .. s.name)
				pictures[s.name] = content
				for p, art in hung do
					if art == s.name then
						dress(p, content)
						hung[p] = nil
					end
				end
				Quality.yieldSlice()
			end
		end)
		if not ok then
			warn("[StreetArt] no pictures:", err)
		end
	end

	-- Let go of everything; load() brings it back.
	function StreetArt.drop()
		dropped = true
		table.clear(pictures)
		table.clear(hung)
	end

	return StreetArt
end

local street = new(require(script.Parent:WaitForChild("StreetData")))
street.new = new
return street
