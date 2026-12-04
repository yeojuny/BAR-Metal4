# Fix notes: startup texture I/O

Review artifacts, not enabled in a release. The SHA-512 patch targets the BAR-Metal4 engine tree; the ARM patch targets the BAR game tree.

- **Rapid SHA-512 on macOS arm64:** On Mac Studio (M1 Ultra) the instrumented version took about 63 ms instead of 277 ms per ~85 MiB payload. Digests and error handling matched the portable path. The exact guarded patch still needs a build on the intended upstream base.
- **ARM normal-map alias:** Both spellings caused the same Rapid member to be inflated twice. Resolve that built-in alias only, preserving loose-file overrides. Studio, Full Metal Plate / Legion, fullscreen startup stress fixture: 38 to 37 preload entries; first gameplay frame 507.6 ms to 468.4 / 471.1 ms. This is not ordinary-match timing. Linux/OpenGL and broader pixel parity are not verified.
- **Alternate PNG decoder:** Measured no material startup benefit on the tested assets. Not carried forward.
- **[Tomjn's MacRenderScale, #3777](https://github.com/beyond-all-reason/RecoilEngine/pull/3777):** Open. Reference for native display density and point/pixel conversion. It scales the entire EGL frame and is not a fix for the Metal4 Retina-OFF UI composition path.
- **[Lazy texture-pool initialization, #3726](https://github.com/beyond-all-reason/RecoilEngine/pull/3726):** Open. Mac Studio allocator-only test, using the port's linked mimalloc: the 512 MiB pool added ~512.5 MiB of physical footprint when eagerly cleared, vs ~0.23 MiB at lazy allocation and ~64.3 MiB after writing 64 MiB. Three runs per variant; alignment and zero-content checks passed. These are allocator-only results, not game RSS. Fullscreen game comparison and adoption remain pending.

Every adopted or rejected change should record the source PR/commit, baseline, test conditions and before/after results. Separate upstream evidence from Mac verification.
