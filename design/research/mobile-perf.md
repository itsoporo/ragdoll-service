# Mobile performance: runtime skinned meshes, editables and the salon

For the current build, see the [December 29 offline audit](mobile-perf-audit.md). The December 23 hot spots
and proposed tiers below predate the split head, strands, client-built salons and the cloth solver.

Research date 2026-12-23. Code read at branch `salon-game` (working tree, uncommitted edits by others included).
Sources are tagged **[doc]** (create.roblox.com), **[staff]** (Roblox staff announcement), or **[forum]** (community
report, not confirmed by Roblox). Numbers from [forum] sources are hypotheses to verify on a device.

---

## 1. What the sources say

### 1.1 Editable memory budget and failure handling

- **Client budgets are strict, server and Studio are unlimited.** "EditableMesh has strict client-side memory budgets,
  although the server, Studio, and plugins operate with unlimited memory." Same wording for EditableImage. [doc: EditableMesh, EditableImage]
  So Studio Play Solo on a PC tells you nothing about the phone budget.
- **Creation returns nil when the budget runs out.** `CreateEditableMesh`, `CreateEditableImage`, `CreateEditableMeshAsync`,
  `CreateEditableImageAsync`: "If the device-specific editable memory budget is exhausted, creation will fail and this method
  will return nil." [doc: AssetService]. Forum users also report a thrown error, "Failed to create EditableMesh that was
  requested due to reaching memory budget limits" [forum: "Editable mesh memory budget reached"]. Handle both: `pcall` and a nil check.
- **`CreateMeshPartAsync` throws on failure** rather than returning nil. [doc: AssetService]
- **Destroy() frees the budget.** Parts that still point at a destroyed editable fall back to an empty mesh or a black image. [staff: Client Beta, Nov 2024 / Jan 2025]
- **Image cost scales with pixel count.** "one 1k x 1k image uses the same budget as four 512 x 512 images." [staff: Client Beta]
  A 256x256 image therefore costs about a quarter of a 512x512 one (inferred from the same rule).
- **Fixed-size meshes are cheaper.** "A fixed size EditableMesh consumes less memory and should be preferred when possible."
  Asset-loaded meshes default to `FixedSize = true`. Empty `CreateEditableMesh()` meshes are always unbounded. [doc: AssetService]
  A fixed-size mesh can still move existing vertices; it just can't add or remove any. [staff: Client Beta]
- **Hard limits:** 60,000 vertices and 20,000 triangles per EditableMesh; up to 4 bones per vertex; max image 1024x1024. [doc]
- **One image upload per frame:** "Only a single EditableImage can be updated per frame on the display side." Three images
  edited in one frame take three frames to show. [doc: EditableImage]
- **No API reports the remaining budget.** None is documented, and the forum confirms people are still asking for one. The only signal is the nil or error on creation. [doc: AssetService, forum]
- **Count cap (unconfirmed):** forum users report a cap of about **8 EditableMeshes and 8 EditableImages per client**,
  "8 no matter what you do", with the vertex and triangle caps tracked separately. Nobody from Roblox has confirmed it. [forum: "Remove Editable Mesh/Image limit on the client", Jan-Feb 2026]
  Another thread reports a budget error after only 3 meshes cloned via `CreateEditableMeshAsync(Content.fromObject(...))`. [forum]
- **Static content escape hatch (2026):** `AssetService:CreateDataModelContentAsync` bakes editable mesh or image data into
  static `Content` that "do[es] not use up Editable* memory budgets". It shipped to published experiences on 2026-05-18.
  Client-baked content is local to that client, and server-baked content replicates (200 MB server cap). The documented
  pattern is to bake, build the MeshPart, then `Destroy()` the editables. To edit again, pass the content to
  `CreateEditableMeshAsync` / `CreateEditableImageAsync`. [staff: "Introducing CreateDataModelContent", 2026]
  **Not stated: whether bones and skin weights survive the bake.** Test this before relying on it for skinned meshes.
