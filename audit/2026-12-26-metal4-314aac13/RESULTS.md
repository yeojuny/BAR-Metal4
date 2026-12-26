# Historical result summary and outstanding evidence

Sanitized result/source reconstruction, not raw logs. Historical receipt hashes identify retained evidence, but do not authenticate an independently reproduced result based on this branch alone. N/A is unobserved/unqualified, not zero. No new benchmark for this publication.

## A. FZ endpoint before TerrainByte

Historical practical-0.4× progression, 10,000-unit overview, exclusive 1920×1080, PiP, VSync off, distance10,500, 16 teams ×625. Per phase displayed median FPS / worst peak interval ms:

| Phase | Official .89 | G/R/J+Major+FZ | MVK3 | Ben |
|---|---:|---:|---:|---:|
| U unselected |38.76/54.98|46.67/53.53|46.02/54.34|44.97/52.07|
| S selected still |36.66/66.67|43.00/49.75|38.11/69.05|36.82/72.54|
| M selected move |26.58/86.36|29.41/74.91|25.81/100.92|27.29/116.67|

Final comparison receipt cea8b2a61015a7a5f06b541d631901259a78cd4bf4f37d550ef71d800c8b65f0. FZ vs MVK3 9/9 same-block FPS wins, lower phase peaks; Ben **contextual only**, older engine/strict sampled scene eligibility absent. Not cross-engine pixel equivalence. .89 LOS invalidation known caveat; retain actual full-copy correctness rather than infer from old pictures.

FZ-only independent 10k guard n4 U46.15/67.66→46.73/48.78, S42.87/51.72→43.78/48.50, M29.06/90.99→29.32/75.47. Low-load200far mixed U178.34/22.63→177.76/29.06, S167.07/22.36→169.26/11.50, M167.74/29.62→168.25/19.39. Optional; tails retained.

## B. TerrainByte: confirmed extreme 2k all-visible bottleneck

Distinct fixture: all 2,000 actors within viewport, 2,000 icons/0 full models, distance15,000/FOV45/PiP, actual1×. Ordinary 2k far ~530 visible anchors is separate. Historical FZ 79.37 U/83.23 M vs Ben208.25/192.20 contextual (legacy sampled later actor/pose mismatch). GPU service means FZ4.605/5.213ms vs Ben4.399/4.859ms are not the whole pipeline or identical per-pass endpoints.

Original native terrain cache fixed128 entries plus96MiB accountable bytes; 188 actual unique keys fit its byte budget. New default-OFF cache removes arbitrary count admission only on known physical extent, preserves same96MiB charge, source identity, validation/order, lease owners and fallback to old ≤128 on uncertainty. Observer-only original OFF actual count misses/evictions674, byte evictions0. Complete main job 105 misses and 17,576,832 uploaded logical bytes; 88 observed repeated immutable owner/byte-equivalent re-misses per later job. Actual new six sampled main/IBL jobs zero miss/evict; retained188/59,442,624 bytes. Original OFF 8-job pace qualification failed; preserved exact six-job comparison is contextual, **not score**. Separate clean optics/score qualified. Ben original ROAM uses persistent per-patch buffers, dirty upload and reuse of normal mesh; physical GL reuse and cheating are not asserted.

Clean same-signed752e, flag only OFF→ON, all8 individual phase pairs positive, n4 per U/M. Receipt 6943960fec855b46267a6990fff6fdaf6adbcdac7473c615e2572842ce8ea359:

| Phase | OFF FPS/worst ms | ON FPS/worst ms | paired median FPS |
|---|---:|---:|---:|
| U |83.60/28.32|142.26/46.02|+69.76%|
| M |81.84/33.33|142.48/46.02|+74.48%|

Two severe ON tails (63 U and93 M OS skips separate blocks) retained. Actual TPS29.897–30.030. Still behind contextual Ben. No default acceptance.

Exact matched worker diagnostic (not score), receipt 52d299b3ef4e7a3ccabcc53b75e70ef9863b1398882e8016596c131af1ecd1c3, n82 vs142 joins:

| Median ms | FZ | retention ON |
|---|---:|---:|
| Prior CPU-worker join wall |6.340|2.118|
| Worker thread CPU |8.407|4.120|
| Worker wall |8.651|4.138|
| Source interval |11.438|6.840|
| First prepare p1 |3.073|1.203|
| Later prepare p4 |3.124|1.280|
| Encode p10 |.710|.714|
| Worker tail |1.032|.188|
| GPU ticket |4.603|4.497|
| GPU end→reported presented |8.753|4.520|

Nested wall/CPU spans overlap, not additive or physical input-to-scanout. Predominantly CPU preparation improvement, not GPU service.

Ordinary 200far strict common Ben comparison n4/n3/n4:

| Phase | native OFF | native ON | Ben | ON vs Ben paired FPS |
|---|---:|---:|---:|---:|
| U |179.73/19.56|177.91/22.77|204.05/27.50|−13.33%|
| S |166.57/25.65|168.73/12.26|192.53/11.72|−11.54%|
| M |167.31/23.15|167.01/24.71|182.31/27.67|−8.21%|

