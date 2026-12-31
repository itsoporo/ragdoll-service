# UI audit: too wordy, too clunky (2026-12-31)

Pictures: [audit_sheet.png](audit_sheet.png), one file per finding (`01_` to `10_`), every full screen under `_work/`.
Phone is 844x390, desktop 1366x768. The Nose Plugs offer is left out on purpose.

The pictures come from the real client code through the offline renderer. The "after" pictures use the exact edits in
[after.py](after.py), applied to a copy in memory: nothing in `src/` changed. `after.py` can be used as the change list.

Rule used: a key says one word (two at most), a note says four, and nothing explains what the picture already shows.

## Top ten

| # | Screen (file) | Now | New |
|---|---|---|---|
| 1 | Order ticket (HudSlip) | "Tap it! Or tap TOOLS." / "Click it to grab the tool! Or press Q." | "Tap it!" / "Click to grab" |
| | | "Tap it to ring the bell!" / "Click it to ring the bell! Or press F." | "Ring it!" / "F to ring" |
| | | "Tap to empty your hand!" / "Click it to empty your hand! Or press G." | "Let go!" / "G to drop" |
| | | "Just these 4 jobs. No need for: ..." | remove the whole strip |
| 2 | Phone keys (TouchKeys, HUD) | Rewind, Hold hair, Hold head, Let go, Tools beside DROP, ZOOM, USE | arrow picture, HAIR, HEAD (yellow while held), TOOLS |
| | | "Do a fair share of the work on a customer to ring for them." | "Help out first!" |
| 3 | Catalogue (HudShop) | No. 104, name, joke, "+ TAPER orders", price, "later on the truck" | picture, name, "New haircut" / "Faster cuts", price |
| | | "IN YOUR SALON", "SERVICE UPGRADE!", "p. 1 · turn the page", "swipe the page" | "OWNED", "BETTER!", "1", nothing |
| 4 | Supply truck (HudShop, HudDay) | "+ PIMPLE POPPING orders Earn more money!", "+10% PATIENCE, was 0%", "+$1 TIP at 4+ stars" | "New job!", "+10% patience", "+$1 tips" |
| | | "NEW SERVICE!", "Pick either one. The other stays for later." | "NEW!", nothing |
| 5 | Invite (HudLobby) | "OR SHARE YOUR SALON CODE", "Co-op · Everybody on the same customer. Four stylists, eight hands.", "STOP PLAYING TOGETHER" | "YOUR CODE", "CO-OP: same customer", "END CO-OP" |
| | | "Same server only. You approve each guest.", "Watch another stylist on this server." | nothing |
| 6 | Join (HudLobby) | "How it works" and two paragraphs, "The host approves your request.", "REQUEST TO JOIN" | "Money goes to your friend. Your salons are safe.", nothing, "JOIN" |
| 7 | Saves (HudLobby) | two red DELETE keys as wide as OPEN; "These saves are for playing alone. Playing with friends? Press CO-OP at the top!" | small bin key (the "are you sure" page stays); nothing |
| 8 | Book (MetaUI) | "Daily goals (new in 20h 13m)", "Weekly goals (reset Monday)" | "TODAY · 20h", "THIS WEEK" |
| | | "Streak: 0 days (best 0). Finish all daily goals each day to keep it; +$25 per streak day." | "Streak 0 · finish all 3 for +$25" |
| | | "→ Complete the page: $200 + Regulars' Gold", "Empty frames. Follow a regular's story ..." | "All: $200 + Regulars' Gold", "No covers yet" |
| | | "One wrist piece and one ring at a time, on the hand you like. A hand chain or mitt takes both places." | "One wrist piece, one ring" |
| 9 | Before you open (HudTitle) | headline, two sentences, two sub-lines, a footer, "OPEN THE SALON" | "GROSS BITS", Pimples, Pores, "OPEN" |
| 10 | Cheat sheet, desktop (HUD) | title, 8 entries, "under the chin? aim there, right click" | turn, up / down, zoom, hold head |

## The rest, in order

11. **Cash by Post**: footnote "Extra cash per Robux compared with the Tip Jar. You can also earn cash by playing." and "BASE RATE": remove both.
    "SEND A GIFT" becomes "GIFT", "STARTER PACK" becomes "STARTER". Check first that the +16% badges still read as "more per Robux" without the note.
