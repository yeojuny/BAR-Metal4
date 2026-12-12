# Upstream intake for v1.12.31

[Scope and controls](README.md) · [Rendering](rendering.md) · [Startup and simulation](startup.md)

**First picks for isolated trials** are Recoil #3435, lobby #818, then the metadata transaction from #815. The low-scope archive cleanup #3596 is useful independently. Keep draft #3848 behind transform parity checks. No whole-branch integration is recommended.

## Search perimeter

Snapshot of public branches and PRs on 12 December 2026. The initial screen used commit subjects and open PR metadata. The short list received patch and consumer review. The counts below record the search space, not the number of tested changes.

| Repository | Tip inspected | Commits on tip side from comparator | PR screen |
| --- | --- | ---: | ---: |
| BAR-Metal4 | main `3f8ef96a` | 10 | 11 open, 1 closed |
| RecoilEngine | [master c0406e74](https://github.com/beyond-all-reason/RecoilEngine/tree/c0406e7479274274e93872d798e12c84a6dc339c) | 114 | 461 open |
| bar-lobby | [master bd5fa08e](https://github.com/beyond-all-reason/bar-lobby/tree/bd5fa08e9f8c5af3ba78b66c7973a99732f8da03) | 72 | 14 open |
| Beyond-All-Reason | [master 88a1249e](https://github.com/beyond-all-reason/Beyond-All-Reason/tree/88a1249edadecf7d70f1428c43a41fc21e053581) | 519 | 194 open |

The official game history diverges from a617033. Use its merge-base comparison as a discovery list. The lobby reference is historical. For Recoil and lobby, **clean** means the downloaded patch passed `git apply --check` against RC3 under `engine/` or `lobby/`. For game changes the check used the corresponding original a617033 files in scratch space. Native overrides and Rapid packaging require further work. A clean patch can still change behavior. Open PRs are pinned below at their reviewed heads. Preserve upstream attribution and license notices on any later backport.

## Port main and PRs

The tag has nine commits on its side of the fork. The ten commits unique to main touch **five documentation paths** covering install/navigation and the renderer comparison. The newest README points at 1.12.23. Read the English comparison for context, keep the RC3 source pinned and handle public installation text separately. There is no renderer patch to take from main.

| Port PR | Decision on RC3 | Evidence |
| --- | --- | --- |
| 1, 3 | Keep as historical fullscreen and overlap controls | #1 is closed. Compare #3 with the launcher's existing BEGIN/PREPARE overlap and default PREPARE policy. [BAR-Metal4 L10–15](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/distribution/BAR-Metal4#L10-L15) |
| 4, 5 | Keep the existing implementation and diagnostic split | Screen state elision and positive model facts are present. Provider, dispatch and preparation timing are already separated. [Metal4ModelTypeFacts.inc L24–89](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Metal4/Metal4ModelTypeFacts.inc#L24-L89) · [Metal4ScreenNative.mm L991–1005](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Metal4/Metal4ScreenNative.mm#L991-L1005) |
| 6, 7 | Re-profile existing opt-ins if allocation evidence warrants it | Identity memo, shared-pair lookup and retired storage exist. Identity and storage switches are off. Reapplying old files risks displacing newer CUS behavior. [Per-piece setup](rendering.md#materials) targets the separate engine path. [Metal4ModelMaterial156.h L85–163](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Metal4/Metal4ModelMaterial156.h#L85-L163) · [BAR-Metal4 L122–144](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/distribution/BAR-Metal4#L122-L144) |
| 12 | Keep preparation reuse. Test contiguous draw encoding separately | The renderer already reuses matching arguments and depth states. [Remaining work](rendering.md#flashes) is at submission. [Metal4WorldParticles.mm L622–655](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Metal4/Metal4WorldParticles.mm#L622-L655) |
| 8, 9, 10, 11, 13 | Use as historical evidence only | Changed-file inventories contain documentation, coordination or audit attachments. No runtime patch to import. |

## Transform trial

**Recoil [#3435](https://github.com/beyond-all-reason/RecoilEngine/pull/3435) · [9803008e](https://github.com/beyond-all-reason/RecoilEngine/commit/9803008ec57f80ea5b860421eb441bbff7f53e14) · open · clean, three-file patch.** Every transform allocation invokes a resize that marks the entire list. This includes reuse of a free gap. The patch marks growth and explicitly dirties the allocated block. Keep the full re-mark after decal compaction because partitioning moves surviving records. Keep the full mark on real GPU storage replacement. [ModelsMemStorage.cpp L119–135](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Models/ModelsMemStorage.cpp#L119-L135) · [UpdateList.h L40–46](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Common/UpdateList.h#L40-L46) · [UpdateList.cpp L10–15](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Common/UpdateList.cpp#L10-L15) · [GroundDecalHandler.cpp L1534–1549](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Env/Decals/GroundDecalHandler.cpp#L1534-L1549) · [NativeCUSModelPublication.cpp L25–32](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Rendering/Backend/NativeCUSModelPublication.cpp#L25-L32)

An isolated Apple Clang 21 C++23 fixture compiled the tagged `UpdateList.cpp` and header, then the same source with only the PR header hunk. The fixture supplied the allocation and compaction calls directly in both arms. It counted marked rows by summing `GetOffsetAndSize` over `GetNext`. No engine build or GPU upload was involved.

| Synthetic sequence | Original marked rows | Trial marked rows |
| --- | ---: | ---: |
| 65,536 clean rows, mark row 37, same-size resize, mark 32 rows at offset 128 | 65,536 | 33 |
| Clear flags, append 128 blocks of 32 and mark each new block | 69,632 | 4,096 |
| Clear flags, shrink to 69,600, explicitly re-mark all, regrow to 69,632 | 69,632 | 69,632 |

The first two counts establish narrower dirty sets. They do not imply proportional GPU savings. Updates can coalesce, immutable pages already compare bytes and obtaining the next range can still scan the list. Test zero-size requests, freed gaps, tail trims, growth through capacity changes, same-size refill after decal compaction, and two frames in flight. Compare published bytes, dirty intervals, model-lock duration, copy plan and frame tails. Check every modified site even where the patch applied with context offsets.

## Animation

**Recoil [#3848](https://github.com/beyond-all-reason/RecoilEngine/pull/3848) · [1a4246ba](https://github.com/beyond-all-reason/RecoilEngine/commit/1a4246ba5e94b2056aaac0aa4c729c7e2d1236ad) · draft · clean.** The original and RC3 traverse a breadth-first queue for each active script. The proposal scans parent-first storage and falls back to breadth-first traversal for reparented pieces. Linear work remains. A late violation can cost both the valid prefix and the fallback. Preserve the native script changes around the matching hunks. [UnitScript.cpp L199–251](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Sim/Units/Scripts/UnitScript.cpp#L199-L251) · [UnitScript.cpp L204–252](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Sim/Units/Scripts/UnitScript.cpp#L204-L252) · [UnitScriptEngine.cpp L130–166](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Sim/Units/Scripts/UnitScriptEngine.cpp#L130-L166) · [LuaSyncedCtrl.cpp L3783–3812](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Lua/LuaSyncedCtrl.cpp#L3783-L3812)

The animation hash precedes transform propagation. Compare bitwise transforms, previous/current uploads over consecutive frames, dirty and updated flags, visibility, callbacks and replay checksums. Exercise Lua and COB, out-of-order parents at both ends, save/load, hidden pieces and stopped animations. Measure allocations, worker time and fallback frequency. Test stock, #3435 only, #3848 only and both before attributing a combined change.

## Other Recoil changes

| Change | Decision | Check |
| --- | --- | --- |
| [57ca147f](https://github.com/beyond-all-reason/RecoilEngine/commit/57ca147f2c954318315490a0ac827219183fb5fa) · #3596 | **Clean. Take separately for reliability.** Close a 7z handle when archive parsing fails. | Repeated malformed opens, valid retry, handle count and no double close. [SevenZipArchive.cpp L278–291](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/System/FileSystem/Archives/SevenZipArchive.cpp#L278-L291) |
| [d6c10d93](https://github.com/beyond-all-reason/RecoilEngine/commit/d6c10d93f438a834d4df27b1023469554b0b9a5d) · #3530 | **Clean.** Select scratch by actual worker identity during HAPFS path-cost updates. | Exercise nested work with different worker counts and compare path costs, checksums and replay sync. [PathingState.cpp L711–730](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Sim/Path/HAPFS/PathingState.cpp#L711-L730) |
| [cad960ae](https://github.com/beyond-all-reason/RecoilEngine/commit/cad960aec423b071fc343026f1ecc8c02d4ca171) · #3797 | **Clean.** Use the data pointer for checksum destinations at empty ranges. | Validate empty and ordinary ranges with identical digest bytes. Keep independent from #3530. |
| [#3586](https://github.com/beyond-all-reason/RecoilEngine/pull/3586) · [d043fa12](https://github.com/beyond-all-reason/RecoilEngine/commit/d043fa12426ad272813932ab9fd6438a9964d7e5) · open | **Clean.** One atlas allocation per backing file on reload. | Only prioritize if reload is active. Verify every alias resolves to the correct texture and UV after repeated reloads. |
| [bbe5af6d](https://github.com/beyond-all-reason/RecoilEngine/commit/bbe5af6d130dc87504e168972f904c71195ac357) · #3631 | **Clean, low priority.** Log outside the bitmap pool mutex. | Profile actual bitmap saves, logging and contention. |
| [26ac8a6d](https://github.com/beyond-all-reason/RecoilEngine/commit/26ac8a6db38237d979fdc257ec629e91f9874c61) · #3814 | **Already represented.** Reverse apply check passes for the ROAM change. | Retain the terrain deformation and shadow regression test. |
| [416bf6e7](https://github.com/beyond-all-reason/RecoilEngine/commit/416bf6e7760e4941d633229c773f9b8b514e5115) · #3722 | The merged patch contains only a changelog file. | It cannot provide a presentation timing fix on its own. Investigate frame pacing at the Metal present path. |
| [66e39eb6](https://github.com/beyond-all-reason/RecoilEngine/commit/66e39eb67d9ba3262032bc535cbcfddbfc967845) · #3825 and [92c092fd](https://github.com/beyond-all-reason/RecoilEngine/commit/92c092fd8e43251c1d512af3009a5f1c15bd5b60) · #3823 | GL framebuffer and depth-copy changes. The former applies, the latter conflicts. | Use as format/parity references. Validate actual Metal attachment formats separately. |
| [#3726](https://github.com/beyond-all-reason/RecoilEngine/pull/3726) · [5d26d6e0](https://github.com/beyond-all-reason/RecoilEngine/commit/5d26d6e0f50a156a3ffa325329f4f89b395919f0) and [#3727](https://github.com/beyond-all-reason/RecoilEngine/pull/3727) · [1342d811](https://github.com/beyond-all-reason/RecoilEngine/commit/1342d81163de8986e133130dfa4f04de409fe6d3) · open | Both need adaptation. One changes startup memory handling, the other GL range draws. | Check native reachability and the existing [range counterexample](../2026-12-07-metal4-counterexamples.md) before spending implementation time. |

## Lobby

| Merged change | Patch check and order | Native acceptance |
| --- | --- | --- |
| [dbe9556c](https://github.com/beyond-all-reason/bar-lobby/commit/dbe9556c515f229d4829457a79bc173755cd5ac8) · #818 | **Clean including test. First.** Drop the unused initial map scan and write only changed install flags. | Keep disk results authoritative after failed writes and database fallback after IPC failure. Count full table reads and changed rows. |
| [e48ee433](https://github.com/beyond-all-reason/bar-lobby/commit/e48ee4337f5a602a1de3b06e0f65dffedc2bb594) · #815 | Full diff conflicts. The main metadata transaction hunk plus its test passed a separate check. | Await the transaction, preserve favorites and image state. Handle preview URL changes and local download notifications separately. Test counts at navigation readiness. |
| [fcc00673](https://github.com/beyond-all-reason/bar-lobby/commit/fcc0067324d31c0c3d8b4771eb9a6621850ff273) · #817 | Manual port. Start with one asynchronous index inflate and two matchers. Add persistence in a separate trial. | Preserve bundled-first multi-root lookup, physical package identity, missing member errors, editable directories and atomic cache writes. Test corrupt packages, duplicate hashes, parser version changes and failed scans. |
| [290f535e](https://github.com/beyond-all-reason/bar-lobby/commit/290f535e436d53b73e0f1e56cc7466ac37f003c4) · #816 | Manual port. RC3 already caches within a process using device, inode, size, mtime and ctime at nanosecond precision. | Persist only a verified name hint using the stronger stamp. Test same-size replacement with preserved mtime, aliases, removal, remounts and checksum requests. |

No map-name cache removes the native [checksum queue](startup.md#play-to-engine-delay). Measure it separately. The #815 and #818 trials affect the renderer database. The other two affect main-process file inspection.

## Game

| Source | Intake decision | Experiment |
| --- | --- | --- |
| [45fee022](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/45fee0223e797f7c5a9298b5fa499b32c3660c58) · #10389 | Clean against a617033. Prefer the unsynced selection membership check. | Compare empty, unchanged, reordered and equal-size replacements. The patch changes random selection from sorted to unsorted input. Preserve the original ordering at sound choice if exact playback matters. [snd_soundeffects.lua L165–202](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luarules/gadgets/snd_soundeffects.lua#L165-L202) |
| [16027c67](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/16027c672b9069da8d4c91e1f71b965ad9effb30) · #10026 | Clean against the original game. Adapt only after checking the native outline wrapper. | Measure individual versus deferred uploads in high churn. Verify zoom cache invalidation even when camera mode changes at a fixed position. [NativeWidgetAdapters.h L16](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Lua/NativeWidgetAdapters.h#L16) |
| [f8066d96](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/f8066d96d41e9ddc0278d7c51f0c360c8aedbcb6) · #10027 and [0835c267](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/0835c26774ae87aaa4c2161bac43411f4c70d757) · #10397 | Manual PiP design references. Later history and options files diverge from the pin. | Test spreading scans/packing and faster startup separately. Preserve scrubbing, projectile history, tick completeness and the pinned native adapter. No live PiP session was run. [NativeWidgetAdapters.h L33](https://github.com/yeojuny/BAR-Metal4/blob/1b5811f054d95919d4559965d7eabdb4ce117746/engine/rts/Lua/NativeWidgetAdapters.h#L33) |
| [2d5c57e0](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/2d5c57e0d7d10c22d268c27df5d4a1827c663255) · #9930 and [5089edb8](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/5089edb8e067595469700664a1697afe66f5b6c1) · #10285 | Preload diff conflicts. The later depth-state fix applies to the original file. Review them together with the CUS wrapper. | Compare time to first frame, first combat, peak memory and depth state restoration. Avoid charging every launch for rarely used resources. |
| [#10391](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/10391) · [fb91f18d](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/fb91f18d845a00fe0ea21070066986d671755f67) · open | Manual port. Defer changelog parsing and layout until the panel is needed. | Record both window readiness and first open. Verify closed-window resize, font changes and cached layout invalidation. |
| [#10390](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/10390) · [a0473e99](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/a0473e998611d58e8d2cda8a89c31f38d16daef4) · open | Clean against the game pin. Hold behind synchronized behavior tests. | Check the order and multiplicity of commands, target selection, reclaim and repair. Run an isolated content identity with replay checksums. |

No gameplay package, executable, main branch or release asset is changed by this intake.
