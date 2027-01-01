# Persistent round 24 — District24 (Mainlines 0.5.27)

## Reference and scope

The real Dovetail Train Sim World 3 Cross-City scene reference shows sustained foreground/medium-distance vegetation, varied buildings and mature urban composition: [official article](https://live.trainsimworld.com/news/tsw3-bustling-birmingham), [image 3](https://media-cdn.dovetailgames.com/2022/112022/11/Xcity_routearticle3.jpg), [image 7](https://media-cdn.dovetailgames.com/2022/112022/11/Xcity_routearticle7.jpg), [image 8](https://media-cdn.dovetailgames.com/2022/112022/11/Xcity_routearticle8.jpg). Civilian regional references: [public Moscow landscaped courtyards](https://msk1.ru/text/gorod/2025/07/20/75744461/) (strata of mature trees and lower planting) and [ordinary Kuntsevo civic architecture and vegetation](https://moskvichmag.ru/gorod/odin-den-v-kuntsevo/). Reviewed public ordinary passenger station and suburban architecture photos for mature birch crowns, warm brick, cream massing, independent balcony enclosures, civic streetside landscape. No photograph pixels, maps, real addresses, operational plans or source 3D assets of TSW copied. Original invented heavily compressed civilian D1 places and existing attributed CC0 sources only; no accurate current infrastructure.

Previous exact q23 .26 source: `81ccbdd5c0cc33f181f2d9523e8d8666141b3e278d7aacedf56138029149f7c1`. Profile District24 requires existing Perspective23 and is explicitly opt-in. The old profile, physics, trains, controls, route geometry and ordinary launcher remain. The dedicated garden extends the existing player walking-height system only on the newly authored connected public area.

## Actual geometry audit through ordinary game initialization

Two fictional station appearances (outbound and return) cover the new 64 × 24.44 m district footprint. Genuine visible soil/stone meshes, curved islands, stepped curb; stable canonical height and root field, multiple mature strata; public linking axes and independent paved-height grid. Five actual residential source meshes with distinct brick low-rise and open/enclosed balcony types and actual room geometry. New mode-0 shader keeps real 9 source maps and physical scale; rotated co-registered texture/ARM/normal coordinates, stable world warp, explicit gradients, physical unresolved-microtexture fade and moisture/humus variety. Other material families remain unchanged.

`MAINLINES_DISTRICT24` source audit completed with exit 0:
- 2 real gardens; stone 147,840 and soil 12,600 actual published vertices; 0 mismatches.
- 536 installed rooted garden instances (including hardscape props), 520 actual additional station-bank plant/leaves; 0 exceptions against actual surface and canonical rail/road/path reserve. Bank root error ≤0.000239 mm, garden actual mesh error ≤29.731 mm.
- 200 actual ground-surface rays across 4 linked public paths, max 36.671 mm; 674 genuine player-walk height samples including original terrace and new path, max adjacent step 145 mm, zero breaks.
- 5 installed distinct actual façade meshes, 351 brick cells, 25 actual open-depth rays (min 1.4500 m), 25 actual enclosed-depth rays (max 0.6600 m), plot envelope intact.
- Mode-0 actual shader includes the new gradient branch.

## Native capture requirements and limitations

Two locked existing player-reachable cameras: 78 m ordinary platform from previous round, 64 m ordinary civic terrace at 1.71 m above existing floor. Exact source camera, stock transforms, source visibility and lighting; camera-frustum isolated native Compatibility diagnostic only, previous local ReflectionProbe independently ablated in both, not the entire world or physical Vulkan gameplay. A previous NPC path baseline was rejected because an existing parked car obstructed the view; no quality claim from it. The selected civic old native capture is real 960×540. The first new source export hit actual RAM during copying (137, no framebuffer); a diagnostic-only source-lifetime reduction after verified copy is being tested. The actual native evidence is not complete at this checkpoint. No quality/FPS claim. TSW3 visual quality and 1440p60 physical A770 remain unverified.

## Commands

Common flags: `--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24`.

Launch real game via included wrappers. Headless `--district24-test` performs actual source validation. `--review-isolated-platform20 --review-platform23-wide` or `--review-district24-civic` preserves previous cameras. Optional `--review-district24-release-source` only releases already verified source cells in the one-shot export process, never changes gameplay or source mesh selection. Small actual native material probe script `district24_material_probe.gd` validates binding/compilation only, not scene quality.
