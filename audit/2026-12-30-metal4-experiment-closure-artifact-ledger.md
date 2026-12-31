# Metal 4 historical experiment closure and artifact retention record (2026-12-30)

This is a documentation-only continuation of the [hold/reject ledger](2026-12-30-metal4-optimization-hold-reject-ledger.md), covering concluded ordinary graphical rendering experiments and the retirement of obsolete derived build outputs. It is not a new release, a performance promise, or authorization to remove source or unique evidence.

## 1. Released baseline and experimental provenance

| Version | Status / provenance |
|---|---|
| [v1.12.89](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.89) | Historical rollback release. Original OpenGL topology inventory is recorded [separately](2026-12-28-original-gl-line-inventory.md). |
| [v1.12.90](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.90) | Superseded public release; its subsequent comparison identified a rendering regression associated with omitted earlier changes. Retain release/source provenance rather than every derived executable. |
| [v1.12.91](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.91) | Restored the missing renderer behavior; public rollback retained. |
| [v1.12.92](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.92) | Subsequent public baseline. Its earlier experimental application bundles and scratch link outputs are derived artifacts, not the authoritative release. |
| [v1.12.93](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93) | Current public baseline for this experiment series; released engine SHA-256 `a1aa4576249dcc87fedeab8f51fa5bea1e81b6427f2bba4e0e015c27647e788f`. The [exact compile recipes](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.93/distribution/renderer-source-1.12.93/compile-recipes.json) and content-addressed source overlays are authoritative. The release includes ground-track varying compression, SSAO immutable sampler and argument-table reuse, grass uniform storage reuse, and Bloom retired argument-table reuse. |
| Later 12-, 15-, 17-, and 18-option experimental builds | Internal, isolated research builds based on .93. Options default OFF; no subsequent public release is asserted here. Retain the latest reference and verified source/patch/recipe evidence; older derived outputs may be reconstructed or retired under the rules below. |

The latest 18-option isolated executable was independently recorded with engine SHA-256 `2749439c25021a55a92f2b296e276da1eb47466d93e45b37382964c4f9f4ae6a`, manifest SHA-256 `e6fd306e27474a479e1a3995f7dee269fdb4c497632a4d83a959a4234ef3b3a6`, and signing/build receipt SHA-256 `3d23fc6ff75854d1f2c38beed59ef630be8a8df618ce68509e50d5a0a3f6f0e4`. These are evidence identifiers, not public download links or new release assets.

## 2. Concluded graphics experiments

Conditions: Apple M1 Ultra, paired or orientation-reversed comparisons where stated. Numerical improvements below are **not additive** and do not imply the same improvement in displayed FPS. Exact neutral synthetic output parity is separate from full application pixel parity.

