# Persistent iteration 28: linked urban parcels (work in progress)

**Baseline:** exact 0.5.30, prior public approaches and existing drive/walk/AI/co-op mechanics. The new profile is opt-in. The visual benchmark remains Train Sim World 3. No claim of parity or physical A770 performance.

## Reference evaluation

- Dovetail official Cross-City release and screenshots: https://live.dovetailgames.com/live/train-sim-world/articles/article/birmingham-cross-city-out-now — the station is part of a continuous urban landscape, not a few disconnected foreground objects. Background masses, varied elevations, ordinary streets and vegetation give a coherent distance hierarchy. Reference images consulted for general scene composition only; no source textures, maps or models copied.
- Archi.ru public architecture photographs and discussion: https://archi.ru/russia/58193/solnechnyi-udar-avangard-xxi-veka — differing volume heights, facade depths and rhythmic street walls. This fictional game uses its existing original Moscow residential model families, not a reproduction of these buildings.
- Public civilian account of Odintsovo courtyard improvements: https://360.ru/news/mosobl/kompleksnoe-blagoustrojstvo-12-dvorovyh-territorij-zavershili-v-odintsove/ — pedestrian paths, green courtyards and ordinary neighborhood access. No real railway geography or operational layout was collected or modeled.

## Diagnosis and verified intermediate work

A complete source-space grid of the fictional 292m station appearance identified the old generic off-site modern pavilion's 24m-radius reservation as the central cause of lost lawful plots after protecting the new public garden. It duplicated the station's new civic hall/forecourt vocabulary and occupied a central neighborhood block; the actual station hall, public garden and through paths are retained. The new profile retires only that generic decorative node (on the two studied suburban town motifs), preserves the existing civil land grade, and checks each actual replacement street-facing parcel against the true game mesh bounds, authored public polygons, station access, terrain, water and real source streets, before claiming the lot. Three distance bands, variable-height buildings, linked multi-volume courtyard blocks, and shared greens with direct access to the actual sidewalks. The plan is independent of the camera.

Plan probe ran the actual custom FreeCager 4.7.2 engine: **95 lots, 37 blocks, 19 shared courts**, distributed over four fictional station appearances. Actual installed path/mesh validation and native review pending; count is not a quality score.

Worker instrumentation from exact .30 normal launcher, 600 simulated seconds: maximum 6077.56ms CPU. Worst sector 121: build 3110ms, land 1214ms, analytic contact 1525ms, other stages 229ms. The land's foundation and bank components were only 255ms, not the primary cause. Subsequent isolated worker-only instrumented run reveals the specific station garden paving stage taking ~2066ms in that sector. Added scoped exact route-position, static configuration and height memoization and tighter contact spatial bins. Final equivalent-output and strict comparative timing remain pending. All times are CPU worker evidence, not GPU frame rate.
