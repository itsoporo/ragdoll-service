-- HudCover: results as the cover of GLOSSIP (UI_SPEC 6.16): cover photo and "before" polaroid (ViewportFrames),
-- headline, pull-quote, cover lines, star sticker, tip flag, plus the till receipt and NEXT CUSTOMER / SAVE COVER.
-- The review is told in this order: a percentage per service, the total, what they say, the pay, and a tip if there is one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")

local Orders = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Orders"))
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
			frozenSkin = frozenSkin or MeshBuilder.freeze(tex)
			tex = frozenSkin or tex
			d.TextureContent = tex
		end
		if d.MeshContent.SourceType == Enum.ContentSourceType.Object then
			local done, err = pcall(function()
				local centre = (d.MeshContent.Object :: any):GetCenter()
				local mesh = MeshBuilder.freeze(d.MeshContent)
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

-- H: {gui, pocket, profile(), onNext()}
function Cover.new(H)
	local pocket = H.pocket
	local api = { open = false }
	local root, conns = nil, {}
	local skip = false

	local function go(obj, t, goal, style, dir)
		if skip then
			for k, v in goal do
				obj[k] = v
			end
		else
			Ui.tw(obj, t, goal, style, dir)
		end
	end
	local function pause(t)
		local t0 = os.clock()
		while not skip and os.clock() - t0 < t do
			task.wait()
		end
	end
	local function run(t, fn)
		Ui.run(if skip then 0 else t, Ui.QUAD, Ui.OUT, fn)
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

		root = Ui.frame({ Name = "Results", Parent = H.gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 50 }) -- dims the HUD under the buttons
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
		T({ Position = UDim2.fromOffset(0, 18 * K), Size = UDim2.new(1, 0, 0, 20 * K), Text = string.format(if pocket then "No. %d" else "THE SALON EVERYONE'S TALKING ABOUT · No. %d", data.served or 0), FontFace = F.till, TextSize = 17, TextColor3 = C.ink })
		-- TextSize stops at 100: the rest of the masthead's size is a UIScale (drawn at full resolution all the same)
		local mast = T({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36 * K), Size = UDim2.new(1 / 1.6, 0, 0, 100 * K), Text = "GLOSSIP", FontFace = F.mast, TextSize = 98, TextColor3 = C.paper, ZIndex = 54 }, { Ui.outline(2) })
		Ui.scaleOf(mast).Scale = 1.6
		-- headline
		local headText = if result.headline then result.headline elseif scandal then "SALON\nDISASTER" elseif style then first .. "'S\nSHOCK\n" .. string.upper(style) else first .. "'S\nGLOW-UP"
		local headline = T({
			Position = UDim2.fromOffset(28 * K, 200 * K), Size = UDim2.fromOffset(420 * K, 190 * K), Text = headText, FontFace = F.print, TextSize = 52,
			TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.92, MaxVisibleGraphemes = 0,
		})
		Ui.outline(math.max(1.5, 3 * K)).Parent = headline
		-- pull-quote: across the cape, never the face; a long one takes two lines, clear of the TIP slip
		local quoteBox = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(34 * K, 886 * K), Size = UDim2.fromOffset(0, 40 * K), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.paper, ZIndex = 61 }, {
			Ui.stroke(math.max(2, 3 * K)), Ui.pad(math.floor(12 * K), 0),
		})
		quoteBox.Visible = false
		local said = result.line or Orders.LINES[stars][1] -- the same words as in the salon
		local quote = T({ Parent = quoteBox, Size = UDim2.fromOffset(0, 40 * K), AutomaticSize = Enum.AutomaticSize.XY, TextWrapped = true, Text = "“" .. said .. "”", FontFace = F.gloss, TextSize = 21, ZIndex = 62, MaxVisibleGraphemes = 0 })
		Ui.new("UISizeConstraint", { Parent = quote, MaxSize = Vector2.new(420 * K, math.huge) })
		-- one line per service, revealed and counted up one by one: {holder, label, box?, score}
		local steps = table.clone(result.steps or {})
		if result.wait then
			table.insert(steps, { label = "Speed", score = result.wait, kind = "speed" })
		end
		local function picture(parent, s, px, pos)
			if s.kind == "speed" then -- the patience candle, burned down as far as the score says
				Ui.candle(parent, px * 0.5, px, pos + UDim2.fromOffset(px * 0.25, 0), nil, 64).set(s.score / 100, true)
			elseif s.kind then
				Shop.icon(parent, s, px, pos, 64)
			end
		end
		-- cover lines (desktop only; phone puts them on the receipt)
		local coverLines = {}
		if not pocket then
			local y = 420
			for _, s in steps do
				-- a paper strip with the score on its band colour, sliding out from the right edge
				local holder = Ui.frame({ Parent = face, Position = UDim2.fromOffset(412, y), Size = UDim2.fromOffset(212, 44), BackgroundColor3 = C.paper, Visible = false, ZIndex = 62 }, { Ui.stroke(3) })
				picture(holder, s, 38, UDim2.fromOffset(4, 3))
				T({ Parent = holder, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -112, 1, 0), Text = string.upper((string.gsub(s.label, ":.*", ""))), FontFace = F.print, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 63 })
				local box = Ui.frame({ Parent = holder, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 62, 1, 0), BackgroundColor3 = Ui.band(0), ZIndex = 63 })
				local label = T({ Parent = box, Size = UDim2.fromScale(1, 1), Text = "0%", FontFace = F.key, TextSize = 21, ZIndex = 64 })
				table.insert(coverLines, { holder = holder, label = label, box = box, score = s.score })
				y += 50
				if y > 820 then
					break
				end
			end
		end
		-- star sticker
		local bad = (result.total or 0) < 40
		local sticker = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(470 * K, 290 * K), Size = UDim2.fromOffset(170 * K, 170 * K), ZIndex = 63, Visible = false })
		Ui.burst(sticker, math.floor(170 * K), if bad then C.steel else C.note, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 63)
		local starRow = T({ Parent = sticker, Position = UDim2.fromScale(0, 0.22), Size = UDim2.new(1, 0, 0, 24 * K), Text = "", FontFace = F.key, TextSize = 22, RichText = true, ZIndex = 68 })
		local total = T({ Parent = sticker, Position = UDim2.fromScale(0, 0.36), Size = UDim2.new(1, 0, 0, 50 * K), Text = "0%", FontFace = F.print, TextSize = 44, ZIndex = 68 })
		T({ Parent = sticker, Position = UDim2.fromScale(0, 0.64), Size = UDim2.new(1, 0, 0, 16 * K), Text = "TOTAL", FontFace = F.print, TextSize = 16, ZIndex = 68 })
		local stickerScale = Ui.scaleOf(sticker)
		-- before polaroid
		local pol = Ui.frame({ Parent = face, Position = UDim2.fromOffset(40 * K, 640 * K), Size = UDim2.fromOffset(150 * K, 180 * K), BackgroundColor3 = C.white, ZIndex = 64 }, { Ui.stroke(math.max(2, 3 * K)) })
		local polPhoto = Ui.frame({ Parent = pol, Position = UDim2.fromOffset(10 * K, 10 * K), Size = UDim2.new(1, -20 * K, 1, -50 * K), BackgroundColor3 = Color3.fromRGB(122, 136, 178), ZIndex = 64 }, { Ui.stroke(math.max(1, 2 * K)) })
		local before = data.before or {}
		photo(polPhoto, before.model, 65, true)
		T({ Parent = pol, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6 * K), Size = UDim2.new(1, 0, 0, 30 * K), Text = "before", FontFace = F.pen, TextSize = 26, ZIndex = 66 })
		-- tip flag
		local tip = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2 * K, 1, -18 * K), Size = UDim2.fromOffset(150 * K, 0), BackgroundColor3 = C.paper, ZIndex = 66, ClipsDescendants = false }, { Ui.stroke(math.max(2, 3 * K)) })
		T({ Parent = tip, Position = UDim2.fromOffset(0, 5 * K), Size = UDim2.new(1, 0, 0, 18 * K), Text = "TIP", FontFace = F.print, TextSize = 17, ZIndex = 67 })
		T({ Parent = tip, Position = UDim2.fromOffset(0, 32 * K), Size = UDim2.new(1, 0, 0, 48 * K), Text = Ui.money(result.tip or 0), FontFace = F.till, TextSize = 38, ZIndex = 67 })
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
		local rw = if pocket then 196 else 284
		local receipt, rface = Ui.card({ Parent = root, Position = if pocket then UDim2.fromOffset(12, 30) else UDim2.fromOffset(160, 90), Size = UDim2.fromOffset(rw, 0), auto = true, shadow = if pocket then 4 else 6, ZIndex = 52 })
		Ui.scallops(receipt, rw, if pocket then 18 else 22)
		local rbody = Ui.frame({ Parent = rface, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 53 }, { Ui.list(2), Ui.pad(14, 12, 14, 18) })
		local function rline(text, font, size, color, order2, h)
			return Ui.text({ Parent = rbody, LayoutOrder = order2, Size = UDim2.new(1, 0, 0, h or size + 6), Text = text, FontFace = font, TextSize = size, TextColor3 = color or C.ink, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, ZIndex = 54 })
		end
		rline("TILL", F.print, 17, C.muted, 1)
		-- what the work paid (quality-scaled), not the menu price: a botched $63 job read as $63 earned (playtest r1)
		local paid = math.max(0, (result.cash or 0) - (result.tip or 0))
		local tipped = result.tip or 0
		if pocket then
			for i, s in steps do
				local holder = Ui.frame({ Parent = rbody, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, if #steps > 6 then 21 else 25), Visible = false, ZIndex = 54 })
				picture(holder, s, if #steps > 6 then 19 else 23, UDim2.new())
				Ui.text({ Parent = holder, Position = UDim2.fromOffset(29, 0), Size = UDim2.new(1, -74, 1, 0), Text = (string.gsub(s.label, ":.*", "")), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 54 })
				local label = Ui.text({ Parent = holder, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 46, 1, 0), Text = "0%", FontFace = F.key, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 54 })
				table.insert(coverLines, { holder = holder, label = label, score = s.score })
			end
			Ui.frame({ Parent = rbody, LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, BackgroundTransparency = 0.6, ZIndex = 54 })
		end
		local payLine = rline("", F.till, if pocket then 17 else 22, nil, 51)
		local tipLine = rline("", F.till, if pocket then 17 else 22, C.starInk, 52)
		payLine.Visible, tipLine.Visible = false, false
		if result.unpaid then
			rline(string.upper(result.unpaid), F.print, if pocket then 15 else 19, C.stamp, 55)
		end
		local balanceNow = data.cash or 0
		local balance = rline("= " .. Ui.money(math.max(0, balanceNow - (result.cash or 0))), F.till, if pocket then 30 else 34, C.tealLo, 60)
		local banked = false

		-- buttons: pinned to the right edge (centre offsets fell off screen on viewports narrower than 16:9)
		Ui.key({
			Parent = root, Size = if pocket then UDim2.fromOffset(260, 72) else UDim2.fromOffset(330, 86), AnchorPoint = Vector2.new(1, 1),
			Position = if pocket then UDim2.new(1, -16, 1, -84) else UDim2.new(1, -110, 0.5, 400), text = "NEXT CUSTOMER", textSize = if pocket then 22 else 26, ZIndex = 70,
			onClick = function()
				api.close()
				H.onNext()
			end,
		})
		if not pocket then
			Ui.keycap(root, "SPACE", UDim2.new(1, -98, 0.5, 340), 70, Vector2.new(0, 0.5), 70)
		end
		local saveKey = Ui.key({
			Parent = root, Size = if pocket then UDim2.fromOffset(180, 52) else UDim2.fromOffset(240, 62), AnchorPoint = Vector2.new(1, 1),
			Position = if pocket then UDim2.new(1, -56, 1, -18) else UDim2.new(1, -200, 0.5, 490), text = "SAVE COVER", textSize = if pocket then 17 else 20, variant = "paper", ZIndex = 70,
		})
		saveKey.button.Activated:Connect(function()
			local CaptureService = game:GetService("CaptureService")
			pcall(function()
				CaptureService:CaptureScreenshot(function(contentId)
					pcall(function()
						CaptureService:PromptSaveCapturesToGallery({ contentId }, function() end)
					end)
				end)
			end)
		end)

		-- any input completes the sequence instantly; SPACE / ENTER / A also mean NEXT once it has landed
		local landed = false
		table.insert(conns, UserInputService.InputBegan:Connect(function(input)
			local kc = input.KeyCode
			if landed and (kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.ButtonA) then
				api.close()
				H.onNext()
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Focus then
				skip = true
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
			Ui.sfx("drop", 0.7)
			pause(0.55)
			local hn, qn = utf8.len(headline.Text) or #headline.Text, utf8.len(quote.Text) or #quote.Text
			run(0.4, function(a)
				headline.MaxVisibleGraphemes = math.floor(a * hn + 0.5)
			end)
			pause(0.4)
			-- services one by one: slide in, count up, change colour on the way
			for i, cl in coverLines do
				local pos = cl.holder.Position
				cl.holder.Position = pos + UDim2.fromOffset(16, 0)
				cl.holder.Visible = true
				go(cl.holder, 0.15, { Position = pos })
				run(0.4, function(a)
					local now = math.floor(a * cl.score + 0.5)
					cl.label.Text = now .. "%"
					if cl.box then
						cl.box.BackgroundColor3 = Ui.band(now)
					end
				end)
				if not skip then
					Ui.sfx("pick", 0.4, 0.9 + 0.06 * i)
				end
				pause(0.4)
				if not skip and cl.score >= 80 then
					Ui.sfx("ding", 0.35, 1.2)
				end
			end
			-- star sticker stamps in, stars fill one by one, TOTAL counts up
			sticker.Visible = true
			stickerScale.Scale = 2
			go(stickerScale, 0.18, { Scale = 1 }, Ui.QUAD, Ui.IN)
			pause(0.18)
			local totalN = result.total or 0
			run(0.6, function(a)
				total.Text = math.floor(a * totalN + 0.5) .. "%"
			end)
			local ink, empty = C.ink:ToHex(), C.muted:ToHex()
			for i = 0, 5 do
				local filled = math.min(i, stars)
				starRow.Text = string.format('<font color="#%s">%s</font><font color="#%s">%s</font>', ink, string.rep("★", filled), empty, string.rep("☆", 5 - filled))
				if i >= 1 and i <= stars and not skip then
					Ui.sfx("ding", 0.5, 1 + 0.06 * i)
				end
				if i < 5 then
					pause(0.12)
				end
			end
			-- what they say about it
			quoteBox.Visible = true
			run(0.4, function(a)
				quote.MaxVisibleGraphemes = math.floor(a * qn + 0.5)
			end)
			pause(0.7)
			-- the pay, then the tip on its own: only for really good work (Orders.TIP_STARS), otherwise nothing is said about it
			payLine.Visible = true
			run(0.4, function(a)
				payLine.Text = "pay  " .. Ui.money(paid * a)
			end)
			if not skip then
				Ui.sfx("register", 0.6)
			end
			pause(0.55)
			if tipped > 0 then
				tipLine.Visible, tipLine.Text = true, "TIP  +" .. Ui.money(tipped)
				tip.Visible = true
				tip.Size = UDim2.fromOffset(150 * K, 0)
				go(tip, 0.25, { Size = UDim2.fromOffset(150 * K, 90 * K) }, Ui.BACK)
				Ui.sfx("ding", 0.8, 1.5)
				pause(0.3)
			end
			local from = math.max(0, balanceNow - (result.cash or 0))
			run(0.4, function(a)
				balance.Text = "= " .. Ui.money(from + (balanceNow - from) * a)
			end)
			banked = true
			landed = true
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
