# Hill climb: what to build next

Written 2027-01-01 from the code, the design docs and the vault. Nothing here was played or run in Studio. Player numbers are from
`hillclimb_diagnosis.md` (30 December to 1 January, all builds mixed, nearly all from ads), so treat them as a direction.

## The answer

Build these three. They share props and feed each other.

| Job | Build | In one line |
| --- | --- | --- |
| First 10 minutes | **Two Phones** | After customer 1, a phone rings in each floppy hand. You answer one and throw the other over your shoulder. That picks what is wrong with customer 2. |
| Come back tomorrow | **Lost & Found** | Everything you pull out of hair goes on a shelf. Tomorrow somebody comes to claim it, and they may be lying. |
| Again and again | **Nap Raid** | A customer fell asleep with half the salon in their hair. Pull while they snore, freeze when they stir, leave before they wake. |

The loop: a caller brings a lost thing, the thing goes on the shelf, its owner comes tomorrow, and Nap Raid fills the empty spaces.

**Add one small thing: Tilly's Sandwich (35).** The largest loss of all is *during* the very first haircut (1,380 picked up a tool, 1,000 finished), and none of the three
touches it. A few snips in, a sandwich springs out of her hair by itself. No lesson and no input. It is also the first thing on the shelf.

**Why these:** the parts the owner enjoyed are the parts players almost never reach.

- The phone call and the gum cannot happen before salon day 4. Of 1,523 players who opened the salon, 150 closed day 3. So **about 10% got to where a phone can ring**.
- On day 4 itself (4 customers, 1 in 5, three surprises) the chance of a phone call is about 24%.
- 980 served a first customer and 645 a second. A third leaves there, and customer 2 is the same trim again, with a clay mask loan put in front of it.
- A minigame is 20 seconds, once a salon day, and cannot be replayed.

Build order if only one agent is free: Two Phones, Nap Raid, Lost & Found. Two Phones is met by the most people. Nap Raid is the safest build, as it touches the fewest shared files.

---

## 1. What exists, and where it is thin

Paths are under `src/`. "Reuse" is what a new idea can take as it is.

| System | Files | Reuse | Thin because |
| --- | --- | --- | --- |
| **Minigames** (Fly Swat, Wig Rescue) | `shared/AfterHours`, `server/AfterHours`, `client/AfterHours`, `client/HudAfter` | The best shell in the game: a seed makes the same plan on both sides, `act` judges on both, the remote carries `(id, t, x, y)`, film card, medals, live scores of the others | Two games. One 20 s round a day, no retry. After gold nothing is left. Everybody plays alone, side by side. `SECS` is one number for all games |
| **Lost property** | `shared/surprises/Property`, `client/surprises/Property`, `meshes/LostProperty` | Hold-to-pull with server pacing, strands that let go one by one, the head leaning along, the pop, hiding behind the head | Three items. They fly off and are gone: nothing is kept, owned or remembered. The only record is a stamp for the first one |
| **Phone call** | `shared/surprises/Phone`, `shared/PhoneMotion`, `client/surprises/Phone`, `meshes/PhoneCall` | A lid that opens, an arm to the ear, six uploaded sounds, the flight and clatter, `smackable` | One call, one answer. No caller, no consequence. The smack always lands on the same bit of floor. Only from day 4 |
| **Gum** | `shared/surprises/Gum`, `client/surprises/Gum` | Lending tools, a three-step job, strands | The same every time |
| **Surprise framework** | `shared/Surprises`, `server/Surprises`, `client/Surprises`, `design/SURPRISES.md` | Two new files and one line add a surprise | 1 haircut in 5, one a customer. Never a choice. Forgotten at the bell |
| **Customers fight back** | `shared/ReactionRules`, `server/Reactions`, `client/Reactions` | Squirm, sneeze with a timed nose tap, bite, swat, dizzy spin, grudges, pokes | Every one is a nuisance to get past. None can be aimed or used |
| **Regulars** | `shared/MetaConfig`, `server/Meta`, `client/MetaUI` | They remember slaps, bad cuts and the hair you left. Next-day bookings | Eight people with five lines each. Only Gertrude has an ending. Six of the eight need 8 to 34 customers first |
| **Book and cover wall** | `MetaConfig.BOOK`, `MetaUI`, `client/CoverWall`, `HudCover.snapshot` | Two-level stamps, page rewards, photos rebuilt from saved numbers | Four pages, none for surprises, lost things or minigames |
| **Goals** | `MetaConfig.DAILY`, `WEEKLY`, `shared/CrewGoal` | Fair pay by shop tier | Ten daily kinds, and none mentions a minigame, a phone or a lost item |
| **Salon event of the day** | `shared/SalonEvents`, `Shift.setEvent` | One event per real day, modifiers, a badge on the HUD | Starts on salon day 4. "Wigpocalypse" changes nothing: `gameFor` ignores the event, so Wig Rescue may not even be tonight's game. The golden fly has the same problem |
| **Punch card, presents, playtime gift** | `shared/Daily`, `server/Daily`, `client/HudDaily`, `HudStay` | Safe once-a-day bookkeeping on the account | It pays people for turning up. There is nothing to be curious about |
| **Daily VIP** | `shared/Vip`, `server/Vip`, `client/VipWear`, `VipEntrance` | The same guest for everybody, hats, monocles, an entrance, a disguise | A richer customer with the same haircut |
| **Cosmetics** | `MetaConfig.ITEMS`, `JewelryList`, `client/Jewelry` | 50 pieces of jewellery, gloves, patterns, tool skins | For looking at. None came with a story |
| **Decor and gift boxes** | `shared/Furnishings`, `DecorList`, `HudBuild`, `HudReel`, `DecorLife` | 159 finished models, a builder, moving parts | Gives mood only. 53% of those who opened the builder picked nothing |
| **Pets** | `shared/Pets`, `client/Pet` | Ten models and a walk | They stroll. You cannot touch, feed or use them |
| **Shop unlocks and truck** | `Config.UNLOCKS`, `client/Truck`, `TruckShop`, `shared/Fringe` | A seller with a face and a stage | 26 things up to day 24. Many are a faster version of the same job |
| **Co-op and Compete** | `shared/Modes`, `server/Room`, `server/Lobby` | Up to 8 hands on one head, hands sent over the network, scores side by side | No job *needs* a second person. No shared minigame |
| **Spectating** | `shared/Spectate`, `Hands.spectator` | Floating heads with names | A watcher can do nothing |