- **Raycasts use the bind pose.** `RaycastLocal` and `FindClosestPointOnSurface` run against bind-pose geometry, not the
  deformed mesh. CustomerView already corrects for this with per-bone inverse transforms. [doc: EditableMesh]. Roblox lists
  "Performance and bug fixes for the EditableMesh Raycast APIs" as upcoming work [staff: Improvements, Jul 2025], so measure
  raycast cost on the device.
- The Client Beta post says the APIs are designed for "a limited number of Editable* objects created and being edited at the same time". [staff]

### 1.2 Skinning and Bone.Transform

- Staff figure: skinned MeshParts cost the GPU about **10-15% more** than unskinned. CPU cost depends on how much of the mesh is skinned to Bones rather than Parts. [staff reply in "Skinned MeshParts are live"]
- Writing many `Bone.Transform` / `Motor6D.Transform` values per frame is reported as costly. There is no bulk setter, and a feature request asks for one. [forum]
  The practical rule is to write fewer Transforms: skip bones at rest and skip customers you can't see.

### 1.3 Device detection and graphics quality

- Roblox scales rendering automatically per device. It also lowers internal render resolution and, on low-memory devices,
  drops texture mip levels. [doc: Design for performance; staff reply on blurry textures, forum]
- **Do not change visual effects based on `UserGameSettings.SavedQualityLevel`:** it "makes it harder for the engine's
  automatic scaling to work". [doc: Design for performance] It also reads `Automatic` for most players and never tells you
  the level Automatic picked. [forum, several threads]
- Usable client signals: `Stats.FrameTime` (client only), `Stats.RenderCPUFrameTime`, `Stats.RenderGPUFrameTime`,
  `Stats:GetTotalMemoryUsageMb()`, and `Stats:GetMemoryUsageMbForTag()`. [doc: Stats]. Editable creation results (nil or not) are the only budget signal.
- Pick at least one "baseline" low-end device and test on it throughout development. Studio memory numbers are far higher
  than on a device, and the device emulator does not measure memory accurately. [doc: Design for performance]
- Frame budget: 16.67 ms at 60 fps. Example scene budget for a baseline device: under 1,000 draw calls and 1,000,000 triangles (illustrative, not a limit). [doc]

### 1.4 StreamingEnabled

- Streaming is on by default for new Studio places and can't be set from scripts. `StreamingMinRadius` defaults to 64 and
  `StreamingTargetRadius` to 1024. `StreamOutBehavior.Opportunistic` lowers memory. `StreamingIntegrityMode.PauseOutsideLoadedArea` is recommended. [doc: Instance streaming]
- The default replication focus is the character's PrimaryPart, and `Player.ReplicationFocus` overrides it. The docs don't say what streams when there is no character and no focus. [doc]
- Client-created instances are exempt from streaming out unless parented under a server-created instance. [doc]
- `Persistent` models never stream out, but the docs warn against overusing it. Atomic models should be awaited with `WaitForChild` on the model itself. [doc]

### 1.5 Lighting cost by technology

- `Lighting.Technology` is **deprecated** and superseded by `LightingStyle` (Realistic / Soft) plus `PrioritizeLightingQuality`.
  Mapping: Future = Realistic + Prioritize on; ShadowMap = Soft + Prioritize on; Voxel = Soft + Prioritize off.
  Realistic with Prioritize off uses Future "with a shorter shading distance". **Neither new property is scriptable**,
  so per-device lighting control from scripts is limited to light count, `Light.Shadows`, light range, post effects and `CastShadow`. [staff: Unified Lighting, fully live 2025-07-23; doc: Lighting]
- "Handling shadows is an expensive process." Disable `Light.Shadows` where they aren't needed, turn `CastShadow` off on
  small parts, limit light range, and use fewer lights. "The Roblox engine automatically degrades shadow quality as client
  graphics quality level decreases." MicroProfiler scopes: `computeLightingPerform`, `LightGridCPU`, `ShadowMapSystem`. [doc: Improve performance]
- `GlobalShadows` voxel shadows are recalculated when BaseParts move. [doc: Lighting]

### 1.6 Particles

- Particles and decals "don't batch well and introduce additional draw calls"; "property changes to ParticleEmitters can
  have a dramatic impact on performance". Overlapping partial transparency forces the same pixels to be drawn many times (overdraw). [doc: Improve performance]
