# BAR Metal4 .87 cumulative experimental source checkpoint

This is an unofficial, opt-in source checkpoint derived from the published .87 engine. It is not a new stable/playable release or an app installer. It does not update Homebrew, the stable tag, the launcher, user defaults, gameplay files or asset distribution.

## Build provenance

- Official v1.12.87 source: `9d69826f67a054e4a5181d2cc814e4fc2517422f`. Prior c371 source checkpoint: `1e02b26df3dbaed0bc137fbc5464a4da8f356cb8`.
- The exact locally tested signed engine is `086fd62de589b5c07cbe0196b3ced0773d9cdf74804e0361728eaa946ea83fc2`. That fingerprint identifies the comparison, not a downloadable executable. The matching local binary and app are not in this archive. This archive includes new/changed engine source, verified source patches, notices, and sanitized benchmark summaries. Original game, maps, replays, settings with private paths, app executable signatures and third-party assets are not distributed.
- Source edits and independent patch application to the exact official base plus c371 were byte-verified. The local binaries were built by relinking the specified original objects with unchanged neighboring members; an independent portable build or identical local signature has not been verified. See `source/BUILD-MANIFEST.json`, the official `BUILD-1.12.87.md`, and upstream engine/dependency terms.
- If starting from the pinned official tree, apply numbered patches 0001 upward in order; if starting from the prior published c371 source checkpoint, apply only 0003 onward. From repository root, for each patch use `git apply --check <patch>` before `git apply <patch>`. Run `python3 tools/verify_cumulative_sources.py /path/to/source` after applying. The earlier source manifest describes the pinned official/earlier checkpoint; this checkpoint's manifest describes the cumulative delta. A complete corresponding source tree remains the official pinned tree plus these ordered text patches.
- No counted unit thresholds were added. The old world-inner 8–48 optimization count window remains absent; original geometry, ordering, selected visibility, clip/stencil/depth/width and hardware-capacity bounds are left intact. This is not a claim that every unrelated line category or preexisting legacy threshold is optimized.

## Tested switches

Ordinary release launcher defaults do not silently enable the experimental profile. Direct single-player engine tests used the pinned .87 launcher defaults, original game files, original 1920×1080 fullscreen 1× backing when measuring, and:

- BAR_QA_WORLD_LINE_SUPPORT87=1
- BAR_QA_PIP_CANNON_INNER87=1
- BAR_QA_PIP_CANNON_OUTER87=1
- BAR_QA_PIP_LRPC_W5_SHORTONLY87=1
- BAR_QA_EMP_ADJACENT_BATCH87=1
- BAR_QA_PIP_AA_INNER_MERGE87=1
 
The independent exact render checks use a separate capture build and private attachment readbacks, not the measured FPS engine process. In the new mixed crossover the old engine has no merged AA route; its comparison to the new engine with AA OFF is an additional composition/no-effect control. Some real-game displays use other state/rotation/output formats; those are not covered by this checkpoint. No ordinary default changed.

Regression notes, exact modes/phases, original all-time highs and limits are in [BENCHMARK-BASELINE.ko.md](BENCHMARK-BASELINE.ko.md). Historical Commander100 uses a separate fixed WORLD V3 and packed-sensor profile. It is NOT the same benchmark as the new PiP mixed/Legion windows. The older direct comparison is retained instead of inventing a new all-time high or attributing ARM100 results to PiP AA.

New timing intervals, where present, contain only numeric synthetic-fixture times; p95 is a draw callback statistic, not measured screen latency. Earlier real display interval tails have not been fixed or inferred away. Gold scores are read-only: compare a new run separately, do not overwrite them. The fixture folder ships only the authored QA Lua/start text, SHA pins, stock game compatibility conditions and read-only content-index verifier. Game/map/assets are not redistributed. Playback, original package retrieval and display lock require an isolated local setup; the verification helpers never launch or alter installations.

Engine source and notices are supplied under the pinned engine terms. See LICENSE.html and related upstream files in licenses/engine. No executable, game assets, raw pixel attachments, user data or game lobby modifications are present.
