# Ragdoll Service · Game-page preview

Use **[ragdoll_service.mp4](ragdoll_service.mp4)** for the experience detail page. It runs 22 seconds at 1920 × 1080, 16:9, 30 fps, H.264 with stereo AAC. The project’s instrumental barbershop loop and game effects are the entire soundtrack. [ragdoll_service_no_voice.mp4](ragdoll_service_no_voice.mp4) has the same picture and no audio stream. Both work muted. The first cut is kept as [ragdoll_service_v1.mp4](ragdoll_service_v1.mp4).

## Upload one version

Once the game is public and the shown features are live, select **Ragdoll Service → Configurations → Places → start place → Videos** in Creator Dashboard. Select the main MP4, check the preview and submit it for moderation. Roblox shows an approved preview first on the detail page and may show it on Home. No upload, purchase or publish was made here.

- The [Creator Hub thumbnail rules](https://create.roblox.com/docs/production/publishing/thumbnails) allow three free uploads per month. Rejections count. Keep gameplay representative and suitable for a broad audience. Use sparse gameplay captions, real UI and game branding. Leave out voice-over, voice chat, lyrics, external material, promotional claims and violent contact.
- The [Dashboard upload panel](https://devforum.roblox.com/t/video-thumbnail-upload-failing-despite-meeting-requirements/4591866/2) lists MP4 or MOV, 60 seconds maximum, 100 MB maximum, 16:9 at 640 × 360 through 1920 × 1080, with 15 Mbps recommended. The public thumbnail guide omits those numeric video limits. Check the live panel before spending a slot.

## Capture and rebuild

Every shot is recorded gameplay in motion, from the first devlog and the Studio takes in [devlog2/raw](../devlog2/raw/). There are no screenshots, mode menus or rewind. The first devlog is portrait, so its shots run as side-by-side panels that keep the whole customer in view. No multiplayer round, new builder or gift opening appears, because none has been recorded. The [shot list](storyboard.md) names each source and the takes still to record.

Run `python build.py` here with Python 3.10+, Pillow, NumPy, FFmpeg, FFprobe, zstd and Windows Segoe UI Black (or set `PROMO_FONT`). Keep the local source MP4s and repository audio. Drop trimmed clips into `pickups/` under the names in the shot list, then run again. Missing clips leave the existing cut or are omitted. The script ignores capture audio, verifies both movies and extracts review sheets in `.work/`. Review new footage for privacy and accuracy before upload.

## A screen inside the salon

That requires a separate moderated [video asset](https://create.roblox.com/docs/ui/video-frames) with permission for the experience. Roblox lists 13+ ID verification and 2,000 Robux per asset upload. A wall screen would use a SurfaceGui containing a VideoFrame with the approved asset ID, Playing and Looped enabled. Use the silent version there so the salon soundtrack stays audible.
