# Stage 5B — PBR candidate QA

Status: source/material validation complete in the ordinary initial route and four bounded native views; final cabinet material refinement is undergoing same-camera verification. No TSW3 visual acceptance or physical Arc A770 frame-rate result is claimed.

Base: exact 0.5.32 / 78c1cb4b14c4c6167b85048349159e39494b484a710a88bed91924a8cbc4518d. Only the optional `--pbr5b` material profile changes. No native core file, route data, mesh generator position/index/normal/UV arrays, animation logic, controller, environment or scene-lighting rig has been changed. Earlier source profiles remain available as separate launchers.

- Native core regression 43/43; ordinary entry with PBR initially 39/39.
- Exact ordinary-world A/B snapshot: 482 stock draws, 2,332 world objects, 11 root actual published instance buffer SHA256 values equal; stock+world full source mesh arrays, transforms, collision shapes, camera, sun transform/energy, ambient, weather identical. 39 unique PBR-material resources, zero missing map bindings.
- Real Vulkan Forward+ bounded fragments rendered with FreeCager 4.7.2 custom runtime on Mesa llvmpipe CPU, 640×360. Actual source geometry and materials, actual framebuffers, not a CPU composition/painted preview. The previous renderer diagnostic reduced render budget and disabled the local probe consistently for both sides; no comparison claims full-world or hardware FPS.
- Exterior platform A/B: 176 actual draws, 94 true MultiMesh readbacks, 133 changed actual material surfaces. Wide station 486 actual draws, 256 groups, 468 changed surfaces. Pedestrian terrace 118 real draws, 69 groups, 147 changed surfaces. First cabin calibration 131 actual draws, 114 changed surfaces. All compared actual mesh hashes, transforms, instance buffer hashes, camera and sunlight identical.
- The advanced 0.5.32 already used partial experimental real PBR maps. Therefore the PBR-only change in the same exterior/garden scenes is modest. This is not a new geometry/lighting pass. First native cab A/B identified an overly dark reflective monitor frame and too-granular controller grip. The source now uses coated alloy trim and molded polymer on controls, replacing the unsuitable grip grain without changing the prior lighting or geometry. Final validation pending.

See [PBR5B_WORK.md](PBR5B_WORK.md) for all material source provenance and calibration. Remaining photorealism deficits include geometry/composition, anti-aliased pavement joints and lighting/atmosphere; they must not be hidden by this material-only stage.