**Useful already, easy to miss:** `client/Puppet` (a cheap crowd for phones), `Grip` and `CustomerView:setHeld` (tilt a head), `client/Reward`
(fly to a counter and ring), `Antics` (claps, high-fives, knocking things over), the sleepy personality with its droop and snore.

---

## 2. Ideas

Size is for one agent in one night. **S** = fits with time to polish. **M** = the whole night. **L** = needs cutting down or a second night.
All of these avoid arrow keys, free-form drawing and new paid random items. "Risk" lists what is left.

### Phone

**1. Two Phones.** A phone rings in each of your floppy hands. Answer one, throw the other.
- **Clip:** the glove flings a ringing phone over its shoulder while the other caller says "Something in my hair just beeped."
- **Tomorrow:** the caller you threw away leaves a message: "You hung up on me. I'm coming tomorrow."
- **Varies:** which two call, and the twist each one brings. 8 callers make 28 pairs.
- **Reuse:** phone mesh, sounds and flight; existing surprises; the time when the next customer already waits behind the cover.
- **Size M. Risk:** one more screen for a new player, so it must be two big targets and very few words.

**2. Mother Is Coming.** Smack somebody's phone away and their mother turns up in your chair tomorrow.
- **Clip:** the same face in a grey bun, on the phone: "I am in the chair of the one who HIT you."
- **Tomorrow:** the closing card says "MOTHER: TOMORROW."
- **Varies:** her face, hair and complaint follow from the customer you upset.
- **Reuse:** bookings, grudges, `Variety` looks, the phone call, `VipEntrance`.
- **Size M. Risk:** keep the joke on the phone, never on a parent hitting anybody.

**3. Hold This.** The customer needs both hands to argue, so *you* hold the phone to their ear and cut with the other hand.
- **Clip:** the phone hand droops, the customer chases the earpiece and headbutts the scissors.
- **Tomorrow:** the call stops at a cliffhanger and goes on at their next visit.
- **Varies:** the ear, how much they wander, how the call ends.
- **Reuse:** a parked hand with `Grip`, the phone mesh, `PhoneMotion` poses.
- **Size M. Risk:** two hands on a phone screen. The holding hand must park by itself.

