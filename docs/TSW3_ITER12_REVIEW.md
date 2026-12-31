# Persistent round 12 – optional lighting and surface study
Base: 0.5.14, remote dd44570387e34342d5a7153b5c5f4cb7c56666726604fcf33940739e287f1ec8. Existing gameplay and comparison presets are not replaced. New features require `--tsw3-cinematic-slice --tsw3-lighting-study` on the existing supported comparison maps.

## Reference before work
Viewed the official Train Sim World 3 Birmingham ground-level scenery/track image:
- https://media-cdn.dovetailgames.com/2022/112022/11/Xcity_routearticle11.jpg
- https://live.dovetailgames.com/live/train-sim-world/articles/article/tsw3-bustling-birmingham
- Moscow summer park ground appearance: https://kuntsevo-gazeta.ru/progulka-s-veterkom-gde-v-kunceve-pokatatsja-na-velosipede
These are visual targets for broad appearance only. No protected reference pixels or real railway plans are included. Our original fictional compressed world is not supposed to match a real alignment.

The substantial deficit in 0.5.14 is flat looking pale ground, weak separation of illuminated/occluded surfaces, insufficient visual soil profile, coarse exposed stones, and still artificial distant surroundings. Building/character models are not yet of TSW3 quality. No new fleet or geographic expansion in this round.

## Actual pre-change memory diagnosis
Actual CAGE 4.7.2 Forward+ (llvmpipe CPU, 1120×672 framebuffer; same existing track10 camera):
| Test | peak process RSS/HWM (KiB) | outcome |
|---|---:|---|
| 0.5.14 Balanced | 5,297,560 | exit 137, no saved frame |
| 0.5.14 Balanced, froxel disabled | 5,282,208 | exit 137, no saved frame |
Baseline min system MemAvailable 1,127,524 KiB. Process grew from approximately 1.8 GiB after READY to ~5.3 GiB during rendering. Consistent with memory pressure, not proof of the precise external kill reason. Removing froxel alone was insufficient.
Actual townlow and quarterlow requests selected the same complete detailed replacement meshes as near models. Use compact actual importer LOD-index companions with full retained vertex attributes for far-only groups, instead of increasing decorative counts. Keep previous comparison unaffected. Software renderer limits cannot establish Arc A770 performance.

## New actual implementation
- Separate optional sky-reflection source, closer real cascades with reduced normal bias, atmospheric height scattering, existing licensed measured sky radiance and live weather. Real Forward+ contact SSAO, SSIL/SSR when full mode, retained froxel. Balanced uses bounded shadow atlas, 0.8 internal scale and geometry LOD threshold (not native 1:1 shading). Mobile has actual cascades and analytic fog but no Forward+ effects; previous presets remain available. Full Forward+ may require physical GPU memory. Optional SDFGI is not included in any claim of verified quality.
- The existing soil mesh gains nested shallow non-overlapping land profiles only in the open invented D1 green belt. Coarse tile edges remain continuous and canonical terrain query uses the exact same piecewise triangles. Avoid apron, hardscape, streets and authored station structures.
- Existing CC0 diffuse, normal, ARM material sources have a new coherent moisture/soil/lawn/litter mix in metric world coordinates, reducing washed uniformity and retaining optically distinct roughness. Actual gravel geometry is more partially buried, with no change to physical railway controls.
- Far companion imported mesh compacts unused source vertices and retains actual surface materials, normals, UVs and tangents; otherwise same near models, no billboards pretending to be buildings.

Checkpoint only: parser passed, actual entrypoint and native comparisons underway. No global stage transition, no TSW3 or physical A770 FPS claim.

### Second checkpoint
The actual first opt-in D1 scene run passed 236/236. 58 resident distant batches/150 instances used compact mesh companions: 1,265,808 source → 354,717 compact unique triangles and 2,193,669 → 575,882 unique vertices, all actual compact indices valid. 1,398 sampled qualifying urban green-belt mesh patches, 4,194 actual vertices consistent with canonical ground, maximum physical centroid displacement 0.270m; also all existing root, door and apron checks passed.
Initial new native renderer attempts still hit 137 around 5.2 million KiB RSS. Investigated material shader complexity: actual shader source now selects the exact fixed material mode at resource creation, keeping its real maps, vertex attributes, common functions and physically relevant outputs, instead of including unrelated material families in every shader variant. The prior dynamic fragment and constant-only specialization are independent diagnostic controls. Real renderer compilation still requires native verification.
An additional environmental cause was discovered: accumulated *own* temporary clean QA extractions on RAM-backed /tmp. Prior to deletion, every file of all twelve generated test folders was compared by SHA256 with its retained full/delta ZIP (zero extra files). Only those temporary exact duplicates were removed, releasing 1,656,462,958 bytes. Every full archive, delta, published Drive/Library artifact, review image and test log is preserved. Native after this cleanup is still a separate software test, not physical hardware.

### Third checkpoint, actual native findings
After removing only verified temporary QA extraction copies, the genuine Mobile framebuffer completed on the new optional profile, and the final iteration-12 rail image was captured at 1120×672 with exactly the same camera pose and FOV72 as 0.5.14. The initial result still showed a visibly dark abrupt shoulder: its old earthy map did not match adjacent turf. The final opt-in shoulder now uses the same metric lawn and ground material maps and coherent physical pigment/normal/roughness blending. The gravel stone tops are physically lower. Final native Mobile track frame: real engine reported 13,714,597 primitives, 1000 draw calls, 501,589,248 texture bytes and 548,295,830 buffer bytes. These are software-renderer resource counters, not a physical GPU benchmark.

Despite the released RAM, earlier actual Forward+ Balanced rail and cab attempts reached 6,852,916 / 6,826,696 KiB process high-water values and still exited 137 without a PNG. Therefore the final Balanced launcher now bounds true per-scene rendering work: 72% internal scale, 4.2-pixel LOD threshold, 1700m camera far clip, smaller 12m spatial groups for fine stones (real near detail to 18m), far-building shadow caster removal only in this experimental performance profile, stronger actual tree mesh LODs, retained true contact SSAO/froxel. Full and Mobile profiles are unaffected. The final renderer test is ongoing; no claims of a successful F+ viewport until its actual result. A further 227,599,280 bytes of own completed software-render shader caches were removed, without touching saved outputs.

Visual appraisal of the actual same-camera Mobile frame: the gravel and shallow relief are better, and material/shadow changes are real but restrained. The landscape remains too pale, flat-looking and sparse; architecture, human-scale scene composition, natural foliage and atmospheric richness still do not match TSW3. This is a technical checkpoint and opt-in study, not graphic acceptance. A large draw-phase geometry / physically measured lighting pass remains necessary; no change to default simulation or future fleet yet.
