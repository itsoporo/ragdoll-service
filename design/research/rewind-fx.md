# Rewind screen effect: what other games do, and what `FxRewind` took from it

Written 2026-12-29. Mostly from search results and write-ups, not from playing the games again.

| Seen in | What it does | Here |
|---|---|---|
| [Prince of Persia film](https://www.awn.com/vfxworld/prince-persia-rewind-dagger-time) | the picture itself is warped and leaves ghosts; made on purpose not to look like a video tape | the picture stretches and leans; no scan lines, no "REW" |
| Life is Strange ([Game Informer](https://www.gameinformer.com/games/life_is_strange/b/pc/archive/2015/01/23/dontnod-details-the-rules-of-time-manipulation-in-life-is-strange.aspx), [PC Gamer](https://www.pcgamer.com/life-is-strange-dev-diary-discusses-time-travel)) | double exposure, colours leave the scene | colours fade, light comes from the edges |
| [Rewind tutorial after Prince of Persia](https://code.tutsplus.com/how-to-build-a-prince-of-persia-style-time-rewind-system-part-2--cms-26363a) | blur, and sound slowed or reversed | a little blur on each tick; the whoosh low going in, high coming out |
| [Rewinding time in Unity](https://www.gamedeveloper.com/design/time-manipulation-in-unity-rewinding-time) | without a change of picture players did not know that time ran backwards | three clear beats: catch, run, let go |
| Tracer's Recall (Overwatch) | space bends round you, very short | the lurch of the field of view in the catch |
| Doctor Strange, the Time Stone | green light, turning rings of signs | green, and a dial of our own drawing (not the film's) turning back in ticks |

Rules that came out of it
- The middle stays clear: what the player looks at is the customer coming undone.
- Everything falls **into** the middle and closes; only the last ripple runs out. That says "backwards" without words.
- 2.5 ticks a second: under the three flashes a second of the accessibility rule (WCAG 2.3.1). With Reduced Motion only colour and light.
- Roblox has no screen shaders. A camera CFrame whose axes are not square bends the picture
  ([devforum](https://devforum.roblox.com/t/camera-distortion-effects/1550184)); it is not documented, and it
  [breaks ClickDetectors](https://devforum.roblox.com/t/clickdetectors-break-when-camera-cframe-is-distorted-through-shearing/2290275)
  while it lasts, so take no clicks on the world during a rewind.
