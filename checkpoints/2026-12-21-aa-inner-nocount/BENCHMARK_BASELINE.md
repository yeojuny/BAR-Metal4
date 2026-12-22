# Fixed regression checkpoint — unofficial .87

**Commander100 historical bar: missed in each of the four confirmed cells.** This is a source checkpoint, not a new record, stable upgrade, official Homebrew update, or expansion of the historical thresholds. The candidate B is `c371a569b48ae2059b4601d41d92ef2531e5c1bf1988fe907d86df5835187f52`; retained control A is `ecc40b312f57996f81fb5f63abc8d203dcce497c9f778d833be48e002a6d5f33`.

## Commander100 moving: both selected and unselected

Mac Studio M1 Ultra, true 1920×1080 fullscreen, same Seths Ravine Remake 1.3.1 camera (4096.000, 2338.860, 3932.558; direction 0, −.92430, −.38166), same 100 ARM commander original fixture, both world and minimap displays. Actual matched camera snapshots, fixed motion/roster checks at 301/512/631/752, native sensor plus retained V3 matched on both roles. Basic external order A/B/B/A, PiP B/A/A/B. Two physical launches per role/mode with the same original fixture's selected/unselected timing windows; historical reference is not reset to today’s number.

| Condition | Historical FPS | Earlier .84 tuned same-day FPS | Fresh .87 retained A FPS | Unofficial candidate B FPS | p95 wall ms A → B |
|---|---:|---:|---:|---:|---:|
| Basic selected | 98.56 | 95.53 | 98.74 / 98.76 | 96.08 / 97.57 | 16.45 / 16.56 → 17.40 / 16.72 |
| Basic unselected | 107.96 | 103.45 | 106.73 / 107.46 | 107.26 / 106.27 | 15.12 / 15.20 → 15.37 / 15.37 |
| PiP selected | 93.77 | 92.01 | 94.00 / 94.13 | 93.73 / 92.34 | 17.38 / 17.36 → 17.43 / 17.45 |
| PiP unselected | 107.25 | 103.08 | 107.38 / 106.27 | 107.10 / 106.67 | 15.16 / 15.17 → 15.12 / 15.21 |

A is the retained rollback point, not B or a new historical reference. In this session A repeated above the former selected-only reference (Basic 98.74/98.76; PiP 94.00/94.13). These observations remain separate from the historical thresholds. The selected and unselected conditions are not interchangeable.

The original Commander100 subject is armcom, not the AA Legion level-3 target. An absence of this AA slot in the roster and observed integrated full-frame timing are different claims: timing differences are not isolated measurements of the changed AA fragment. Raw accepted draw intervals in benchmark/raw and per-run results/paired differences are stored without user logs or machine paths. The fourth original PiP capture was disqualified before scoring because simulator tick 600 was absent in both of its live camera/motion witnesses. The remaining observations and all four synced state checks matched. The pre-declared one-run replacement used the identical candidate, lane and required sequence role and passed the full original gate, with no threshold or scene change. All eight accepted arms are used.

## Controlled Legion high load

With the actual AA128 display of 1,024 original points each, same 204 actors ×226 simulation ticks, physical fullscreen and world-only change: in Basic, stationary FPS +6.5–7.6%, moving +5.8–7.0%, zero-ring-adjusted average saving 2.03–2.28ms. In PiP, stationary +4.9–5.4%, moving +4.3–5.0%, zero-ring-adjusted saving 1.48–1.99ms. The original PiP internal 12 range packets remained the same in 211/211 joined witness draws. No change to the internal PiP code path in this leaf. Basic AA stationary p95 was mixed; PiP showed a stationary p95 reversal and 0-world-AA tail spikes, so long-tail parity is unproven. The fixed Legion fixture pins (including scene, f142/f800, camera and 56-tick sampling windows) are in benchmark/LEGION400-AA128-fixture-pins.json. Independent AA Basic real GPU screenings in both still and moving conditions had 0 BGRA/D32/S8 differences with nonvacuous omitted-inner controls (161,369 and 159,999 pixels).

## Reproducible guard and release scope

Stable source pin, both source patches, exact fixture recreation, original sanitized settings and per-build hashes are in source/BUILD-MANIFEST.json and README-CHECKPOINT.md. Neither camera, visible geometry, product options nor draw order changed. The public leaf removes the historic 8–48 performance restriction on the unmasked world AA inner fragment; that is not all line classes. World-support was explicitly ON in both sets of bench results. The historical Commander100 run forced the packed sensor and retained V3 state ON; the normal launcher is not silently changed to these benchmark flags. The current comparison is not evidence for minimap-internal optimization, many different units in an actual battle, newly configured systems, long stalls, or all low-count/cold-start conditions.

Regressions are reviewed against these immutable conditions rather than replacing the target with a newer baseline. Meaningful late-game gains can justify minor low-load losses, but report both with repeat variation and playability; do not add per-count runtime thresholds. ARM-vs-Legion whole-scene comparisons, no-AA paths, and historical records for different games/roster sizes stay distinct.
