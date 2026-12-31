# Persistent round 13 – real draw budgets, exact geometry preservation
Base: 0.5.15, source 9a31b58bbf6603fe8ca15a0c9abe5940b9f0bc428cba841ea23a95c9d43eef9e. Source branch stays separate; no merge. Scope: a new explicit optional draw experiment after the accepted-for-continuation atmosphere study. Ordinary gameplay, previous graphical presets and existing simulation/runtime remain unchanged. No new fleet or geographic expansion.

## Real baseline and why geometry, not cosmetic colour
The actual native CAGE 4.7.2 Mobile llvmpipe 0.5.15 comparison frame at 1120×672 rendered 13,714,597 primitives (rail view) / 14,685,011 (driver view), 1000 / 1038 draw calls, 548,295,830 buffer bytes and 501,589,248 texture bytes. This includes engine passes and is software-only. The final Forward+ Balanced attempt reached 6,993,116 KiB RSS high-water and exited 137 without a PNG. Actual Arc A770 performance unverified.

Reused the already studied exact official TSW3 visual target and civic photos:
- https://media-cdn.dovetailgames.com/2022/112022/11/Xcity_routearticle11.jpg
- https://live.dovetailgames.com/live/train-sim-world/articles/article/tsw3-bustling-birmingham
- https://kuntsevo-gazeta.ru/progulka-s-veterkom-gde-v-kunceve-pokatatsja-na-velosipede
Original fictional artwork only, no protected reference pixels copied. This round is a geometry-preserving performance change; close models are not remodeled or recoloured arbitrarily.

The first headless analysis using dummy-renderer MultiMesh AABBs returned no tree candidates and is invalid. The corrected audit matches each live installed MultiMesh node and instance count to the **exact retained row-major transforms submitted at publication**, then computes actual local mesh AABBs and conservative group/individual frustum tests with the actual camera planes. It records estimates of base-source triangle submissions, not exact engine mesh LOD selections, occlusion, shadow passes, FPS or GPU counters.

Same exact rail camera as native 0.5.15: 6,407 matched actual retained groups / 124,511 instances; zero unresolved MultiMesh groups. 10,223,878 source triangle group candidates, 8,443,197 conservative individual source triangles; actual 0.5.15 native engine counts above provide the separate measured rendering counter.

| Actual family | conservative group source triangle estimate | observation |
|---|---:|---|
| treemid | 3,255,201 | 989 of 992 individually frustum-visible roots >180m |
| tree | 1,730,254 | 96 of 160 individually frustum-visible roots >180m |
| quarter (high) | 1,480,122 | all 12 individual candidates >90m |
| forest | 712,152 | only 630 of 1,440 submitted instances individually frustum-visible |
| quarterlow | 584,220 | already compacted source LOD but still aggregate geometry |
| stone_coarse | 427,632 | 15 near, 17 at 18–40m, 1 at 40–90m |
| nature_sward | 64,751 | far smaller cost in this view; do not strip the close grass blindly |

## Exact geometry source remap
Previously tree bark and leaf surfaces each retained the entire original source vertex set, and the original source mesh also stayed in cache. The new explicitly optional `--tsw3-draw-study` uses compact independently referenced attributes for both surfaces, preserving all triangle corner positions, UVs, colors and normals; validate the actual installed ArrayMesh independently. Release the redundant source only if both actual installed surface checks pass. Shared original foliage atlas/material and the actual source files remain unchanged.

The old far tree assets are genuine existing source-derived CC0 meshes (not new billboards). Their source files `tree_KIND_0/1/2.mlmesh` have 7,010/2,618/367, 7,334/3,006/450, 10,295/3,824/590, and 7,201/2,481/425 triangles respectively. All have identical per-kind maximum height, and closely matched crown width/depth across levels, based on the actual source mesh positions. Use these when the group is sufficiently far beyond the preserved near visual region; exact camera native comparison required before acceptance.

This is a work-in-progress engineering checkpoint; no final visual or performance claims.

