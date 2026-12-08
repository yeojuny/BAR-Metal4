# 2026-12-07 · Metal4 optimization rollout order

All experiments build one change at a time on the [1·2·4·9 candidate baseline](2026-12-07-bar-port-audit-status.md). Keep stock v1.12.23 as a reference and retain the existing path as a fallback. This is a plan, not evidence of a gain.

| Order | Work | Decision gate |
| --- | --- | --- |
| 0 | Pin the candidate's engine and lobby source; finish packaging and relevant lifecycle checks | Do not call the split verification a combined-app pass. Keep the intermittent 120 draw-FPS plateau separate from patch attribution. |
| 1 | Remove narrow redundant work: full first Unit Stencil clear; Water4 duplicate validation (#7); final Water4 reflection depth store | Unit Stencil: exact R8 and downstream SSAO output. Water4: preserve reflection color and intermediate depth, verify water-heavy and no-water controls, including frames after a resource change. Bloom's intermediate seed copy may proceed independently **only** if old version ownership, later readers and rollback are proven; retain it otherwise. |
| 2 | Tackle the real workload: shield validation (#5) and common material submission for the actual per-part model path | Count per-draw resource validation and repeated material bindings on isolated scenes that exercise those paths. Do not repeat CUS optimizations or reorder draws. Check pixels and GPU/CPU frame time with the change alone. |
| 3 | ROAM geometry (#6) only after tracing geometry upload cost | Reuse unchanged vertex positions and update indices at their original rate; verify cracks/LOD, deformation and shadow parity in camera pans where the path is active. Keep shader, compiler and screenshot/output choices fixed. |
| 4 | Mesh shading experiment, not a global renderer rewrite | Pick **one profiled workload** where the current geometry path repeats measured work beyond existing CPU culling. Compare current indexed/noGS or instanced path, a simpler compute reuse path where viable, and direct object/mesh dispatch. Check culling, clipping, blend order, color/depth and total GPU time. An optional engine 3D nano workload can be a stress fixture but not ordinary Seths evidence. No feature-level uplift for the default: Apple7/8 direct mesh on M1/M2 and Apple9 indirect/mesh ICB only where supported. |
| 5 | Compiler experiments and wider acceptance | ThinLTO on/off as a separate build axis, PGO optional with representative training, per-chip tuning opt-in. After renderer changes settle, verify normal and heavy workloads, late-window trends and real multiplayer before describing a V2 release. |

Links: [original GS cleanup discussion](https://github.com/beyond-all-reason/Beyond-All-Reason/issues/7946) · [Apple Metal GPU family and mesh feature table](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf#page=4) · [existing FeatureDrawer CPU culling](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Features/FeatureDrawer.cpp#L409-L427) · [existing baseline rendering audit](2026-12-07-metal4-rendering.md).


## Cross-check against the supplied discussion

- Separate **material bindings** from **864 B per-part data copies** in the basic model path. Measure the binding change first, then the data layout/lifetime change separately. Do not redo existing CUS batching. [Native model submission](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4EngineModelDeferred.mm#L123-L147).
- Track **spawn transform rechecks [upstream #3435](https://github.com/beyond-all-reason/RecoilEngine/pull/3435/files)** as a separate CPU investigation. Use the Jade spawning workload, count comparisons and time, and check transform parity. Do not assume the native Metal path incurs the same multiple uploads as OpenGL.
- Track **tile-local intermediate reuse** as a real Apple GPU-specific direction distinct from mesh shading and port cleanup. Begin with one producer–consumer pair whose intermediate has no other reader and can legally remain in the same render pass; preserve blending, ordering, and exact output. Measure store/load traffic and GPU time before promoting. [Apple tile architecture](https://developer.apple.com/videos/play/wwdc2020/10631/).
- Track **maps' existing CPU culling** as a reason not to add a duplicate object-culling pass. If a measured geometry bottleneck remains, use one small feature/model type and compare the actual useful geometry eliminated between M1 Ultra and M4 Pro. Do not confuse the engine's optional 42-vertex nano path with the separate Lua path or default Seths workload.
- Separate **performance diagnosis** from patch work: 120 draw-FPS pacing reproduced on unmodified 1.12.23, not a confirmed Spotlight or monitor-frequency change. Review transition intervals and CPU/GPU waits, not just overall averages; first-start shader stalls and frame pacing are different problems. Mac Studio benchmarks use protected monitor 2 only.
- Recovery/housekeeping is not an optimization: retain pinned source, unique logs, exact binary and test inputs; only remove verified duplicate or reproducible inactive artifacts. The original recovered measurements are not merged into new cohorts.

**Bloom guard result:** A witness using the candidate-identical texture registry and binding history reproduced an old-version consumer, a sampler-only clone and intermediate rollback that all need the old pixels. Directly overwriting the previous backing changes those reads even when the final Bloom pixels match. Preserve the existing copy unless a separately verified ownership/last-reader guard can exclude those cases.


## Complete work register (not a list of things to merge together)

| Work item | Current disposition |
| --- | --- |
| RC source and benchmark pins; exact lobby and engine packaging | Source pinned. Separate engine/lobby evidence exists; full combined app runtime not proven. |
| Unit Stencil R8 first full clear | Native equivalence passed in 13 fixtures, two runs per arm. Exactly 1 eligible clear draw removed; no game FPS claim. |
| Water4 final reflection depth store | Do not discard unconditionally: subsequent frames reuse the image with partial/depth-write-masked initialization. Existing Store retained. |
| Water4 duplicate same-frame validation (#7) | Started as a separate CPU change. |
| Bloom intermediate mip seed copies | Simple alias rejected by a concrete ownership/rollback counterexample above. Retain existing copy unless proven private. |
| Depth state object cache | Standalone native output matched; object-acquisition effect too small to rank as a frame-rate improvement. Not in RC. |
| Shield repeated resource checks (#5) | Started; count actual per-draw checks in overlapping shield scene. |
| Basic model repeated material bindings | Queued test independent of common payload redesign. |
| Basic model common 864 B copy per part | Separate queued test; preserve immutable buffer lifetimes. |
| ROAM positions recopied on index update (#6) | Started; motion/deformation with normal and shadow parity. |
| SSAO per-tile repeated occupancy | Queued; only reuse when mask inputs and semantics match and total GPU time improves. |
| Weapon range ring shared endpoints | Isolated trial: four synthetic GPU pixel checks matched. No meaningful gain at 1×; 4× MSAA 0.662 → 0.842 ms in the fixture. Default path unchanged; not merged. |
| Ground-decal duplicated projection | Queued; preserve triangle and blend order; distinguish supplied/default normal cases. |
| Nano particle duplicated per-instance evaluation | Queued; keep optional engine 3D and actual Lua paths distinct. |
| Spawn-time transform recheck (#3435) | Separate queued Jade CPU experiment. |
| Shadow debris resource at teardown (#3) | Started as a separate correctness/memory lane. |
| Bulk heightmap reads (#8) | Started as a separate loading-time lane; same endian/short-read semantics. |
| Apple tile-local intermediate reuse | Later exploratory lane; no visual changes, one provable producer/consumer pair. |
| Mesh shading | Later measured geometry experiment; retain M1/M2 direct path and fallback, no duplicate CPU/GPU culling. |
| ThinLTO / profile-guided optimization / optional chip tuning | Separate build comparisons; no render changes in the same delta. |
| First-combat shader stall and intermittent 120 draw-FPS cadence | Separate diagnostics; neither an unexplained FPS gain nor a regression attributed to an individual patch. |
| Original OpenGL / Ben Breen parity and host housekeeping | Keep provenance, exact replay controls and independent monitors; no unsupported performance claim. |

For audit #4, both fixes are already present in the candidate. The remaining work is verification of the same-process reload and the fixed-camera deformation/shadow cases, not reimplementation.
