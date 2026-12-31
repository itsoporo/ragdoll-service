"""The proposed changes as source edits, applied in memory only (src/ is never written). {file: [(old, new)]}"""
import re

CUT = "\0cut"      # drop the whole line holding the text
EDITS = {
    "HudSlip": [                                                       # 1 ticket
        ('"Tap it to ring the bell!" else "Click it to ring the bell! Or press F."', '"Ring it!" else "F to ring"'),
        ('"Tap to empty your hand!" else "Click it to empty your hand! Or press G."', '"Let go!" else "G to drop"'),
        ('"Tap it! Or tap TOOLS." else "Click it to grab the tool! Or press Q."', '"Tap it!" else "Click to grab"'),
        ('restBox.Visible = restText.Text ~= "" and not folded', 'restBox.Visible = false'),
    ],
    "TouchKeys": [                                                     # 2 phone keys
        ('Text = "Hold head"', 'Text = "HEAD"'), ('Text = "Hold hair"', 'Text = "HAIR"'), ('Text = "Tools"', 'Text = "TOOLS"'),
        ('else "Rewind"\n', 'else ""\n'), ('Name = "Rewind", Text = "Rewind", Visible = false, BackgroundColor3 = Color3.fromRGB(110, 230, 150)', 'Name = "Rewind", Text = "", Visible = false'),
        ('Phone.key(rewindBtn, 3, 2)\n', 'Phone.key(rewindBtn, 3, 2)\nArt.put({ Parent = rewindBtn, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), ZIndex = 9 }, "turnleft", function() end)\n'),
        ('steadyBtn.Text = if holding then "Let go" else "Hold head"', 'steadyBtn.BackgroundColor3 = if holding then Ui.C.star else Ui.C.white'),
        ('fringeBtn.Text = if hair then "Let go" else "Hold hair"', 'fringeBtn.BackgroundColor3 = if hair then Ui.C.star else Ui.C.white'),
        ('else "Tools"\n', 'else "TOOLS"\n'),
    ],
    "HUD": [
        ("Do a fair share of the work on a customer to ring for them.", "Help out first!"),
        # 10 cheat sheet
        ('{ { "W", "S" }, "high / low" }, { { "Q" }, "tools" }, { { "RMB" }, "zoom spot" }, { { "R" }, "swap hands" }, { { "H" }, "hold head" }, { { "." }, "signs" }, { { "1-5" }, "level", "guard" }', '{ { "W", "S" }, "up / down" }, { { "RMB" }, "zoom" }, { { "H" }, "hold head" }'),
        ('{ { "A", "D" }, "walk round" }', '{ { "A", "D" }, "turn" }'),
        ("under the chin? aim there, right click", CUT), ('Text = "cheat sheet"', CUT),
    ],
    "HudShop": [                                                       # 3 catalogue, 4 truck
        ('return Ui.format("DecorTip", "+$%d TIP at 4+ stars", u.decor.tip)', 'return "+$" .. u.decor.tip .. " tips"'),
        ('return Ui.translate(Config.gearLine(u.gear))', 'return (Config.gearLine(u.gear):gsub(", was .*", ""):gsub(" at 4%+ stars", "s"):lower())'),
        ('return Ui.translate(Repairs.LINE)', 'return "+1% patience"'),
        ('if #what == 0 and svc then Ui.format("Orders", "+ %s orders", Ui.translate(string.upper(u.name)))', 'if #what == 0 and svc then (if u.extra then "" else "New haircut")'),
        ('line ..= (sep or " · ") .. Ui.translate("Earn more money!")', 'line = "New job!"'),
        ('"+ " .. table.concat(what, ", ")', '(if u.tools[1] and table.find(Config.LADDERS.cut, u.tools[1]) and u.price > 0 then "Faster cuts" else "")'),
        ('"SERVICE UPGRADE!" else "NEW SERVICE!"', '"BETTER!" else "NEW!"'),
        ("px * (if upgrade then 9 else 8)", "px * (if upgrade then 6 else 4)"),
        ('Ui.format("Number", "No. %d", it.no)', '""'),
        ("Position = UDim2.fromOffset(144, 26), Size = UDim2.fromOffset(w - 330, 40)", "Position = UDim2.fromOffset(144, 30), Size = UDim2.fromOffset(w - 330, 40)"),
        ("Position = UDim2.fromOffset(144, 68), Size", "Visible = it.u.franchise or it.u.stone or false, Position = UDim2.fromOffset(144, 68), Size"),
        ("Position = UDim2.fromOffset(144, 120 + more)", "Position = UDim2.fromOffset(144, 74 + more)"),
        ("Text = laterText(it, kind), TextSize = 18", 'Text = if kind == "next" then "on the truck" else "", TextSize = 18'),
        ("Text = laterText(it, kind), TextSize = 17", 'Text = if kind == "next" then "on the truck" else "", TextSize = 17'),
        ('Text = "IN YOUR SALON"', 'Text = "OWNED"'),
        ('Ui.format("Supply", "%s PROFESSIONAL BEAUTY SUPPLY", "FLOPPY & CO.")', '""'),
        ('"Winter issue · Prices good while your hands are floppy"', '""'),
        ('Ui.translate(sec.name) .. ", " .. Ui.translate(sec.line)', "Ui.translate(sec.name)"),
        ('"ORDER FORM · account"', '""'), ('"p. %d · turn the page"', '"%d"'), ('"%d / %d · swipe the page"', '"%d / %d"'),
        ('Ui.format("Section", "No. %d · %s", it.no, Ui.translate(sec.name))', "Ui.translate(sec.name)"),
        ("Position = UDim2.fromOffset(184, 118), Size", "Visible = it.u.franchise or it.u.stone or false, Position = UDim2.fromOffset(184, 118), Size"),
        ("else 184), Size = UDim2.fromOffset(330, 36)", "else 122), Size = UDim2.fromOffset(330, 36)"),
        ('FontFace = F.key, TextSize = 13, TextColo', 'FontFace = F.key, TextSize = 20, TextColo'),
    ],
    "HudDay": [("Pick either one. The other stays for later.", "")],
    "HudLobby": [
        # 5 invite
        ('"OR SHARE YOUR SALON CODE"', '"YOUR CODE"'),
        ('if s.code and not s.code.anywhere then "Same server only. You approve each guest." else "New codes replace old ones. You approve each guest."', '""'),
        ('Ui.translate(m.name) .. "  ·  " .. Ui.translate(m.about)', 'if m.id == "compete" then "COMPETE: a chair each" else "CO-OP: same customer"'),
        ('"Watch another stylist on this server."', '""'), ('"STOP PLAYING TOGETHER"', '"END CO-OP"'), ('"Stylists  ·  %s"', '"%s"'),
        # 6 join
        ('"Enter your friend\'s code."', '"Friend\'s code"'), ('"The host approves your request."', '""'), ('"REQUEST TO JOIN"', '"JOIN"'),
        ('words(note, "How it works"', CUT), ("Your friend finds the code behind their INVITE key", CUT),
        ('"You play on your friend\'s save: co-op money goes to their till. Your own salons stay as they are.", 26, 184, 456, 110, 26)', '"Money goes to your friend. Your salons are safe.", 26, 100, 456, 110, 34)'),
        # 7 saves
        ('"These saves are for playing with friends. Playing alone? Press SOLO at the top!"', '""'),
        ('"These saves are for playing alone. Playing with friends? Press CO-OP at the top!"', '""'),
        ('"DELETE", x + 12, 492 - lift, 216, 52 + lift', '"", x + 80, 492 - lift, 80, 52 + lift'),
        ("\n\t\t\tbin.button.ZIndex = 6", '\n\t\t\tfor _, f in { { 0, -12, 26, 4 }, { 0, -16, 10, 4 }, { 0, 3, 20, 22 } } do Ui.frame({ Parent = bin.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, f[1], 0.5, f[2]), Size = UDim2.fromOffset(f[3], f[4]), BackgroundColor3 = C.paper, ZIndex = 12 }, { Ui.corner(2), Ui.stroke(2) }) end\n\t\t\tbin.button.ZIndex = 6'),
        ('else "Empty slot"', 'else ""'),
    ],
    "MetaUI": [                                                        # 8 book
        ('"Daily goals  (new in " .. clock(86400 - now % 86400) .. ")"', '"TODAY  ·  " .. clock(86400 - now % 86400):match("%d+h")'),
        ('"Weekly goals  (reset Monday)"', '"THIS WEEK"'),
        ('string.format("Streak: %d day%s (best %d). Finish all daily goals each day to keep it; +$%d per streak day.",\n		s, if s == 1 then "" else "s", m.streak.best, MC.STREAK_BONUS)', 'string.format("Streak %d  ·  finish all 3 for +$%d", s, MC.STREAK_BONUS)'),
        ("Empty frames. Follow a regular's story to the big day and the cover hangs here.", "No covers yet"),
        ('"%s  %d/%d  (gold %d)", page.name, got, #page.entries, gold', '"%s  %d/%d", page.name, got, #page.entries'),
        ('Ui.format("Reward", "%s %s: $%d + %s", if m.paid[page.id .. level] then "✓" else "→", label, r.cash, Ui.translate(it and it.name or r.item))', '(if level == 1 then "All: " else "All gold: ") .. "$" .. r.cash .. " + " .. Ui.translate(it and it.name or r.item)'),
        ('"One wrist piece and one ring at a time, on the hand you like. A hand chain or mitt takes both places."', '"One wrist piece, one ring"'),
        ('"Jewelry Box: a ring and a wrist piece on each hand."', '"Both hands!"'), ('"Jewelry Box: fill both hands"', '"Wear on both hands"'),
    ],
    "HudTitle": [                                                      # 9 before you open
        ('"BEFORE YOU OPEN"', '"GROSS BITS"'),
        ("Skin care gets close-up. Switch off anything you would rather not see.", ""),
        ('"Keeps pimple orders from customers."', '""'), ('"nose dots, strips, skin vacuum"', '""'),
        ('"You can change this any time in the House Rules."', '""'), ('58 + i * 70 else 82 + i * 78', '12 + i * 70 else 20 + i * 78'), ("UDim2.fromOffset(500, if H.pocket then 368 else 440)", "UDim2.fromOffset(500, if H.pocket then 300 else 340)"),
        ('"Pimple popping"', '"Pimples"'), ('"Pore cleaning"', '"Pores"'), ('"OPEN THE SALON"', '"OPEN"'),
    ],
    "HudCash": [
        ('"Extra cash per Robux compared with the Tip Jar. You can also earn cash by playing."', '""'), ('"BASE RATE"', '""'), ('"SEND A GIFT"', '"GIFT"'), ('"STARTER PACK"', '"STARTER"'),
    ],
}


def patch(name, text):
    for old, new in EDITS.get(name, []):
        if old not in text:
            print("edit does not fit:", name, old[:70])
            continue
        if new == CUT:
            text = "\n".join("" if old in line else line for line in text.split("\n"))
        else:
            text = text.replace(old, new)
    return text
