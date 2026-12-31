# BAR Metal4 1.12.96

Experimental native Metal 4 single-player development release. The generic 278-key high profile is now selected automatically on the two exact measured hardware/OS configurations: Apple M1 Ultra (Mac13,2) and Apple M4 Pro (Mac16,8), macOS build 26D5036l. This is a qualification gate, not a statement that the optimizations are specific to one chip. Other model/OS combinations use the conservative 184-key Auto fallback. The same 278-key profile can be explicitly selected with the following command on those exact tested configurations:

```sh
BAR_METAL4_VERIFIED_PROFILE=experimental96 "/Applications/BAR Metal4.app/Contents/MacOS/BAR-Metal4"
```

For the conservative profile, use:

```sh
BAR_METAL4_VERIFIED_PROFILE=off "/Applications/BAR Metal4.app/Contents/MacOS/BAR-Metal4"
```

The legacy explicit experimental95 profile (279 keys) is retained for reproducibility; it is not the new Auto setting. Quit and relaunch normally to restore Auto. For exact previous binary/default rollback use [1.12.95](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.95). No automatic activation on unqualified devices. Ambient private experiment flags are sanitized.

## Changes and evidence

- Enables the already validated bounded ordinary ground-decal payload journal as part of the qualified generic high profile. Keeps full-copy fallback for unknown producer history/ownership.
- Adds qualified Sky uniform reuse and small postprocess reset plan switches, plus ordinary font-bound accumulation (ARM64 NEON with exact fallback) and sky uniform argument reuse. These are independent resource-preparation improvements; cumulative interactions have been measured separately.
- The optional bump-water uniform pool is compiled but remains OFF in the new Auto/experimental96 profile because natural activation alone did not establish wet performance and visual parity. Three earlier experimental95 switches remain held from new Auto: effect descriptor hoist, fixed input units and fixed output scratch. No WorldInfo resource separation or other admission/ownership changes included.
- Exact matching-layout replay independently rebuilt the three changed translation units and final signed engine byte-for-byte from the corresponding source and 592 ordered link inputs. All 46 effective translation-unit inputs, overlays and headers and 42 mapping records verified; portable compilation passed for the three changed sources (two objects matched byte-for-byte, one path-dependent). Fresh toolchain/dependency builds do not carry a universal byte-identity guarantee.

## Measured scope and tradeoffs

These are controlled synthetic noncombat graphics workloads under the exact tested configurations, not a universal FPS guarantee or a new default-vs-prior-default benchmark.

The 1.12.95 incremental decal-only comparison on M4 Pro, 10,000 units, requested 1x, 1920x1080 fullscreen actual render and drawable, far overview, VSync OFF, Retina option OFF, selected 625 and moving 9,993, four same-binary runs with earlier experimental options held constant, measured moving displayed FPS 20.429 to 24.690 (+20.86%), GPU 23.439 to 22.624 ms, actual progression 27.444 to 28.007 ticks/s (30 requested). This is not the gain from the new 278-key Auto against the previous 184-key Auto. Separate matched M1 Ultra locked diagnostics of decal-only 10k at requested 1x measured moving submission throughput +18.03%, GPU time -5.84%, moving progression +3.58%, selected progression -2.85%. The locked results are internal renderer diagnostics, not displayed FPS.

For the four additional switches, matched M4 Pro 10k 1x fullscreen high decal-ON baseline (274 keys, 1.12.95 engine) versus new (278 keys) measured selected displayed FPS 50.578 to 50.960 (+0.75%, mixed pairs) and moving 25.990 to 24.468 (-5.85%, both pairs); moving GPU 22.416 to 23.129 ms, progression 27.512 to 28.031 ticks/s. M1 Ultra fixed 0.4x locked 10k high baseline versus all four additional switches measured moving GPU +0.76%, submission interval +2.27% with actual progression nearly matched. A separate locked 2k 1x cumulative run measured selected and moving submit intervals -0.52% and -0.80%, with moving progression -0.68%. Those conditions must not be conflated.

Subsequent same-binary incremental M1 Ultra fixed 0.4x 10k ABBA tests isolated the font and sky-argument switches. Font added to the decal plus older two-switch baseline: selected submit interval -2.55% (both pairs), moving +0.28% (mixed), moving GPU -0.08%, progression -0.18%; the earlier single large moving slowdown was not reproduced. With font enabled, adding sky arguments: selected submit -0.93% (both pairs), moving submit +0.70%, moving GPU -0.98% (mixed), progression +0.39%, whole-process CPU time -0.45% and mean peak physical footprint about 245MB lower (process-level, not allocation attribution). The older Sky uniform pool had four fresh allocations, repeated reuse and zero fallback in these runs.

This release includes the resource-positive candidates with these explicit mixed timing caveats. It does not claim uniform or repeated all-scenario FPS gains, full-application temporal pixel equivalence, rare custom Lua/save/load paths, every supported device/display, or multiplayer/desync certification. Sync version remains unchanged; that alone is not proof of multiplayer compatibility. No gameplay/simulation logic changes are included in this release's delta. Ad hoc signed, not notarized.