- Particle count = Rate x Lifetime. [doc: ParticleEmitter]. The engine throttles emitter `Rate` at lower graphics quality.
  One estimate is `Rate * level / 10`, and staff call it intended. Whether `Emit(n)` is throttled too is disputed. [forum]

### 1.7 UI

- There is no official UI performance page. Forum guidance (weak evidence): `TextScaled` costs CPU and memory, so prefer a
  fixed `TextSize` with `AutomaticSize`. Many `UICorner` / `UIStroke` instances are reported to lag mobile, but the threads are anecdotal and old. [forum]
- Highlight: up to 255 simultaneous instances, and a disabled one still takes a slot. [doc: Highlight]

### 1.8 Rendering, physics and memory basics

- Meshes that share the same `MeshContent` and material draw in one call (instancing). Every EditableMesh-driven
  MeshPart is unique, so each one is its own draw call. Built-in materials use far less memory than custom textures. A
  1024x1024 texture uses 4x the memory of a 512x512 one, and most minor images should be 256x256 or smaller. [doc]
- Anchor everything not driven by physics. Set `CanTouch` / `CanQuery` false when not needed (collision data stays in
  memory otherwise), and use `CollisionFidelity.Box` for small anchored parts. [doc: Improve performance]

### 1.9 MicroProfiler workflow (from the docs)

1. Phone: Settings, then MicroProfiler **On**. On a PC on the same Wi-Fi, open `http://<phone-ip>:1338`. Append `/90` to
   capture 90 frames instead of 30. **Re-capture** fetches fresh frames and **Save to file** writes
   `microprofile-<date>-<time>.html`. Desktop and Studio use `Ctrl+F6` (`Ctrl+P` pauses). Dumps go to `%LOCALAPPDATA%\Roblox\logs`. [doc: MicroProfiler]
2. Bar colour: **orange** means jobs (scripts, physics, animation) are slower than render. **Blue** means render-bound.
   **Red** means render-bound with GPU wait over 2.5 ms (GPU limits: complexity, texture size, effects). [doc]
3. Script scopes appear as `RunService.PreSimulation`, `PreRender`, `Heartbeat` and so on. Add your own with
   `debug.profilebegin("Name")` / `debug.profileend()`. [doc]
4. Server: `Ctrl+F9`, then MicroProfiler, Server tab, up to 60 frames. [doc]

---

## 2. Hot spots in this code

Line numbers are as of this read. Files are being edited by others, so re-check them before acting.

### 2.1 Editable budget: the biggest risk

| Where | What | Budget use |
|---|---|---|
| `src/client/MeshBuilder.luau:23` | head: one unbounded EditableMesh per customer (6,182 verts / 11,574 tris, `src/shared/meshes/HeadData.luau:4`) | 1 mesh per customer |
| `src/client/Hair.luau:8,23` | hair: one unbounded EditableMesh per customer, `MAX_TRIS = 19500` (just under the 20k cap), up to 32.5k verts, `DoubleSided` (`:124`) | 1 mesh per customer |
| `src/client/Skin.luau:9,185` | skin: one 512x512 EditableImage per customer | 1 image per customer |
| `src/shared/Config.luau:7-11` | 3 chairs, all built on every client at once | x3 |
| `src/client/Hands.luau:221` (via `init.client.luau:150`) | local left and right hands are EditableMeshes too | 2 meshes |
| `src/client/Hands.luau:522-523` | **each remote player adds 2 more EditableMesh hands** | +2 meshes per player |
| `src/client/Hands.luau:552` | remote hands are destroyed after 5 s without packets and rebuilt on the next packet | create/destroy churn |

With 3 customers that is 6 meshes plus 3 images, and the local hands make **8 meshes**. That sits exactly at the
community-reported cap of 8 before any second player joins, and every extra player pushes past it. The
memory budget is device-specific, so low phones may fail even earlier.

What a failure does today:
- The head failing drops the whole customer (`CustomerView.luau:152-156`), so the player can't serve that chair. This is **game-breaking**.
- `Hair.luau:23` and `Skin.luau:185` call the create APIs **without pcall**. If they throw (the forum-reported behaviour),
  `CustomerView.new` aborts inside the pcall at `init.client.luau:84`. If `Hair.new` throws, the skin image (`:143`) and
  the head mesh and part (`:145`) are never destroyed, so the budget leaks until the client leaves.