**4. Phone Fling.** How hard you smack decides how far the phone flies. Every smack is measured.
- **Clip:** "41.3 FEET. OUT THE DOOR."
- **Tomorrow:** a daily best among friends and a flag on the floor at your record.
- **Varies:** swing, angle, and what it hits on the way.
- **Reuse:** `smack(v, glove)` already passes the speed; the flight; leaderboards.
- **Size S. Risk:** the speed comes from the client, so cap it. A tap has no swing: give taps a fixed middling throw.

**5. Hang Up!** After Hours: phones pop up all round one head. Smack the ringing ones. Do not smack the banana.
- **Clip:** the customer tries to answer the banana.
- **Tomorrow:** the next medal, and it takes its turn with the others.
- **Varies:** order, side, decoys, speed.
- **Reuse:** almost all of Fly Swat, with a phone for a fly.
- **Size S. Risk:** feels like Fly Swat again. The decoys have to carry it.

**6. Party Line.** In Compete, the customers in two chairs are on the phone with *each other*, about you.
- **Clip:** "Mine is worse." "No, MINE is worse."
- **Tomorrow:** they bring up last time's winner.
- **Varies:** who is ahead decides what they say.
- **Reuse:** Compete scores, `Voice.say`, the phone call.
- **Size M. Risk:** few people play together yet, so few will see it. Surprises are off in Compete today.

**7. Answering Machine.** When you come back, a red light blinks: three messages from while you were away.
- **Clip:** message three is eleven seconds of snoring. "That was Kevin."
- **Tomorrow:** the light only blinks if you were away overnight.
- **Varies:** messages follow from what you did: slaps, a flopped cut, a lost shoe, a best score.
- **Reuse:** `phone_talk`, bookings, grudges, the title screen's punch card corner.
- **Size S. Risk:** reading. Three short lines at most, skippable.

**8. Is This the Pizza Place?** The same wrong number keeps calling. Say yes and it becomes your problem.
- **Clip:** the next customer walks in with a pizza box in their hair, holding the receipt with your name.
- **Tomorrow:** the order gets bigger every day you say yes.
- **Varies:** the story has steps, and you decide how far it goes.
- **Reuse:** Two Phones, the lost-property pull.
- **Size M** (S once Two Phones exists). **Risk:** needs a pizza box model, and a sheet first.

### Lost objects

**9. Lost & Found.** What you pull out goes on a shelf. The owner comes for it tomorrow, or somebody who says they are the owner.
- **Clip:** a huge man swears the tiny shoe is his. You believe him. He puts it on his thumb.
- **Tomorrow:** "Somebody is coming for the sandwich tomorrow."
- **Varies:** the item, who claims it, true or fib, and a shelf of 18 to fill.
- **Reuse:** the whole pull, decor and prop models as items, bookings, a new page in the Book, `Reward.fly`.
- **Size M. Risk:** saved data in two places, and lines that must be easy to judge at age ten.

**10. It Keeps Coming.** You pull a scarf out of their hair. It is tied to another scarf. It is tied to a toaster.
- **Clip:** the whole rope in your floppy arms, and the customer says "Oh, you found the end."
- **Tomorrow:** the longest pull so far is marked on the wall.
- **Varies:** length, and what is on the end. Stop when you like, or keep going for more.
- **Reuse:** the pull, `GumStrand` as rope, decor models as the ending.
- **Size M. Risk:** mesh count on a phone. Draw the last five pieces only.

**11. Somebody Lives There.** A small bird has a nest in their hair. Lift it out without waking it.
- **Clip:** it moves to *your* glove and will not leave for the rest of the cut.
- **Tomorrow:** the nest has an egg. It hatches if you left it alone.
- **Varies:** which bird, where, and whether you move or trim round it.
- **Reuse:** five bird pets that already exist, the lost-property spots.
- **Size M. Risk:** pets come from a paid random box, so this bird must be a visitor and never a free pet, or the other way round on purpose.

**12. You Left Your Scissors In There.** Now and then your own tool stays in their hair when they leave.
- **Clip:** they walk out the door with your scissors standing up like an antenna.
- **Tomorrow:** they come back, with the scissors and an opinion. Until then you use a silly spare.
- **Varies:** which tool, and the spare: salad tongs, safety scissors, a comb with one tooth.
- **Reuse:** `ToolModels`, `Motion` walk-out, bookings.
- **Size M. Risk:** taking away something bought feels bad. The spare must be just as good.

