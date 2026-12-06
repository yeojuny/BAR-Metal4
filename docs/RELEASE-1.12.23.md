# BAR Metal4 1.12.23

## Changes from 1.12.22

- **Less CPU work in particle-heavy battles.** The native renderer used to grow its vertex and index arrays to the exact size of each incoming batch, repeatedly copying geometry already assembled. The arrays now grow geometrically. Three captured battle samples retained identical vertex bytes, index bytes and ordered draw ranges. The particle-only comparison improved median draw-loop FPS from 14.24 to 21.70 on Starwatcher; it did not eliminate the initial combat hitch.
- **A shorter first-combat stall.** Prepare seven previously identified Metal shader-library variants during loading: two unit, four particle and one unattached cone-light variant. First use adopts only an exact ready match. An unavailable or unmatched library follows the original path. This does not change shader source, math settings, texture formats or draw order.

## What changed in the combined build?

Offline Starwatcher Bots stress workload on an M1 Ultra Mac Studio, fixed inputs, fullscreen 1920×1080 drawable, VSync off. Both builds completed three runs each (candidate/stock, stock/candidate, candidate/stock). All six runs spawned 8,150 units. Values below are medians of the three runs per build. FPS is measured at the engine draw loop over simulation frames 40–2000, not monitor scanout.

| Metric | 1.12.22 | 1.12.23 |
| --- | ---: | ---: |
| Average draw-loop FPS | 14.12 | 23.47 |
| 1% low FPS | 1.47 | 4.95 |
| First combat stall | 4.455 s | 0.647 s |
| Separate later lighting stall | 0.996 s | 1.077 s |
| Launch to first accepted UI command | 74.730 s | 75.207 s |
| Launch to simulation frame 2001 | 150.785 s | 147.792 s |

The average FPS gain was 66% **on this stress workload**, not across all games. First interaction took about 0.48 s longer; the same end-of-test simulation frame was reached about 3.0 s sooner. The initial hitch was reduced, not eliminated, and a later lighting hitch remains.

## Scope

Water4 is unchanged. The shipped wet-map path used the pre-water screen snapshots, not the separately redrawn particle-refraction path under investigation; the dry control did not take the Water4 path. No wet-map FPS improvement or Linux OpenGL pixel-equivalence is claimed. UI composition, game assets, lobby, LTO, PGO and target-CPU tuning are unchanged.

The arm64 build is ad-hoc signed, not notarized. Source pins and the source file inventory are in `docs/releases/v1.12.23/`.
