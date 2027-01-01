# Mainlines 0.7.1 · Light 6B — evidence and scope

Separate candidate following NVY's concern that 0.7.0 lighting was neither beautiful nor realistic enough. The accepted 0.7.0 base branch is unchanged; `--pbr5b --lighting6 --lighting6-polish` opts into 6B. This is **not** an environment/model/PBR pass, not a resumption of the paused graphics Persistent, not Stage 7.

## Actual visual review (unmodified pixel A/B)
Each panel is a genuine FreeCager 4.7.2 custom runtime Forward+ Vulkan software framebuffer (llvmpipe), **640×360 each, internal render scale 1.0**, five settle frames, same bounded real game geometry, camera and PBR. The separate renderer reconstructs game-exported actual visible geometry and exact source MM buffers. It is not a full-world frame or a GPU benchmark. Off-camera incomplete local probes were identically ablated in these camera-only captures; source SSR, SSIL, SSAO, shadow cascades and real froxel fog remain enabled. The actual existing local probe reuse/recapture is separately exercised by gameplay QA.

- **Daylight: ES2G and wide D1** — `Mainlines-0.7.1-Lighting6B-Day-AB.png`, SHA256 `3374b1020104211ae142b258341fb88d3574996422a182b2dfe1ae0cfc82e981`. Less washed-out shadowed paint, deeper contact on rails/platform, clearer facade contrast. Change is visible but moderate; building and rolling-stock geometry unchanged and still too simple for TSW3.
- **Interiors: Ivolga cab and saloon** — `Mainlines-0.7.1-Lighting6B-Interiors-AB.png`, SHA256 `dd79c6652eed7bd0d7f7c6440fbe4db1cbd3ac1de62ae2b5f35b67ff5eeb1550`. More restrained sky fill / softer actual mounted LED distribution and contact, readable dash/trim and restrained glazing. Not a new cabin model or interior material pass. Daytime saloon changes are relatively modest.
- **Clear and cloudy dusk, 18:35** — `Mainlines-0.7.1-Lighting6B-Dusk-AB.png`, SHA256 `20f0e7630a22579c1210d25ac8b7872b601c925b32346f39e2dee8c190b08a00`. Strongest visual change: formerly gray twilight / incorrectly almost daytime-bright overcast scene now has a distinctly warm directional low sun, dark track shade, structured cloud coverage, physically separated neutral lamp pools, warm glass reflections. Different weather in the two rows, identical weather/camera/materials **within each pair**. No bloom or exposure/tonemap/color grade adjustment.

The comparison images are private Drive files; no third-party reference images are included in the product.

| Actual game fragment | Exact draw meshes | Exact PBR surface entries | Exact existing fixture mounts |
|---|---:|---:|---:|
| ES2G exterior |54|54|14|
| D1 wide, 108m actual bounded view |486|600|17|
| Ivolga cab |131|142|17|
| Ivolga saloon |157|160|18|
| Clear dusk |176|180|17|
| Cloudy dusk |176|180|17|
| **Total draws across pairs** |**1180**|**1316**|**94**|

Same source geometry, materials, transforms, camera, stock pose, visibility tiers, actual instance bytes, local lamp placements, source exposure and tone mode were asserted. Native raw bytes were hashed and compared to the unmodified PNG pixels. Clear final source re-export after cloudy-only fixes was exact to the clear native-capture source: 54/54 draws, 54/54 surfaces, 14/14 fixture entries and exact source environment, all sky uniforms, camera and stock transforms. The 108m native capture initially hit software memory (exit 137, no PNG); one retry after freeing 0.48GB of confirmed duplicate temporary extractions and losslessly preserving old unique intermediate diagnostic sources succeeded at **identical source, camera and 640×360**, no downgraded setting. All previous releases and screenshots remain.

## Lighting cause, not beauty metrics
The same actual clear 18:35 camera has solar elevation 1.25 degrees. The 6A beam scalar was .04135 and already spectrally subtracted again by color; 6B scalar .30961, correct relative linear RGB [.30961,.07226,.00639], luminance .11796. The corrected physical approximation retains a warm beam without global exposure gain. Clear diffuse target .1343; thick-cloud dusk diffuse .10115 instead of previously .47973, fog scattering scales with available flux. Daytime HDR direct disk removed, upper cosine-weighted relative source luminance measured .4740024 at 39 degrees (normalizer .47388, error .026%; about -2.36% at 43 and -5.57% at 48 degrees). These are relative source units, not measured lux or a lighting-quality score. New F+ source contact AO affects ambient only, not the direct beam; exact original geometry/materials retained. No added draw meshes or light nodes: actual ordinary world/stock audit retains 482/2332 non-light nodes, 11/11 root instance buffers, 40 PBR resources and zero missing bindings, with 68/82 original stock/world light nodes.

