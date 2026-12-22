# Benchmark baseline — experimental source checkpoint

This branch preserves the tested .87 cumulative source delta, including the world AA inner eligibility window removal, on the exact original v1.12.87 source commit. It is **not** a stable upgrade or an executable release. It does not modify the official stable tag, main branch, launcher defaults or Homebrew.

- [Complete benchmark baseline, qualifications and historical targets](checkpoints/2026-12-21-aa-inner-nocount/BENCHMARK_BASELINE.md)
- [Reproduction instructions and licenses](checkpoints/2026-12-21-aa-inner-nocount/README-CHECKPOINT.md)
- [Machine-readable Commander100 baseline](checkpoints/2026-12-21-aa-inner-nocount/benchmark/COMMANDER100-BASELINE.json)
- [Legion AA128 baseline](checkpoints/2026-12-21-aa-inner-nocount/benchmark/LEGION400-AA128-baseline.json)
- [Read-only comparison tool](checkpoints/2026-12-21-aa-inner-nocount/tools/compare_benchmark.py)
- [Source/engine hash manifest](checkpoints/2026-12-21-aa-inner-nocount/source/BUILD-MANIFEST.json)

Historical highs and the previous A/control's newer repeated selection highs remain separate from candidate B. B is a high-load checkpoint: large Legion world AA128 gains were reproduced, but Commander100 does not beat all historical bars, and intermittent frame tails are not completely resolved. Do not reset prior highs, claim a record from a single unmatched run, or treat isolated world results as minimap-internal or full-game results.

The 25 changed engine source files have been materialized in this branch and matched against the leaf manifest. The original root RELEASE-SOURCE-PINS.json and SOURCE-MANIFEST.json describe the **stable v1.12.87 base only**; the checkpoint BUILD-MANIFEST is the source delta authority. The two patches are also provided to reproduce the delta against a fresh stable checkout. Do not reapply them to this already patched branch.

No compiled binary or game assets are distributed with this checkpoint. Exact tested local signed engine hashes are recorded; a clean-build candidate needs separate build and performance validation.
