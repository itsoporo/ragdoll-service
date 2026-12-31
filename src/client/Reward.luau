-- Reward: something they have just won pops up like a bubble, flies to where it is kept (a card or a wallet at the top right) and is gone in a
-- ring that grows out of it. Used for the minigame's stamps (client/HudAfter); coins and gifts can go the same way.
-- Positions are middles, in the px of `parent`: a frame over everything, without a list in it, that lives as long as the show may last. Once that
-- frame is destroyed nothing more happens or sounds. Reduced Motion: no flight, only the sound and a ring that stands there for a moment.
-- Reward.collect does all of it for coins, stamps and gifts, over whatever screen is up: only say what, from where and how much.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Art = require(script.Parent:WaitForChild("HudArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Reward = {}

local MID = Vector2.new(0.5, 0.5)
local FLIGHT = 0.6
Reward.GAP = 0.45 -- seconds between two of them

-- It is there: a bubble. i = 1, 2, 3...: each a little higher.
function Reward.pop(icon: GuiObject, i: number)
	icon.Visible = true
	Ui.pop(icon, 0.2)
	Ui.sfx("pop_2", 0.8, 0.8 + 0.12 * math.min(i, 8))
end

-- The chime and the ring at the place it went to. over = that card, which gives a little jump.
function Reward.ring(parent: Instance, at: UDim2, i: number, over: GuiObject?)
	local up = math.min(i, 8)
	Ui.sfx("ding", 0.6, 1.1 + 0.1 * up)
	Ui.sfx("tooth_sparkle", 0.4, 1 + 0.08 * up)
	if over then
		Ui.pop(over, 1.25)
	end
	local line = Ui.stroke(7, Ui.C.star)
	local halo = Ui.frame({ Name = "Halo", Parent = parent, AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(60, 60), ZIndex = 9 }, { Ui.corner(UDim.new(0.5, 0)), line })
	if GuiService.ReducedMotionEnabled then
		halo.Size, line.Thickness = UDim2.fromOffset(130, 130), 4
		task.delay(0.8, halo.Destroy, halo)
		return
	end
	Ui.run(0.55, Ui.QUAD, Ui.OUT, function(a)
		halo.Size, line.Thickness, line.Transparency = UDim2.fromOffset(60 + 150 * a, 60 + 150 * a), 7 - 5 * a, a
		if a >= 1 then
			halo:Destroy()
		end
	end)
end

-- Copies of `icons` go to `to`, one after another, the first after `wait` seconds; the icons themselves stay where they are.
-- gap = seconds between two (Reward.GAP).
-- icons = {{icon = GuiObject, at = UDim2}}, over = the card at `to`, land(i) = the i-th has arrived (add it to the number there).
function Reward.fly(parent: Instance, icons, to: UDim2, over: GuiObject?, wait: number, land: (number) -> (), gap: number?)
	local function arrive(i)
		if parent.Parent then
			land(i)
			Reward.ring(parent, to, i, over)
		end
	end
	for i, c in icons do
		task.delay(wait + (gap or Reward.GAP) * (i - 1), function()
			if not parent.Parent then
				return
			elseif GuiService.ReducedMotionEnabled then
				arrive(i)
				return
			end
			local flyer = c.icon:Clone()
			flyer.Name, flyer.AnchorPoint, flyer.ZIndex, flyer.Parent = "Flyer", MID, 10, parent
			local size = Ui.scaleOf(flyer)
			Ui.sfx("whoosh", 0.3, 1.3 + 0.1 * math.min(i, 5))
			Ui.run(FLIGHT, Ui.QUAD, Ui.IN, function(a)
				if a >= 1 then
					flyer:Destroy()
					arrive(i)
					return
				end
				flyer.Position = c.at:Lerp(to, a) + UDim2.fromOffset(0, 70 * math.sin(math.pi * a)) -- down first, then up in a curve
				flyer.Rotation, size.Scale = 30 * a, 1.1 - 0.65 * a
			end)
		end)
	end
end

----------------------------------------------------------------------------------------------------
Reward.till = nil :: number? -- the cash in their own till (client/HUD keeps it): with it the wallet counts up to that, without it "+$20"
local gui: ScreenGui? = nil
local scale: UIScale
local wallets = {} -- [kind] = {card, label, n, till, users}: one for each kind on its way

local function picture(parent: Instance, kind: string)
	for i, name in if kind == "gift" then { "gift_grand", "gift_grand_lid" } else { kind } do
		Art.put({ Parent = parent, Size = UDim2.fromScale(1, 1), ZIndex = 10 + i }, name)
	end
end

local function write(w, kind: string)
	w.label.Text = if w.till then Ui.money(w.n) elseif kind == "coin" then "+" .. Ui.money(w.n) else "+" .. w.n
end

-- The wallet they fly to: over the HUD's own while that shows, else in the top right corner. A second kind stands under the first.
local function wallet(kind: string, amount: number, room: Vector2)
	local w = wallets[kind]
	if w then
		w.users += 1
		return w
	end
	local row = 0
	for _, other in wallets do
		row = math.max(row, other.row + 1)
	end
	local right, y = room.X - 16, 44
	local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("SalonHUD")
	local own = hud and hud.Enabled and hud:FindFirstChild("Wallet", true)
	if own and own.Visible and own.AbsoluteSize.X > 0 then
		local at = own.AbsolutePosition - (gui :: ScreenGui).AbsolutePosition
		right = math.clamp((at.X + own.AbsoluteSize.X) / scale.Scale, 200, room.X - 4)
		y = math.clamp((at.Y + own.AbsoluteSize.Y / 2) / scale.Scale, 34, room.Y / 2)
	end
	y += row * 70
	local till = kind == "coin" and Reward.till or nil
	local card = Ui.frame({ Name = "Wallet_" .. kind, Parent = gui, AnchorPoint = MID, Position = UDim2.fromOffset(right - 92, y), Size = UDim2.fromOffset(184, 60), BackgroundColor3 = Ui.C.ink, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4, Ui.C.star) })
	picture(Ui.frame({ Parent = card, AnchorPoint = MID, Position = UDim2.fromOffset(34, 30), Size = UDim2.fromOffset(46, 46), ZIndex = 6 }), kind)
	local label = Ui.fitLabel(Ui.comic({ Parent = card, AutoLocalize = false, Position = UDim2.fromOffset(62, 6), Size = UDim2.fromOffset(110, 48), Text = "", TextSize = 32, ZIndex = 6 }, 3))
	w = { card = card, label = label, row = row, till = till, n = if till then math.max(0, till - amount) else 0, users = 1, to = card.Position + UDim2.fromOffset(-58, 0) }
	wallets[kind] = w
	write(w, kind)
	Ui.pop(card, 0.3)
	return w
end

-- They won something and it goes to their wallet. Never waits, never takes a press, and tidies up after itself.
-- kind = "coin", "stamp" or "gift" (or any picture of client/HudArt), from = what it comes out of (or a camera point: ViewportSize, WorldToViewportPoint), amount = how much.
-- o = {screen = once this is destroyed the show is over, draw(frame) = its own picture instead}
function Reward.collect(kind: string, from: GuiObject | Vector2, amount: number?, o: { screen: Instance?, draw: ((Frame) -> ())? }?)
	local opts, calm = o or {}, GuiService.ReducedMotionEnabled
	local much = math.max(1, math.round(amount or 1))
	if not gui or not gui.Parent then
		gui = Ui.new("ScreenGui", { Name = "SalonReward", ResetOnSpawn = false, DisplayOrder = 30, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
		scale = Ui.scaleOf(gui :: any)
	end
	local screen = gui :: ScreenGui
	local size = screen.AbsoluteSize
	scale.Scale = math.clamp(math.min(size.X / 1440, size.Y / 810), 0.6, 1.2)
	local room = size / scale.Scale
	local middle = if typeof(from) == "Vector2" then from - GuiService:GetGuiInset() else from.AbsolutePosition + from.AbsoluteSize / 2
	middle = (middle - screen.AbsolutePosition) / scale.Scale
	local w = wallet(kind, much, room)
	local layer = Ui.frame({ Name = "Flight", Parent = screen, Size = UDim2.fromOffset(room.X, room.Y), ZIndex = 8 })
	local over = false
	local function finish(rest: number)
		if over then
			return
		end
		over = true
		w.users -= 1
		if w.users == 0 and w.till and Reward.till then
			w.n = Reward.till
			write(w, kind)
		end
		task.delay(rest, function()
			layer:Destroy()
			if w.users == 0 and wallets[kind] == w then
				wallets[kind] = nil
				w.card:Destroy()
			end
		end)
	end
	if opts.screen then
		opts.screen.Destroying:Connect(function()
			finish(0)
			layer:Destroy()
		end)
	end
	local n = if calm then 1 elseif kind == "coin" then math.clamp(math.ceil(much / 10), 3, 8) else math.min(much, 5)
	local gap = if kind == "coin" then 0.13 else 0.3
	local first = 0.45 + 0.08 * n -- all of them are there, and seen
	local icons = {}
	for i = 1, n do
		local r = 34 * math.sqrt(i - 1)
		local at = UDim2.fromOffset(middle.X + r * math.cos(i * 2.4), middle.Y + r * math.sin(i * 2.4))
		local icon = Ui.frame({ Name = "Icon", Parent = layer, AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(72, 72), Visible = false, ZIndex = 7 })
		if opts.draw then
			opts.draw(icon)
		else
			picture(icon, kind)
		end
		icons[i] = { icon = icon, at = at }
		if not calm then
			task.delay(0.08 * (i - 1), function()
				if icon.Parent and layer.Parent then
					Reward.pop(icon, i)
				end
			end)
			task.delay(first + gap * (i - 1) + 0.05, icon.Destroy, icon) -- (its copy is off)
		end
	end
	Reward.fly(layer, icons, w.to, w.card, if calm then 0.1 else first, function(i)
		w.n += much * i // n - much * (i - 1) // n
		write(w, kind)
		if i == n then
			finish(1.1)
		end
	end, gap)
end

return Reward