Native-only strict4 U/S/M paired median −1.01/−.33/−.36%; no material low-load win. Lower actual optics passed genuine original near/far/edge. Ordinary2k near n4 native pairs U/S/M −.06/+0.70/+2.25% FPS; separate far continuation n3 −1.27/+0.69/+0.96%, not pooled with earlier single pair. Earlier Ben near/far legacy/monitor qualification failures; no strict rank. High repeat stopped on request: completed practical .4× blocks only field U/S/M +.38/−.13/+1.15% (n4/4/1), overview −.12/−.99/−1.06% (n3 each). No material 10k retention gain. The extreme2k win is workload-specific.

## C. CommonPrep, current experimental 314aac13

Four local flags all default OFF. Diagnostic five one-switch arms all normal actual1×, 16 complete main jobs per arm, 48 bounded role receipts, **not clean FPS**:

| Arm | Actual positive branch | Named local BASE→ON median ms |
|---|---|---:|
| BASE | 5744 depth/PSO, 11563 sampler,32 original main rosters |—|
| DEPTH |4576/5744 exact reuse|.06642→.03450|
| PSO |5550/5600 exact full-key reuse|.06847→.04713|
| SAMPLER |3028/11122 reuse|.03766→.03482|
| OWNER |32 main arena-hash rosters, no fallback|.04915→.05613|

Receipt 912fba5111423d2c038849208af70ca7ee84f9ba1db2f4910607c34d2ae0b29d. No additive causal inference, PSO IBL phase differs. SAMPLER tiny, OWNER named scope worsens, both HOLD. DEPTH/PSO genuine main Ground optics passed exact retained geometry and independently regenerated original source bytes, C/D/S exact/positive omission controls, receipt c4203bd4a7e74431f750e5aea32a29bcacbe34646012597d8856dc0478756330; **PSO IBL/whole-scene optics not established**, no PSO score.

Brief clean DEPTH only n2 both directions positive but not replicated: U138.89/37.82→142.96/17.64 (+2.95% paired), M140.51/14.57→143.23/26.43 (+1.94%). GPU med U4.539→4.528ms, M5.095→5.121ms; tail direction varies. Receipt 1409a7fc2a0b4053964d20792b8e95a6bda39f170262aa907e14eb28bf843166. Optional, default OFF, no broad micro-panels.

BASE main source capture .773667ms, original terrain Draw .770313, callbacks .000313, depth publication .000917, map package .009417, edge .015521, sort .002041, validate .000166. Broad sort/callback cost does not close Ben gap. Three heavy IBL face3 each144 actual terrain rows, prep1.032/1.036/1.078ms; other13 sampled leaves zero rows ~.012–.025ms. Preserve original cycle, actual consumer and first reveal; no cadence change.

## D. P0 resource cap census, source attribution and holds

Separate passive diagnostic dd923cd8, not current314aac13 score, seven strict native scenes, one contextual legacy Ben. Terminal 8e87408d81b1d7324ff1b8de9d7c68ef931238d72f7b71ec7a96573350dfcdb2; matrix 04c355da79ff5381482f6302011b4ec61ba4ac47da532f422d19033671421435. Lifetime counts include loading unless specified. No exclusive service inference.

| Observation | 200far | 2k near | 2k far | 2k all-visible | 10k field | 10k overview | 10k all-visible |
|---|---:|---:|---:|---:|---:|---:|---:|
| Terrain retained max entries |118|20|118|188|18|48|48|
| Terrain accounted MiB max |37.00|7.09|37.00|56.69|11.03|24.60|23.31|
| Terrain count-only paid repeat |0|0|0|0|0|0|0|
| Terrain view cap256 sampled |94|18|94|144|18|48|48|
| Material cap128 count evictions |0|0|0|0|4|76|0|
| Material new buffer bytes |1920|1920|2688|0|25344|39168|7872|
| Screen upload cap64 max |46|43|42|34|54|55|51|
| Screen upload byte-only fallback |0|0|0|0|0|335|198|
| Screen upload shape/device remainder |0|0|0|0|0|0|1314|
| Raw coverage cap16 eviction |4092|3929|4126|0|9031|10491|0|
| Raw coverage exact same-owner paid repeat lower bound |0|0|0|0|0|0|0|

Geometry188 stable, 1,286,039 actual requests/188 compulsory misses/zero evictions in all-visible2k. View cap and other count limits not materially hit. Material128 count pressure <40KB cumulative new bytes, exact repeat key/timing unknown. Screen upload 16MiB/64 retained exclusive slots; true-super10k peak51/64 slots and16,293,888 charged bytes. 1512 actual fallbacks =198 byte-only+1314 shape/device-ineligible/unknown, zero count-only. Exact active allocations, caller, copy bytes and exposure unobserved. Do not increase count/byte cap blindly. Raw coverage allocation churn real but immutable old weak owner expires; never inflate16 or reuse stale LOS revision; investigate completed-storage reuse independent from source content. Ben equivalent shipping GL cache/physical allocation telemetry N/A. Separate prospective material/screen observer source efc1a031 was outside current signed lineage; no score or product integration at this boundary.

