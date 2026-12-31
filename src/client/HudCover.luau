-- HudCover: results as the cover of GLOSSIP (UI_SPEC 6.16): cover photo and "before" polaroid (ViewportFrames),
-- headline, pull-quote, stars, grade stamp, tip flag, plus the till receipt with the scores and SKIP ANIMATION (then NEXT CUSTOMER) / SAVE COVER.
-- The review is told in this order: a percentage per service, what slaps and slips cost, the total, what they say, the pay, and a tip if there is one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local AssetService = game:GetService("AssetService")

local Orders = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Orders"))
local SalonEvents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SalonEvents"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Shop = require(script.Parent:WaitForChild("HudShop")) -- the service pictures

local C, F = Ui.C, Ui.F
local Cover = {}

-- Clone a customer model for a ViewportFrame (WorldModel so skinned bones keep their pose). nil if it can't be cloned.
-- The customer's meshes and skin image are frozen into immutable copies (MeshBuilder.freeze), so the photo costs no
-- editable budget, never changes with later work, and outlives the customer. Yields (~50 ms).
function Cover.snapshot(model: Instance?): Model?
	if not model then
		return nil
	end
	local ok, clone = pcall(function()
		local was = model.Archivable
		model.Archivable = true
		local c = model:Clone()
		model.Archivable = was
		return c
	end)
	if not (ok and clone) then
		return nil
	end
	for _, part in model:GetChildren() do -- Clone forgets Bone.Transform: copy the pose, or hat and glasses miss the face
		local twin = part:FindFirstChildWhichIsA("Bone") and clone:FindFirstChild(part.Name)
		if twin then
			for _, b in part:GetDescendants() do
				local t = b:IsA("Bone") and twin:FindFirstChild(b.Name, true)
				if t then
					t.Transform = (b :: Bone).Transform
				end
			end
		end
	end
	local waited = false
	local function freeze(content: Content): Content?
		local copy = MeshBuilder.freeze(content)
		if not copy and not waited then -- no room for the copy just now: once more, a beat later
			waited = true
			task.wait(0.2)
			copy = MeshBuilder.freeze(content)
		end
		return copy
	end
	local frozenSkin: Content? -- one image on every piece of the head
	for _, d in clone:GetDescendants() do
		if not d:IsA("MeshPart") then
			continue
		elseif d.Transparency >= 1 then
			d:Destroy() -- whichever of Face and Jelly is not on show
			continue
		end
		local tex = d.TextureContent
		if tex.SourceType == Enum.ContentSourceType.Object then
			frozenSkin = frozenSkin or freeze(tex)
			tex = frozenSkin or tex
			d.TextureContent = tex
		end
		if d.MeshContent.SourceType == Enum.ContentSourceType.Object then
			local done, err = pcall(function()
				local centre = (d.MeshContent.Object :: any):GetCenter()
				local mesh = freeze(d.MeshContent)
				assert(mesh, "could not freeze the mesh")
				local np = AssetService:CreateMeshPartAsync(mesh)
				np.Name, np.Color, np.Material, np.DoubleSided = d.Name, d.Color, d.Material, d.DoubleSided
				np.CFrame = d.CFrame * CFrame.new(centre) -- cut hair has new bounds: shift it to where it sits on the head
				np.Transparency, np.Anchored, np.CanCollide, np.CastShadow = d.Transparency, true, false, false
				np.TextureContent = tex
				for _, ch in d:GetChildren() do
					ch.Parent = np
				end
				np.Parent = d.Parent
			end)
			if not done then
				warn("[Cover] photo is missing", d.Name, err)
				if d.Name == "Hair" then -- the paper silhouette is better than a bald customer
					clone:Destroy()
					return nil
				end
			end
			d:Destroy() -- a part that could not be frozen is dropped rather than drawn as a box
		end
	end
	return clone :: any
end

