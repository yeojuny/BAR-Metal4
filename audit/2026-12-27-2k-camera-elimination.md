# 2,000-unit camera-distance crossover: visual-effect elimination

**Date:** 2026-12-27 (Pacific)  
**Status:** investigation checkpoint; no renderer optimization or release is promoted by this note.

## Scope

A stationary spectator replay with 2,000 units, 1920 × 1080 render target, VSync off, and near / far / ultra-far camera positions (2,650 / 7,900 / 15,000). The local accepted cumulative Metal4 checkpoint is the signed Optional 16 engine (SHA-256 prefix `5ba271e8`); the installed official 1.12.89 remains unchanged. This is a measurement note, not a claim that the entire local source/build closure has been published.

FPS below is the rate of positive presentation reports, not panel refresh rate. Peak is the worst observed presented frame interval in ms. GPU duration, CPU work, completion reports, and presentation intervals can overlap; they are not an additive frame budget.

## 1. Initial three-engine camera ladder

| Distance | Metal4 FPS / peak ms | Ben FPS / peak ms | MVK3 FPS / peak ms |
|---|---:|---:|---:|
| Near | 179.37 / 17.26 | 133.85 / 21.11 | 134.83 / 23.82 |
| Far | 86.00 / 20.01 | 74.47 / 18.98 | 122.93 / 33.54 |
| Ultra | 145.24 / 18.01 | 206.75 / 17.88 | 138.57 / 30.64 |

OS GPU means (ms):

| Distance | Metal4 | Ben | MVK3 |
|---|---:|---:|---:|
| Near | 4.995 | 7.514 | 5.133 |
| Far | 11.560 | 13.566 | 6.578 |
| Ultra | 4.500 | 4.434 | 5.279 |

The initial Metal4 far effective simulation rate differed from the rivals and one original observation anchor was missing; that comparison is contextual, not a strict matched-pace win/loss. At common observed anchors, actor positions and visual model/icon classifications matched, including 666 models and approximately 817 icons at far and 2,000 icons / zero models at ultra. Same observed projection does not prove identical rendered pixels, triangles, raster coverage, or actual GPU commands across engines.

## 2. Ultra-far CPU supply

A same-source stock presentation-watch trace found that, in 42/42 qualified adjacent ultra pairs, the next frame was not ready at the preceding primary GPU completion (41 still had unfinished encode, one unfinished capture). The median same-primary GPU work gap was 2.069 ms, versus 0.057 ms at far (24/25 next submissions already returned before preceding GPU completion). Reported GPU completion-to-presented durations were similar at far and ultra (4.407 and 4.442 ms). The evidence points to exposed CPU preparation/supply cadence, *not* a completion callback blocking an already-ready next frame.

The gap remains approximately 2.015 ms after excluding seven periodic longer-P4 samples. No claim that all of this can be eliminated is made. The rival's exact binary-internal endpoint and threading/ownership architecture were not authenticated.

## 3. Far GPU attribution and rejected theories

In current Native diagnostic runs, after the first model deferred MRT, actual later main GPU work was much higher at far than ultra. The first MRT had zero physical preservation copies in both conditions. The subsequent feature MRT was truly read-only (9/9 each, zero actual render/copy/callback/issue); feature forward also issued zero models. After that feature MRT through the original final main close, the observed mixed interval was 7.543 ms far vs 1.944 ms ultra.

A final natural-boundary diagnostic observed the same relevant late command counts at both distances:

| Observed operation | Far | Ultra |
|---|---:|---:|
| SSAO renders / clears / copies | 5 / 4 / 0 | 5 / 4 / 0 |
| SSAO summed render extent (pixels) | 10,368,000 | 10,368,000 |
| Bloom ops / private renders / borrowed render | 10 / 9 / 1 | 10 / 9 / 1 |
| Bloom copies / summed copy pixels | 3 / 170,160 | 3 / 170,160 |
| Ordinary deferred-light indexed draws / instances | 4 / 10,829 | 4 / 10,829 |
| Outline draws | 0 | 0 |

First Bloom boundary through final main close was 6.995 vs 1.625 ms. These are mixed cumulative intervals and reported counts, not exclusive shader costs or proof of equal fragment work. The observation ruled out a simple excess-pass/count explanation but did not show whether visible output or data-dependent pixel work was equal.

## 4. Decisive aggregate elimination — Metal4

