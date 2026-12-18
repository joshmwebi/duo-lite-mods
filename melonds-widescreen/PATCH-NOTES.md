# melonds-widescreen patch notes

A maintainer's map of `melonds-nano-widescreen.patch`: what each change does, whether it runs with
every feature off, how invasive it is, and where GammaOS 1.5.1 is likely to collide with it.
Documentation only; nothing here changes the patch.

**How it was made (2026-12-11):** the HTPC's local Qwen model read the patch as per-file diffs
against stock GammaOS 1.5.0 (10 lines of context) and wrote notes for each part. Claude then checked
the strongest claims against the source, corrected what was wrong and marked what is still unchecked.
Items not listed under "Checked" are the model's reading of the diff: treat them as leads.

## Checked against the source

- **Savestates and save files are untouched.** The state format and save code are unchanged.
  Since the 1.5.1 merge, two frontend fixes run after a state load (the wireless-address skip and
  the lid-open on resume), but neither changes what is written. `ViewWidth`
  and the wing state are not serialised; the frontend sets the view width at every launch, and the
  wing edge detection rebuilds itself over a few frames after a state load (cosmetic only).
- **The seam fix is on by default:** `seam_fix_3d` defaults to `"1"`, `SeamFixPx = 1.0f`. So the
  patch changes Platinum's look even with widescreen off. Stock 1.5.1 adds its own
  **Close Polygon Seams**, also on by default. Decided on the 1.5.1 merge: both stay on, because they
  fix different things and theirs only runs above 1x (see "What the 1.5.1 merge found").
- **Runs with every feature off, but inert at 256 wide:**
  - `src/GPU3D.cpp` `ClipPolygon`: the `HiresPosition[0]` mask is widened from `0x1FFF` to `0x3FFF`.
  - `ComposeFused`: the linear-sampler test changed from `tex3d->Width != fw` to `tex3d->Height != fh`.
    This is the same test whenever the 3D image has the stock 4:3 shape.
  - `kMaxSets` went from 16 to 32, and the stock screen descriptor pool is now sized from it
    (`dp.maxSets = (u32)kMaxSets`). That's a little more descriptor memory on every launch.
- **Debug and test hooks the patch adds**, all inert unless set by hand:
  - `debug.melonds_nano.shot_scanout`, read at launch.
  - The `seam` test hook (`sys.gammaos.melonds_nano.seam`, handled in `main.cpp`). It sets the seam
    size live, in hundredths of a render pixel.
- **The fast-forward audio replaces stock code.** Stock 1.5.0 already had a piece-based fast-forward
  path (`kFfPieceMs = 70`); the patch swaps it for the WSOLA stretch. A conflict here means stock
  changed its own fast-forward, not that two features collided.
- **False lead removed:** the model flagged that toggling the seam setting alone might only apply
  later because of the `displayGen` early return in `applyDisplay`. Every settings write bumps that
  generation (`Gen.fetch_add` in `Settings.cpp`), so the toggle applies at once.

---

*Everything below is the model's per-file reading, lightly corrected.*

## Summary
The patch adds widescreen 3D (a 342-pixel-wide 3D view with side "wings" on the 16:9 top panel), PokeDaisy-style battle-edge margins, a 3D seam fix for the black dashes between map meshes, and a rewritten time-stretched (WSOLA) fast-forward audio path, plus a couple of unrelated debug/test hooks. It touches the Vulkan 3D renderer (`core/src/GPU3D_Vulkan.*`), the GPU core (`core/src/GPU_Vulkan.*`, `core/src/GPU2D_Vulkan.cpp`), six Vulkan GLSL shaders, the software 3D engine (`src/GPU3D.*`, applied via `patches/0003-video.patch`), the presenter (`frontend/VkPresent.h/.cpp` plus a new `ScreenWingFS` shader), `frontend/Audio.h/.cpp`, `frontend/main.cpp`, the settings/menu/input tables and `frontend/CMakeLists.txt`. Most of it is additive — new functions, new files, new members — but it also edits many stock functions, push-constant/std140 layouts and stock conditions, so a fair number of hunks are Medium invasiveness. A handful of changes run with every feature off: the seam fix is on by default (renderer default `SeamFixPx = 1.0f`, settings default `"1"`), the `HiresPosition[0]` mask widening in `src/GPU3D.cpp` is unconditional, `kMaxSets` goes from 16 to 32 with the stock descriptor pool sized from it, and the scanout read-back flag gains a system-property trigger.

