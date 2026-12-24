# BAR Metal4 1.12.89 — cumulative native renderer baseline

**Independent experimental Apple Silicon port.** This release packages the validated C11 renderer checkpoint as the new cumulative baseline. No new experimental floating-point policy is enabled. The game content and synchronization version remain unchanged. Offline single player remains the supported scope; multiplayer, cross-version replays, all other GPUs and all maps are not certified.

## What changed

- Ordinary player LOS source correctness: retain the full-copy path and leave the unqualified trusted-writer alternative disabled.
- Decal/track capacity and exact source-type transport; retain existing validated sensor, range and radar paths.
- Terrain provider/transport reuse, exact deferred fragment binding ownership, and shadow root storage reuse with actual producer/retirement checks. No stale shadow content is reused.
- Existing selected cannon span path accepts the actual matching PiP viewport, without changing the original range geometry or attachment predicates.
- LOS outline shares the original per-point height/projection calculation within the current source generation, preserving its original geometry, clipping, raster, visibility and mask readers. The current-frame eligible path uses existing compute submission and retired storage; unsupported cases retain the original draw path.

The cumulative profile is automatically enabled only for the qualification device: Mac Studio Mac13,2 (Apple M1 Ultra), macOS build 26D5036l. On other hardware/builds or with the renderer profile disabled, the launcher leaves optional cumulative switches off while retaining the ordinary LOS correctness repair. This conservative fallback is not a cross-device performance or graphics certification. The complete effective profile is in `distribution/renderer-profile-1.12.89.json`. Held R16F/R32 alternatives, the separate high-load retired-pool and NoCopy experiments, deferred-light prefix/Fast-function experiments and MAP-content reuse are not enabled.

## Actual display-update observations

Same physical display, fullscreen 1920×1080, 60 Hz display mode, VSync **off**, pinned scene, camera, selection and orders. The table uses the OS Metal per-layer actual on-glass drawable interval statistics, independently cross-checked against native `MTLDrawable.presentedTime` callbacks (positive shown timestamps and explicit zero/skipped events). For each phase, only complete interior OS windows were used: 3 seconds unselected, 1 second stationary selected, 5 seconds moving selected. Each cell gives **drawable updates/s / observed maximum interval in ms**. These are observed intervals, not full-phase maxima, a universal FPS ranking, or complete tear-free panel scanouts. VSync-off drawable updates may exceed the 60 Hz physical refresh rate.

| Scenario | Native Metal4 C11 | Ben Breen bundled app | MoltenVK 3 bundled app |
|---|---:|---:|---:|
| Far 200 / unselected | 174.78 / 11.89 | 203.37 / 31.73 | 160.02 / 25.47 |
| Far 200 / selected still | 166.66 / 10.01 | 190.74 / 12.85 | 153.35 / 21.36 |
| Far 200 / selected moving | 162.88 / 13.26 | 182.29 / 27.22 | 157.44 / 24.68 |
| Mixed 2,000 / unselected | 137.51 / 14.69 | 133.12 / 14.44 | 132.79 / 24.06 |
| Mixed 2,000 / selected still | 128.23 / 11.93 | 125.58 / 13.91 | 136.90 / 24.26 |
| Mixed 2,000 / selected moving | 123.57 / 17.50 | 119.18 / 21.72 | 137.19 / 20.23 |

These are measured whole-application paths, not an isolated driver-speed experiment. Ben retains the higher mean rate in the 200-unit far scene; MoltenVK retains the higher rate in the 2,000-unit selected/moving scenes. Native observed worst intervals are lower in most of these sampled windows. The older Ben synchronization version produced a small pose divergence in the 2,000-unit moving stage (44 of 2,000 printed actor rows at frame 870). Configured graphics, actual actor/view snapshots and selection were checked; effective nano-particle behavior differs between native and Lua implementations and emitted-count parity was not established. The movement fixture has no construction orders. Short complete interior windows and one measured run per original comparator limit generalization. No claim is made about all-time highs or actual input-to-photon latency.

## Visual and source verification

Independent same-loaded-prefix tests for the PiP cannon and LOS outline paths compare complete valid color, depth and stencil output bytes against two original controls, with positive omission controls. The LOS test also verifies the actual retained R8 mask before/after. The tests passed at the exercised camera/source states; they are not a universal full-screen parity guarantee. Current C11 uses no diagnostic observer by default.

The downloadable source includes the prior open engine source, byte-exact stock base reconstruction, all exact per-translation-unit source overlays and ordered private headers of the native relink, with normalized compile/link recipes. Historical header selections differ by translation unit; a flattened directory alone does not reproduce the tested program. See `distribution/renderer-source-1.12.89/README.md`. Fresh independent bit-identical reproduction with a different compiler/SDK has not been certified. The distributed binary is the exact previously validated signed C11 engine.

Requires Apple Silicon and macOS 27.2 or later. The application is ad-hoc signed, not notarized. First launch prepares pinned official content and needs adequate free disk space and network access.

---

## 한국어

**BAR Metal4 1.12.89는 검증된 C11 누적 최적화를 새 기준판으로 고정한 Apple Silicon 실험판입니다.** 일반 플레이어 LOS의 올바른 원본 소스, 지형 리소스 재사용, 그림자 저장소 재사용, PiP 포 범위 경로의 실제 뷰포트 지원, LOS 외곽선의 현재 프레임 공유 계산 등을 포함합니다. 원래 가시성·범위·도형·마스크의 의미를 줄이지 않고 검증된 경로만 적용합니다. 보류된 부동소수점 Fast, R16F/R32 대안 및 별도 1만기 NoCopy 실험은 켜지 않았습니다.

위 표는 1920×1080 전체화면, 실제 60 Hz 모드, VSync OFF에서 운영체제가 확인한 실제 drawable 화면 업데이트 간격입니다. 200기 먼 시야에서는 Ben의 평균 업데이트율이 높고, 2,000기 선택·이동에서는 MVK가 높지만, Metal4는 관찰된 최대 간격이 대체로 짧았습니다. 이 수치는 전체 구간 최악값이나 60 Hz 패널의 완전한 물리 스캔아웃 횟수가 아닙니다. Ben의 2,000기 이동 배우 상태 일부 차이와 파티클 구현 차이 등 비교 한계가 있습니다.

누적 최적화 자동 활성화는 검증한 Mac Studio M1 Ultra / macOS 빌드 26D5036l에 한정하며, 타 기기는 보수적인 기본 경로와 필수 LOS 수정만 유지합니다. 검증한 렌더 경로의 색·깊이·스텐실 독립 비교와 양성 대조를 통과했지만 모든 장면·하드웨어의 완전한 동등성을 보증하지 않습니다. 다른 실험을 섞지 않은 현재 C11을 .89 이후 최적화의 기준으로 사용합니다.