-- Prints a snapshot into `parent`, from the customer's own front so the photo never depends on where the player stood.
-- The whole head with its hair and hat fills `fill` = {width, height, centre Y} of the frame (fractions).
local function photo(parent: Instance, model: Model?, z: number, gray: boolean?, fill: Vector3?)
	local vf = Ui.new("ViewportFrame", {
		Name = "Photo", Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z,
		Ambient = Color3.fromRGB(170, 170, 180), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -1, -0.6),
		ImageColor3 = if gray then Color3.fromRGB(205, 205, 215) else Color3.new(1, 1, 1),
	})
	local face = model and (model:FindFirstChild("Face") or model:FindFirstChild("Jelly"))
	if model and face and face:IsA("BasePart") then
		local world = Ui.new("WorldModel", { Parent = vf })
		model.Parent = world -- the snapshot itself (owns its mesh copies; freed with the cover)
		local front = face.CFrame.Rotation
		local rot = CFrame.lookAt(Vector3.zero, front * Vector3.new(-0.22, -0.08, 1), front.UpVector)
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Clipping" and not string.find(d.Name, "^Customer") and (d.Position - face.Position).Magnitude < 2.5 then
				for corner = 0, 7 do
					local at = d.CFrame * (d.Size * Vector3.new(corner % 2 - 0.5, corner // 2 % 2 - 0.5, corner // 4 - 0.5))
					local p = rot:PointToObjectSpace(at)
					lo, hi = lo:Min(p), hi:Max(p)
				end
			end
		end
		local want = fill or Vector3.new(0.94, 0.94, 0.5)
		local px = (parent :: GuiObject).AbsoluteSize
		local tan = math.tan(math.rad(15))
		local size, mid = hi - lo, (lo + hi) / 2
		local dist = math.max(size.Y / want.Y, size.X / want.X * px.Y / math.max(px.X, 1)) / 2 / tan
		local cam = Ui.new("Camera", { Parent = vf, FieldOfView = 30 })
		cam.CFrame = rot * CFrame.new(mid.X, mid.Y + (want.Z - 0.5) * 2 * tan * dist, mid.Z + size.Z * 0.25 + dist)
		vf.CurrentCamera = cam
		return vf
	end
	-- fallback: a paper silhouette so the frame never shows empty
	Ui.frame({ Parent = vf, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.5, 0.55), BackgroundColor3 = Color3.fromRGB(245, 190, 150), ZIndex = z }, {
		Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3),
	})
	Ui.frame({ Parent = vf, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.8, 0.28), BackgroundColor3 = C.teal, ZIndex = z }, {
		Ui.corner(UDim.new(0.4, 0)), Ui.stroke(3),
	})
	return vf
end

Cover.photo = photo -- the Book reprints kept covers with it