## Changes that run even with every feature off
- **core/src/GPU3D_Vulkan.h** — `SetViewWidth()`/`GetViewWidth()`/`SetSeamFix()` declarations and members: declarations always exist, and `SeamFixPx = 1.0f` means the seam fix is active before any toggle is touched. (Low)
- **core/src/GPU3D_Vulkan.h** — `ClearBitmapPC`: `__pad0` replaced by `float uClearBitmapScaleX`, changing the push-constant layout. (Medium)
- **core/src/GPU3D_Vulkan.cpp** — `SetupVertex` split into `SetupVertexXY` + `VertexXY`: the refactor itself always runs (only the new `ViewWidth != 256` branch is gated). (Medium)
- **core/src/GPU3D_Vulkan.cpp** — `RenderSceneChunk` outline rects: always runs, expressions identical to stock at 256. (Medium)
- **core/src/GPU3D_Vulkan.cpp** — `RecordScene`: always runs; `uClearBitmapScaleX` is `1.0f` when widescreen is off. (Medium)
- **core/src/GPU_Vulkan.h** — `sCaptureConfig`: two trailing padding longs replaced by `uSrcA3DScaleX`/`uSrcA3DOffsetX`. (Medium)
- **core/src/GPU_Vulkan.cpp** — `ComposeFused`: stock sampler-selection condition rewritten (width test → height test), always runs. (Medium)
- **core/src/GPU_Vulkan.cpp** — `DoCapture`: always runs, no condition; fills the two new capture-config floats. (Medium)
- **core/src/GPU2D_Vulkan.cpp** — `UpdateLayerConfig`: 3D layer `Size[0]` now comes from `GetViewWidth3D()`; no explicit condition, on the path every game takes. (Medium)
- **core/src/Vulkan_shaders/3DRenderVS.glsl** — the `zv` depth computation always runs (result unchanged when attribute bit 21 is clear). (Medium)
- **core/src/Vulkan_shaders/3DClearBitmapVS.glsl** — the new push-constant block is read unconditionally on every draw. (Medium)
- **core/src/Vulkan_shaders/CaptureFS.glsl** — no condition in the shader; the new scale/offset run inside the existing `uSrcALayer == 1` branch. (Medium)
- **core/src/Vulkan_shaders/CaptureVS.glsl** — `ubCaptureConfig` gains two fields; declaration only, always runs. (Low)
- **src/GPU3D.cpp** — `ClipPolygon`: `HiresPosition[0]` mask widened from `0x1FFF` to `0x3FFF`, applied unconditionally with no `ViewWidth` test. (**High**)
- **src/GPU3D.h** — `SetViewWidth`/`GetViewWidth` declarations and `int ViewWidth = 256;`: always runs, default keeps stock behaviour. (Low)
- **frontend/VkPresent.h** — `kMaxSets` raised from 16 to 32: changes the stock copy pass's cache capacity and whatever pool size depends on it. (Medium)
- **frontend/VkPresent.cpp** — includes and shader blobs (`NanoProps.h`, `ScreenWingFS`, `ScreenWingFS_Colour`, `kWingRowsBytes`): compile-time only. (Low)
- **frontend/VkPresent.cpp** — `WingPushParams`/`WingPush`/`WingPassInfo`/`UprightToScanVp`: declarations only. (Low)
- **frontend/VkPresent.cpp** — `Init`: scanout read-back debug flag can also be set via `debug.melonds_nano.shot_scanout`; always runs, the one presenter change not tied to `Wide3D`. (Medium; a strict reading of the rule calls it High)
- **frontend/VkPresent.cpp** — `CreatePipeline`: stock screen pipeline's descriptor pool sized from `kMaxSets` instead of hard-coded 16. (Medium)
- **frontend/VkPresent.cpp** — `CreatePipeline`: wing pipeline block built at init, not gated by `Wide3D` (only its use is). (Medium)
- **frontend/VkPresent.cpp** — `MakeColourPipelines`: colour-wing pipeline built whenever the plain wing pipeline and set layout exist, not gated by `Wide3D`. (Medium)
- **frontend/Audio.h** — `SetFastForward` and `Stats` comment rewrites: comment only. (Low)
- **frontend/Audio.h** — fast-forward members and constants (`kFfSeqMs`/`kFfOverlapMs`/`kFfSeekMs`, `FfIn`, `FfSkipFrac`, `FfMono`, `FfStep`): always compiled in. (Medium)
- **frontend/Audio.cpp** — `Init`: input buffer, overlap tail and mono scratch are allocated whether or not fast-forward is ever used. (Medium)
- **frontend/main.cpp** — file header and fast-forward comment block: comment only. (Low)
- **frontend/main.cpp** — startup seam-fix wiring: always runs, `SeamFix3D` defaults to `true`, so stock rendering changes with every other feature off. (**High**)
- **frontend/Settings.h + frontend/Settings.cpp** — `Widescreen3D`/`SeamFix3D` keys and `kTable` entries: declarations always exist, and `SeamFix3D` defaults to `"1"`. (**High**)
- **frontend/IngameMenu.cpp** — `BuildRows` `PageDisplay`: both toggle rows are listed unconditionally (unlike the Per-Screen Scale rows below them). (Medium)
- **frontend/Input.h + frontend/Input.cpp** — hook table widened from 9 to 10 slots with `seam` appended: compile-time, always runs. (Medium)
- **frontend/CMakeLists.txt** — `ScreenWingFS` added to both shader lists: compiled on every build whether or not `Widescreen3D` is enabled. (Low)