- With no hair mesh the customer shows bald and the haircut can't be seen, even though the order is a haircut.
- Hands fall back to part gloves (`Hands.luau:232-246`), which is fine.

Structural observation: **the head and the hands never change topology or vertex data after they are built.** Only bones move them.
The head needs an EditableMesh only for `RaycastLocal` (`CustomerView.luau:787`), and every customer shares the same
HeadData. Hair needs editing only on the chair being cut, and skin only on the chair being painted.

### 2.2 Per-frame CPU (scripts)

- `CustomerView.luau:192`: each customer has its own `PreSimulation` loop that runs **for all 3 chairs whether visible or not**.
  The player sees one chair at a time, and chairs are 20 studs apart (`Config.luau:6`).
- `CustomerView.luau:20,674-681`: springs step at a fixed `DT = 1/120` with `MAX_STEPS = 12`. At 30 fps that is 4 substeps
  per customer per frame. After a hitch it is 12, which makes the next frame slower too (a spiral of death).
- `CustomerView.luau:439-450`: `_targets` blends 13 poses x ~24 bones every frame, about 300 inner iterations per customer.
- `CustomerView.luau:682-686`: every animated bone's `Transform` is written every frame, even at rest.
- `CustomerView.luau:785-832`: `raycast` runs 2-4 `RaycastLocal` calls on the 11.6k-tri head **every frame**
  (`init.client.luau:396`), plus `Tools.pick`, which rebuilds its filter list each frame (`Tools.luau:466-475`).
- `Hands.luau:349-355,366-401`: 3 substeps with `Orthonormalize`, then a per-bone loop with `string.sub` calls, every frame
  for 2 local hands **and every remote hand on every chair** (`Hands.luau:549-558`).
