# BAR Metal4 v1.12.31 · Where to spend the next frame-time experiments

12 December 2026 · RC3 · Apple Silicon · Native Metal 4

Start with **transform invalidation** for mass spawns, **per-piece material setup** for multi-part objects, and **contiguous ground-flash draws** for dense combat. For a spike at first light use, instrument the two compiler queues before adding any warm-up work. For a delayed Play button, measure the checksum queue independently of the renderer.

| Workload | First experiment | What should fall | What could falsify it |
| --- | --- | --- | --- |
| Spawns and reused slots | [Mark only allocated transforms](upstream.md#transform-trial) | Dirty rows, model-lock time, publication CPU | Real storage replacement dominates or the scene barely allocates |
| Large moving armies | [Publish by page spans](rendering.md#publication) | Map searches, row comparisons and bytes copied into idle slots | Sparse edits, short spans, or a persistently busy slot pool |
| Repeated material across parts | [One common setup per source draw](rendering.md#materials) | Argument table acquisitions and repeated resource setters | Few eligible parts on the engine path or a matching rise in encode time |
| Allied selection | [Use the validated shape limit](rendering.md#allied-selection) | Requested vertices per instance from 186 to 18 at limit 8 | No eligible draws or bottleneck elsewhere |
| Explosions | [Coalesce adjacent compatible ranges](rendering.md#flashes) | Indexed calls and encoder CPU | State alternates, ranges are discontinuous or very few flashes survive culling |
| First combat | [Deduplicate equivalent lighting requests](rendering.md#lights) | Duplicate library requests, cold compile time and hitch count | A pipeline miss or another subsystem dominates |
| Tracks, footprints and high resolution | [Separate sparse updates from full-screen work](rendering.md#decals) | Clone/upload bytes or compute time, depending on the trial | Dense updates or sufficient overdraw already favor the current path |
| Warm launch and Play | [Index reads, DB writes and checksum backlog](startup.md) | Time to window, event-loop delay and time to engine spawn | Network, content repair or a selected map checksum dominates |

[Native rendering and CPU evidence](rendering.md) · [Startup, Lua and AI](startup.md) · [Commit and PR intake](upstream.md) · [Per-file line ledger](coverage.tsv)

## Evidence and scope

The [published prerelease](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.31) points to [1b5811f0](https://github.com/yeojuny/BAR-Metal4/tree/1b5811f054d95919d4559965d7eabdb4ce117746). Use that tree for every source location below. The install README in that snapshot still names an older build. The audit branch carries historical code. Its working tree is unsuitable as the test baseline.

The release source archive SHA-256 was `4cd1c42bc075fa3373cc79dc4cb9b76b6e200f7932e595b02be3d213ff9fb933`. All 11,335 archived file payloads matched the tag by path and Git blob ID. The four export omissions are simdjson's `.editorconfig`, `.gitattributes`, `.gitignore` and `dependencies/.gitignore`. The archive comparison covers source payloads. It does not attest the executable or the contents of separately acquired game data.

Three independent GPT-6.3 Astra passes used Ultra, Max and xhigh. Each traversed the source tree independently and followed selected call paths. A separate reconciliation pass checked the tag, Linux-side originals, launch switches, old evidence and upstream patches. This AI-assisted review used **programmatic inspection of every text line** and **selective semantic review of functions, branches and consumers**. No claim of manual review of every line, human sign-off, combined build or new in-game FPS measurement. The isolated C++ checks are described below and in the intake report.

| Comparator | Paired files | Same Git blob | Different | Lines in tag | Added / removed in pairs |
| --- | ---: | ---: | ---: | ---: | ---: |
| [RecoilEngine 01efdf43](https://github.com/beyond-all-reason/RecoilEngine/tree/01efdf43121dfd40d105649ef7eb89a8804662d9) | 3,360 | 3,166 | 194 | 1,038,353 | 9,603 / 1,346 |
| Its 18 dependency pins and 2 nested pins | 5,169 | 5,159 | 10 | 2,198,109 | 109 / 52 |
| [bar-lobby 32e7216b](https://github.com/beyond-all-reason/bar-lobby/tree/32e7216bc0894c7f386f595b0ef50e983892bef5) | 611 | 471 | 140 | 129,023 | 5,192 / 1,274 |
| [BAR a6170333](https://github.com/beyond-all-reason/Beyond-All-Reason/tree/a61703336e586233f242376ec3b7855d00855ff5) content and corresponding adapters | 20 | 10 | 10 | 7,370 | 492 / 18,563 |
| No direct file pair | — | — | — | 794,615 | 2,179 files |
| **All 11,339 files** | **9,160** | **8,806** | **354** | **4,167,470** | **15,396 / 21,235** |

Recoil and game pins follow the reconstruction recipe. The lobby comparator is the historical official reference. The exact fork point of the exported lobby is unproven. Game wrappers often load or adapt original behavior, so a shorter wrapper does not measure removed functionality. The unpaired group includes native adapters, tooling, generated code and documentation. It contains all 372 Metal4 files (91,910 lines) and 443 Backend files (41,527 lines). Their comparison uses equivalent Linux behavior such as binding order, dirty spans, depth events and visibility. No Linux runtime was exercised. [Engine provenance](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md) · [prepare-official-content.pl L31](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/distribution/official-content-recipe/prepare-official-content.pl#L31) · [VERSION L1](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/VERSION#L1)

### Reading the ledger

The ledger has one row per tracked file, including vendored sources, tests and historical material. All 174,513,820 tagged bytes were read and checked against their Git blob IDs. Lines are LF-delimited, including a final unterminated line. Five NUL-containing blobs (two images and three gzip data files) are listed as binary. The 11,334 text blobs include comments, documentation, patches and data. The total is a traversal count, not executable lines of code.

Reproduction uses `git ls-tree -rz` and `git cat-file --batch` at the revisions above. Strip `engine/` or `lobby/` for same-path comparisons. Expand Recoil gitlinks at their exact tree pins. Match game-relative paths case-insensitively after dropping the overlay prefix, including the historical 1.11.2 layer, and map native widget wrappers to the corresponding original widgets. Keep package documentation separate. Compare differing pairs with Git Myers diffs, zero context, no text conversion or whitespace folding. `changed_tag_lines` lists inclusive new-side spans. A dash means no new-side span. Pure deletions contribute only to `deleted`. Unpaired rows use zero for both diff counts.

The six counters count lines containing lexical indicators of waits/locks, growth/allocation, transfers, draw/state calls, loading/compilation or iteration. A line can enter multiple columns once each. These counters include inactive code and incidental matches. The linked call paths and preconditions govern the rankings.

## Independent review cross-check

| Review | Findings selected for follow-up | What the comparison changed |
| --- | --- | --- |
| Ultra | Material tables, terrain-depth lifetime, flash runs | The first material experiment is confined to engine pieces. A CUS cache hit cannot establish the benefit. |
| Max | Transform invalidation, shadow repacking, decal coverage | Count the selected destination generation and actual reuse across passes. A changed row does not imply a whole new GPU allocation. |
| xhigh | Allied-selection bounds, health-bar copies, lobby metadata | The eight-vertex program has a provable smaller prefix. The lobby can borrow some changes directly and requires native file-identity handling for others. |

These are selected leads from three independent whole-tree passes. The [publication](rendering.md#publication), [flash](rendering.md#flashes) and [lighting](rendering.md#lights) observations recurred in all three. Agreement helps prioritize an experiment. It cannot establish the size of a gain.

## How to verify a gain

1. **Isolate one change on the tag.** Use the same app launch through the lobby, identical game package, engine settings, replay, camera, render dimensions, display mode, power state and trace configuration. Keep machine results separate. Record the resolved flags, including the launcher's resets. [Launcher](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/distribution/BAR-Metal4#L5-L15)
2. **Establish repeatability.** Run A/A, then repeat paired ABBA blocks with the same cache policy. For the historical Seth's control, use 18–58 s, fullscreen, Ultra, VSync off, Clouds and DOF off. Match 1512×982 actual rendering only for that comparison. Add a second workload that exercises the candidate and a control with almost no eligible work. Test enabled effects separately.
3. **Measure the right interval.** Track CPU capture/prepare/encode, GPU pass time, actual presentation intervals, p50/p95/p99 in ms, 1% low with a fixed definition, maximum and counts over 16.7/33.3/50 ms. Preserve raw outliers and mark log writes, compilation, waits, map transitions and captures on a common timeline. Keep timing runs free of capture overhead. Compare first use separately from warm steady state.
4. **Check correctness and lifetime.** Align layer color, depth, stencil and final output at the same frame. Compare ordered draws or equivalent primitive streams and replay checksums. Exercise resize, pause, map changes, failed submission and overlapping frames. Record peak and post-retirement live bytes over repeated reloads. Preserve the original path on uncertainty.
5. **Decide per workload.** Require the predicted counter to move, end-to-end time to improve beyond A/A variation, and no reproducible regression in tails, memory, rendering or simulation. A reduced count alone justifies further measurement. Changing a flag, saving a logical byte or compiling a shader earlier does not establish a delivered FPS gain.

Previous [counterexamples](../2026-12-07-metal4-counterexamples.md) and [rollout notes](../2026-12-07-metal4-rollout-order.md) remain relevant. A confirmed improvement on a prior build still needs a fresh control on RC3.
