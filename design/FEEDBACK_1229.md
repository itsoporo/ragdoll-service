# User playtest feedback, 2026-12-29 (overnight list)

Read design/RELEASE.md too. The user played on a laptop in Studio and will come back in the morning. "add all of that it
should take the whole night". Screenshots are in `C:/Users/Itsou/.t3/userdata/attachments/`, prefix
`97e4a076-be10-4f43-b44b-d2920616d9b4-`; look at yours before you change anything.

## Rules for this round
- Work in your own worktree. Do not touch Roblox Studio, publish, upload or spend. Do not push.
- Many agents run at once. Stay inside your items. salon-game will move while you work (a large integration of review
  branches is landing): merge the latest `salon-game` into your branch before your final commit, resolve, re-run checks.
- No uploads are possible (no sound or image asset ids can be added). Use assets already in the code, or draw in code.
- Say plainly in your report what you could not verify.

## Items (the user's words are quoted)

### A. Menus
- A1 `9a6a42d1...png` save picker: "vertical slots big panels that you can select (gray out when hover) and animated, and
  honestly this should be when you ring up not like on the bottom left". Our reading: the picker comes up when you start
  (punch in), not from a small SAVES button at the bottom left.
- A2 `aaf9711c...png` invite panel: "re work this too everything is just in my face, way too big for laptop, its okay size
  for mobile". Compete and co-op "should be icons not text labels".
- A3 `cc2caa4a...png` cash shop: "not attractive, theres no greatest value or discount so I would never be inclined to buy
  it". Bonus / best-value claims must be true arithmetic against the smallest pack.
- A4 `f355ccdd...png` catalogue: "the binders here should be on the paper not below the book" (the side tabs).
- A5 `aaeffa85...png` Spray Bottle entry: "explain that". Rewrite so it says plainly what it does in play.
- A6 `4a1485ed...png` music list: "these shouldn't be toggle switches I was thinking they just be text buttons, but make
  the player know they are text buttons".
- A7 `1c5526d9...png` "Pimple popping / off: nobody asks for it": "what does that description mean???" Rewrite.

### B. In-game HUD (`79a0bc0e...png`, `4563aa4a...png`, `38201841...png`)
- B1 "everything is just in my face, way too big for laptop, its okay size for mobile": shrink on desktop, keep phone.
- B2 Bottom-right buttons clip into the bell ("theres clipping").
- B3 "why the heck would you put '[' as a keybind": remove the [ and ] binds and their key caps.
- B4 "back to the person should be an icon rather than a text label".
- B5 An icon showing both hands: the active hand lit, the other grey, swapping when hands swap.
- B6 "for the face wash component should have also the next tool in use (washer) not just in the same one": the current
  job card shows this tool and the next one (soap, then washer).
- B7 The height slider's eye icons "don't make sense, maybe like a viewport head showing the angle".
- B8 "the pop ui is reused for the shower but it shouldn't be called pop anymore, maybe just clean".
- B9 "when I was washing them I got the pimple pop message".

### C. Camera, hands, grabbing
- C1 "pc scroll wheel should work currently doesn't do anything"; pinch to zoom on phones.
- C2 `3dbea425...png` "being at the top of their hair should be a bit more zoomed out".
- C3 "pressing z for razor is good but it shouldnt teleport me away": pick the tool up without leaving the customer. If
  the camera must go to the bench ("to the seat"), it comes back by itself; today it sometimes stays there.
- C4 "the grabbing is still so clunky, it should be almost immediate click to grab".
- C5 "I can't slap anymore even when I start far and go in" (regression; keep: no accidental slaps).
- C6 `515ff8f5...png` "im not properly gripping it and theres currently no way to let go".
- C7 "why does it just switch hands when I click when im on my left hand, don't do that".
- C8 "have steady hands on default".
- C9 `85e59b71...png` "the water dispenser here is in the way".

### D. Customer and tool bugs
- D1 "when they sneeze everything is shaved, if anything it should just make a small crater of what clip size that it did".
- D2 "when the characters had hats there was literally no way to remove them, make it so they don't do that".
- D3 "hands are too transparent when popping pimples".
- D4 Pimple plasters: "a cross with white strips".

### E. Effects timing
- E1 Rewind has no sound; the animation "shouldn't last more than 0.4 seconds, and then there should be a flash".
- E2 "the animation for when an object is removed or upgraded is wayyyy too slow": wait about 0.2 s for the camera to
  settle, then quick and flashy.

### F. Counter shop (`17159bb9...png`)
- F1 "the time gem whatever infinity stone inspired thing should be here with the gamepass robux amount and also the
  money": the Time Stone as a thing on the counter, showing its R$ price and its salon-cash price. No Marvel likeness.
- F2 "each should have a surface label showing what tier they are".

### G. New features
- G1 Dev menu, only for the group owner ("only to me since im the group owner", Factorial Studios). Server-checked on
  every call; use `game.CreatorId` and the group's owner, no hard-coded user id.
- G2 Continue: leaving mid-customer and rejoining lets you carry on with that customer.
- G3 A clear way to spectate the other salons.
- G4 "ability to pause the timer, and then do other things like change hands (customization) and the building
  customization too".

### H. Building customization (asked in the first brief, never built: "ADD IT")
- H1 Decorate the salon: inventory, place, move, rotate, remove; easy on phone, mouse and gamepad. Items come from rolls
  paid with Stamps (earned by playing only, never bought), rarities with shown chances, placed decor lifts mood.
- H2 Models for the 100 decorations from design/png/art/decor_v2/ (fans turn, TVs show something, and so on).
- H3 Models from design/png/art/tool_ladders_v2/ and design/png/art/cloth_and_chairs/ (tools, chairs, towels, capes).

### I. Store art, ads and dev log (added the same night; do after A-H are merged and checked in Studio)
The user's words: "take screenshots and make new thumbnails and ads for the game so I can post, and then make a dev log
video with all the new stuff we added in the same format as the last time (captions and the game name (with thumbnail) on
roblox and discord server in the description and bio) can be as long as you want 20-60 seconds, make it funny but also
interesting deep research make sure nothing clips if something happens during recording then fix it and rerecord, hill
climb and swarm"
- I1 Screenshots of the real game, new thumbnails and ads. The user posts them.
- I2 Dev log video, 20-60 s, same format as `design/launch/ragdoll_devlog.mp4`. Earlier wishes still apply: funny opening
  hook, ElevenLabs voiceover, "Discord in bio". Write the script first and keep it beside the video (the user usually
  wants to see it). Anything that looks wrong or clips while recording gets fixed and the shot recorded again.

### J. Ship it (asked 2026-12-29: "then publish save commit and push")
After A-I are merged and checked: save and publish the Studio place (no DemoProfile left in it; the game stays private
unless the user says otherwise), commit, push `salon-game`.