**13. The Sandwich Gets Older.** If you leave a lost thing in their hair, it is still there next time, and it has changed.
- **Clip:** third visit: the sandwich has a small tree and a fence.
- **Tomorrow:** you want to see what it turns into.
- **Varies:** each item has its own stages.
- **Reuse:** regulars' saved hair, lost-property spots, small plant models.
- **Size M. Risk:** it rewards *not* doing the fun pull. Cute growth only, no mould.

**14. The Other Shoe.** Some lost things are half of something. Find both halves.
- **Clip:** the shoes meet and run off together.
- **Tomorrow:** you have a left shoe and want the right one.
- **Varies:** sets: shoes, remote and batteries, cup and lid.
- **Reuse:** Lost & Found, the shoe mesh mirrored.
- **Size S after idea 9. Risk:** dull without the shelf.

**15. Fringe Wants a Shoe.** The truck seller trades odd things for your lost ones. The want list changes daily.
- **Clip:** Fringe pays for one sandwich with a slightly larger sandwich.
- **Tomorrow:** a new want list.
- **Varies:** wants, offers, and what you have on the shelf.
- **Reuse:** the truck, its goods row, `Shared.Fringe`.
- **Size M. Risk:** trading away what you collect. Only doubles may be traded, for a fixed and visible offer.

**16. The Moustache Bandit.** A poster shows today's thief. They wear a fake moustache. Somebody's moustache is real.
- **Clip:** "OW! That's ATTACHED!" and it snaps back.
- **Tomorrow:** a new poster every real day.
- **Varies:** three clues, a different customer, different moustaches to pull.
- **Reuse:** the pull, `Accessories` moustaches, `Vip` day seeds, disguise event.
- **Size M. Risk:** pulling every moustache blindly. A wrong pull costs a point, as the phone does.

**17. Spin Cycle.** Spin the chair and things fly out of their hair. Catch them with the other hand.
- **Clip:** a remote, a shoe and a wig leave in three directions.
- **Tomorrow:** catches go on the Lost & Found shelf.
- **Varies:** what comes out, when, and how dizzy they get.
- **Reuse:** chair spin and dizzy, Wig Rescue's catch judge.
- **Size M. Risk:** motion sickness. The camera stays still and only the chair turns.

### Minigames

**18. Nap Raid.** They fell asleep in your chair with the salon's things in their hair. Hold to pull, let go to freeze.
- **Clip:** one eye opens. Your floppy hand is holding a cactus. Nobody breathes.
- **Tomorrow:** the night's first raid can add one thing to the shelf.
- **Varies:** the sleeper, the snore rhythm, what is stuck where, and how greedy you are.
- **Reuse:** the After Hours shell and its remote as it is, the pull, the strands, the sleepy face, the snore.
- **Size M. Risk:** the eye has to be readable on a small phone, and silence needs a picture too, for people with sound off.

**19. Sneeze Bowling.** Aim a customer's head, tickle the nose, and the sneeze takes out ten foam cups.
- **Clip:** a strike, by nose, with the moustache flying off behind it.
- **Tomorrow:** a new lane every real day, the same for your friends.
- **Varies:** lanes, moving cups, a cup on the pet, two throws a frame.
- **Reuse:** head tilt (`Grip`), the sneeze, the Foam Cup model, the minigame shell.
- **Size M. Risk:** keep it to air and sparkles. No snot, for the rating and for taste.

**20. Everything At Once.** Every job in the salon, four seconds each, faster and faster. Three mistakes and you are out.
- **Clip:** SLAP THE FLY. PLUG THE NOSE. CATCH THE WIG. DO NOTHING.
- **Tomorrow:** beat your streak. New surprises join the mix when they ship.
- **Varies:** order, speed, and what is left out.
- **Reuse:** fly, wig, nose plug, phone, pull. Each already has a judge.
- **Size L.** Cut to four jobs it is M. **Risk:** quick verbs must work in every language, and the format is well known: own jobs, own name, own look.

**21. Clap Track.** Your two gloves clap to the salon's music and get it wrong together.
- **Clip:** a perfect run that ends with the gloves slapping each other.
- **Tomorrow:** another song.
- **Varies:** four uploaded tracks at three speeds.
- **Reuse:** `Antics` claps, `Hands` poses, the salon's own music.
- **Size M. Risk:** audio delay on phones. Judge by the picture, with a wide window.