## Invasiveness by file
| File | Changes | Highest invasiveness | 1.5.1 merge risk |
|---|---|---|---|
| core/src/GPU3D_Vulkan.h | `SetViewWidth`/`GetViewWidth`/`SetSeamFix` API, `ViewWidth`/`ViewWidthChanged`/`SeamFixPx` members, helper declarations; `ClearBitmapPC` push-constant field | Medium | Low |
| core/src/GPU3D_Vulkan.cpp | `SetViewWidth`; widescreen sizing in `EnsureWDepth`/`SetRenderSettings`/`BuildAt`; `SetupVertexXY`/`VertexXY`; `ComputeCoverageVertices`; `Shape_FanDup`/`kSeamFillAttr`; seam-fix copy in `BuildPolygon`; `BuildIndices`; `BuildPolygonsInBank`; `BuildRings`; 256-wide assumptions skipped in `MarkGridPolygons`/`SetFogTiles`/`RenderFogEdge`/`TrimPolygons`; frame-reuse off in `CompareKept`/`PlanCompare`/`PlanDecide`; `RenderSceneChunk`; `RecordScene` | Medium | High |
| core/src/GPU_Vulkan.h | `SetViewWidth3D`/`GetViewWidth3D`/`SetSeamFix3D`/`GetWing3DState`; `Wing3DState`; `sCaptureConfig` floats; wing state and `BuildWingRows`/`BuildWingObjs` declarations | Medium | Low |
| core/src/GPU_Vulkan.cpp | `SetViewWidth3D`/`GetViewWidth3D`/`SetSeamFix3D`; `GetWing3DState`; `BuildWingObjs`; `BuildWingRows`; `ComposeFused`; `DoCapture` | Medium | Low |
| core/src/GPU2D_Vulkan.cpp | `UpdateLayerConfig` 3D layer width from `GetViewWidth3D()` | Medium | Low |
| core/src/Vulkan_shaders/3DRenderVS.glsl | `zv` depth variable and seam-fix depth push-back on attribute bit 21 | Medium | High |
| core/src/Vulkan_shaders/3DClearBitmapVS.glsl | New push-constant block; horizontal texture-coordinate scaling | Medium | Low |
| core/src/Vulkan_shaders/2DCompositorFS.glsl | `BG0CalcAndFetch()` half-width centring shift | Medium | Low |
| core/src/Vulkan_shaders/CaptureFS.glsl | `uSrcA3DScaleX`/`uSrcA3DOffsetX` in the config block and applied to source A | Medium | Low |
| core/src/Vulkan_shaders/CaptureVS.glsl | Same two floats in the mirrored block; `FusedA` centring shift | Medium | Low |
| core/src/Vulkan_shaders/FusedCommon.glsl | `BG0CalcAndFetch()` centring shift against `s1.x` | Medium | Low |
| src/GPU3D.cpp | `ClipPolygon` hires viewport scaling and widened `HiresPosition[0]` mask; `SubmitVertex` clip-space X rescale (NEON + scalar); bounding-box cube rescale; new `SetViewWidth()` | High | Medium |
| src/GPU3D.h | `SetViewWidth`/`GetViewWidth` declarations and `ViewWidth` member | Low | Low |
| frontend/VkPresent.h | `WingParams` forward declaration; `SetWidescreen()`/`Widescreen()`/`Wide3D`; colour-wing handles; `GetWingSet()`/`StreamWingRows()`; wing pipeline state and set cache; `kMaxSets` 16 → 32 | Medium | Low |
| frontend/shaders/ScreenWingFS.glsl | New 187-line fragment shader: push constants, bindings, `Unpack18()`/`ApplyBldBright()`, row plan lookup, base layer, 3D BG0 wing and `PanelOut()` | Low | None |
| frontend/VkPresent.cpp | Includes/blobs; wing types and `UprightToScanVp`; `RecordWings`; `RecordScreenPass`; `RecordFxPass`; `Init` property; descriptor pool sizing; wing pipeline; `MakeColourPipelines`; `StreamWingRows`; `GetWingSet`; `DirectPossible`; `Present`; `RecordPlainCopy`; `RecordFxCopy`; `Shutdown` | Medium | Low |
| frontend/Audio.h | Comment rewrites; fast-forward members/constants for the stretch | Medium | Low |
| frontend/Audio.cpp | `Init` allocations; `Resume`; `SetFastForward`; `FeedFastForward`; `FfStep` (search/crossfade, tempo/advance); `Feed` exit crossfade | Medium | Low |
| frontend/main.cpp | Comment rewrites; startup widescreen and seam-fix wiring; `applyDisplay`; `applySmooth`; shot block property; `seam` hook; fast-forward stats labels | High | High |
| frontend/Settings.h + frontend/Settings.cpp | `Widescreen3D`/`SeamFix3D` keys and `kTable` defaults (`"0"` / `"1"`, per-game, live) | High | High |
| frontend/IngameMenu.cpp | Two toggle rows on the Display page | Medium | High |
| frontend/Input.h + frontend/Input.cpp | Test-hook table widened to 10 with `seam` | Medium | Low |
| frontend/CMakeLists.txt | `ScreenWingFS` added to the shader and colour-variant lists | Low | Low |

## What the 1.5.1 merge found (2026-12-12)

The patch now applies against stock 1.5.1. Measured on the Duo Lite. Most of the predictions below
didn't happen:

- **Only one text conflict:** `patches/0003-video.patch` (a patch of a patch; see UPDATING.md for
  how to rebuild it). The `src/GPU3D.h` merge inside it was trivial: both sides added a member at the
  end of `GPU3D`. Every other file, `GPU3D_Vulkan.*`, settings, menu and `main.cpp` included, merged
  without conflicts.
- **The two seam fixes are different and both stay on.** 1.5.1's Close Polygon Seams (`seam_join`,
  `FindSeamJoins()`) is a T-junction fix: a polygon edge is extended through the corner of a
  neighbour that sits on it. It runs only when the render scale is above 1x. Ours (`seam_fix_3d`,
  `Shape_FanDup`) draws a grown copy behind each polygon at any scale. Josh plays at
  `persist.gammaos.melonds_nano.scale=1`, where theirs never runs.
