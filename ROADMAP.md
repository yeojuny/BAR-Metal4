# BAR Metal4 development roadmap

**Status: 2026-12-30.** This roadmap records planned milestones and acceptance gates, not a release announcement, a committed date, or a universal FPS target.

The current public stable reference for this project is [v1.12.93](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93), the experimental native Metal 4 **single-player** release. Its [release notes](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.93/RELEASE-NOTES-1.12.93.md) describe five ordinary graphics resource/data-transport changes, its tested auto profile and fallback, and rollback to .92. Full-application pixel parity is not certified; neither are multiplayer, cross-version replays or Linux graphics parity.

A later 18-option cumulative build exists only as an isolated experimental reference. Do not call it a public release. The working next version label is **1.12.94, proposed**; promotion depends on the following gates.

## Milestones

| Milestone | Goal | Status | Exit criteria |
|---|---|---|---|
| **M0 — Reproducible baseline and environment cleanup** | Preserve .93, the current isolated reference and the evidence needed to reproduce past results; retire obsolete generated outputs safely. | **In progress** | Verify authoritative released artifacts/source/recipes/checksums and current build dependency closure; maintain rollback; preserve raw/unique evidence and tested configuration; verify backup before retirement; measure actual filesystem free-space changes rather than apparent directory sizes. |
| **M1 — Cumulative graphics optimization integration** | Consolidate individually demonstrated ordinary rendering candidates into an isolated test build, without losing existing accepted improvements. | **In progress** | Pin every exact source/patch/object and eligible default/optional switch; verify original fallback and resource lifetime, source/compile/link closure, strict output tests and actual activation where applicable. Repeat matches before claiming a gain. Keep failed/held proposals excluded or OFF; do not promote demonstrated compensating cost or unresolved visual regressions. |
| **M2 — Final controlled performance and graphics validation** | Qualify the cumulative candidate against the exact .93 reference across the intended near/far/ultra-far camera and 2k/5k/10k workload matrix. | **Pending qualified coverage** | Same graphics settings, resolution/backing scale, original visual workload and comparable progression; repeat orientation/order-reversed comparisons; record displayed update FPS, worst/p95 intervals, GPU/CPU time, memory and actual progression separately. Keep visual/temporal, startup and fallback checks distinct. Mark missing/invalid cells explicitly; no fabricated or mismatched comparisons. |
| **M3 — Proposed .94 stable release packaging** | Promote the verified cumulative candidate only after M1–M2 gates and explicit release approval. | **Pending** | Reconstruct exact source/build manifest; check linked artifact provenance and signatures, package checksums, license/notices, sanitized release notes and current/default launcher profile. Confirm install/start and rollback. Release note actual scope, known exceptions and measured evidence; only publish when authorized. Preserve .93 and complete rollback. |
| **M4 — V2 multiplayer readiness** | Treat compatibility and multiplayer readiness as a separate milestone, not an assumed consequence of faster graphics. | **Deferred pending stable baseline** | Establish user-authorized compatibility and stability validation, independently check desynchronization and repeatability, and complete appropriate soak/rollback tests before claiming multiplayer support. The current release remains single-player. Broad simulation/render restructuring is deferred, not a prerequisite assumed solved by prior rendering work. |
| **M5 — Continuous evidence and artifact maintenance** | Keep results, baseline, storage and documentation trustworthy as work continues. | **Ongoing** | Record intent, settings, result and disposition for each experiment; preserve accepted/rejected/held/unknown distinctions, source/patch/recipe, raw logs and unique configuration. Periodically audit storage, verify backups, retire inactive derived outputs only with evidence, and preserve active dependency pins and canonical releases. |

## Current evidence and unresolved gates

- The public .93 release includes ground-track material payload efficiency, SSAO sampler reuse, retired grass uniform uploads, and retired Bloom/SSAO argument table reuse. Do not infer these from unmodified inherited source files; the release's exact source manifest and compile/link recipes are authoritative.
- The 17-option isolated cumulative comparison versus the earlier 12-option isolated build had two qualified reversed-order pairs in each condition. Ordinary graphical preset, DOF OFF: mean paired displayed FPS −0.159%, average GPU time 13.3934 → 13.3884 ms (effectively flat). Optional DOF ON: mean paired displayed FPS +0.614% with mixed direction, GPU 15.0455 → 14.8649 ms (both pairs improved). These are **not** stock .93 or final .94 benchmark results.
- Independent neutral tests established narrow output-preserving resource/cost improvements for several decorative paths; actual bounded witnesses established admission of corrected DOF per-pass and Bloom grouping. The latest 18-option isolated build additionally includes a grass argument-table candidate with neutral measured resource savings, but actual natural activation or full 18-option performance/temporal parity is not yet established.
- Historical 2k and 5k measurements are not automatically comparable with current displayed-output instrumentation. The exact new matched 2k/5k visual-only fixture/observer coverage remains an unresolved M2 gate; report unavailable until correctly qualified.
- GPU completion, CPU wait, display presentation and actual progression are different measurements. A resource savings or a synthetic helper speedup is not a whole-application FPS claim. In particular, optional cold initialization changes must not be counted as recurring frame savings.
- Do not reopen rejected or held proposals without a new evidence-based premise. No broad quality reduction, unsupported synchronization bypass, or blanket performance promise is a milestone.

## Existing issue follow-up

- [#14 — selectable 1× / 2× backing](https://github.com/yeojuny/BAR-Metal4/issues/14): keep as a separate optional presentation feature; do not duplicate it as a new performance milestone or claim switching is solved.
- [#2 — bounded deferred-light pipeline key allocation](https://github.com/yeojuny/BAR-Metal4/issues/2): reconcile its current status against the released baseline before considering further work; do not assume an older issue is unresolved or adopted solely from its age.

## Evidence and decision records

- [v1.12.93 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93) and [release source guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.93/distribution/renderer-source-1.12.93/README.md).
- [Original OpenGL line inventory](audit/2026-12-28-original-gl-line-inventory.md).
- [Optimization holds and rejects](audit/2026-12-30-metal4-optimization-hold-reject-ledger.md).
- [Experiment closure and artifact-retention ledger](audit/2026-12-30-metal4-experiment-closure-artifact-ledger.md).

Milestone states change only when the relevant evidence and acceptance check is recorded. Do not equate completing a diagnostic, preparing an isolated build or recording a cleanup candidate with releasing a supported version.