**22. Nose Patrol.** Three customers in a row are about to sneeze. You have two hands.
- **Clip:** you plug the wrong nose and the other two go off.
- **Tomorrow:** next medal.
- **Varies:** who goes, false alarms, hay fever speed.
- **Reuse:** the sneeze ring and its timing, nose plugs, `Puppet` heads.
- **Size M. Risk:** three heads in memory. Use puppets, not real customers.

**23. Tip Flick.** Flick coins off your thumb into the tip jar across the room.
- **Clip:** off the lamp, off the customer's forehead, in.
- **Tomorrow:** the jar is somewhere worse.
- **Varies:** jar, obstacles, a fan that blows.
- **Reuse:** coins, decor as obstacles.
- **Size S. Risk:** must pay no cash by chance. Score only.

**24. Soap Hockey.** Two players, one wet counter, one bar of soap.
- **Clip:** both gloves miss and hit each other.
- **Tomorrow:** a rematch.
- **Varies:** the other person.
- **Reuse:** remote hands, counter, slaps.
- **Size L. Risk:** fast shared physics over a bad connection, for a mode most players have no partner for.

**25. Wig Tower.** Balance a growing stack of wigs on one floppy hand while customers bump you.
- **Clip:** nine wigs, one sneeze.
- **Tomorrow:** your tallest tower stays drawn on the door frame.
- **Varies:** wig shapes, bumps, wind.
- **Reuse:** the Wig Rescue stage and its pile.
- **Size S. Risk:** close to a game we have. Better as a second phase of Wig Rescue.

**26. Hot Towel.** Pass a steaming towel round the crew. Whoever holds it when it whistles wears it.
- **Clip:** the towel lands on a friend's face camera.
- **Tomorrow:** ask the same friends.
- **Varies:** the whistle and the people.
- **Reuse:** hot towel model, high-five detection, crew list.
- **Size M. Risk:** needs two or more people.

### Reasons to come back, and bigger swings

**27. Postcards.** Overnight your regulars send photos of the haircut you gave them, out in the world.
- **Clip:** Gertrude mid-air out of a cannon, with the mohawk you got wrong.
- **Tomorrow:** the picture is only there tomorrow.
- **Varies:** eight regulars, a few scenes each, and *your* cut, good or awful.
- **Reuse:** the cover photos made from saved hair, `Montage` backdrops, regulars' stories.
- **Size M. Risk:** a phone has no memory for this beside a customer. Develop it on the title screen, with a drawn fallback.

**28. An Ending for Everybody.** Gertrude has Race Day. The other seven get one.
- **Clip:** the Tall Stranger's coat opens: three children on each other's shoulders, each wants a haircut.
- **Tomorrow:** you can see how many visits are left.
- **Varies:** seven endings, good and bad.
- **Reuse:** `finale` in `MetaConfig`.
- **Size M for three of them. Risk:** hardly anybody reaches them yet. Right idea, wrong month.

**29. Head of the Day.** One identical customer for the whole world, one try, and your result beside your friends'.
- **Clip:** your masterpiece next to your friend's disaster, same face.
- **Tomorrow:** a new head at midnight UTC.
- **Varies:** one seed a day.
- **Reuse:** VIP day seeds, Compete scoring, friends boards, cover photos.
- **Size M. Risk:** unfair between good and early tools, so everybody gets the same kit.

**30. Clump.** Sweep up the hair and it becomes a creature in the corner that eats lost property and turns into it.
- **Clip:** it ate the remote, and now it changes the salon's TV when it burps.
- **Tomorrow:** it digests overnight. You do not know what it will grow.
- **Varies:** its colour is the hair *you* cut. Feed it a shoe and it grows one foot.
- **Reuse:** the sweeping tools, `hairs` counter, lost items as body parts, the pet walk.
- **Size L. Risk:** a new creature needs a sheet and the owner's yes before a mesh, and it must be cute and not a wet drain.

**31. Plant It.** Hide a tiny shoe in a friend's salon. It turns up in their customer's hair tomorrow, with your name on the tag.
- **Clip:** "PLANTED BY ZIGGY," read out in the middle of somebody else's haircut.
- **Tomorrow:** you wonder who found yours, and who got you.
- **Varies:** who, what and where on the head.
- **Reuse:** lost property, visits and spectating, the account record.
- **Size M to L. Risk:** writing to another player's save. Friends only, one a day, no typed text, and an off switch.

