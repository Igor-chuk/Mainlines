# TSW3 persistent, round 6 — in development

Base: remote round-5 `faee6e68d6edf01394c8e6b543797dd0d6b9125af0beb0dda1ff829e7274a873`; native FreeCager 4.7.2 custom runtime unchanged. This is a bounded cinematic visual study on fictional route compression, not an actual railway infrastructure reconstruction. No real operational drawings or third-party photographic pixels are included.

## Reference gate (public civilian visual material viewed before implementation)

- [Moscow Kuntsevo residential courtyards, MSK1](https://msk1.ru/text/gorod/2025/07/20/75744461/): mature deciduous trees screen the ground floors of mixed Soviet and modern slabs, intimate paths/play areas, uneven understory; this is a compositional reference only, no site layout reproduced.
- [Moscow Seasons: Kuntsevo park corridor](https://moscowseasons.com/articles/plan-razvitiia-raiona-kuntsevo/): continuous 10–15m leafy canopy, shade and depth, ground/paths as one composition. Actual trees should be spatially concentrated, not mechanically distributed along rail.
- Public municipal editorial [Kuntsevo redevelopment](https://krt.mos.ru/news/detskie_sady_i_tsentr_dopolnitelnogo_obrazovaniya_postroyat_na_uchastke_byvshey_promzony_kuntsevo_po/): varied building volumes, green public parcels. No exact site or current network geometries used.
- Public summer birch grove / meadow imagery (general landscape morphology only; [example source](https://ppzem.ru/bolshoe_subbotino/)): asymmetric dense tree wall against open grass; understory and clearings interlock. No exact addresses/maps used.
- [Dovetail official TSW3 Glossop screenshots](https://store.steampowered.com/app/2259154/): depth of terrain silhouette, variable shoulder gravel, mature trees on one side and open fields, photo-like but not flat road/ballast transitions. No replication of protected game assets.

## Checkpoint A — continuous physical terrain and ecology

Existing 8m outer triangular grid is preserved. Inside each eligible triangle its original centroid-connected faces gain local barycentric refinements; all exterior shared edges are unchanged. Terrain query evaluates exactly the same piecewise triangles. Coherent asymmetric landscape field governs tree placement/edge colour, irregular species colonies, and urban foliage richness. Legacy crop-row overlays now have a separate actual published surface, retaining shape/material but not masquerading as canonical ground. `--native-legacy-microrelief` and `--native-legacy-ecotone` allow opt-in comparison; ordinary gameplay remains on baseline modes. 

Actual FreeCager headless route 5 checkpoint: **180/180** material/scenery checks, 150,146 canonical terrain triangles in resident set, 1,735 barycentric comparisons (822 refined-region samples), maximum height disagreement **0.0301 mm** (Float32 positions), 5,704 actual plant-placement clearance samples / zero failures. Software headless CPU peak publish 80.28ms / worker 1,074.68ms, not a physical GPU result. No visual acceptance or TSW3 match claimed. Next: natural gravel/soil transition, actual verge growth and courtyard composition, then native framebuffer comparison.