- `Skin.luau:101-178,200`: spawning a customer rasterizes the full 512x512 base in Luau (262k `writeu32`, then every
  triangle's pixels) and uploads 1 MiB **on the main thread in one frame**. Expect a visible hitch when a customer
  arrives. Lua heap is about 1.6 MiB per customer (`:191-194`).
- `Skin.luau:434`: `_composite` allocates a new buffer for every dirty rect every frame while painting, which causes GC churn.
  Slap marks re-dirty their area every 0.1 s until they fade (`:525-537`). Off-screen chairs with remote players working on them composite too.
  Only one EditableImage upload is shown per frame, so 3 skins compete.

### 2.3 Rendering and lighting

- `default.project.json:63`: `"Technology": "Future"` is deprecated and maps to Realistic + PrioritizeLightingQuality. It is not scriptable per device.
- `World.luau:201,225`: three `PointLight`s with `Shadows = true`, range 17, one per chair. Shadowed lights are the most expensive light type.
- `World.luau:515-526`: the server `flickerLoop` toggles `Light.Enabled` and `Color` every 0.05-0.6 s. That replicates to every
  client and keeps changing the lighting, which costs network and lighting work and can't be tiered per device.
- `World.luau:321-345`: Bloom, Atmosphere and ColorCorrection, plus `GLASS` Reflectance 0.35 on mirrors (`:21`) and Neon windows (`:105,110`).
- `World.luau:37-54`: one Part per floor tile, plus inlay strips (`:58-65`). Combined with ShopTiers and Decor this reaches about 2,500 parts per tier.
  `Kit.luau:37-39` already turns off `CastShadow` below 1.5 studs. But `Kit.box` leaves `CanQuery = true` on every non-solid prop (`:35-36`).
  Note that `World.luau:12-13` requires `ShopTiers` and `Decor`, which are not in `src/server` yet.
- Customer bits: pimples, blackheads and spinach are separate parts moved with `BulkMoveTo` (`CustomerView.luau:651`). This is already good.

### 2.4 Particles

- `World.luau:405-413`: the renovation dust is `Rate 260` x lifetime up to 2.6 s, so roughly 680 smoke quads up to 7 studs
  across fill the whole room. That is heavy overdraw at the exact moment the map is rebuilt, which is already a spike.
  It is server-created, so clients can't scale it per device.
- `World.luau:471`: room-wide sparkle at rate 160 for 1.2 s, also server-side.
- `Tools.luau:574-597`: up to 60 unanchored physics `Part`s for clippings, each created and destroyed per burst
  (Instance churn). `Hair.luau:202-245` already pools its clippings. Tools emitters (`Tools.luau:601-657`) are reused and fine.

### 2.5 UI

- `HUD.luau:166-185`: the cut reference makes up to ~160 cells x 2 views x 2 rows, so **up to ~640 Frames, each with a
  UICorner**. They are rebuilt per customer and resized and recoloured every 0.4 s (`HUD.luau:200-205`).
- `HUD.luau:600-615`: tool-bar text, visibility and colour are rewritten every frame. `Orders.score` runs every 0.4 s (`:622`).
- `Tools.luau:670-701`: `popText` builds a BillboardGui with `TextScaled` and tweens it with a `task.wait()` loop per pop.
  `Kit.luau:122`: `TextScaled` on every SurfaceGui sign. `UIStroke` is used across the HUD (`HUD.luau:54`) and on bubbles (`init.client.luau:131`).

### 2.6 StreamingEnabled

- `init.server.luau:4` sets `CharacterAutoLoads = false`, so nobody has a character and the default replication focus is gone.
  The docs don't say what streams in that case.
- `ragdoll-service.rbxlx` / `default.project.json` set no streaming properties at all. The behaviour therefore depends on the place's
  default, which is ambiguous for a Rojo-built place.
- The whole game is one 68x30-stud room (`Kit.luau:10`). Everything is inside the default 64-stud min radius anyway, so
  streaming saves almost no memory here and adds risk: parts arriving late or missing.
- Customers, hands, tools and FX are client-created, so streaming never touches them. Editables are client-side too.

---

## 3. Quality-tier plan

### 3.1 Structural fixes (do these regardless of tier)

1. **Take the head and the hands off the editable budget.**
   - Preferred: upload HeadData and HandData as normal skinned mesh assets (the Blender pipeline in `tools/` already
     produces them) and spawn them as ordinary MeshParts. Zero editable budget, and instancing applies.
   - Or, at runtime: build each once, bake with `CreateDataModelContentAsync`, create MeshParts from that content
     (reused by every customer and every remote hand), then `Destroy()` the EditableMesh. **First verify that bones and skin weights survive the bake.**
   - Keep **one hidden shared head EditableMesh** (not parented, never rendered), used only for `RaycastLocal`. All customers share HeadData, so one is enough.
   - Result: 1 query mesh, 3 hair meshes and 3 skin images. Remote players cost nothing, and the count is under 8 with room to spare.
2. **Hair: fixed-size, and only the focused chair stays editable.** After the first build, bake the hair and reload it with
   `CreateEditableMeshAsync(content)`, which is fixed-size by default and cheaper. `Hair:refresh` only moves existing vertices,
   so fixed-size works. For chairs not in view, bake to static content, destroy the editable, keep applying ops to the
   state, and rebuild when the camera moves to that chair (`CameraRig.setChair`, `init.client.luau:263`).
3. **Skin: only the focused chair keeps a live 512 image.** The other chairs keep their last baked image as static content.
4. **Make every create call fail soft.** `pcall` plus a nil check at `Hair.luau:23` and `Skin.luau:185`. In `CustomerView.new`,
   destroy anything already created on any failure. If the hair mesh fails, **show hair length as scalp vertex colours** on the head mesh,
   using the existing `colorId` map and `MeshBuilder` `colorOverride`, so haircuts stay playable.
5. **Spread the skin bake across frames.** Rasterize in row chunks with `task.wait()` between them (the docs recommend ~5 ms per frame slices), or bake while the customer walks in.
   Reuse one scratch buffer in `_composite` instead of allocating per rect.
6. **Move the flicker loop and renovation particles to the client.** The server already fires `"renovate"` (`World.luau:458`),
   so the client spawns dust and sparkle locally, scaled by tier. The server stops toggling `Light.Enabled`.
7. **Pin streaming explicitly.** Set `Workspace.StreamingEnabled = false` in `default.project.json` (small single room, no
   characters). If it must stay on, set `Player.ReplicationFocus` to a server part at the room centre, or set the `Salon` model to `ModelStreamingMode.Persistent`.
8. **Add profiler labels** (`debug.profilebegin`) around: `CustomerView:_frame` (step, targets, transforms, hair, skin), `CustomerView:raycast`,
   `Skin:_bake`, `Skin:_composite`, `Hands.step`, `Tools.pick`, `HUD.update`.

### 3.2 Picking the tier

Don't key visuals off `SavedQualityLevel` (see 1.3). Scale only **our own** costs: editables, springs, hair density, our particles, our UI.

- **Initial guess:** `UserInputService.PreferredInput == Touch` starts at Mid. Anything else starts at High.
- **Budget probe:** at join, create editables in priority order: focused chair's skin and hair, then the other chairs.
  The first nil sets the editable tier. Never retry creation in a loop.
- **Adaptive:** keep a 5 s rolling median of `Stats.FrameTime`. Drop one tier if it stays above 1/28 s for 5 s. Raise one
  tier only if it stays below 1/50 s for 30 s, and at most once per minute. Log `RenderGPUFrameTime` and
  `GetTotalMemoryUsageMb()` with each tier change for tuning. Don't hard-code memory thresholds until they are measured on the baseline device.
- **Settings toggle:** add a HUD settings override ("Performance mode") next to the existing Steady hands toggle (`HUD.luau:384`).

### 3.3 Tiers

| Knob | High (desktop, flagship) | Mid (default on touch) | Low (phones that miss 30 fps) | Survival (editable create failed) |
|---|---|---|---|---|
| Live editable skin | focused chair 512 | focused chair 512 | focused chair 256 (1/4 budget) | none: flat tag colours (already supported, `CustomerView.luau:148-150`) |
| Other chairs' skin | baked static | baked static | baked static | flat colours |
| Hair cards (`Hair.luau:8,40`) | `MAX_TRIS` 19,500, up to 4 per cell | 10,000, up to 2 per cell | 5,000, 1 per cell, `DoubleSided` off | scalp vertex colours |
| Spring step (`CustomerView.luau:20`) | 1/120, max 12 steps | 1/90, max 6 | 1/60, max 3 | 1/60, max 3 |
| Off-screen customers | full sim | 20 Hz, primary bones only | frozen in idle pose, no Transform writes | frozen |
| Transform writes | all animated bones | skip bones whose change is below 0.1 degree / 0.001 stud | same, plus ears, tongue and cheeks dropped off-focus | same |
| Face raycast (`init.client.luau:396`) | every frame | every frame | 30 Hz, reuse last hit | 30 Hz |
| Remote hands | static skinned mesh | static skinned mesh, 20 Hz off-chair | part gloves off-chair | part gloves |
| Work-light shadows (`World.luau:201,225`) | focused chair only | focused chair only | none (client sets `Shadows = false` locally) | none |
| Flicker (client) | on | on | light colour only, no Enabled toggles | off |
| Bloom / Atmosphere | on | on | Bloom off, Atmosphere density 0 | off |
| Renovation dust (client) | rate 260 | 120 | 40 via `Emit`, smaller size | 20 |
| Clipping bits (`Tools.luau:574`) | 60 live | 30 | 12, pooled | 12 |
| Cut reference dots (`HUD.luau:166`) | 160 cells | 80 | 40, no UICorner | 40 |
| popText / bubbles | as now | as now | no UIStroke, fixed TextSize | same |

Keep across all tiers: `Kit.luau` CastShadow rule, `BulkMoveTo` for bits, Hair clipping pool. Also set `CanQuery = false` for non-solid props in `Kit.box`.

### 3.4 Test plan (MicroProfiler)

Use one low baseline phone (3-4 GB Android) and one mid phone, both on a published test place with **Enable Mesh / Image APIs** on.
Capture 90 frames over `:1338` for each scenario, save the HTML to `design/research/profiles/`, and compare before and after each fix.

1. Join with 3 customers seated, idle, looking at chair 1. Check how `RunService.PreSimulation` splits between the 3 customers.
2. Customer arrival: look for the `Skin:_bake` spike.
3. Painting foam and makeup continuously: `Skin:_composite`, GC, image upload delay.
4. Clipping a full head: `Hair:refresh`, raycast cost.
5. Renovation: dust overdraw (blue/red bars), `ShadowMapSystem`.
6. Two and then four players in the server: editable creation results (log every nil) and remote-hand cost.
7. Confirm bar colour per scenario. Orange means fix scripts first. Red means cut shadows, particles and hair density first.

---

## Sources

- EditableMesh API: https://create.roblox.com/docs/reference/engine/classes/EditableMesh
- EditableImage API: https://create.roblox.com/docs/reference/engine/classes/EditableImage
- AssetService API (nil on budget, FixedSize, CreateMeshPartAsync throws): https://create.roblox.com/docs/reference/engine/classes/AssetService
- [Client Beta] In-experience Mesh & Image APIs (staff, Nov 2024 / Jan 2025): https://devforum.roblox.com/t/client-beta-in-experience-mesh-image-apis-now-available-in-published-experiences/3267293
- EditableMesh and EditableImage Improvements (staff, Jul 2025): https://devforum.roblox.com/t/editablemesh-and-editableimage-improvements/3818624
- Introducing CreateDataModelContent (staff, 2026): https://devforum.roblox.com/t/full-release-introducing-createdatamodelcontent-convert-editable-mesh-and-image-data-into-static-content/4541898
- Remove Editable Mesh/Image limit on the client (forum, 2026, the "8" reports): https://devforum.roblox.com/t/remove-editable-meshimage-limit-on-the-client/4219561
- Editable mesh memory budget reached (forum): https://devforum.roblox.com/t/editable-mesh-memory-budget-reached/3469104
- Bypassing 8 EditableMesh limit on client (forum): https://devforum.roblox.com/t/bypassing-8-editablemesh-limit-on-client/3683517
- Skinned MeshParts are live (staff GPU cost reply): https://devforum.roblox.com/t/skinned-meshparts-are-live/831011
- BulkMoveTo for Transform properties (forum request): https://devforum.roblox.com/t/bulkmoveto-for-transform-properties/1337793
- Design for performance: https://create.roblox.com/docs/performance-optimization/design
- Improve performance: https://create.roblox.com/docs/performance-optimization/improve
- MicroProfiler: https://create.roblox.com/docs/performance-optimization/microprofiler
- Stats API: https://create.roblox.com/docs/reference/engine/classes/Stats
- Instance streaming: https://create.roblox.com/docs/workspace/streaming
- Player.ReplicationFocus: https://create.roblox.com/docs/reference/engine/classes/Player
- Lighting API (Technology deprecated, LightingStyle, PrioritizeLightingQuality): https://create.roblox.com/docs/reference/engine/classes/Lighting
- Unified Lighting is fully live (staff, 2025-07-23): https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512
- Graphics quality lowering particle emission rates (forum): https://devforum.roblox.com/t/graphics-quality-lowering-particle-emission-rates/1241979
- Allow us to disable VFX scaling with graphics level (forum): https://devforum.roblox.com/t/allow-us-to-disable-vfx-scaling-with-graphics-level/2301568
- All about text: best practices (forum, TextScaled cost): https://devforum.roblox.com/t/all-about-text-best-practices/1515743
- UICorner performance thread (forum): https://devforum.roblox.com/t/dont-use-uicorner-for-just-rounding-frames-you-are-killing-performance/811070
- Highlight API: https://create.roblox.com/docs/reference/engine/classes/Highlight
- Reading SavedQualityLevel / Automatic (forum): https://devforum.roblox.com/t/how-do-you-read-what-quality-settings-a-player-has-set-if-they-have-automatic-on/101291
- Low-memory mip dropping (staff reply, forum): https://devforum.roblox.com/t/all-materials-and-many-textures-and-decals-very-blurry-on-4-gb-ram-mobile-devices-even-in-a-baseplate-game-at-60-fps-major-bug/3414955