**32. Peanut Gallery.** People who watch can hold up score cards and throw popcorn.
- **Clip:** a row of floating heads, all holding a 2.
- **Tomorrow:** your fans ask when you open.
- **Varies:** the crowd.
- **Reuse:** spectator heads, emote wheel, `Fx`.
- **Size S. Risk:** teasing. Nothing may cover the face, and the host can switch it off.

**33. The Big Yank.** Once a week a giant head comes in with something enormous stuck in it. The whole crew pulls together.
- **Clip:** four pairs of floppy arms, one grand piano.
- **Tomorrow:** the poster shows the day and the silhouette.
- **Varies:** the object, and who lets go first.
- **Reuse:** the pull, held-head teamwork, crew goal.
- **Size L. Risk:** needs a crowd we do not have, and a solo version that is not sad.

**34. The Pet Did It.** Your pet wanders off and comes back with something from the street.
- **Clip:** the smallest bird drags in a whole traffic cone.
- **Tomorrow:** one find a day, waiting by the door.
- **Varies:** finds by pet. Some belong to a customer.
- **Reuse:** pets, `Daily` presents, the shelf.
- **Size S after idea 9. Risk:** most players have no pet.

**35. Tilly's Sandwich.** A few snips into the very first haircut, half a sandwich springs out of Tilly's hair and lands in your other glove.
- **Clip:** the glove catches it, looks at it, and Tilly says "I was gonna eat that later!"
- **Tomorrow:** it is the first thing on the shelf, and the first closing card says who is coming for it.
- **Varies:** it does not. It happens once per salon.
- **Reuse:** the sandwich, its pop and its line. The framework refuses surprises in a lesson, so this is a small scripted moment and not a surprise.
- **Size S. Risk:** it must not stop the cut, open a note or need a tap. If the other hand is busy, it lands on the cape.

---

## 3. Top 10

Ordered by expected gain for the night's work: how many players meet it, how good the clip is, how much is already built.

| # | Idea | Size | Why here |
| --- | --- | --- | --- |
| 1 | **Two Phones** (1) | M | Comes where a third of players leave, before minute 5. The player gets to pick what happens next, and it needs both hands |
| 2 | **Nap Raid** (18) | M | Offered on the first closing card. One button. Real tension, which the game has none of. Joins minigames and lost objects |
| 3 | **Lost & Found** (9) | M | Turns a joke that vanishes into something you own, and puts a question in your head overnight |
| 4 | **Sneeze Bowling** (19) | M | Probably the best single clip on this list. The swap if Nap Raid fails |
| 5 | **Plant It** (31) | M to L | The only idea where a friend pulls you back while they are offline. Needs the shelf first |
| 6 | **Everything At Once** (20) | L | The long-term replay game. Better in a month, with more jobs to throw in |
| 7 | **Postcards** (27) | M | Shows off the strongest system we have, hair that is remembered, outside the Book |
| 8 | **Clump** (30) | L | The mascot idea. Needs the owner's eye on a drawing first |
| 9 | **It Keeps Coming** (10) | M | Pure comedy, and a natural rare item for the pull |
| 10 | **Mother Is Coming** (2) | M | The best punchline to the phone. Follows Two Phones cheaply |

Not ranked because it is so small: **Tilly's Sandwich (35)**. Build it whatever else is picked.

Just outside: Head of the Day (29), The Moustache Bandit (16), Answering Machine (7).

---

## 4. The three, ready to prototype

### A. Two Phones: the first 10 minutes

**What the player sees.** The cover of customer 1 closes. RING RING. Both gloves come up, each strangling a flip phone. One line over each:

> LEFT: "Something in my hair just beeped."  RIGHT: "I'm always on the other line."

They tap a phone. That glove slaps it to the ear, and the other throws its phone over the shoulder: whoosh, clatter. "Coming NOW," and customer 2 is there
with exactly that problem. No pick in 8 seconds: both stop, and an ordinary customer comes.

**When.** Once after customer 1 on day 1. Then once a salon day, never before the VIP, a purchase to try, or in Compete. In co-op the first tap counts.