- **Seam A/B test (2026-12-12), and the result: ours does the work, keep both on.** Same Platinum
  state (Route 201 by Twinleaf), 6 shots each (start, then walking left and right), at 1x, 2x and
  3x, each fix alone, both, and neither. Metric: pure-black pixels on the full 1920x1080 scanout
  (the 256-wide `_top.ppm` composite leaves out the wings, so it can't show these). Sprite outlines
  give a floor of about 3,850 per shot; anything above that is seam dashes.

  | Scale | Neither | Theirs only | Ours only | Both |
  |---|---|---|---|---|
  | 1x | 29,875 | (doesn't run) | 24,086 | (= ours) |
  | 2x | 26,541 | 26,071 | 23,647 | 23,613 |
  | 3x | 26,636 | 26,269 | 23,731 | 23,686 |

  In this scene ours removes every dash at every scale (not everywhere: see Jubilife below), and
  "both" matches it to within noise. Theirs removes only
  about 15% of the excess at 2x and 11% at 3x, and leaves dashes **in the 4:3 centre too**, not
  only the wings: these are gaps between neighbouring map tile meshes, not T-junctions. Every run
  held 60.0 fps, emu 37–41%, gpu within 3 points of the no-fix run. Running both together showed
  no artefacts.
- **Jubilife City road dashes, fixed (2026-12-12).** Josh saw black dashes flash in the road while
  walking up and down at 2x, with both fixes on. A polygon dump at the dash showed a T-junction
  between three road tiles: one tile's corner misses its neighbour's edge by about 1/30 of a DS
  pixel. Both road textures are clamped (TexParam bits 16-17 clear), and `useCov` only grew
  repeating ones. `useCov` now also takes a clamped texture whose texels are all opaque
  (`covSolid`: `texalpha == AlphaFull`). Textures with holes stay out, because those are sprites
  and growing them would thicken their outlines.
  - Same standing frames, old rule against new, stock's fix on: 2x 12 dashes to 0 (36 frames), 1x
    11 to 0 (24), 3x 6 to 0 (24). The installed build was also clean over 80 walking frames at
    60 fps. Of two Platinum battle states, one was pixel-identical and the other differed only
    around the blinking battle cursor. Other games weren't checked.
- **GPU floor while a game runs (2026-12-12).** In normal play Platinum sometimes fell to about
  50 fps for a few seconds in Jubilife. GammaOS's Stock mode let the GPU sit at 600 MHz, where a
  widescreen frame takes about 15.5 of its 16.6 ms. `frontend/GpuBusHold.cpp` now also holds
  `min_pwrlevel` at the 745 MHz level while frames run. It acts only in Stock mode and only on a GPU
  with a 745 MHz step. The old level goes back on the menu, sleep, exit and a crash; after a SIGKILL
  it goes back at the next wake or mode change. `MELONDS_NANO_GPU_FLOOR=keep` turns it off.
  - Same build, alternating 40 s walks at 2x: repeated frames 1, 34, 9 without and 8, 4, 5 with;
    worst second 59.3, 48.9, 55.1 fps without and 59.0, 59.1, 58.7 with. The dips come and go, so
    compare several runs. Render scale barely matters (1x 15.2 ms, 2x 15.6 ms).
  - Fast forward: 200 % is held exactly, with about 60 new frames a second. 250 % and 300 % both
    averaged 230 % in Stock. Even in Max, 300 % averaged 283 %. Battery cost wasn't measured.
- **Second-opinion review (Astra, gpt-6.3-astra, read-only):** found no vertex-layout or
  spare-budget clash between the two fixes (`Shape_FanDup` writes `2n` vertices and
  `BuildSeamJoins` starts after them). Two notes, neither acted on:
  - Stock's sliver code rejects polygons past x=256 and uses a 256-wide search grid, so in
    widescreen it can miss wing repairs. Not worth fixing, because ours already covers the wings.
  - Our copy has zero outline weights, so in the per-pixel Outline shader variant
    (`kOutlinePoly` polygons: cut-out textures in edge-marked frames) its surviving pixels carry
    the edge flag. That matches what the non-Outline variant does for every opaque pixel, and a
    seam pixel lies on a polygon edge anyway, so it was left as is. If an edge-marked game ever
    shows outline-coloured dots along seams, add `!(rp->RenderKey & kOutlinePoly)` to `useCov`.
- **New 1.5.1 bug, fixed in the patch:** `WirelessIdentity::KeepConsoleAddress()` (new in 1.5.1,
  runs after every state load) hung forever on Pokemon Platinum states. A game that never powered
  its wireless stores the chip address as `FF:FF:FF:FF:FF:FF`. The search compares every RAM
  occurrence with every save occurrence, and inside the long FF runs of RAM and the save every byte
  offset matches. Stock 1.5.1 hangs too. It was found by symbolizing a `debuggerd -b` dump.
  `frontend/WirelessIdentity.cpp` now skips an all-FF address, as it already skipped all-zero.
- **Old bug, fixed in the patch:** a state saved while the console slept resumed to two black
  screens. The game sits in DS sleep (LCDs off, waiting for the lid-open interrupt), and the lid
  isn't part of a melonDS state. `frontend/main.cpp` raises the lid-open once after the launch
  resume when POWCNT1 bit 0 is clear.
- **Bundle gap:** the 1.5.1 sources don't ship `common/src/NanoSliderHud.h` for melonds-nano, so
  the patch adds it, an unchanged copy of the one in `drastic-nano/common`.
- **Size:** our build is 7.70 MB against stock 1.5.1's 7.31 MB (1.5.0: 7.19 against 6.69 MB).

## Charge Limit row (2026-12-12)

`frontend/IngameMenu.cpp`, `PagePerformance`: one row after Fan that reads and writes
`persist.gammaos.duo.charge_limit`. It shows only while the `duo_led` service is running, so
without the [charging helper](../charging-light/README.md) the menu is unchanged. It is
unrelated to widescreen and safe to drop in a merge.

## Predicted conflicts (written before the 1.5.1 merge, kept for comparison)
- **frontend/main.cpp — startup seam-fix wiring and `applyDisplay`** (High): 1.5.1 adds "Display > Close Polygon Seams (on by default, per game)", which removes the same background lines between ground tiles; two seam fixes may overlap or fight, and 1.5.1's per-game display settings (Close Polygon Seams, Accuracy) plus volume/dimming changes all live in the same settings-apply path.
- **frontend/Settings.h + frontend/Settings.cpp — `Settings::Key` Display block and `kTable`** (High): 1.5.1's own per-game seam setting will land in the same key block and the same table.
- **frontend/IngameMenu.cpp — `BuildRows` `PageDisplay`** (High): 1.5.1's "Display > Close Polygon Seams" row is added to the same block, and its "System > Accuracy" row touches nearby pages — a likely both-added conflict.
- **core/src/GPU3D_Vulkan.cpp — `ComputeCoverageVertices` and the seam-fix copy in `BuildPolygon`** (High): 1.5.1 ships its own "Close Polygon Seams" (on by default, per game) for the same ground-tile seams, addressing the same artefact in the same function area; the two fixes may overlap or fight.
- **core/src/Vulkan_shaders/3DRenderVS.glsl — `main()` depth computation** (High): 1.5.1's seam option targets the same class of problem, so upstream may have changed the same polygon/depth path; unsure whether it edits this shader itself.
- **core/src/GPU3D_Vulkan.cpp — `Shape_FanDup`, `kSeamFillAttr`, `BuildIndices`, `BuildPolygonsInBank`** (Medium): upstream seam handling could add its own polygon shape or attribute bit in the same enum/switch.
- **core/src/GPU3D_Vulkan.cpp — `MarkGridPolygons`/`SetFogTiles`/`RenderFogEdge`/`TrimPolygons`** (Medium, unsure): 1.5.1's seam option and Accuracy setting may rework edge marking or these passes.
- **core/src/GPU3D_Vulkan.cpp — `SetupVertex` split** (Medium, unsure): the new per-game "Accuracy: Accurate/Fast" option may touch vertex handling in the same area.
- **core/src/GPU_Vulkan.h — public API** (Low, flagged Medium in the notes): 1.5.1's "Close Polygon Seams" display option means the seam-fix entry point may end up next to a stock one doing a similar job.
- **src/GPU3D.cpp — `ClipPolygon`, the `HiresPosition[0]` mask, the cube rescale** (Medium): 1.5.1 adds its own per-game seam work in the same 3D pipeline, and this is the file upstream touched; also unsure whether "System > Accuracy: Fast" skips the bounding-box work, which would bypass the rescale.
- **frontend/VkPresent.h — `Wide3D` member** (Low): it sits in the per-screen-scale/settings area of the class, where 1.5.1 adds new per-game settings to the frontend settings/menu that UPDATING.md already lists as an edit site.
- **frontend/Audio.h — fast-forward members** (Low): nothing in the 1.5.1 changelog touches this class, but the volume-slider-over-game change is frontend/audio-adjacent.
- **frontend/VkPresent.cpp — includes and shader blobs** (Low): the closest 1.5.1 item is "screens no longer dim during play", which may touch nearby ScreenFx code (unsure).
- **frontend/Input.h + frontend/Input.cpp — hook table** (Low): 1.5.1's input change ("Hold Power opens the in-game menu; short press still sleeps") is elsewhere in `Input`; a conflict would only arise if 1.5.1 adds a test hook of its own to these arrays.
- **frontend/CMakeLists.txt — shader lists** (Low): 1.5.1 may add its own shaders to the same lists (unsure which), a trivial both-added conflict.
- **core/src/Vulkan_shaders/CaptureFS.glsl** (Low, unsure): no listed 1.5.1 change touches capture, but it is unsure whether the new per-game Accuracy setting alters which capture paths run.

## Notes for later
- **core/src/GPU3D_Vulkan.h** — `SeamFixPx` defaulting to `1.0f` means the fix is active before any toggle is touched, and the setter silently clamps to 0..1.5 DS pixels.
- **core/src/GPU3D_Vulkan.h** — the matching `ClearBitmap` shader change is not in this diff part; the offset of `uClearBitmapScaleX` must match it exactly.
- **core/src/GPU3D_Vulkan.cpp** — odd or out-of-range widths fall back to 256 silently, and the caller of `SetViewWidth()` is not in this diff, so where the setting is wired up is unsure.
- **core/src/GPU3D_Vulkan.cpp** — `ViewWidthChanged` is consumed (cleared) inside `SetRenderSettings()`, so any future early return added above that clear would swallow the change.
- **core/src/GPU3D_Vulkan.cpp** — in widescreen the DS-grid path (`VtxDSGrid`) is bypassed and positions are rounded (`+8 >> 4`) rather than truncated, so sub-pixel cases like the speech-bubble tail described in `MarkGridPolygons()`'s comment are worth re-testing.
- **core/src/GPU3D_Vulkan.cpp** — `ComputeCoverageVertices` assumes at most 10 vertices and convex polygons, and the miter limit of `2.0f * coveragePx` is a magic number worth revisiting if the gap grows.
- **core/src/GPU3D_Vulkan.cpp** — bit 21 of the attribute word must match `3DRenderVS`, whose change is not in this diff part.
- **core/src/GPU3D_Vulkan.cpp** — the seam fix scales with `ScaleFactor` so it "holds during fast forward too" (commit 5bb68eb), and with `BetterPolygons` on only triangles get the copy, so quads and larger can still show seams there.
- **core/src/GPU3D_Vulkan.cpp** — the `first + k * numvertices` offset in `BuildIndices` assumes the copy immediately follows the original in the vertex buffer.
- **core/src/GPU3D_Vulkan.cpp** — if a future shape also writes extra vertices it must be added to the `BuildPolygonsInBank` condition.
- **core/src/GPU3D_Vulkan.cpp** — `BuildRings` duplicates `VertexXY()`'s math instead of calling it; the two must be kept in sync by hand.
- **core/src/GPU3D_Vulkan.cpp** — turning `edgemask` off in widescreen also removes the DS's legitimate edge-marking look, not just the dashes; check against a game that relies on it.
- **core/src/GPU3D_Vulkan.cpp** — expect measurably higher GPU cost in widescreen because the reuse paths are off; profile before adding more per-polygon work.
- **core/src/GPU3D_Vulkan.cpp** — the outline area budget grows with the width, so the "give up and draw everything" threshold moves; check it still triggers on the same scenes.
- **core/src/GPU3D_Vulkan.cpp** — verify a game with a clear bitmap looks unchanged at 256 wide, since the shader now multiplies by this factor.
- **core/src/GPU_Vulkan.h** — the header comment says the seam fix is `VKRenderer3D::SetSeamFix` "in DS pixels", so callers must convert from screen pixels before calling.
- **core/src/GPU_Vulkan.h** — `kObjCols = 64` caps the scenery margin at 64 columns per side, and `BuildWingObjs` computes `cols` as `(st.ViewWidth - 256 + 1) / 2`, so view widths above roughly 383 DS pixels get clipped; the struct is also returned by value each frame.
- **core/src/GPU_Vulkan.h** — if upstream adds or removes a field in `sCaptureConfig`, the `__pad0` count must be adjusted or the layout will not match.
- **core/src/GPU_Vulkan.h** — `WingEdgeSeen`/`WingEdgeSteady`/`WingSureColour`/`WingSureAge` are frame-to-frame state with no save/restore (checked: savestates are untouched); after a state load the edges settle again over a few frames.
- **core/src/GPU_Vulkan.cpp** — commit 5bb68eb says the seam fix "scales with resolution, so it holds during fast forward too", so the DS-pixel unit matters when wiring the setting.
- **core/src/GPU_Vulkan.cpp** — `GetWing3DState` reads exactly one line (`constexpr int line = 96`) of engine A and assumes the top screen is screen 0; the backdrop is widened from 15-bit BGR555 to 18-bit "matching 2DResolveFS", so that bit layout is an assumption to re-check if the 2D resolve changes.
- **core/src/GPU_Vulkan.cpp** — `BuildWingObjs` reads VRAM per pixel on the CPU every frame and hard-codes 128-entry piece arrays plus the comment "a platform is 64-pixel pieces"; worth measuring the cost and testing a busy battle frame.
- **core/src/GPU_Vulkan.cpp** — `BuildWingRows` has several magic numbers (`kEdgeBand` 5 px, `kEdgeSteady` 8 frames, `kBoxRun` 3, `kSureKeep` 300 frames, corner steps `{2, 1}`, and "a box in the screen's lower half" via `if (top < 96)`); `bgOpaque` re-reads VRAM per pixel per BG per row per frame, and the mirror formula assumes the box's top row is the mirror line.
- **core/src/GPU_Vulkan.cpp** — test dynamic-resolution linear filtering (`MELONDS_VK_DYNRES_FILTER=1`) at 1x and with widescreen off; the height test in `ComposeFused` only matches the old behaviour if the 3D texture keeps a 192-row height.
- **core/src/GPU_Vulkan.cpp** — `vw3d` is read at capture time in `DoCapture`, so if the view width can change mid-frame the capture and the 3D pass could disagree.
- **core/src/GPU2D_Vulkan.cpp** — this is the only place in the gpu-core diff where a stock line's meaning changes for all games; confirm a non-Pokémon title still gets `Size[0] == 256`.
- **core/src/Vulkan_shaders/3DRenderVS.glsl** — bit 21 must stay clear of the bits the shader already reads (`zshift` is bits 16-20, the depth-equal flag is bit 14), and the push-back is a magic ~1.6% of depth plus `0x100u` clamped to `0xFFFFFEu` to stay short of the far plane; retest the W-buffer and WRev variants, not just the default one, since all of them were rewritten.
- **core/src/Vulkan_shaders/3DClearBitmapVS.glsl** — `uClearBitmapOffset` and `uOpaquePolyID` are declared but never read (unsure why — presumably to match what the host pushes), and only X is scaled, so any vertical change would have to be added separately.
- **core/src/Vulkan_shaders/2DCompositorFS.glsl** — the `>> 1` rounds down, so an odd extra width leaves the picture half a pixel off centre, and only BG0 is shifted here; check the other layers if the 3D layer ever stops being BG0.
- **core/src/Vulkan_shaders/CaptureFS.glsl** — the scale is applied after the scroll, so the scroll offset is scaled too, and the two new floats must be appended in the same order in CaptureVS and in the C++ `ubCaptureConfig` struct or the whole pass reads garbage.
- **core/src/Vulkan_shaders/CaptureVS.glsl** — this block is a byte-for-byte mirror of CaptureFS's; change one and the other must change with it.
- **core/src/Vulkan_shaders/CaptureVS.glsl** — the centring is now written three times against three different names (`uBGConfig[0].Size.x`'s sibling in 2DCompositorFS, `uSrc1.x`, and `s1.x` in FusedCommon); all three must agree or the fused and non-fused paths will disagree.
- **core/src/Vulkan_shaders/FusedCommon.glsl** — the new line lands directly under the comment "s1.z (clamp) chose the sampler", which now describes the `return` rather than the line above it, and the `>> 1` again rounds an odd extra width down.
- **src/GPU3D.cpp / src/GPU3D.h** — per `UPDATING.md` this file is not edited directly: it is the `src/GPU3D.*` part of `patches/0003-video.patch`, applied on top of `upstream/melonDS`.
- **src/GPU3D.cpp** — the `+ 128) >> 8` is a round-to-nearest for the `/256` ratio, and the code assumes the frontend has already set `Viewport[0]`/`Viewport[4]` for the wide view; if only `ViewWidth` is changed and the viewport registers are left at stock, the scaling will be wrong.
- **src/GPU3D.cpp** — the mask widening is the one unconditional behaviour change in this part; test it with widescreen off (e.g. geometry running off the right edge) before assuming it is inert.
- **src/GPU3D.cpp** — the NEON path uses `vgetq_lane_s32`/`vsetq_lane_s32`, which breaks the vector store into a lane round-trip, so check fast-forward frame cost with widescreen on; also confirm the scalar (non-aarch64) build still compiles, since the two copies must stay in sync.
- **src/GPU3D.cpp** — the cube rescale truncates toward zero while `SubmitVertex` rounds, so the box and the vertices can differ by a pixel; also unsure whether 1.5.1's "System > Accuracy: Fast" mode skips this bounding-box work, which would bypass the rescale.
- **src/GPU3D.cpp** — the odd-width rejection means a future width like 341 would silently drop back to 4:3 rather than error, and the 768 ceiling is a hard limit on how wide the 3D can be stretched.
- **src/GPU3D.h** — checked: `ViewWidth` is not added to savestate serialisation, so the state layout is unchanged.
- **frontend/VkPresent.h** — the C++ `WingParams` must match the shader's `layout(push_constant) uniform WingParams` field-for-field in order and size, or the pass records garbage; the shader file is the source of truth.
- **frontend/VkPresent.h** — no rebuild/dirty path is shown with `SetWidescreen()`, so it is unsure whether flipping it mid-game needs a `Rebuild()`; test toggling it in-game rather than only at startup.
- **frontend/VkPresent.h** — `MakeColourPipelines()` is not in this diff, so it is unsure whether it also creates and destroys the wing module/layout/pipeline; check that path for a leak or a missing recreate after a device loss.
- **frontend/VkPresent.h** — `StreamWingRows()` returns a *dynamic offset*, so the ring buffer's size and alignment are set elsewhere; the shader's block needs at least 192×16 + 3072×16 = 52,224 bytes if rows and objects share one buffer.
- **frontend/VkPresent.h** — `kMaxWingSets = 16` is a hard cap and the diff does not show what happens when it is exceeded (eviction, or a failed set); with two screens' worth of images plus the rows buffer, 16 may be tight — test a resolution change and a game switch.
- **frontend/VkPresent.h** — checked: the pool is sized from `kMaxSets` (`dp.maxSets = (u32)kMaxSets` in `CreatePipeline`), so the 32 slots can be allocated.
- **frontend/shaders/ScreenWingFS.glsl** — `uSrcSize`, `uDstSize`, `uLayer`, `uRotate180`, `uFrame` and `uNudge` are declared but never read in `main()`; they must stay for layout parity, and the packed `uFlags` bit layout (bits 0-5 plus two 8-bit fields in `w`) is a contract with the CPU side that must be kept in sync by hand.
- **frontend/shaders/ScreenWingFS.glsl** — `192` and the `8` uvec4s per row are hard-coded (64 margin columns × 16 bits = 8 × 128 bits); if the margin width or screen height ever changes, the shader, `BuildWingRows()`/`BuildWingObjs()` and the ring buffer must all change together.
- **frontend/shaders/ScreenWingFS.glsl** — the same brighten/darken maths appears three times in this file with different rounding (`+ 8`/`+ 7` in the helpers, plain `>> 4` and `+ 0xF` in `main()`); it is unsure whether that difference is deliberate, so test a battle with a strong brightness effect.
- **frontend/shaders/ScreenWingFS.glsl** — `fillEnd`/`capEnd` are 4-bit fields, so the row plan only covers 15 DS columns past the edge while the sprite path reaches 64; also `uint row` is declared inside the indexed-BG3 branch, shadowing the outer `int row` — intentional or not, it is easy to break on edit.
- **frontend/shaders/ScreenWingFS.glsl** — the sprite colour is taken from a single 16-bit word per column (`0x8000 | BGR555`), so a column with two overlapping sprites keeps only one; the indexed path also assumes the palette texture stacks palettes by row (`row += (row != 0u) ? pal : 0u;`).
- **frontend/shaders/ScreenWingFS.glsl** — `uWideInfo.x` is assumed to be 342 (43 pixels of 3D per side) and `uWideInfo.y` must match the renderer's BG0 X offset or the wings will not line up with the game's picture; `PanelColour.glsl` is included but not in this diff, so it is unsure whether that include is stock or added elsewhere in the patch.
- **frontend/VkPresent.cpp** — `kWingRowsBytes` is `sizeof(Rows) + sizeof(Obj)` from `VKRenderer::Wing3DState`, so it must stay in step with the shader's block layout and with the renderer struct.
- **frontend/VkPresent.cpp** — `UprightToScanVp` duplicates the rotation logic that `ScreenParams.Rotate180`/`Quarters()` already encode elsewhere; if the panel geometry code changes, both must change.
- **frontend/VkPresent.cpp** — `RecordWings` reuses `RecordColour` at set index 1, so the colour-wing pipeline layout must keep `PanelColour::SetLayout()` in slot 1.
- **frontend/VkPresent.cpp** — the default argument on `RecordScreenPass` means any other caller keeps stock behaviour unchanged.
- **frontend/VkPresent.cpp** — `wingDrawIdx` is the top panel's FX draw index (`topDraw`); if the top panel is not drawn in that pass the wings silently do not appear.
- **frontend/VkPresent.cpp** — the scanout read-back property is the natural thing to drop if the owner wants the patch strictly widescreen-only; it is also the only reason for the `NanoProps.h` include.
- **frontend/VkPresent.cpp** — `kMaxSets` is 32 (it was 16), so the stock pool is larger on every device, widescreen on or off.
- **frontend/VkPresent.cpp** — the wing pipeline reuses the stock `pd` description, so it inherits the stock blend state and colour format; if it fails to build, `WingPipeline` stays null and the wing paths quietly do nothing.
- **frontend/VkPresent.cpp** — the colour-wing block sits inside the `ok` chain, so a failure there trips the "all or nothing" path that tears down the colour pipelines — a wing failure could take the colour pass with it.
- **frontend/VkPresent.cpp** — `StreamWingRows` zeroes the block when `HasRows`/`HasObj` are clear rather than skipping it, because the shader reads it unconditionally except for the `HasObj` flag bit.
- **frontend/VkPresent.cpp** — `WingSetKey` and `kMaxWingSets` are defined outside this diff; the stream buffer is part of the key, so a recreated scheduler invalidates the cache.
- **frontend/VkPresent.cpp** — with widescreen on the direct scanout path is off, so `DirectPossible` is also a performance change on the Duo Lite, not just a correctness one.
- **frontend/VkPresent.cpp** — `Present` gives up the dirty-rect saving whenever widescreen is on; worth measuring if fast-forward performance regresses.
- **frontend/VkPresent.cpp** — `RecordPlainCopy` has several magic numbers to keep in mind: the `flagBits` packing (bit 0 = 3D, 1 = BG3, 2 = indexed BG3, 3 = blend, 4 = rows, 5 = obj, `ObjBright` in the top 16 bits), the `ww <= 0.5f` and `wings.Count >= 2` limits, and the fact that the wing sampler here is the panel's own (`samplers[topIdx]`), unlike the FX path.
- **frontend/VkPresent.cpp** — the `!dirty` condition in `RecordFxCopy` is why `Present` forces whole-frame FX copies under `Wide3D`; the two must stay in step. Also note the sampler differs from `RecordPlainCopy` (always linear here).
- **frontend/VkPresent.cpp** — `WingSets.clear()` happens after the pool is destroyed in `Shutdown`, matching the existing FX-set pattern; keep that order if this is ever reworked.
- **frontend/Audio.h** — the stat meanings changed (`FfDropped` is now frames passed over by the stretch, `FfJoints` is steps made), so any debug readout or log comparison against old captures will not match.
- **frontend/Audio.h** — the piece-based fast-forward path (`kFfPieceMs = 70`, `FfSkipping`) is stock GammaOS 1.5.0; the patch replaces it rather than adding beside it.
- **frontend/Audio.cpp** — `FfMono` is sized `seek + seq + 1` while the search in `FfStep` indexes up to about `2 * seek + ov`; that is only safe because `seek` (15 ms) is well under `seq` (40 ms), so changing either constant needs rechecking.
- **frontend/Audio.cpp** — `FfTailLen` is deliberately not cleared in `Resume`, so a pause inside a fast-forward keeps the overlap for the next step's crossfade.
- **frontend/Audio.cpp** — keeping `FfTailLen` on the "off" path in `SetFastForward` is what makes the exit joint click-free; clearing it there would silently reintroduce a click at the end of fast-forward.
- **frontend/Audio.cpp** — the `FeedFastForward` loop only ends because `FfStep` leaves `FfInLen` untouched when it cannot make progress (`FfInLen < seek + seq`, or no ring space); if `FfStep` ever advances `FfInLen` without queueing, this loop can spin.
- **frontend/Audio.cpp** — `FfStep`'s score divides only by the input window's energy, not by the tail's, so it is not symmetrically normalised — worth testing across quiet-to-loud transitions; also `float t[1024]` with `tl = std::min(ov, 1024)` assumes the overlap stays under 1024 frames.
- **frontend/Audio.cpp** — the `24.0` gain and the `Rate / 50` keep margin are unexplained magic numbers; the commit records a device capture at 300 % with no gaps or clicks, which is the case to re-test if they are retuned.
- **frontend/Audio.cpp** — `Feed` is the one hunk on the always-on path, so a regression here would be heard at normal speed too; test that ordinary playback is bit-identical when no fast-forward has been used.
- **frontend/main.cpp** — the reworded comments are the only in-repo description of the stretch; keep them in step if the audio path changes again.
- **frontend/main.cpp** — `342` is a magic number (the widescreen 3D view width in pixels against the stock `256`); it must stay in step with the renderer and the 16:9 panel, and `wideSetting` is captured by reference by `applyDisplay` and `applySmooth`.
- **frontend/main.cpp** — decide on upgrade whether our fix should stay on by default now that stock has its own per-game seam setting, and test Diamond/Pearl and Platinum with both enabled.
- **frontend/main.cpp** — the reason for disabling smoothing under widescreen is not recorded anywhere in the diff; ask before re-enabling it.
- **frontend/main.cpp** — `debug.melonds_nano.shot_scanout` (whole-panel captures, read at launch) is documented only here.
- **frontend/main.cpp** — the `seam` hook writes the renderer value directly and does not update `seamSetting`, so a later `applyDisplay` can overwrite it; the unit is hundredths of a *render* pixel, so it scales with the resolution.
- **frontend/main.cpp** — `as.FfDropped` now means samples passed over by the stretch, not dropped, so read the percentage with that in mind when comparing against older runs.
- **frontend/Settings.h + frontend/Settings.cpp** — two magic numbers are baked into the comments: the widescreen 3D view is 342x192 and the seam fix grows polygons by 1.5 render pixels; re-check them if the renderer's geometry or scaling changes.
- **frontend/IngameMenu.cpp** — the trailing `false` is the restart flag, matching the "live" comments in `Settings.h`; test that both toggles take effect without a game restart.
- **frontend/Input.h + frontend/Input.cpp** — three things must stay in sync: `HookProps` size, `kNumHooks`, and the length of `kHookNames`, and the position in the list is the hook's index; `seam` is handled in `main.cpp` and sets the seam size live (a test hook).
- **frontend/CMakeLists.txt** — `shaders/ScreenWingFS.glsl` must exist and its descriptor layout must match `PANEL_COLOUR_SET=1` (the same set number `ScreenFS` uses); if the shader is ever dropped, both lists have to be edited together or the build breaks.