The actual ordinary driver-camera baseline confirms these are also the major costs from the cab: 12,294,371 candidate group source triangles / 9,943,654 conservative individual source triangles; treemid 3,384,725 with 997 of 999 visible individual roots over 180m, high tree 2,072,402 with 135 of 210 over 180m, high quarters 1,987,344 (all 13 visible candidates over 90m), forest 805,719. Actual all 6,407 retained groups matched, no unresolved group.

### First actual remap-only scene result
Real D1 opted into the new draw study before any distance-tier changes: **239/239** actual resident scene checks. Eight unique high/medium source-derived tree models, 672 actual resident groups and 4,511 actual source tree instances. Previously duplicated vertex count 171,420 → 75,900 installed compact vertices (−55.72%); actual referenced attribute elements 1,371,360 → 607,200. 43,769 original source triangles preserved. Independently checked every actual installed triangle corner against the original source: position error 0m, UV error 0, color error 0, maximum normal packing roundoff 0.000129, zero invalid indices/attribute mismatches. All eight proven replaced source cache entries released, untouched source files and shared atlas/material retained. Native exact-camera check prepared on this immutable remap-only snapshot.

Remap-only real Mobile native proof: exact same camera transform (maximum component delta 0) and FOV72, 1120×672. Mean absolute RGB difference 0.197/255, only 10,164 of 752,640 pixels changed (including engine LOD packing/normal effects). Actual renderer primitives 13,714,597 → 13,543,015, actual buffer bytes 548,295,830 → 542,233,856. This is a genuine close-view preservation result, not a graphics redesign. Raw PNG and manifest saved, source checkpoint f847da0d80ab167b460b9a2e678180f72b20682d67dd69f2f0e51fd2376c480d. Software Vulkan only; no A770 frame-rate inference.

## Targeted distance-tier experiment
Based on the actual draw-family ranking, use 24m tree group cells and 64m existing far forest cells, and 32m high urban group cells, not blanket near geometry removal. High trees use the original exact source within the 62m group centre band; medium source 62–145m; genuine existing far source from 145m. Existing medium tree groups keep their original medium source until 135m and same species source-derived far model thereafter. Actual high city models retain original within a 112m group-centre band; the real compact source-derived companion beyond. Every alternative shares the same exact union custom AABB of all tiers and retained instance transforms, with identical adjoining ranges and no dual fade. Full and old atmosphere remain separately available; draw study is explicit. Check actual distant geometry budget, close-source guarantees and native frame before claiming improvement. No artificial fog, object hiding for camera review, or extra geometry embellishment.

### Actual tier validation and same-camera source-budget result
Corrected the old corridor root audit to visit each logical root once; dormant alternate render representations are separately verified against the exact shared instance buffers rather than mistaken for additional roots. Final D1 tier scene passed **240/240**. 4,918 actual alternative render nodes, 1,996 logical groups, 4,558 logical tree/building roots, 10,574 resident LOD instances (count includes alternatives), zero range/bounds/instance/triangle errors. Maximum tree group-centre offset 19.630m; original near tree source guaranteed for all roots within at least 42.762m. Every close-source vertex/UV/normal/color invariant remains verified.

Actual retained-buffer same-camera rail source estimate: 10,223,878 → 3,993,405 submitted group base-source triangles (−60.9%), 8,443,197 → 3,382,766 conservative individually visible source triangles (−59.9%). Near individually visible instances stayed 181 → 181; zero unresolved MultiMesh groups. Specifically treemid 3,255,201 → 488,878; tree 1,730,254 → 204,242; quarter 1,480,122 → 377,241; forest 712,152 → 334,766. This deliberately exchanges some group overhead (597 → 896 conservative candidate groups) for a major reduction of source geometry. Actual engine renderer counters, memory and visual comparison remain required; no physical FPS estimate. The hard source-mesh band transition is exactly non-overlapping; visual pop timing during live camera motion has not yet been measured.