| Attempted change | Verified result | Disposition |
|---|---|---|
| Ground-track varying transport compression | Isolated large ordinary graphical workload: GPU 12.416 → 8.698 ms, exact output; in later matched visual comparison on .92, GPU cost fell roughly 0.70–1.55 ms across reported phases. | **Released in .93.** Do not infer this from inherited base files alone. |
| SSAO immutable sampler reuse; grass uniform storage; Bloom and SSAO retired argument tables | Narrow resource reuse with lifetime and binding controls. Existing SSAO tile storage was already enabled before these changes, so the duplicate tile proposal was excluded. Grass requests 3,842, reuse 3,836, creation 6, fallback 0 in one prior measured run. | **Released in .93.** Resource reuse is not a generic whole-application FPS claim. |
| Decorative RGBA8 UI operations (invert, grayscale, tint, exact half-size) | Isolated exact output, exhaustive RGB controls, narrow optional SIMD path. Natural UI cold-load analysis was limited; this is not a demonstrated per-frame gain. | **Accepted for isolated testing only.** |
| Ordinary terrain camera matrix validation/packing | Exact isolated helper and dispatch: net approximately 9–10 ns saved per tested matrix pair, including ON flag dispatch. Actual observed count approximately 29,746 matrices over a prior full run means only a tiny aggregate benefit; no FPS claim. | **Accepted for isolated testing only.** |
| Decorative specular cube row and cloud matrix SIMD | Exact neutral controls; specular 15.34 → 11.935 ns/pixel in 36/36 paired wins, cloud matrix approximately 19 → 3–5 ns in isolated tests. Natural cloud activation unverified. | **Accepted for isolated testing only.** |
| Decorative Bloom, DOF and CAS finite-validation groups | Isolated exact finite/exception cases; Bloom leaf 6.7 → 3.5 ns, DOF 7.5 → 3.3 ns, CAS 14.62 → 5.33 ns. Costs are helper timings, not measured whole-frame gains. | **Accepted for isolated testing only.** |
| DOF global all-nine copy scheduling | Synthetic independent-copy graph showed a gain, but did not represent the real shared intermediate lifetime; real admission rejected. The ordered-receipt alternative also did not admit the required group. | **Rejected/superseded.** Corrected per-pass approach below. |
| DOF per-pass history-copy grouping | Exact 420,050,880 bytes across 9 changing frames. GPU paired saving 0.19408 ms, 31/32; wall paired saving 0.17308 ms, 31/32. Actual bounded diagnostic admitted each of three pass groups at least 4,096 times (lower bounds). | **Accepted for isolated testing only.** Real matched cumulative result in §3. |
| Bloom medium-quality precopy grouping | Exact 92,962,080 bytes across paired changing fixtures. RG11B10 GPU 0.70775 → 0.64573 ms; RGBA16F GPU 0.61506 → 0.51454 ms, 26/32 each. Actual bounded witness first 16/16 admitted. | **Accepted for isolated testing only.** Aggregate ordinary-app gain not established. |
| Postprocess predeclaration unused completion sink | Exact neutral controls; 48/48 CPU wins, approximately 0.37 µs saving for the tested 48-output synthetic batch. Other ownership and completion evidence unchanged. | **Accepted for isolated testing only.** |
| Independent initial water clear and mip command batching | Cold texture operations, exact pixel/mip outputs. Three equal-size clear targets: GPU 0.147 → 0.031 ms, 20/20. Independent two-texture mips: 0.173 → 0.120, 0.198 → 0.153, 0.204 → 0.188 ms by size; wall mixed. | **Accepted for isolated testing only.** Startup benefit, not recurring FPS. |
| Grass retired argument-table pooling | Exact direct baseline with full modeled holder: one-draw batch approximately 0.09019 µs paired saving, 16/16; 34/34 wins across tested batch sizes, exact 6,144 bytes. Included in latest 18-option isolated build; actual natural activation not proved. | **Accepted for isolated testing only.** |
| SSAO shared tile compute | One-per-pass GPU 0.2340 → 0.3664 ms, 1/32 wins. Three-pass shared variant saved 0.0057 ms GPU but added 0.0359 ms wall paired. Exact synthetic outputs did not rescue net cost. | **Rejected.** |
| SSAO eight-to-five barriers | Exact 746,496,000 bytes; GPU paired cost increased 0.00325 ms without history and 0.00715 ms with history. | **Rejected.** Further scope reduction held. |
| General postprocess same-extent cross-format eviction | Stable mixed new allocation count 55 → 10 and −14.36 µs/batch; alternating full-format case 63 → 119 and +20.49 µs/batch, 0/32 wins. | **Rejected unconditional policy.** |
| Ground coordinate/copy batching | Unscoped full-height GPU 0.22365 → 0.24423 ms, 6/32; scoped variants paired GPU savings 0.02442/0.01308 ms, 23/32 and 25/32, exact 540,672,000 bytes but wall mixed and additional table ~1 µs. Source proposal had unresolved shared-class translation-unit closure. | **Reject broad unscoped; hold scoped candidate.** |
| Other graph/barrier, codec or broad SIMD proposals | Full decision reasons and reopening requirements in the [hold/reject ledger](2026-12-30-metal4-optimization-hold-reject-ledger.md). | **No new experiment or release claim.** |

## 3. Cumulative actual display experiment closure

The matched 10k ordinary-far visual comparison used the 12-option and 17-option isolated builds, both with their respective options ON; this was not a stock .93 comparison. Two strict, reversed-order pairs in each configuration:

| Configuration | Display FPS pair A | Display FPS pair B | Mean paired FPS change | Mean GPU time |
|---|---:|---:|---:|---:|
| Ordinary preset, DOF OFF | 55.373 → 55.758 | 56.564 → 55.991 | −0.159% | 13.3934 → 13.3884 ms |
| DOF ON | 49.548 → 49.475 | 49.425 → 50.104 | +0.614% | 15.0455 → 14.8649 ms |

