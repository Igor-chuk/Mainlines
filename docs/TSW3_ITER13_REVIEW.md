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

### Native visual rejection and correction (do not ship the first tier candidate)
The first actual tier Mobile frame reported 10,641,025 track primitives (vs 13,714,597) and 12,733,419 driver primitives (vs 14,685,011), but draw calls rose to 1,590 / 1,659. More importantly the actual track image showed obvious missing opaque facade panels and skeletal roof gaps in the closer reused aggressive Far12 city proxy. This is a genuine visual rejection, not an accepted quality step. The first tier source estimates, actual native images and failure are retained as diagnostic evidence only. Do not select this proxy in a user launcher.

Corrected final draw profile keeps the previous original high urban facade and automatic LOD exactly, keeping existing distant placement models from 0.5.15. The measured dominant tree draw tiers remain real; high tree cells widened to 36m, medium tree cells to 48m, far forest cells to 96m to reduce group overhead. High source band widened to 76m; source medium 76–160m; existing medium group source retained to 155m. Same exact custom AABB of all source tiers and transforms. The previous broken high-city explicit tier is available only under an explicit diagnostic flag, never a packaged launcher. Real corrected camera comparisons and resource tests required. Hard transition visual timing remains unverified.

Corrected actual D1 resource gate **241/241** including explicit test that no aggressive closer high-city proxy is selected. 3,255 actual tree tier nodes / 1,253 logical groups / 4,511 original logical tree roots (10,480 resident LOD instances, alternatives included); zero range, AABB, transform, remap or root violations. Original source guaranteed within at least 50.357m of each tree root, maximum group offset 35.553m across all tree bands. Actual prior near/source compaction metrics unchanged. Headless async worker peak957.127ms, publication peak3.527ms; not FPS.

Corrected final same-camera rail conservative estimate 10,223,878→5,422,712 group source triangles (−47.0%), 8,443,197→4,673,141 individually visible source triangles (−44.7%), 597→734 group candidates. Near individually visible roots 181→181; zero unresolved retained buffers. High quarters retained exactly 1,480,122 source triangles, old high city geometry preserved. Treemid 3,255,201→491,578, existing forest712,152→366,227; real distant tree reductions remain substantial without accepting broken building geometry.

The rejected first tier full Forward+ and Balanced diagnostic both still exited 137 without a PNG even with one llvmpipe CPU worker (high-water approximately 6.375m / 6.356m KiB). This is software-only and not hardware A770 data. The corrected final native Mobile and separate F+ Balanced attempt remain pending. Only own exact duplicate temporary release verification extracts (414,735,713 B, compared every file to retained archives) and own completed renderer cache directories (119,395,588 B) were removed before the final test; every original/archive/user artifact and real frame/log preserved.
Corrected final actual driver-camera estimate 12,294,371→7,247,136 group source triangles (−41.1%), individually visible9,943,654→5,839,589 (−41.3%), candidate groups633→816. 264 near individual roots unchanged and all retained buffers resolved. High quarter/town source geometry counts remain exactly the old baseline, preserving facade closure. Native renderer counters separately measured, not inferred from these source estimates.

## Corrected final native verification
Both final actual FreeCager Vulkan Mobile software framebuffers were saved at the exact same camera transform and FOV as 0.5.15 (all 12 camera components delta zero). The corrected native track facade roofs/panels are intact, the close crown/trunks and rails remain; the rejected urban proxy is not in this candidate. Driver view retains the actual station, windshield and control dashboard. Native Mobile captures intentionally stopped after saving the frame and manifest when cleanup exceeded 10s; no false claim of graceful application exit.

| actual CAGE renderer counter | 0.5.15 | corrected 0.5.16 |
|---|---:|---:|
| rail primitives | 13,714,597 | 11,802,194 |
| rail draw calls | 1,000 | 1,307 |
| driver primitives | 14,685,011 | 13,644,639 |
| driver draw calls | 1,038 | 1,366 |
| buffer bytes (both) | 548,295,830 | 542,615,872 |
| texture bytes (both) | 501,589,248 | 501,589,248 |

Rail RGB mean absolute change 1.013/255 (36,056 of 752,640 pixels differ); driver 0.295/255 (15,085 differ). These are actual native Mobile frames, not engine-independent projections or FPS. Software process high-water rail 5,272,304 KiB / driver 5,398,488 KiB. Corrected Forward+ Balanced (internal 0.72 render scale, one llvmpipe worker) still exited 137 without a PNG, high-water 6,412,832 KiB, minimum sampled system available 1,151,816 KiB. The earlier more aggressive diagnostic failed both full and Balanced; further identical software attempts would not establish performance. Full Forward+ on the physical A770 remains untested. The unusually high software peak may include internal compiled shaders and CPU-side framebuffer/draw replication; external process measurements do not identify their precise cause. The new draw profile lowers actual primitives and reported buffer bytes at the cost of more actual draw calls, not a measured frame-time improvement.

**Honest comparison:** round 13 preserves the close native image while reducing geometric workload, but the substantial TSW3 visual gap remains. Trackside ground still reads too planar and uniform; distant housing/landscape is insufficiently composed; physically convincing AO/indirect light, glass and interior material depth need the next substantive pass. Hard tier distances are checked numerically, not a proof of imperceptible LOD transition during camera motion. No physical 1440p60 claim.
