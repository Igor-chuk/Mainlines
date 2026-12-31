# Persistent round 3 — graphical baseline
Baseline 0.5.5 standalone runtime; five unmodified native software Vulkan captures using FreeCager 4.7.2 custom runtime on X11 (authenticated loopback-only test server). Mobile: Kuntsevskaya station/platform, Ivolga cab/saloon, Irkutsk railway shoulder; Forward+: Tverskaya square. Compared with actual published Dovetail Train Sim World 3 Steam screenshots (https://store.steampowered.com/app/2259154/). No protected source content is included or reconstructed.
 
Observed causes of strong shortfall:
- Original fog affects sky at default 1.0; a uniform grey background obliterates depth.
- Overbright ambient and simplistic colour-only interior, façade and ground shading wash out physical structure. In close view the railway stones are discrete and bright against a pale base rather than a coherent granular shoulder.
- Locals have recognizable motion but visibly blocky limbs and faces; trees are textured source geometry, yet the lawn plane is empty and unnaturally even.
- Platforms have real integrated geometry but their repeating station and residential frontage architecture lacks natural detail and glass/weathering.
- Interior has correct continuous geometry/readouts and handrails but still faceted seats, uniform rubber/plastic surfaces and insufficient local occlusion. 
- Native Mobile and Forward+ both run in llvmpipe; no physical Arc A770 frame rate or TSW3 acceptance.
 
Only the optional --tsw3-cinematic-slice experiment changes lighting, not the previously shipped default. First actual Forward+ test of physical atmosphere, four cascades, AgX, SSAO, SSIL, SSR, and froxel fog completed with no shader/script errors; sky visibility restored, but the square was too dark/backlit at original sun orientation. Adjustment made on a newly saved source checkpoint; native validation of revised light and composition pending.