P18 diagnostic failed original qualification, original rejection d03bb647bd950e9b73ba0c13c1db96598268e2e3a417a8ae46a077cce3444e70 preserved. Contextual22 original source requests, actual144 deferred+144 forward regular+44 border rows; original ROAM updates early return, no tessellation/index regeneration/upload. Nested combined Ground.Draw median .814063ms, ROAM loop .661541, source submit .300749, image capture .225692, square texture .144001, ROAM update .008105. Overlap, not exclusive/removable cost. Original source/owner/first-reveal must remain. Exact isolated row-proof host synthetic (378 controls/21 positive) old→new med stable .109298→.015360ms, one-changed-per-square .098737→.013014ms: **not gameplay GPU or FPS result**, active source materiality/optics remain.

Other held work: K8 contiguous grouping optical exact but clean2k all6 slower, whole GPU24/24 worse, isolated producer .015292→.021584ms. C5 exact-width quotient and stencil candidates no durable clean gain; incorrect skip-clear bit mismatch unsafe. NoCopy original pre-GPU VM init 4.55ms vs20.55(copy)/19.84(NoCopy); NoCopy wrap .107ms does not eliminate first-touch. Retired driver-owner reuse only with original lifetime safety. Logical table reductions do not prove actual API-call elimination/FPS. Fast Math paused. Apple GPU timestamp probe actual M1 Ultra typed24MHz/8-byte,20 writes, C/D/S controls: producer .015875→.076854ms, draw3.264813→3.336625ms, overhead nonnegligible; sparse public endpoints only. Ben GL timer query implementation busy-polls prior frame; a comparable future diagnostic must use ready older queries asynchronously/post-window, not add hot-loop busy poll.

## E. P1 actual public Metal HUD: not physical scanout

Same signed314aac13 all-common OFF, retention ON, ordinary200far1×, diagnostic plan a01ce6a7, receipt b853633ef5af1aeb0da1a7c2787f39e12815848f186d3a81cccdc04b7df1824e. Two owned active game window captures literal Apple HUD 1920×1080 **Composited**, Game Mode Off. HUD/capture may perturb composition. Owned-process log zero explicit Direct/Composited state. Capture-free/physical route N/A; no framebufferOnly/window/pacing change. Actual layer hierarchy, focus, overlap, properties pending. Ben “direct pixel-buffer present” is PBO transport, not physical scanout.

Actual shipped SDL 3.4.18 (829a65d76) source creates opaque CAMetal subview of NSWindow contentView; pinned Ben a49a8ecc attaches layer directly to contentView. Exact source difference, not proof ancestor composition cost. Need bounded passive actual NSWindow/CAMetalLayer root/siblings, alpha/opacity/colorspace/framebufferOnly/focus properties. Both native and Ben framebufferOnly=false; native live final stage compute/read/copy consumer demands it. Prior Dec10 synthetic fbOnly null/HOLD. Only if actual material, isolate original blit/OFF vs exact equivalent render-copy/OFF vs same render-copy/ON, color/alpha/format, screenshot, DOF, resize, loading, AA/PiP and ownership proof; no blind flip. Game Mode/launch path separate confounds; no performance claim.

Siliconium pinned [1.7.0 ba452752…](https://github.com/sirdankdabs/siliconium/tree/ba4527523d62e75b309bd56cc9528ff1367a4044): Wine SDR ancestor, Metal3 private shader-cache, D3D JIT sleep and VM mapping mechanisms are not native BAR evidence. Public Metal4 pipeline serializer/archive relevant to measured cold/first-use stalls, not presumed warm FPS. Existing drawables2/3, cap1 FPS tradeoff and route2 reverse-moving pacing/peak regressions remain HOLD. No arbitrary sleep/drop or private hook.

Primary sources: [Ben MacPresentBackend](https://github.com/benbreen/RecoilEngine-AppleSilicon/blob/a49a8ecc/rts/System/Platform/Mac/MacPresentBackend.mm), [Ben MetalPresent](https://github.com/benbreen/RecoilEngine-AppleSilicon/blob/a49a8ecc/rts/System/Platform/Mac/MetalPresent.mm), [SDL source](https://github.com/libsdl-org/SDL/blob/829a65d76/src/video/cocoa/SDL_cocoametalview.m), [Apple game window](https://developer.apple.com/documentation/metal/managing-your-game-window-for-metal-in-macos), [Apple Metal HUD](https://developer.apple.com/documentation/xcode/monitoring-your-metal-apps-graphics-performance). Compare same functional outputs/active branches, not presumed-equivalent queue timings or labels.
