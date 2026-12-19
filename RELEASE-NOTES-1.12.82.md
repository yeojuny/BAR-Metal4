# BAR Metal4 1.12.82

**HUGE JUMP for range-heavy selections: both Basic and PiP minimaps now use the optimized renderer.**

- Basic minimap: **70.6 → 81.6 FPS** against the prior optimized test path; median GPU time on refresh frames fell from **24.1 → 16.0 ms**.
- PiP: **about 43 → 62.5 FPS** against the previous PiP optimization stage. A separate mixed-unit test of the same PiP optimization measured **about 70–72 → 91 FPS**.
- Benchmarks: Mac Studio M1 Ultra, Seths, 100 selected commanders, 1920×1080 in and out for the primary figures. These are targeted test comparisons, not general game-wide or direct Homebrew-to-Homebrew claims.
- Both paths preserve ring geometry, line width and minimap refresh behavior. The core coverage tests matched pixel-for-pixel. Existing sensor optimization and duplicate Dock-icon fix are included.
- MVK3 and Ben Breen's port are internal references. Their range/display costs are not necessarily identical; this release does not claim a cross-renderer speedup.

Experimental Apple Silicon single-player release. No multiplayer, iMac, or high-resolution certification.