## Regression evidence
43/43 native FFI/core tests including all seven regional route journeys, four MCD loops, traffic, weather, freight, editor and save passed. Actual ordinary F+ and Mobile light tests each passed 4323 spectral samples, max linear RGB reconstruction error 5.34e-7, 68 adaptive existing train fixture checks, 50 exact published station mounts, 32 street day/night checks, zero failures; control/clock/camera untouched, no grade changes. Detailed D1 and route/clean release results follow in final QA receipt.

## Boundaries
No TSW3 parity claim. Mainlines models and world geometry are still a limiting visual factor and are unchanged by design. Relative sky/ground approximation and existing local probe/SSIL/SSR are not physically calibrated full-world GI. Optical clouds are not volumetric cloud meshes. Mobile does not have F+-only effects. No hardware Arc A770 present in cloud (/dev/dri absent), so 1440p60 is unverified. Full/Balance keep internal scale 1.0; only diagnostic fragments 640x360. New launchers preserve old optional profiles. Do not start Stage 7 without NVY's explicit approval.

## Actual publication correction and focused Kuntsev hall proof
A first new 600s replay was functionally exact but publication peak 43.891 ms versus contemporaneous old-mode 35.591 ms. Measured `station_11` combined existing seven heads and repeated identical sign tessellation (14.319 ms old heaviest job). New existing-head jobs and one immutable prewarmed exact sign reduced that bottleneck, but separate instrumentation demonstrated 48.740 ms descriptor-list setup peak. The full ordered descriptor list is now made by the existing CPU worker and passed as immutable data; no Node/Mesh/RenderingServer creation moved off main. CPU render-object publication budget and exact source rows remain. A true normal game transfer to the compressed D1 Кунцевская hall loaded 18 actual cells and **14/14 exact pre-existing hall/canopy light mounts, 2/2 shared original TextMesh signs at exact transforms and original mesh digest, 3072/3072 street light heads** with zero errors; 18/18 independent worker-plan roundtrips matched all ordered descriptors. Individual hall-head peak 88µs; sign prewarm 9.362ms at startup only, prewarmed sign publications peak 4.876ms (actual headless timing rather than GPU). Local probe reused the same light/geometry state and recaptured when time sought. This is measured CPU scheduling work, not new environment scenery or changes to visual optics.

Final comparable **600 simulated seconds** of ordinary actual D1 traversal (headless main-thread timing, NOT GPU frame rate):
| Measured candidate | Main publication max | Biggest individual job | Route wall time |
|---|---:|---|---:|
| Exact prior accepted 0.7.0 |38.768 ms|station_11 13.826 ms|73.530 s|
| Contemporaneous old 6A mode |35.591 ms|station_11 14.319 ms|87.336 s|
| 6B before publication corrections |43.891 ms|station_11 13.843 ms|88.776 s|
| Split existing lights/prewarm original sign, before worker plan |48.743 ms|civic17_stone 10.589 ms|81.702 s|
| **Final 6B, ordered worker plan** |**20.436 ms**|roads 19.177 ms|**72.921 s**|

Exact final setup peak **0.286 ms** (was 48.740 ms with main-thread full descriptor allocation), root voxel upload peak 0.265 ms; 49,388 ordered data-only jobs prepared on the existing worker with async peak 14.611 ms. Street head peak 0.559 ms; fourteen actual hall head publishes ≤0.060 ms; two original sign publishes ≤3.782 ms, prewarm 11.292 ms before gameplay. Route exactly 6121.159 m, 33 visited sectors, four scheduled stops, 79 loads/649 built tiles, peak live instances incl. LOD 136574, zero missed stops, overlaps, sector failures or focus-residency misses. Four actual station reflection probes correctly created/released and sixteen mineral-reflection emitters created/released. No reduced scene or changed publication thresholds. Timing variability and the residual 19.177 ms roads job mean **physical native QHD60 is still not established**. The calibrated lighting and new worker scheduling are distinct improvements; road/geometry/routing further optimization is not claimed as part of this narrow stage.

Final post-worker source export of the exact native 108m camera independently matches all 486 actual draw geometries, 600 material entries, 17 fixture photometric/transform entries, four local mineral reflection/bounce entries, labels, actual reflection-probe parameters, instance buffers, banked stock transforms, camera and environment/sky values of the genuine final camera captured before scheduling-only changes. Full audit and all six native raw hashes are in `LIGHTING6_POLISH_QA_RECEIPT.json`.
