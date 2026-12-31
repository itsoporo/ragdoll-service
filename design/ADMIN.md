# Moderator commands

Type them in the game's normal chat. Other players do not see the line, and the answer appears in your chat only. Your Roblox account needs chat switched on. Somebody who is not a moderator gets no answer at all.

`NAME` is the **username** (the one with the @ on the profile), not the display name. A user id works too: `/ban 123456789 7d spam`. For a username made only of digits, put @ in front: `@12345`.

| Command | What it does | Example |
|---|---|---|
| `/cmds` | Lists the commands | `/cmds` |
| `/lookup NAME` | User id, and day, cash and customers served for each save slot. Works offline too (then as of the last time each slot was closed) | `/lookup Bob_1` |
| `/announce TEXT` | A notice on everybody's screen, this server only. 120 letters at most, goes through Roblox's text filter | `/announce Restarting in 5 minutes` |
| `/kick NAME REASON` | Off this server. They can rejoin. The reason is optional | `/kick Bob_1 Stop spamming` |
| `/ban NAME TIME REASON` | Out of the whole game, on every server. Works when they are offline. The player sees the reason | `/ban Bob_1 7d Harassing players` |
| `/unban NAME` | Lets them back in | `/unban Bob_1` |
| `/money NAME AMOUNT` | Adds cash to the save they are playing. 1 to 10000 each time | `/money Bob_1 500` |
| `/reset NAME confirm` | Wipes **all** their saves. No way back in the game | `/reset Bob_1 confirm` |

`TIME` is `30m`, `12h`, `7d`, `2w` or `perm`. A ban also covers accounts Roblox thinks belong to the same person.

## Limits

- `/money` and `/reset` only work on somebody who is on the same server with their salon open.
- You cannot kick, ban or reset the owner or anybody whose rank is the same as yours or higher.
- You cannot give yourself money (the owner can).
- One command a second.

## What a reset does

It closes their salon, wipes all 12 slots (8 solo, 4 co-op) and opens slot 1 as a new salon. They are back on the title, and PUNCH IN plays the opening film.

To only watch the film (group owner): pause, DEV, OPENING FILM, PUNCH IN. It runs in a blank test slot; RETURN TO SAVE goes back to the real one.

It keeps everything on the account: game passes, gifted passes, the Starter Pack, settings, used promo codes and the daily card. Cash booked on the account is paid again into the fresh slot it was booked for. That is mostly bought and gifted cash, but daily bonuses and promo codes are booked the same way, so a reset player can start with some money. Money from `/money` is gone.

Leaderboards are not touched. Take a cheater's score off by hand in the Creator Hub's data store manager (`FloppySalon_Stars` and the other ordered stores).

If it answers "NOT finished", run it again.

## For the owner

**One time in Studio, before publishing:** click `Players` in the Explorer and tick `BanningEnabled` in Properties. Scripts cannot switch it on. Without it `/ban` and `/unban` answer "NOT banned" with Roblox's error. Every other command works without it. Bans only take effect in the published game, not in Studio.

**Who may use the commands:** by default only the owner of the Factorial Studios group. To add somebody, open `src/server/Admin.luau`, then publish and restart the servers:

- One person: add a line to `MODERATORS`, their user id and the rank they act with, for example `[123456789] = 100, -- Bob_1`. Use 100: fans who join the group have rank 1, and a moderator can only act on people below their own rank.
- A group role: set `MIN_RANK` to that role's rank number. Everybody at that rank or higher is then a moderator. Never set it to 1, that is every fan in the group. The role must be public.

To remove somebody, delete the line or take the role away. Roblox remembers ranks for a while, so a server that is already running may let them go on until it restarts.

**The log:** every use on a player, refused ones included, and every announcement is printed in the server log and stored in the data store `AdminLog_v1`. The key is `<target's user id>/<time>_<random>`, so all entries about one player are together. See it in the Creator Hub under Data Stores.

Bans can also be seen and lifted in the Creator Hub, under the experience's moderation pages.
