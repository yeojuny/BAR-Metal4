# MVK3 versus Native Metal 4 220: original comparison

English translation of the [archived comparison record](original/README.md). The original document, data, and checksums are unchanged.

The comparison ran on one Mac on November 5, 2026 (Pacific time). Both renderers used the same macro, camera, seed, and AI-free scene at 1512×950, Ultra, MSAA 0, and VSync off. The measured window was simulation frames 600–1800; the runs exited normally at frame 2250. FPS is engine DrawScreen throughput; p99 is the CPU-observed interval between frames. These runs do not establish pixel or shader-work equivalence, performance across a complete match, or performance on other Macs.

| Run group | MVK3 | Native 220 | Native relative to MVK3 |
| --- | ---: | ---: | ---: |
| Product builds, two runs per backend | 226.02 FPS | 161.23 FPS | −28.67% |
| Unlocked diagnostic builds, limiter inactive, collector off, one run each | 224.61 FPS | 161.27 FPS | −28.20% |
| Same diagnostic builds, collector on, one run each | 224.68 FPS | 159.70 FPS | −28.92% |

The product builds recorded p99 of 7 ms for MVK3 and 8 ms for Native, with 11 and 1 intervals over 16.667 ms, respectively. The separate MVK4 result in the same experiment was 99.24 FPS. The BC213 frame limiter widget was active in the product experiment and verified inactive in the separate unlocked diagnostic. Four initial runs with the wrong screen-lock and limiter states were preserved separately.

With the collector on, the recorded command-buffer interval unions were 3.213 ms per draw for MVK3 work and 5.130 ms for Native main work, a difference of 1.917 ms. Excluding MVK3 presentation buffers increases that difference by 0.000019 ms per draw. These intervals can include dependency waits and non-raster work. The renderers use different command-buffer groupings and have different trace coverage. One fixed-order run per collector setting is insufficient to separate instrumentation overhead, order, and run-to-run variation.

## Optimization hypotheses and evidence

- **CPU threading.** Stack samples showed Zink draws and Vulkan descriptor work on MVK3's `spring:gdrv0`, and MoltenVK and Apple Metal encoding on `spring:zfq0`. The intrusive sampling run is separate from the performance comparison. It shows how work is distributed, not elapsed time per core or how much threading contributes to the gap.
- **GPU submission depth.** Native distinguishes slots where the CPU can record from slots already submitted to the GPU. Its deferred submission path waits for the earlier GPU event and feedback. The mean span from the previous GPU end to the next host commit start was 0.948 ms, and to the next GPU start was 1.132 ms. These spans include draw preparation, host scheduling, and submission conditions. Gaps in the MVK3 work stream totaled 1.238 ms per draw. The different stream groupings preclude a direct comparison of hardware idle time or an independent estimate of feedback delay. Earlier pass 87 gained 8.19% from overlapping CPU updates and GPU work, while retaining a GPU submission depth of one.
- **Residency.** Separate persistent, infrequently changing, and transient resources. Native 220 already has shared ownership and an asynchronous commit path. Measure the actual add/remove counts, commit waits, and overlapping preparation before estimating a gain from long-lived residency sets.
- **Barriers and MRT copies.** The 16 inspected Native 220 MRT0 owners made zero prior-image copies. Outer-pass median values were approximately 0.49–0.56 ms across windows; these do not isolate barriers, draws, or attachment stores. The first hypothesis to test in this scope is the barrier at one specific producer–consumer boundary.
- **Upload and encoding separation.** All 13 tracked pool summaries in each product Native run reported zero fallback. This says nothing about general allocation costs. A narrow capture/preparation split reduced throughput from 160.58 to 156.37 FPS and improved p99 from 10 to 8 ms. It cannot settle the question of splitting the whole render thread.
- **Build flags.** The retained Native 220 link command included `-O2` and `-ffp-contract=off`. The compile settings of every input object and their equivalence to MVK3 were not verified. Treat a different optimization level or LTO as a separate candidate.

[Native submission implementation](../../../engine/rts/Rendering/Metal4/Metal4RuntimeNative.mm) · [MRT implementation](../../../engine/rts/Rendering/Metal4/Metal4CUSDeferred.mm) · [Build recipe](../../REPRODUCING.md)

## Data files

- [Stock runs](original/stock.json), [unlocked diagnostics](original/diagnostic-unlocked.json), and [locked diagnostics](original/diagnostic-locked.json): run order, measurements, limitations, and hashes.
- [Frame intervals](original/frames): 14 original CSV files. `seconds` is elapsed wall-clock time between successive DrawScreen calls.
- [GPU interval summary](original/gpu-intervals.json) and [original traces](original/gpu): both losslessly compressed originals, with hashes before and after compression.
- [Original checksums](original/SHA256SUMS): hashes for the archived corpus. This English translation is deliberately outside that checked corpus.
