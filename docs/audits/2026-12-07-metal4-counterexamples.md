# 2026-12-07 · Verified counterexamples and rejected shortcuts

Pacific date. Source is pinned to v1.12.23 and, where stated, the identical files in the 1·2·4·9 local source tree `cdcc4c4ce27fbe67825875b8b23ba4326110c52f`. Keep each rejected shortcut, reproducing case, and the neighboring source decisions together. Keep the default path unless a new proposal excludes the counterexample; no numerical result here is a broad performance claim.

## Bloom intermediate mip destination reuse

**Rejected:** Reuse the prior backing solely because the stock Bloom shader does not sample its current render destination. The producer order check is not a last-read check, and a version reference count did not identify all captured readers.

**Reproducer:** Run the real capture/registry control flow for two downsample draws and one additive upsample; model pixel values as integers. An earlier destination contains 7 and the add supplies 4. In both paths the newest result is 11. With a copy, a generic reader of the earlier publication, a sampler-only clone, and intermediate rollback each still read 7. In-place aliasing silently changes all three to 11. The final pre-frame rollback still shows 3 in both cases, so checking only final output/rollback does not detect it. This was a CPU control-flow witness, not a new Metal frame or FPS measurement.

**Adjacent code:** [publish new and retain old registry/cell for rollback](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Lua/LuaNativeBloom.cpp#L39-L46) → [destination predecessor and new generation](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Backend/NativeBloomContext.cpp#L37-L42) → [later generic consumer validation](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4WorldRenderer.mm#L1987-L1993) / [resolve in-world texture](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4WorldRenderer.mm#L2079-L2081) → [seed copy and barrier](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4Bloom.mm#L244-L252) / [prepared draw and attachment](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4Bloom.mm#L345-L366). Witness SHA-256 `a1adef87d059c4f66a426445e3330e32f67c831e2b9bdfb327ed63127f9edcfb`.

**Reopen only if** the generation is explicitly unpublished/private or a real last-reader proof excludes all captured references and rollback, while preserving hardware blend, format, order, and synchronization.

## Water4 final reflected-depth discard

**Rejected:** Make the last Water4 reflection depth store `DontCare` unconditionally because the following frame supposedly clears all depth. Do not apply this change to the shared reflection/refraction loop.

**Reproducer:** The same depth image rotates back into use. A two-pixel logical fixture through the real pool and clear classifier matched for full overwrites, but differed after partial scissor, depth-write-disabled, and zero-width clears. The retained second pixel could affect the next reflection color. A full clear in the *current* frame does not guarantee a full clear before the *next* read. CPU resource/clear contract only, not GPU traffic or timing.

**Adjacent code:** [reflection request and image reuse](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4SceneBridge.cpp#L1547-L1558) → [full/masked/scissored clear classifier](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Backend/NativeInitialClearLoad.h#L9-L25) → [shared depth descriptor Store](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4WorldRenderer.mm#L5672-L5689) → [reflection encoder tail](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4WorldRenderer.mm#L5795-L5798). Witness SHA-256 `110d8599cc750bdebbc50397bac1ed80d38c59a5d6deb4305c701696b6ebfc1e`.

**Reopen only if** no later read exists, or the next use is proven to perform a full depth overwrite before reads. Preserve reflection color and all intermediate depth/stores. #7 removes redundant CPU validation independently.

## Range-ring point-cache compute prepass

**Rejected for adoption:** Use the tested extra compute pass and temporary buffer for all large range-ring batches. Correct output did not imply lower total GPU time.

**Reproducer:** 4,096 points, 128 KiB scratch, 512×384, four nonblank synthetic tests with three A/B pairs on M1 Ultra; exact pixels in all four. Flat 1.376→1.383 ms, near steep map edge 0.726→0.713 ms, coast 1.964→1.961 ms, coast with 4× MSAA 0.662→0.842 ms (+27.3%). Timing includes compute, render, and resolve. This was standalone Metal with production shader logic, not a live Metal4 engine run. The isolated patch stays default-off.

**Adjacent code:** [height samples and ballistic correction](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/NativeWeaponRangeShaders.h#L179-L226) → [segment endpoints and quad expansion](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/NativeWeaponRangeShaders.h#L468-L487) and [existing intrasegment index reuse](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4WeaponRangeNative.mm#L23-L42). Trial patch SHA-256 `470d43f916b79f11b6d8224d558f71fde1cbc4862a02dc9dfc2dd9e1fc1dd052`.

**Reopen only if** actual play shows enough work to amortize the extra pass, or an implementation avoids that extra cost. Keep ring width/color, clipping, sonar and type-specific edges, blending, ordering and MSAA exact. Require a win including synchronization and a no-ring control.

## Shield audit #5: use draw count, not unit count

The repeated scan is real, but the pinned game batches shields by size into at most two instanced lineages per gadget invocation. Two depth inputs: one batch 2→2 checks, two batches 8→4. A hundred instances can still be one or two draws. No large FPS estimate is justified from instance count. [Pinned Lua batching](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a617033/luarules/gadgets/gfx_unit_shield_effects.lua#L1332-L1337), [native validation path](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Rendering/Metal4/Metal4ShieldNative.mm#L1-L240).

## Heightmap #8: do not zero-fill a truncated input

The in-game float overload historically reuses the previous two-byte word when a read is short. Four expected little-endian samples with raw `34 12 78` produce `1234,1278,1278,1278` before float conversion, not `1234,0078,0,0`. Use the exact fallback or make a separate deliberate malformed-input policy change. Preserve null unsynced output aliasing and endian conversion; unitsync's unsigned-short overload already bulk reads. [two overloads and read semantics](https://github.com/yeojuny/BAR-Metal4/blob/987d6bb7da75ad8be0cb5ba2bf85d51a3e8f4c6d/engine/rts/Map/SMF/SMFMapFile.cpp#L1-L230).

## Benchmark attribution

The same 1.12.23 baseline binary also exhibited the near-120 draw-FPS plateau, while the patched binary sometimes did and sometimes did not. Four-second startup shader stalls are a separate phenomenon. The logs had no display-sync setting transition in the tested fast/slow comparison, and draw count is not display refresh. Do not assign the plateau to #3814, Spotlight, physical 120 Hz, or warming without a timing/trace witness.
