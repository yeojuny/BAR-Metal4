# BAR Metal4 1.12.88 — faster concurrent radar and jammer previews

**Source-only clarification:** [Corrected world-sensor source and provenance](SOURCE-CORRECTION-1.12.88.md). The app ZIP and Homebrew cask are unchanged.

**Independent experimental Apple Silicon port.** This release combines the locally verified R32F radar-preview optimization and the R16F jammer-preview predecessor transport. The original stock preview rendering logic and published intermediate texture generations are preserved in the tested paths. The renderer remains an experimental single-player build; official multiplayer, other GPUs and all maps are not certified.

## Performance

Mac Studio M1 Ultra, actual fullscreen 1920×1080. Same pinned game package, map, seed, camera, selection and movement commands. Controlled 200-unit scene: one selected radar tower, 16 mobile radars (8 moved), 64 stationary jammers, one moving jammer, and other units. Radar and jammer overlays were both active. Two independent run-order blocks compared the same local 086fd62d baseline with the e1f14ae9 combined engine. These are *not* a comparison against the released 1.12.86 or 1.12.87 engine, nor a claim about general gameplay or all-time highs.

| Minimap / phase | Block | Baseline FPS | Combined FPS | Change |
|---|---:|---:|---:|---:|
| PiP / moving | 1 | 76.29 | 96.59 | +26.60% |
| PiP / moving | 2 | 74.67 | 92.45 | +23.80% |
| Basic / moving | 1 | 80.45 | 99.38 | +23.53% |
| Basic / moving | 2 | 76.99 | 97.94 | +27.21% |
| PiP / stationary | 1 | 131.25 | 134.33 | +2.35% |
| PiP / stationary | 2 | 133.11 | 134.71 | +1.20% |
| Basic / stationary | 1 | 141.95 | 139.70 | −1.58% |
| Basic / stationary | 2 | 136.76 | 139.65 | +2.12% |

During movement, p95 frame interval improved from 27–28 ms to 19.95–21 ms; p99 improved from 98.26–101.00 ms to 38.16–40.94 ms. FPS is calculated from measured render-frame intervals, not the monitor's refresh rate or measured physical presentation latency.

## Additional whole-application ARM Commander 100 comparison

Observed FPS in fullscreen 1920×1080 on Mac Studio M1 Ultra. Each cell lists independent observed runs, rather than choosing only the fastest run.

| Minimap / selection | MVK app | Ben Breen bundled app | Native Metal4 combined |
|---|---:|---:|---:|
| Basic / selected | 48.15 / 47.98 | 66.26 / 66.27 / 66.64 | 97.35 / 97.50 |
| Basic / unselected | 50.19 / 49.42 | 67.98 / 67.88 / 68.18 | 106.09 / 106.12 |
| PiP / selected | 47.74 / 48.52 | 66.33 / 66.21 / 66.31 | 93.23 / 93.31 |
| PiP / unselected | 49.35 / 50.10 | 67.77 / 67.83 / 67.99 | 105.57 / 106.16 |

These are observed **whole-application** results, not an isolated Metal4 versus Vulkan driver-speed measurement. The older bundled Ben build has a different engine synchronization version and the long movement/actor paths were not exactly identical. They do not prove identical graphics or gameplay state across all applications. In a separate moving mixed-200 scene, MVK (~93 FPS) and native Metal4 (92.93 FPS) were effectively tied; the ARM100 result must not be generalized to every scenario.

## Visual verification and scope

On the exercised radar and jammer submissions, the original and combined build produced identical checked texture and sheet output. The radar verification included 42,369,024 R32F intermediate texture samples across three matched simulation ticks with zero differing samples. Jammer verification included two 66-version chains, preserving all prior versions with no observed differences. Omission controls changed actual visible pixels, confirming the comparisons were not empty. This is targeted verification, not proof of universal graphics parity.

