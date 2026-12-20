# BAR Metal4 1.12.87

**Faster battlefield range circles with mixed armies selected.**

- Optimizes masked battlefield outer outlines without the old minimum-count cutoff and speeds up eligible anti-air inner outlines. Circle geometry, range display settings, and game rules are unchanged.
- Mac Studio M1 Ultra, 1920×1080, Seths Ravine, 100 mixed units selected and moving, no combat, same-engine A/B against the 1.12.86 render paths: **113.0 → 125.9 FPS (+11%)** in Basic and **100.4 → 116.0 FPS (+16%)** in PiP. These gains are scenario-specific. The same moving test with 100 commanders was roughly unchanged.
- The test found no affected outer draws during 396 observed unselected Basic frames. The combined change did not beat inner-only in the stationary Basic selection sample. Both optimizations are included for the mobile mixed-unit gains.
- This update preserves 1.12.86's minimap improvements. Game content, lobby, and gameplay sync version are unchanged.
