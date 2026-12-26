# BAR Metal4: cumulative experimental renderer audit (2026-12-26)

**Source-only audit snapshot, not an official release.** Public base: [BAR Metal4 v1.12.89](https://github.com/yeojuny/BAR-Metal4/tree/95ff097efcff6ac0873ae65f96e39af4b62f2241), Git 95ff097efcff6ac0873ae65f96e39af4b62f2241. Historical signed ARM64 engine 1ac110a99cb667b1d1f399c5df64325901757e41d1fa6badf31ea2d552fb622c (SHA-256); sync version 2026.09.01-24-g01efdf4 master. Audit endpoint experimental signed engine 314aac13d0d44236be0259696e8212f1ee92766cc6c3ac0dc0c28146dc7109e0.

This branch contains no packaged executable and changes no release, Homebrew formula, default profile or installed application.

## Contents

- [provenance.json](provenance.json): signed-engine ancestry, source seals, historical build/object/archive hashes and exact experimental flags.
- [source-delta.json](source-delta.json): SHA-256 per source file and regenerated portable patch. Every patch was applied to the precise preceding source and verified byte-for-byte; added headers supplied as exact text.
- [compile-overlay.json](compile-overlay.json): ordered actual per-TU switches, include groups and VFS mapping, host paths normalized. Public inherited input referenced by SHA.
- [stages/](stages/): ordered source/patch directories. Review-reference MSL and builders are reference material, not additional linked TUs.
- [RESULTS.md](RESULTS.md): sanitized historical clean scores, non-score diagnostics, holds and unresolved differences. [REVIEW-GUIDE.md](REVIEW-GUIDE.md): independent audit checklist.
- [verify-audit.py](verify-audit.py) / [ARTIFACTS.sha256](ARTIFACTS.sha256): read-only verification. No compiler, installation or game launch.

| Stage | Signed engine SHA prefix | Scope |
|---|---|---|
| Official .89 | 1ac110a9 | Published C11 |
| 01 G_CPU | be4a5206 | Ground common CPU preparation |
| 02 R / inherited J available | 3b830790 | Exact visual display-line early coverage |
| 03 Major | a7d35854 | Display AA0 exact major-axis slab rejection |
| 04 FZ | d372f0ac | Finite-zero suffix; optional, low-load/tail caveats |
| 05 TerrainByte | 752e997e | Same 96 MiB terrain cache; optional count-gate removal |
| 06 CommonPrep | 314aac13 | Four individually default-OFF lexical state/owner experiments |

**Do not flatten C11.** The public release's [corresponding-source instructions](../../distribution/renderer-source-1.12.89/README.md) preserve exact original stock inputs and ordered include overlays. The root engine directory is a historical readable base, not identical to actual C11 compiler input. Changed TUs here are the precise effective source. G/R/Major/FZ/TerrainByte replace archive member(s) of reference 574; CommonPrep replacements are archive references 574/590 and direct reference 546. TerrainByte recompiles the identical G_CPU terrain TU with a different cache include. Public link recipe supplies inherited order; historical object/archive hashes are provenance, not a promise of a fresh bit-identical build.

From this audit directory in a clean clone, run:

    python3 verify-audit.py --repo ../..

For full source reconstruction, follow the official .89 recipe without --execute-build in a new directory, then independently materialize the ordered overlay mappings and external prerequisites. Placeholder meanings are in compile-overlay.json. Fresh independent compilation/relink of this package is **not certified**. No game assets, distribution packages, executables, third-party binaries, private logs or images are provided.

Scope: Apple M1 Ultra/macOS; original same-roster visual benchmark fixtures. Primary outcomes displayed FPS and worst display interval (peak ms); actual game progression separate admission condition. Timing observers/microbenchmarks are not clean FPS. Preserve original visual fidelity, game logic, visibility, ordering and ownership. No Fast Math or private presentation hooks.
