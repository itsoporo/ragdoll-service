# Ragdoll Service · The sunroof

Start with [the phone sheet](phone.png) and [the script, description and bio](script.md). The top row of the sheet is the five store thumbnails. Below it are five social covers in ad order.

| Deliverable | Where to look |
| --- | --- |
| Captioned dev log with game sounds | `devlog2_no_vo.mp4` · 41.5 seconds. The voiced version defaults to `devlog2.mp4`. |
| First store pick | [Granny sees the clippers](thumbnails/01_granny.png). Compare [the moment before the slip](thumbnails/02_the_trim.png) at phone size. |
| Five 1920 × 1080 game thumbnails | [thumbnails](thumbnails/) · text-free crops of real gameplay |
| Five 15-second social clips and matching 1080 × 1920 PNG covers | [ads](ads/) · the MP4 and PNG share the same stem |
| Nine clean frame exports | [screenshots](screenshots/) · original Studio frame size except the tighter crop for Thumbs Up |
| Narration | [voice.tsv](voice.tsv) · one-based clip number, in point, out point and exact text, tab-separated, in seconds |

The videos and source recordings are local. Git contains the stills, scripts and timing sheet. The game remains in development. Check the profile’s Discord destination before posting the social copy. No link was supplied or added.

## Voice handoff

Run these commands in this folder with Python 3.10+, NumPy, Pillow, FFmpeg and FFprobe. The reference font is Windows Arial Black. The two commands below are alternatives. Each copies the picture stream, lowers the game effects under the voice and creates a new stereo mix. The voice step needs the no-voice master and no raw video.

```powershell
python build.py --voice "C:\path\aligned.wav"
python build.py --voice "C:\path\lines" --output devlog2.mp4
```

For a single track, place the lines on a 41.5-second timeline starting at zero. Include the pauses. For a folder, put each trimmed read in one file named `01.wav` through `19.wav`. MP3, FLAC, OGG and M4A also work. Fit each read inside its window. The script rejects overlong reads and preserves shorter ones at natural speed. Keep the pause between “For speed” and “I’m on decorating duty now.”

## Rebuild and review

```powershell
python build.py --art --ads
python review.py --takes
python review.py --only devlog2.mp4
```

The last command checks a voiced export after mixing. To rebuild from source, retain the local `raw` folder, including the menu captures with the temporary session code. Keep those sources private. The cut uses open, modes, visit, meridian, salute, sunroof, glasses, rating, verdict and fan. The thumbs-up still also uses heart. All footage is from the same Roblox place, shot in Studio. The code column is excluded from the published framing. The blur behind the menus comes from a separate storefront frame.

- The solo edit uses real mode selections and the empty spectator list. The [group storyboard](multiplayer_storyboard.md) is an alternate production plan. No extra players, gloves, or spectators were composited.
- Studio recorded video only. The soundtrack uses the project’s own ambient room tone, clippers, customer reactions and UI effects from [audio](../../../audio/), synchronized in the edit. The Time Stone uses the game’s suction, whoosh, sparkle and bell sounds. No music or generated voice is baked into the master.
- The Studio profile used a progressed save with clippers, Time Stone, gold cape, throne, the Meridian on the right glove and Lunch Break in inventory. The HUD was hidden locally for clean shots. The gameplay, flying glasses and final score are real. The rewind restores the brows and leaves knocked-off glasses off by design. The edit compresses the cooldown between activations.
- The sleeve crossed the tool tray on an early take. The local sleeve fix preserves its projection while clearing the counter. The main cuts and reaction were recorded again. Earlier sessions produced some Studio mesh-budget warnings. The retained close-ups show the modeled face, hair, hands, watch and clippers. No simplified background foot is used as a subject.
- The source review covered 30 recordings and 5,942 decoded frames. One unused brow take triggered the brightness change check during rewind. The finished 1,245-frame dev log and five 450-frame ads passed duration, stream, peak and individual frame checks. Review sheets in `work` are in row order with 100 frames per page. They include unused takes. The checks flag blank frames and isolated flashes. Review the frame sheets for framing, geometry, identity and timing.
- A standalone narration track and a folder of 19 test cues were both mixed locally. The H.264 stream hashes matched the unvoiced master. The test mixes stay under `work`.

## Creative choices

[Roblox’s thumbnail guidance](https://create.roblox.com/docs/production/publishing/thumbnails) informed the 16:9 format and 1920 × 1080 exports. [YouTube’s short-form interview](https://blog.youtube/creator-and-artist-stories/youtube-shorts-deep-dive/) informed the immediate visual joke. [TikTok’s creative guidance](https://ads.tiktok.com/help/article/creative-best-practices) informed the vertical, captioned social cuts. The opening puts the missing hair on screen before the feature list. The gold watch sets up a freeze on the exact frame the glasses leave Granny’s face. The game’s own scorecard supplies the second punchline.

For a first comparison, post the sunroof and glasses edits with similar distribution. Compare early exits, completion and shares per thousand views over equal windows. These are creative options. No campaign ran and no money was spent.