-- H: {gui, pocket, profile(), onNext(), last() -> that was the last customer of the day}
function Cover.new(H)
	local pocket = H.pocket
	local api = { open = false }
	local root, conns = nil, {}
	local skip = false
	local pending = {}

	local function go(obj, t, goal, style, dir)
		if skip then
			for k, v in goal do
				obj[k] = v
			end
		else
			pending[obj] = { tween = Ui.tw(obj, t, goal, style, dir), goal = goal }
		end
	end
	local function pause(t)
		local t0 = os.clock()
		while not skip and os.clock() - t0 < t do
			task.wait()
		end
	end
	local function run(t, fn)
		Ui.run(if skip then 0 else t, Ui.QUAD, Ui.OUT, function(a)
			fn(if skip then 1 else a)
		end)
	end

	function api.close()
		if not api.open then
			return
		end
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		conns = {}
		if H.onClose then
			H.onClose()
		end
		local r = root
		if r then
			Ui.tw(r, 0.3, { Position = r.Position - UDim2.fromScale(0, 1.2) }, Ui.QUAD, Ui.IN)
			task.delay(0.3, function()
				r:Destroy()
			end)
		end
	end

	-- data: {result, order, served, slaps, cash, model, before = {model}}
	function api.show(data)
		if root then
			root:Destroy()
		end
		for _, c in conns do
			c:Disconnect()
		end
		conns = {}
		api.open = true
		skip = false
		table.clear(pending)
		local result, order = data.result, data.order or {}
		local stars = result.stars or 1
		local scandal = stars <= 2
		local first = string.upper(string.match(order.name or "Customer", "^(%S+)") or "CUSTOMER")
		local style
		for _, s in order.services or {} do
			if s.kind == "haircut" then
				style = Orders.STYLES[s.style] or s.style
			end
		end

		root = Ui.frame({ Name = "Results", Parent = H.gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = if pocket then 1 else 0.45, ZIndex = 50 }) -- dims the HUD under the buttons (a phone's stopped at the safe area)
		local flash = Ui.frame({ Parent = root, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 99 })
		go(flash, 0.25, { BackgroundTransparency = 1 })

		-- cover
		local K = if pocket then 240 / 640 else 1
		local W, Hh = 640 * K, 960 * K
		local REST = if pocket then UDim2.new(0.5, -30, 0.5, 0) else UDim2.new(0.5, 0, 0.5, 0)
		local cover = Ui.frame({ Name = "Cover", Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = REST, Size = UDim2.fromOffset(W, Hh), ZIndex = 51 })
		Ui.frame({ Parent = cover, Position = UDim2.fromOffset(14 * K, 16 * K), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.65, ZIndex = 51 })
		Ui.frame({ Parent = cover, Size = UDim2.fromScale(1, 1), Rotation = -2, BackgroundColor3 = C.paper2, ZIndex = 51 }, { Ui.stroke(if pocket then 2 else 3) }) -- the pages behind: crooked, and blank (see Ui.card)
		local face = Ui.frame({ Parent = cover, Size = UDim2.fromScale(1, 1), BackgroundColor3 = if scandal then C.sore else C.teal, ZIndex = 52 }, { Ui.stroke(4) })
		Ui.frame({ Parent = face, Position = UDim2.fromOffset(40 * K, 200 * K), Size = UDim2.new(1, -80 * K, 1, -300 * K), BackgroundColor3 = if scandal then Color3.fromRGB(255, 133, 133) else Color3.fromRGB(44, 196, 180), ZIndex = 52 })
		local function T(props, children: { Instance }?)
			props.Parent = props.Parent or face
			props.ZIndex = props.ZIndex or 60
			if props.TextSize then
				props.TextSize = math.floor(props.TextSize * K) -- Ui.floor keeps it readable
			end
			return Ui.text(props, children)
		end
		-- cover photo behind the text
		local photoBox = Ui.frame({ Parent = face, Position = UDim2.fromOffset(0, 170 * K), Size = UDim2.new(1, 0, 1, -230 * K), ZIndex = 55 })
		photo(photoBox, data.model, 55, nil, Vector3.new(0.96, 0.66, 0.6)) -- low in the frame, clear of the masthead
		T({ Position = UDim2.fromOffset(0, if pocket then 2 else 18 * K), Size = UDim2.new(1, 0, 0, if pocket then 14 else 20 * K), Text = string.format(if pocket then "No. %d" else "THE SALON EVERYONE'S TALKING ABOUT · No. %d", data.served or 0), FontFace = F.till, TextSize = 17, TextColor3 = C.ink })
		-- TextSize stops at 100: the rest of the masthead's size is a UIScale (drawn at full resolution all the same)
		local mast = T({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if pocket then 16 else 36 * K), Size = UDim2.new(1 / 1.6, 0, 0, 100 * K), AutoLocalize = false, Text = "GLOSSIP", FontFace = F.mast, TextSize = 98, TextColor3 = C.paper, ZIndex = 54 }, { Ui.outline(2) })
		Ui.scaleOf(mast).Scale = if pocket then 1.48 else 1.6
		-- headline
		local headText = if result.headline then result.headline elseif scandal then "SALON\nDISASTER" elseif style then Ui.format("Shock", "%s'S\nSHOCK\n%s", first, Ui.translate(string.upper(style))) else Ui.format("Glow", "%s'S\nGLOW-UP", first)
		local headHeight = 62 * #string.split(headText, "\n")
		local headline = T({
			Position = UDim2.fromOffset(28 * K, 200 * K), Size = UDim2.fromOffset(420 * K, headHeight * K), AutoLocalize = result.headline ~= nil or scandal, Text = headText, FontFace = F.print, TextSize = 52,
			TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.92, MaxVisibleGraphemes = 0,
		})
		if pocket then Ui.fitLabel(headline) end
		Ui.outline(math.max(1.5, 3 * K)).Parent = headline
		-- pull-quote: across the cape, never the face; a long one takes two lines, clear of the TIP slip
		local quoteBox = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(34 * K, 886 * K), Size = UDim2.fromOffset(0, 40 * K), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.paper, ZIndex = 61 }, {
			Ui.stroke(math.max(2, 3 * K)), Ui.pad(math.floor(12 * K), 0),
		})
		quoteBox.Visible = false
		local said = result.line or Orders.LINES[stars][1] -- the same words as in the salon
		local quote = T({ Parent = quoteBox, Size = UDim2.fromOffset(0, 40 * K), AutomaticSize = Enum.AutomaticSize.XY, TextWrapped = true, AutoLocalize = false, Text = "“" .. Ui.dialogue(said) .. "”", FontFace = F.gloss, TextSize = 21, ZIndex = 62, MaxVisibleGraphemes = 0 })
		Ui.new("UISizeConstraint", { Parent = quote, MaxSize = Vector2.new(420 * K, math.huge) })
		-- one line per service on the receipt (on the cover they hid the face), revealed and counted up one by one
		local steps = table.clone(result.steps or {})
		if result.wait then -- good work that lost its tip to the timer says so here
			local slow = if stars >= Orders.TIP_STARS and (result.tipShare or 1) < 1 then (if result.tipShare == 0 then ", no tip" else ", half tip") else ""
			table.insert(steps, { label = "Speed" .. slow, score = result.wait, kind = "speed" })
		end
		local function picture(parent, s, px, pos)
			if s.kind == "speed" then -- the patience candle, as far down as their timer was
				Ui.candle(parent, px * 0.5, px, pos + UDim2.fromOffset(px * 0.25, 0), nil, 64).set(result.patience or s.score / 100, true)
			elseif s.kind then
				Shop.icon(parent, s, px, pos, 64)
			end
		end
		local center = Vector2.new(0.5, 0.5)
		local starY = (200 + headHeight + 60) * K
		local row, glints = {}, {}
		local gold = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.star), ColorSequenceKeypoint.new(0.32, C.star),
			ColorSequenceKeypoint.new(0.5, C.white), ColorSequenceKeypoint.new(0.68, C.star), ColorSequenceKeypoint.new(1, C.star),
		})
		for i = 1, 5 do
			local earned = i <= stars
			row[i] = T({
				Name = "Star", AnchorPoint = center, Position = UDim2.fromOffset((62 + (i - 1) * 74) * K, starY),
				Size = UDim2.fromOffset(76 * K, 76 * K), Text = if earned then "★" else "☆", FontFace = F.key, TextSize = 76,
				TextColor3 = if earned then C.white else C.paper, ZIndex = if earned then 63 else 62, Visible = false,
			}, { Ui.outline(math.max(1, (if earned then 3 else 2) * K)) })
			if earned then
				glints[i] = Ui.new("UIGradient", { Parent = row[i], Color = gold, Rotation = 20, Offset = Vector2.new(-1, 0) })
			end
		end
		-- Follow the earned stars, reserving S for a perfect score.
		local total = result.total or 0
		local rank = if total == 100 then 6 else stars
		local grade = ({ "F", "D", "C", "B", "A", "S" })[rank]
		local verdict = ({ "FLOP", "ROUGH", "OKAY", "FRESH", "FAB", "PERFECT" })[rank]
		local ink = if scandal then C.stamp else C.tealLo
		local stamp = Ui.frame({
			Name = "Grade", Parent = face, AnchorPoint = center, Position = UDim2.fromOffset(518 * K, 294 * K),
			Size = UDim2.fromOffset(168 * K, 160 * K), Rotation = 9, BackgroundColor3 = C.paper, ZIndex = 64, Visible = false,
		}, { Ui.corner(8 * K), Ui.stroke(6 * K, ink) })
		Ui.frame({ Parent = stamp, Position = UDim2.fromOffset(6 * K, 6 * K), Size = UDim2.new(1, -12 * K, 1, -12 * K), ZIndex = 65 }, { Ui.stroke(math.max(1, 2 * K), ink) })
		T({ Parent = stamp, Size = UDim2.fromScale(1, 0.52), Text = grade, FontFace = F.print, TextSize = 86, TextColor3 = ink, ZIndex = 66 })
		T({ Parent = stamp, Position = UDim2.fromScale(0, 0.52), Size = UDim2.fromScale(1, 0.22), BackgroundColor3 = ink, BackgroundTransparency = 0, Text = verdict, FontFace = F.print, TextSize = 30, TextColor3 = C.paper, ZIndex = 66 })
		T({ Parent = stamp, Position = UDim2.fromScale(0, 0.74), Size = UDim2.fromScale(1, 0.21), Text = total .. "%", FontFace = F.key, TextSize = 32, TextColor3 = ink, ZIndex = 66 })
		-- before polaroid
		local pol = Ui.frame({ Parent = face, Position = UDim2.fromOffset(40 * K, (if pocket then 560 else 640) * K), Size = UDim2.fromOffset(150 * K, 180 * K), BackgroundColor3 = C.white, ZIndex = 64 }, { Ui.stroke(math.max(2, 3 * K)) })
		local polPhoto = Ui.frame({ Parent = pol, Position = UDim2.fromOffset(10 * K, 10 * K), Size = UDim2.new(1, -20 * K, 1, -50 * K), BackgroundColor3 = Color3.fromRGB(122, 136, 178), ZIndex = 64 }, { Ui.stroke(math.max(1, 2 * K)) })
		local before = data.before or {}
		photo(polPhoto, before.model, 65, true)
		T({ Parent = pol, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6 * K), Size = UDim2.new(1, 0, 0, if pocket then 14 else 30 * K), Text = "before", FontFace = F.pen, TextSize = 26, ZIndex = 66 })
		-- tip flag
		local tip = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2 * K, 1, -18 * K), Size = UDim2.fromOffset(150 * K, 0), BackgroundColor3 = C.paper, ZIndex = 66, ClipsDescendants = false }, { Ui.stroke(math.max(2, 3 * K)) })
		T({ Parent = tip, Position = UDim2.fromOffset(0, if pocket then 0 else 5 * K), Size = UDim2.new(1, 0, 0, if pocket then 15 else 18 * K), Text = "TIP", FontFace = F.print, TextSize = 17, ZIndex = 67 })
		local tipAmount = T({ Parent = tip, Position = UDim2.fromOffset(0, if pocket then 15 else 32 * K), Size = UDim2.new(1, 0, 0, 48 * K), Text = Ui.money(result.tip or 0), FontFace = F.till, TextSize = 38, ZIndex = 67 })
		if pocket then Ui.fitLabel(tipAmount) end
		tip.Visible = false
		-- footer
		T({
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 200 * K, 1, -20 * K), Size = UDim2.fromOffset(300 * K, 26 * K), Visible = not pocket,
			Text = if (data.slaps or 0) > 0
				then string.format(if scandal then "%d SLAP%s. WE ASKED WHY." else "STYLIST TELLS ALL: %d SLAP%s", data.slaps, if data.slaps == 1 then "" else "S")
				elseif scandal then "STYLIST: \u{201C}IT'S A LOOK.\u{201D}" else "NOBODY WAS SLAPPED. ALLEGEDLY.",
			FontFace = F.print, TextSize = 20, ZIndex = 62,
		})

		-- till receipt on the left
		local rw = if pocket then 212 else 330
		local receipt, rface = Ui.card({ Name = "Receipt", Parent = root, AnchorPoint = Vector2.new(if pocket then 0 else 1, 0), Position = if pocket then UDim2.fromOffset(12, 16) else UDim2.new(0.5, -360, 0.5, -Hh / 2), Size = UDim2.fromOffset(rw, 0), auto = true, shadow = if pocket then 4 else 6, ZIndex = 52 })
		Ui.scallops(receipt, rw, if pocket then 18 else 22)
		local rbody = Ui.frame({ Parent = rface, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 53 }, { Ui.list(2), Ui.pad(14, 12, 14, 18) })
		local function rline(text, font, size, color, order2, h)
			return Ui.text({ Parent = rbody, LayoutOrder = order2, Size = UDim2.new(1, 0, 0, h or size + 6), Text = text, FontFace = font, TextSize = size, TextColor3 = color or C.ink, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, ZIndex = 54 })
		end
		rline("TILL", F.print, 17, C.muted, 1)
		-- what the work paid (quality-scaled), not the menu price: a botched $63 job read as $63 earned (playtest r1)
		local paid = math.max(0, (result.cash or 0) - (result.tip or 0))
		local tipped = result.tip or 0
		local lines, lost = {}, result.lost or {}
		local lh = if pocket then math.clamp((if result.vip then 169 else 194) // math.max(1, #steps + #lost) - 2, 14, 25) else 44
		local function line(text: string, color: Color3?)
			local holder = Ui.frame({ Parent = rbody, LayoutOrder = 2 + #lines, Size = UDim2.new(1, 0, 0, lh), Visible = false, ZIndex = 54 })
			local service = Ui.text({ Parent = holder, Position = UDim2.fromOffset(lh + 6, 0), Size = UDim2.new(1, -lh - (if pocket then 56 else 76), 1, 0), Text = text, TextColor3 = color, TextSize = if pocket then 13 else 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 54 })
			local label = Ui.text({ Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.new(0, if pocket then 46 else 64, 1, if pocket then 0 else -8), Text = "", FontFace = F.key, TextColor3 = color, TextSize = if pocket then 17 else 21, TextXAlignment = if pocket then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center, ZIndex = 54 }, { Ui.corner(6) })
			if pocket then
				Ui.fitLabel(service)
				Ui.fitLabel(label)
			end
			table.insert(lines, { holder = holder, label = label })
			return lines[#lines]
		end
		for _, s in steps do
			local l = line((string.gsub(s.label, ":.*", "")))
			l.score = s.score
			picture(l.holder, s, lh - 4, UDim2.fromOffset(0, 2))
		end
		for _, l in lost do
			line(l.label, C.stamp).points = l.points
		end
		Ui.frame({ Parent = rbody, LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, BackgroundTransparency = 0.6, ZIndex = 54 })
		local payLine = rline("", F.till, if pocket then 17 else 22, nil, 51)
		payLine.AutoLocalize = false
		local tipLine = rline("", F.till, if pocket then 17 else 22, C.starInk, 52)
		tipLine.AutoLocalize = false
		Ui.fitLabel(tipLine)
		local vipLine = rline("", F.till, if pocket then 17 else 22, C.stamp, 53) -- the Daily VIP pays the lot again (server/Vip)
		vipLine.AutoLocalize = false
		Ui.fitLabel(vipLine)
		payLine.Visible, tipLine.Visible, vipLine.Visible = false, false, false
		if result.unpaid then
			rline(string.upper(result.unpaid), F.print, if pocket then 15 else 19, C.stamp, 55)
		end
		local balanceNow = data.cash or 0
		local gained = (result.cash or 0) + (if result.vipAway then 0 else result.vip or 0) -- (away: into their own salon's till)
		local balance = rline("= " .. Ui.money(math.max(0, balanceNow - gained)), F.till, if pocket then 23 else 34, C.tealLo, 60)
		if pocket then Ui.fitLabel(balance) end
		local banked = false

		local landed, since = false, 0 -- since: when it was hurried, then when it landed
		local function hurry() -- to the end of the show, at once
			if skip then
				return
			end
			skip, since = true, os.clock()
			for obj, anim in pending do
				anim.tween:Cancel()
				go(obj, 0, anim.goal)
			end
		end
		local function press() -- one key: to the end of the show, then on
			if not landed and not skip then
				hurry()
			elseif os.clock() - since > (if landed then 0.4 else 2) then -- (a press meant for SKIP must not go on; a show that broke must not hold them)
				api.close()
				H.onNext()
			end
		end

		-- buttons: pinned to the right edge (centre offsets fell off screen on viewports narrower than 16:9)
		local nextKey = Ui.key({
			Name = "Next", Parent = root, Size = if pocket then UDim2.fromOffset(260, 72) else UDim2.fromOffset(330, 86), AnchorPoint = Vector2.new(1, 1),
			Position = if pocket then UDim2.new(1, -16, 1, -100) else UDim2.new(1, -110, 0.5, 400), text = "SKIP ANIMATION", textSize = if pocket then 22 else 26, ZIndex = 70,
			onClick = press,
		})
		if not pocket then
			Ui.keycap(root, Ui.forPad(Enum.KeyCode.ButtonA, "SPACE"), UDim2.new(1, -98, 0.5, 340), 70, Vector2.new(0, 0.5), 70)
		end
		local saveKey = Ui.key({
			Parent = root, Size = if pocket then UDim2.fromOffset(180, 68) else UDim2.fromOffset(240, 62), AnchorPoint = Vector2.new(1, 1),
			Position = if pocket then UDim2.new(1, -56, 1, -18) else UDim2.new(1, -200, 0.5, 490), text = "SAVE COVER", textSize = if pocket then 17 else 20, variant = "paper", ZIndex = 70,
		})
		local saving = false
		local function saved(words: string) -- how it went, on the key itself; it can be pressed again
			saving = false
			saveKey.label.Text = words
		end
		saveKey.button.Activated:Connect(function()
			if saving then
				return
			end
			saving = true
			saveKey.label.Text = "SAVING..."
			local CaptureService = game:GetService("CaptureService")
			local taken, expired = false, false
			local function try(fn)
				local ok, err = pcall(fn)
				if not ok then
					warn("[HudCover] save failed:", err)
					saved("NOT SAVED. TRY AGAIN")
				end
				return ok
			end
			local asked = try(function()
				CaptureService:CaptureScreenshot(function(contentId)
					if expired then
						return
					end
					taken = true
					try(function()
						CaptureService:PromptSaveCapturesToGallery({ contentId }, function(results)
							local _, kept = next(results or {}) -- {[contentId] = they said yes}
							saved(if kept then "SAVED!" else "NOT SAVED. TRY AGAIN")
						end)
					end)
				end)
			end)
			if asked then
				task.delay(10, function() -- a screenshot that fails never calls back
					if not taken then
						expired = true
						saved("NOT SAVED. TRY AGAIN")
					end
				end)
			end
		end)

		Ui.pop(nextKey.button, 0.6, 0.2)
		Ui.pop(saveKey.button, 0.6, 0.28)

		local smoke = Ui.frame({ Parent = face, Size = UDim2.fromScale(1, 1), ZIndex = 61 })
		local function slam(mark, pitch, big)
			mark.Visible = true
			if skip then
				return
			end
			local scale = Ui.scaleOf(mark)
			scale.Scale = if big then 2.6 else 2.1
			local fall = if big then 0.18 else 0.12
			go(scale, fall, { Scale = 1 }, Ui.QUAD, Ui.IN)
			pause(fall)
			if skip then
				return
			end
			Ui.sfx("drop", if big then 0.9 else 0.6, pitch)
			cover.Position = REST + UDim2.fromOffset(0, (if big then 12 else 6) * K)
			go(cover, 0.13, { Position = REST }, Ui.BACK)
			local radius = (if big then 100 else 30) * K
			for i = 1, 8 do
				local angle = i * math.pi / 4
				local x, y = math.cos(angle) * radius, math.sin(angle) * radius
				local size = (if i % 2 == 0 then 1 else 0.7) * radius
				local puff = Ui.circle(smoke, size * 0.6, C.wax, mark.Position + UDim2.fromOffset(x * 0.8, y * 0.8), nil, 61)
				puff.BackgroundTransparency = 0.2
				Ui.tw(puff, 0.32, {
					Position = mark.Position + UDim2.fromOffset(1.7 * x, 1.4 * y - radius * 0.4),
					Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1,
				})
			end
			pause(if big then 0.33 else 0.09)
		end

		-- a double tap anywhere completes the sequence instantly; SPACE / ENTER / A press the key
		local twice = Ui.twice()
		table.insert(conns, UserInputService.InputBegan:Connect(function(input)
			if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
				return -- typing in the chat is no key press here
			end
			local kc = input.KeyCode
			if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or (kc == Enum.KeyCode.ButtonA and not GuiService.SelectedObject) then
				press()
				return
			end
			if not skip and input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Focus and twice() then
				hurry()
			end
		end))

		function api.setCash(cash)
			balanceNow = cash
			if banked then
				balance.Text = "= " .. Ui.money(cash)
			end
		end

		task.spawn(function()
			-- cover drops from above
			cover.Position = REST - UDim2.fromScale(0, 1.3)
			cover.Rotation = -12
			pause(0.15)
			go(cover, 0.55, { Position = REST, Rotation = 0 }, Ui.BACK)
			if not skip then
				Ui.sfx("drop", 0.7)
			end
			pause(0.55)
			-- ContentText is the localized, rendered copy. Always uncap the reveal
			-- in case a late cloud table changes the line during the animation.
			local function length(label)
				local n = 0
				for _ in (utf8.graphemes or utf8.codes)(label.ContentText or label.Text) do n += 1 end
				return n
			end
			local hn, qn = length(headline), length(quote)
			run(0.4, function(a)
				headline.MaxVisibleGraphemes = math.floor(a * hn + 0.5)
			end)
			headline.MaxVisibleGraphemes = -1
			pause(0.4)
			-- services one by one: count up, changing colour on the way; then what was taken off
			for i, l in lines do
				l.holder.Visible = true
				if l.points then
					l.label.Text = "-" .. l.points .. "%" -- (of the score, like the lines above: not money)
					if not skip then
						Ui.sfx("drop", 0.4)
					end
					pause(0.3)
					continue
				end
				run(0.4, function(a)
					local now = math.floor(a * l.score + 0.5)
					l.label.Text = now .. "%"
					if not pocket then
						l.label.BackgroundTransparency, l.label.BackgroundColor3 = 0, Ui.band(now)
					end
				end)
				if not skip then
					Ui.sfx("pick", 0.4, 0.9 + 0.06 * i)
				end
				pause(0.4)
				if not skip and l.score >= 80 then
					Ui.sfx("ding", 0.35, 1.2)
				end
			end
			for i, star in row do
				star.Visible = i > stars
			end
			for i = 1, #glints do
				slam(row[i], 0.9 + 0.1 * i, false)
			end
			for _, shine in glints do
				go(shine, 0.4, { Offset = Vector2.new(1, 0) }, Ui.LIN)
			end
			pause(0.4)
			slam(stamp, 0.72, true)
			smoke:Destroy()
			-- what they say about it
			quoteBox.Visible = true
			run(0.4, function(a)
				quote.MaxVisibleGraphemes = math.floor(a * qn + 0.5)
			end)
			quote.MaxVisibleGraphemes = -1
			pause(0.7)
			-- the pay, then the tip on its own: only for really good work (Orders.TIP_STARS), otherwise nothing is said about it
			payLine.Visible = true
			run(0.4, function(a)
				payLine.Text = Ui.format("Pay", "pay  %s", Ui.money(paid * a))
			end)
			if not skip then
				Ui.sfx("register", 0.6)
			end
			pause(0.55)
			if tipped > 0 then
				tipLine.Visible, tipLine.Text = true, Ui.format("Tip", "TIP  +%s", Ui.money(tipped))
				local event = SalonEvents.byId(result.event or "")
				if event and (result.eventTip or 0) > 0 then -- how much of it the day's event added
					tipLine.Text ..= "  (" .. Ui.translate(event.badge) .. " +" .. Ui.money(result.eventTip) .. ")"
				end
				tip.Visible = true
				tip.Size = UDim2.fromOffset(150 * K, 0)
				go(tip, 0.25, { Size = UDim2.fromOffset(150 * K, 90 * K) }, Ui.BACK)
				if not skip then
					Ui.sfx("ding", 0.8, 1.5)
				end
				pause(0.3)
			end
			if result.vip then
				vipLine.Visible, vipLine.Text = true, Ui.format("VipPay", "VIP PAYS 2x  +%s", Ui.money(result.vip))
				Ui.pop(vipLine, 0.7)
				if not skip then
					Ui.sfx("register", 0.8, 1.2)
				end
				pause(0.5)
			end
			local from = math.max(0, balanceNow - gained)
			run(0.4, function(a)
				balance.Text = "= " .. Ui.money(from + (balanceNow - from) * a)
			end)
			banked = true
			landed, since = true, os.clock()
			nextKey.label.Text = if H.last() then "CLOSE UP" else "NEXT CUSTOMER"
			Ui.beckon(nextKey)
			table.clear(pending)
			PadFocus.menu(root, nil, nextKey.button)
		end)
	end

	function api.destroy()
		if root then
			root:Destroy()
			root = nil
		end
		for _, c in conns do
			c:Disconnect()
		end
		api.open = false
	end

	return api
end

return Cover