The ordinary preset did not establish repeatable displayed FPS improvement; the DOF configuration showed GPU reductions in both pairs, with mixed FPS direction. Receipt SHA-256 identifiers: ordinary `cf3c2c30fc5b786d17478eef297633378d19061bf083f225e1dd24b797e31d5c`; DOF `5ab4538872a44e998799abc2a917f736adb7481647727fb67f11a751837203e3`. Full application temporal pixel parity was not established by these measurements. No qualified new 2k/5k displayed-FPS result exists under these exact controls; earlier renderer-only interval diagnostics are not interchangeable.

## 4. Retired derived-artifact categories and preservation

A cleanup ledger is not an experiment result by itself. The approved closure policy retains authoritative releases, current reference builds, source overlays, patches, exact build/link recipes, manifests, measured results and negative evidence. It permits removing superseded derived binaries and reproducible generated caches when provenance is verified. Private archival destinations and raw unpublished data are intentionally omitted.

| Historical artifact category | Experiment/evidence association | Historical disposition / retention |
|---|---|---|
| Older isolated 12-, 15- and 17-option signed applications | Cumulative ordinary graphics resource and scheduling campaign (§2–3). | Exact app reconstruction checked against retained baseline and archived deltas, including path/digest/mode and signing verification. Old bundles retired; latest 18-option reference protected. |
| Additional historical isolated signed application families, including earlier resource-supply, GPU profiling and UI-format trials | Earlier implementation and benchmark campaign; the exact per-binary result must be taken from its recorded recipe/receipt, not guessed from directory or build name. | Source/recipe and distinct resource/configuration records separately preserved and verified before retirement of obsolete application copies. Where attribution is unknown, no acceptance or speedup is claimed. |
| Historical direct-linked/unstripped engines and duplicate signed/link executables | Derived outputs of earlier resource-supply and graphics diagnostic chains. | Old derived executables removed after recoverability/recipe checks or byte equality where applicable. This does not claim that stripped and unstripped binaries are identical. Current references excluded. |
| Historical .91/.92 and .93 stage/download duplicates | Released baseline and experiment-build provenance in §1. | Exact redundant archive/source packages or app copies retired only with canonical released material retained; ambiguous profile differences held. |
| Old object and static archive intermediates | Compiler outputs referenced by retained exact source and link recipes, in earlier graphic experiment families. | Exact duplicates or verified reproducible/obsolete outputs retired. Mismatched, partial, missing-receipt and active dependency items held. |
| Generated archive/cache data | Reproducible derived cache output, not source or benchmark evidence. | Cleared only after generated/cache provenance and completed run status were verified. Raw/derived measured evidence with unique value protected. |
| Bulky GPU timing XML exports | Previously captured graphics profiling evidence, not a new measured result. | Six original exports losslessly compressed (14,298,310,195 → 851,323,965 bytes), full byte/SHA round-trip verified, compressed archive preservation verified. Original large uncompressed copies retired. Raw traces, export scripts and analysis retained. |

These categories overlap historically; do not sum counts across cleanup stages as independent measurements. Byte-identical duplicate retirement is different from source/recipe-backed retirement of a unique obsolete executable. APFS cloned extents mean apparent file size is not physical disk space reclaimed. No per-project free-space claim is implied here.

## 5. Rules for future retirement/reopening

1. Record what changed, workload and baseline, whether the result was neutral/actual, parity and qualification status, measurement direction, and the accepted/rejected/held outcome.
2. Pin source, patch, recipe, release and relevant output receipt. Verify the canonical copy or recoverability before deleting a derived artifact. Do not delete unique source, uncovered configurations, raw evidence, current dependency objects or active references.
3. A failed attempt remains documented even if its executable is gone. Where a historical receipt is unavailable, mark that result unknown rather than fabricating attribution.
4. Do not publish private absolute paths, personal data, unpublished assets, credentials, private archive URLs or private account identifiers.
5. Preserve visual semantics, compiler correctness, exact resource ownership and producer/consumer dependencies. Reopen a rejected or held proposal only with a new justified premise and comparable measured evidence. The public released .93 baseline is not changed by this document.
