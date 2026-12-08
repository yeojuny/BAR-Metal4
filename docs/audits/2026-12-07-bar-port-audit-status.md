# 2026-12-07 · BAR port audit status and release-candidate baseline

Dates use Pacific time. This is a verification checklist, not a release or a performance claim. See the separate [Metal4 rendering audit](2026-12-07-metal4-rendering.md) for the new optimization candidates.

**Next test baseline:** v1.12.23 source (`987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d`) plus original audit items **1, 2, 4, and 9**. The engine portion is the verified combined benchmark binary (SHA-256 `2d7519e9371c9ea407f15f48045ad02cb301b01fc18206e252eeff080b1fc81f`). The lobby portion is the separately reconstructed and verified #9 patch (SHA-256 `5b401e9eb1fbdb91499e92932d0b8bd6ab5e94b90b1c39e97981632d5ea1765b`). The two components have **not** been run together as one app. For a future optimization, add exactly one change on this candidate and compare against the same candidate without it. Keep stock v1.12.23 for reference.

The reconstructed source is now pinned locally as tree `cdcc4c4ce27fbe67825875b8b23ba4326110c52f`. The benchmark-only source tree is `2bd0e0a9b21614edaa1647af2d0ee01f87b5c6a2` (adds only the test display-mode guard to the candidate). These are local provenance identifiers, not published releases.

| Item | Finding | Status and evidence |
| --- | --- | --- |
| 1 | Gzip archive reads can fail at the final chunk or skip cleanup | **Fixed and verified in the Metal4 engine candidate.** Six valid and six truncated cases plus an empty-input case passed the archive-reader checks; included in the combined engine replay. The other ports were audited, not rebuilt. |
| 2 | Ground blocking-map overflow slots accumulate across reloads | **Fixed; slot-reuse test and isolated replay completed.** Nine reuse cycles verified in a fixture. The two fresh-process Seths runs averaged 142.03 and 141.86 FPS. An in-app same-process reload remains unverified. |
| 3 | Shadow debris buffer survives map teardown | **Open.** Separate lifetime issue; not included in this candidate. |
| 4a | Previous match's maximum movement footprint survives teardown ([Recoil #3805](https://github.com/beyond-all-reason/RecoilEngine/pull/3805)) | **Applied; isolated replay completed.** Checksums matched. A same-process transition from larger to smaller footprints remains unverified in the app. |
| 4b | ROAM normal and shadow meshes can lose one height-change update ([Recoil #3814](https://github.com/beyond-all-reason/RecoilEngine/pull/3814)) | **Applied; isolated replay completed.** Candidate averaged 142.68 and 142.16 FPS vs. 141.69 and 141.68 for the matching control runs. A controlled fixed-camera terrain deformation and shadow check remains unverified. |
| 5 | Shield draws revalidate other shields' depth resources | **Open.** Candidate for reducing repeated checks while retaining each draw's own dependencies and output. |
| 6 | ROAM index changes also copy unchanged vertex positions | **Open.** Check geometry sharing and update frequency before adopting. |
| 7 | Water4 validates the same frame resources twice | **Open.** Separate CPU-side candidate; does not change reflection or refraction quality. |
| 8 | Heightmap reader makes one read call per sample | **Open.** Map-load candidate, not a claim of one disk operation per sample or a change to frame FPS. |
| 9 | Lobby save failures, stale failed-download progress, stale map identity at a reused path | **Fixed in a separate lobby candidate; package-code verification complete.** 306 tests passed (3 skipped), 21 targeted macOS tests passed, and the compiled code in the signed scratch ASAR passed 6 isolated checks. Existing settings survived injected write/rename failures, failed progress was cleared, and replaced maps were reidentified with a checksum request queued. Not a live GUI, an engine-calculated replacement checksum verification, or a combined app test. |
| 10 | Ben Breen's KK shader-source cache does not eliminate Metal pipeline compilation | **Observation only, no action in this candidate.** Do not count a source-cache hit as a native pipeline-cache hit. |

**Combined engine replay, A/A then B/B:** 141.62 / 141.81 FPS for baseline and 140.87 / 141.77 FPS for the candidate; four matching replay checksum checkpoints in each run, first-run disk cache carried into each repeat. No sustained 120 FPS plateau in these four runs; earlier runs reproduced it on the unmodified baseline too. Neither a new release nor a claim of final app integration.