**It replaces something.** On day 1, customer 2 now gets a clay mask on loan (`Taste.offer`, the day's last customer): about five notes, no pay, and a promise of a toy for day 11.
The call takes that place, and the mask moves to day 2, where `Taste` already has a fallback. Adding the call on top of the loan would make the second customer worse.
A customer with a loan cannot have a surprise anyway.

**Callers.** Every twist for version 1 is something the game does today.

| Caller says | Twist |
| --- | --- |
| Something in my hair just beeped. | lost property: the remote |
| I'm always on the other line. | phone call |
| I lost my gum. Near my head. | gum |
| I sneeze at scissors. And Tuesdays. | sneezes twice as often |
| My wedding is in four minutes. | double tip while the timer is green |
| Five stars, I tip double. Four, I tell Mother. | five stars double the tip, less halves it |
| I am so thirsty. Do you also cut hair? | water in the middle of the cut |
| I buttered the scissors. You're welcome. | floppier arms for one customer |

The first two are always the first call: both are funny to look at and both have a lesson.

**How.**
- Solo, the next customer is already built behind the cover (`Shift` `leave` → `clear` → `spawnCustomer(s, chair, true)`, `c.waiting = "cover"`). Keep that.
  The call only adds a *twist* to that customer before `seated`, so nobody waits for a model and the caller's face never has to match.
- New: `shared/Callers` (pure: list, `pair(seed, last)`, `selfTest`), `server/Callers` (offer, check, apply), `client/Callers` (gloves, phones, two targets).
- Small hooks: `Shift` (offer, wait for the answer), `server/Surprises` (a way to plan a named surprise, like `force` but for a real visit).
- `Surprises.SURE` on day 2 must become "the one they have not met", or somebody who picked the remote gets the same joke twice.
- The two tip twists are franchise house rules (`Config.HOODS`: `rush`, `press`). Each order already carries its own `order.hood`, so one customer can have one.
  The slip then shows that neighbourhood's line, so check how it reads.
- Sneezing and floppy arms are set for the whole salon by the day's event (`today(s, "sneezeBoost")`, `Hands.event`). They need a small per-customer version.
  Sneezes also wait until two customers were served, so that caller cannot come on day 1.

**Cut line.** Four callers and no thrown phone is still worth shipping. The throw is the clip, so cut callers first.

**Worked if** more first-day players finish customer 2. Log `call_offered`, `call_picked` (which), `call_ignored`. If over 20% ignore it, it is in the way.

### B. Lost & Found: come back tomorrow

**What the player sees.** The sandwich pops out and flies to a shelf with a RING. At closing the card shows it with a shadow beside it: "SOMEBODY IS COMING FOR THIS TOMORROW."

**Both first calls leave something behind:** the remote, or the phone you smacked away. So the first closing card always has a name on it, and it is somebody they met. Tilly's sandwich
covers whoever let the phone call run out.

Next day that somebody sits down, points at the shelf and makes one claim:

> Brick, holding up the tiny shoe: "That's my shoe. I run marathons in it."

Hold it out to hand it over, or smack the reaching hand away. Then the truth: thanks and a finder's fee, or "...Fine. It was worth a try."

**Rules.**
- One line, one obvious fact, judged with the item in view. Fibs are silly, never tricky: "My remote! The one with wheels."
- Wrong is never expensive: they leave with it, wear it as a hat, and no money is lost.
- A claimed item keeps its place on the shelf as a photo with the owner's name, so the collection never goes down.
- The **first** claim comes on the next *salon* day, so a new player learns the loop in one sitting. After that one a *real* day.

**Items without new art.** The three we have, plus models that exist, scaled to hand size: flip phone, Mushroom Mug, Foam Cup, Good Egg, Kitty Minute, Prickle Pal,
Tin Vanilla, Best Plunge, Lunch Break, Soap Aloe, Pocket Money, Picnic Portable, a wig, a top hat, a monocle. Under 1,500 triangles each where checked.
Each needs a pinch point and a `found` height, as `LostProperty` has. Show about 18 silhouettes.

**How.**
- New: `shared/LostFound` (items, claims, `selfTest`), `server/LostFound`, `client/LostFound` (shelf and claim), one page in `MetaConfig.BOOK`.
- `Property` picks from the longer list. It builds its props up front, so load the one item that is due and not all eighteen.
- Saved in the slot: `lost = {[id] = count}`, `claim = {id, day, honest, seed}`. Clean both in `server/Save`. The claim's outcome is the server's alone.
- **Save trap:** an older server drops fields it does not know. Restart all servers at publish and never roll back.

**Cut line.** Six items, the Book page and claims by customers in the chair. The shelf in the room can follow.

**Worked if** players with a claim waiting return the next day more often than those without. Log `claim_waiting`, `claim_met` (right, wrong), by real day.

### C. Nap Raid: again and again

**What the player sees.** Closing time. The last customer is snoring. Three things stick out of an enormous head of hair. "GET OUR STUFF BACK."

- **Hold** one thing to pull. **Let go** to freeze. That is all of it: finger, mouse, Space or RT.
- The snore stops. The nose twitches. **One eye opens.** If you are pulling now, they stir. Three stirs and they wake with a scream, and you keep half.
- Pull without a break and the hair gets tight: the pop is loud and counts as a stir. Little tugs at the end come out silent. That is the skill.
- Each thing out goes on the pile in your other, wobbling hand, and something bigger appears in its place.
- **TIPTOE OUT** whenever you like, with all of it. Greed is the game.

**Why again.** Every loss is your own fault, and you know which pull it was. A round is 45 seconds at most. Sleeper, rhythm, things and depth change with the seed.

**How.**
- A third entry in `AfterHours.GAMES` and `ORDER`. The plan from the seed holds the snore windows and the items.
- The remote fits unchanged: `AfterHit(id, t, x, y)` with `x` = which of the three (0 = tiptoe out) and `y` = 1 hold, 0 let go. Both sides run the same sum over the holds.
- Needs: round length per game in place of the one `SECS` (16 uses in four files, plus the selftest), a `nap` counter in `Stylist`, three badges, a picture and a film in `HudAfter`.
- Reuse the glove, strands, lean and pop from `client/surprises/Property`, and a real `CustomerView` as Fly Swat does.
- The warning must be seen as well as heard: the sleep bubble stops and shrinks for 0.6 s, then the eye. First round: slower, with STOP! in large letters.
- Tests, like the other two: standing still scores nothing, holding blindly never reaches bronze, gold is possible on every seed, junk numbers are ignored.

**Decision for the owner: free retries.** I recommend AGAIN is free and unlimited, for score and medals only. The one free play a day still gives the gift box stamp and one thing
for the shelf. This gives up most of what a paid extra play could sell. That product does not exist yet (`Config.AFTER.product = 0`). Without free retries this game cannot do its job.

**Cut line.** Skip the growing pile and use five items. Never cut the eye, the tight hair or AGAIN.

**Worked if** most who play once play again in the same evening. Log rounds per evening and how each ended: woke, tiptoed, time. If over half wake in round one, slow it down.

---

## 5. Small fixes worth doing while in there

1. **Let the event deal its own minigame.** Wigpocalypse should always be Wig Rescue, and Lord of the Flies always Fly Swat. Today both can advertise a game you do not get. (S)
2. **Goals that mention the fun parts:** "Play a minigame", "Pull out a lost item", "Survive a phone call". (S)
3. **Free AGAIN for the two old minigames**, by the same rule as Nap Raid. (S)
4. **Surprises from day 3** and not day 4, if Two Phones slips. One number: `Surprises.DAY`. Mind the VIP. (S)

## 6. For whoever builds

- **Shared files are busy.** At the time of writing `Shift`, `server/Reactions`, `HUD`, `init.client`, `Orders` and `server/Daily` had uncommitted edits. Nap Raid needs none of them for
  its core. Two Phones and Lost & Found both hook into `Shift` and `Surprises`, so one agent should own those hooks.
- **No new sounds needed.** Snore, creak, pop, ring, clatter and gasp are uploaded.
- **New words** go in `design/Localization.csv`. No long dashes. Try every line on the smallest phone with `tools/analysis/phone.py`.
- **Owner test keys:** add each one to pause → TEST, or nobody can review it in the morning.
- **Ratings:** Nap Raid is "get our things back", never stealing. Smacking a hand or a phone is not a slap on a person. No new item may be sold or come from a paid box.

## 7. Not checked

- Nothing was played. Fun, readability on a real phone and the claim that Nap Raid is tense are judgement.
- The names (Nap Raid, Two Phones, Clump) were not searched for on Roblox. Do that before they go on a thumbnail.
- Decor models at hand size in hair were not rendered. Some may look odd or need a different grip.
- I did no market research. That is in `hillclimb_market.md`, and the player-loss analysis is in `hillclimb_diagnosis.md`, both written by other agents at the same time.