A fresh same-engine baseline and aggregate-OFF pair used the same signed clean16 engine, unchanged replay/actor/camera and practical 1× progression, with actual observed widget-state witnesses. The only intentional changes were five stock user-facing graphical controls:

- SSAO
- Bloom Shader Deferred
- Deferred rendering GL4 (ordinary visual lighting)
- Distortion GL4
- Picture-in-Picture Minimap (ordinary minimap retained)

This is a deliberately reduced graphical-quality diagnostic, not a same-quality optimization. No simulation, game rules or underlying game behavior was changed. Concentric/other line overlays were not included: neither a genuinely active isolated overlay nor an independent stock visual switch was established in the unselected scene.

| Distance | Baseline FPS | Baseline peak ms | Baseline GPU ms | Five OFF FPS | Five OFF peak ms | Five OFF GPU ms |
|---|---:|---:|---:|---:|---:|---:|
| Far | 86.39 | 20.11 | 11.486 | 102.20 | 17.40 | 9.602 |
| Ultra | 146.33 | 20.83 | 4.495 | 179.71 | 21.36 | 2.602 |

**Far-minus-ultra GPU gap: 6.991 ms → 6.999 ms.** Gap reduction: −0.008 ms, effectively zero, well below the predefined 1 ms materiality threshold.

Both distances benefit similarly from disabling the five visual effects (~1.89 ms GPU). They do not explain the additional far GPU cost in this fixture. The original profile was restored; no quality downgrade or patch is adopted. Individual effect re-enable tests are not warranted by this result.

## 5. Interpretation and next steps

- Far: prioritize the remaining core ordinary graphics pipeline/workload (actual model/terrain rendering, attachment/depth handling, and raster/fragment coverage). Run a matched stock MVK3 baseline / five-OFF pair to establish the comparative reduced-profile result. Do not infer exact rival behavior or claim omissions from matching API observation alone.
- Ultra: prioritize genuinely independent CPU graphical preparation and command supply, preserving all ordering and resource lifetime rules. No arbitrary synchronization, queue-depth or presentation changes.
- The attempted exact held visual captures failed because the recorded replay did not enter the required paused state; no qualified screenshots exist for this current fixture. Do not substitute historical images or claim pixel equality.
- Prior detailed and coarse shadow-provider timing variants remain HOLD: the low-observer paired full Prepare median savings were approximately 0.0058 ms (wall and CPU), below 0.020 ms with adverse bins. Do not merge or rerun without a distinct new premise.

**Evidence boundary:** this record describes measured results and open hypotheses. The official release and accepted local checkpoint are preserved. All proposed product changes require separate actual workload, graphical correctness, lifecycle and clean performance verification.

## 6. Follow-up: matched MVK3 aggregate pair

The same five stock graphical toggles were tested on the stock MVK3 1.0.3 Lobby engine (exact measured executable SHA-256 prefix `7d32a46c`). Both new arms produced actual widget witnesses, matching common actor/camera observations, normal restoration and practical 1× progression. This does not establish cross-engine pixel or private command equivalence.

| Engine / profile | Far FPS / peak ms | Far GPU ms | Ultra FPS / peak ms | Ultra GPU ms | Far − ultra GPU ms |
|---|---:|---:|---:|---:|---:|
| Metal4 BASE | 86.39 / 20.11 | 11.486 | 146.33 / 20.83 | 4.495 | 6.991 |
| MVK3 BASE | 125.14 / 25.60 | 6.346 | 144.14 / 30.94 | 5.072 | 1.274 |
| Metal4 five OFF | 102.20 / 17.40 | 9.602 | 179.71 / 21.36 | 2.602 | 6.999 |
| MVK3 five OFF | 144.03 / 28.54 | 5.306 | 183.81 / 22.16 | 2.841 | 2.465 |

With those five effects off, Metal4 far GPU time is still **4.296 ms greater** than MVK3, while Metal4 ultra GPU time is 0.239 ms lower. MVK3's far-minus-ultra gap increased upon disabling the effects; it did not disappear. The five effects therefore do not explain the remaining comparative far gap. The original profiles are intact; this is an attribution experiment only.

Priority is now the exact MVK3 ordinary far rendering path and source provenance. The ultra-far Ben comparison remains a separate CPU-supply problem to pursue after the ordinary far gap. No renderer change is qualified by the aggregate tests.