12. **Lesson notes** say it twice: "Boop the nose! Tap their nose!", "Get the scissors! Tap the scissors!", "Cut the hair! Rub the red hair!".
    Show one line: "Tap the nose!", "Tap the scissors!", "Rub the red hair!". Same for every guide in HUD.
13. **Notes that pop up** (init.client):
    - "Some hair is still red. Look behind them too! Ring again to send them away." → "Red hair left! Look behind."
    - "That was a SLAP! Customers hate it. Free this time, the next one costs you." → "No slapping! Next one costs you."
    - "Your left hand is full: put its tool down to hold the head." → "Left hand full!"
    - "Both hands are full: put a tool down to hold their hair back." → "Hands full!"
    - "That one takes both hands: let go of the head first." → "Let go of the head!"
    - "There is no hair in their face to hold back." → "No hair to hold!"
    - "The Time Stone needs 12 more seconds." → "Rewind: 12s"
    - "<tool>: not needed on this order." → "Not needed!"
14. **Minigame start card**: two outlined lines hang under the card, the lower one off the phone's edge
    ("Uses 1 play · new play every 1 salon days", "3 stamps open a free gift box. The decor inside makes customers more patient!"). Remove the second; first becomes "1 play".
    "Score 6 to win a gift box stamp!" → "Score 6 = 1 stamp".
15. **House Rules**: MAIN MENU and SAVES are already in the pause menu: remove both here. Drop the sub-lines, except "Two-thumb controls".
16. **Pause menu**: the one wordy key is the Nose Plugs offer (not covered here). The six picture keys have no words at all, and on a phone
    you must hold one to learn its name. Put one small word under each: DECORATE, STYLE, RULES, WATCH, FRIENDS, CODES. "MY SALONS" → "SAVES".
17. **My card**: 16 numbers and 24 stamp names on one page. Keep the four big numbers and the stamps; put the 12 small ones behind MORE.
    On a phone the TIMER PAUSED plate sits on the player's name.
18. **Day card**: "$8 short of the goal" repeats the $42 / $50 bar: remove. Four news tiles of three lines each: show two.
    "Free again next salon day" → "Tomorrow".
19. **Title**: remove the "SALON · SPA · SLAPSTICK" plate and "KEEP COMING BACK? FAVORITE AND LIKE THE GAME!". FRIENDS and INVITE sit side by side and
    sound the same: FRIENDS only opens Roblox's invite window, which is the first key inside INVITE. Remove FRIENDS.
20. **Boombox**: the yellow note becomes "Everyone hears it". "Find sounds in Roblox's Creator Store. Some only work in their owner's games." → "Creator Store sound ID".
21. **Send a gift**: nine text-only gift keys. Use the pictures the shop already has.
22. **Fancy Card**: "Everybody who looks at your card sees them. Stamps and ranks are still earned." → remove. "One purchase, every border and seal, in all your saves." → "All borders and seals".
23. **Working in a friend's salon**: the yellow note becomes "Money goes to your friend."
24. **Switching mode mid-customer**: "Restart now to switch to Compete (you're paid for the work so far), or switch on the next customer?" → "Switch now or next customer?" with NOW and NEXT.
25. **Spectate bar**: "You are watching Casey's salon" → "Casey's salon"; "BACK TO MINE" → "BACK".
26. **Decorate help**: five sentences → "Tap to pick. Drag to move."

## Dark plates behind words

The one behind DROP on the tool row is already gone in the working copy (`HudTools`: outlined text now). The same dark plate is still behind:
the tool's name when you hover it, "IN USE" over the cutting level, the makeup colour's name, the title's notes and tagline, and TIMER PAUSED on My card.
Give them the same outlined text.

## Not checked

- Drawn offline: 3D parts (glove preview, card portrait, cover photo) are blank or stand-ins, and exact text widths need Studio.
- Some full screens in `_work/` show keys on top of menus (hand keys over the book, MY CARD over the stick). That is the test walk, not the game, so it is not listed.
- The "SERVICE UPGRADE!" sticker looks cut off at both ends in the drawing. Look at it in Studio.
- The shorter lines need new rows in the translation table, and the tests that quote the old words need the new ones.