The source-level changes apply to verified original game paths. No change in weapon range, radar/jammer gameplay rules or graphics quality is claimed. Initial reveal latency, multiplayer and other hardware are not certified; the local benchmark did not exercise the Electron installation/launch flow. GlobalLOS R16F radar seeding and other subsequent prototypes are excluded from this candidate.

Requires Apple Silicon and macOS 27.2 or later. The application remains ad-hoc signed. First launch prepares pinned content from the official BAR/Recoil sources and requires adequate local disk space and network access.

---

# 한국어

## BAR Metal4 1.12.88 — 레이더·재밍 동시 표시 최적화

**독립 Apple Silicon 실험판**입니다. 원래 게임 위젯과 공개되는 각 중간 텍스처 세대를 유지하면서, 검증된 레이더 R32F 및 재머 R16F 렌더링 경로 개선을 합쳤습니다.

Mac Studio M1 Ultra, 실제 1920×1080 전체화면 기준으로 동일 맵·게임·카메라·선택·이동 조건을 비교했습니다. 레이더 타워 1기 선택, 이동 레이더 8기 및 이동 재머 1기 등 총 200기 상황에서 두 오버레이를 동시에 표시했습니다.

- **PiP 이동:** 76.29→96.59 FPS (+26.60%), 74.67→92.45 FPS (+23.80%).
- **기본 미니맵 이동:** 80.45→99.38 FPS (+23.53%), 76.99→97.94 FPS (+27.21%).
- 정지 상태: PiP +1.20~2.35%; 기본 미니맵 −1.58~+2.12%로 혼재했습니다.
- 이동 시 느린 프레임(p99)은 98.26~101.00ms에서 38.16~40.94ms로 감소했습니다.

원본 대비 레이더 중간 텍스처 42,369,024개 샘플의 차이는 0이며, 재머의 66개 세대씩 두 체인도 차이 0을 확인했습니다. 실제 렌더 타깃의 색·깊이·스텐실 비교 및 표시를 생략하는 양성 대조도 포함했습니다. 모든 맵과 모든 기기에서의 그래픽 동등성을 뜻하지는 않습니다.

비교 기준은 공개 .86/.87이 아닌 로컬 086fd62d입니다. 누적판은 e1f14ae9이며, 후속 GlobalLOS R16F 레이더 및 다른 실험적 최적화는 포함하지 않았습니다. 전체 실전 장면, 최초 표시 지연, 멀티플레이, 다른 하드웨어, 로비를 통한 실제 설치·기동 흐름은 아직 별도 검증이 필요합니다.

**별도 ARM 커맨더 100기 전체 앱 측정:** 표는 각 반복에서 실제 확인된 FPS입니다.

| 미니맵 / 선택 | MVK 앱 | Ben Breen 원본 앱 | 네이티브 누적판 |
|---|---:|---:|---:|
| 기본 / 선택 | 48.15 / 47.98 | 66.26 / 66.27 / 66.64 | 97.35 / 97.50 |
| 기본 / 미선택 | 50.19 / 49.42 | 67.98 / 67.88 / 68.18 | 106.09 / 106.12 |
| PiP / 선택 | 47.74 / 48.52 | 66.33 / 66.21 / 66.31 | 93.23 / 93.31 |
| PiP / 미선택 | 49.35 / 50.10 | 67.77 / 67.83 / 67.99 | 105.57 / 106.16 |

서로 다른 앱 전체의 측정 결과이며 GPU 드라이버 단독 비교가 아닙니다. 구형 Ben 원본의 엔진 동기화 버전 및 장시간 이동 궤적이 완전히 같지 않아 동일 상태·그래픽을 보장하는 비교는 아닙니다. 별도 혼성 200기 이동에서는 MVK 약 93 FPS와 네이티브 92.93 FPS로 사실상 동률이었습니다. 이 수치를 모든 장면에 일반화하지 않습니다.

Apple Silicon 및 macOS 27.2 이상이 필요합니다. 이 프로젝트는 공식 Beyond All Reason 배포판이 아닙니다.
