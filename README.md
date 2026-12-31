# BAR Metal4

**BAR RAE** — Recoil Apple-silicon Edition

An independent, experimental Apple Silicon port of Beyond All Reason with a native Metal 4 renderer. Requires Apple Silicon and macOS 27.2 or later. Intended for single-player testing; official multiplayer and cross-version replay compatibility are not certified.

## Install the current downloadable build

[Download BAR Metal4 1.12.96](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.96). Homebrew installations follow the cask version, which may lag the direct download. Install the cask from this project’s tap:

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

For an existing Homebrew installation, check the cask version before upgrading. Once the tap advertises the desired release, update Homebrew metadata and upgrade **only this cask**:

```sh
brew update
brew info --cask yeojuny/bar-metal4/bar-metal4
brew upgrade --cask yeojuny/bar-metal4/bar-metal4
```

The explicit trust command above trusts this third-party tap; inspect its [cask](https://github.com/yeojuny/homebrew-bar-metal4/blob/main/Casks/bar-metal4.rb) first. It is not a recommendation to trust arbitrary taps. You can also use the direct release ZIP without Homebrew.

Allow at least 10 GB of free disk space and a stable internet connection. On first launch the app downloads pinned game data from the official BAR CDN and original Recoil resources from the official Recoil repository, then applies and verifies the bundled code changes. Maps are downloaded in the lobby. You do not need an existing installation or the retired content formula.

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, use Privacy & Security to approve this app. Automatic Retina is off by default. The v1.12.2 package passed startup smoke tests on three maps on Mac Studio. The experimental sharp UI and unit-stat panel changes are not included.

## Historical 1.12.94 renderer update

The [1.12.94 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.94) adds guarded ARM64 graphics preparation, resource reuse and conservative native graphics scheduling. The existing qualified automatic profile enables 17 additional options; the Grass argument-table reuse option remains OFF by default. A matched windowed native-renderer comparison reduced mean GPU time from 16.23118 to 16.15080 ms (−0.495%, both pairs improving); screen-presented FPS and full-screen visual parity were not measured in this final comparison. There is no universal frame-rate or multiplayer/synchronization certification. See the [release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.94), [source reconstruction guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.94/distribution/renderer-source-1.12.94/README.md) and the previous [1.12.93 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93) for complete rollback.

## 1.12.93 renderer update

The [1.12.93 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93) brings five cumulative ordinary graphics improvements: track material payload efficiency, SSAO sampler reuse, retired grass uniform uploads, and retired Bloom/SSAO argument table reuse. Qualified Mac Studio M1 Ultra / Mac13,2 / OS build 26D5036l auto profile enables the tested track option. The explicit off profile keeps the prior settings; four resource-reuse changes are compiled into the engine. Full-app pixel equivalence and multiplayer remain uncertified. The previous [1.12.92 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.92) remains available for complete rollback. See the [source reconstruction guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.93/distribution/renderer-source-1.12.93/README.md).

## Previous 1.12.92 renderer update

The [1.12.92 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.92) reduces repeated UI preparation and uses native lines for eligible minimap guides, resource area outlines, placement grids and blueprint outlines. These settings turn on automatically for Mac Studio with M1 Ultra, Mac13,2, OS build 26D5036l. Other configurations keep the conservative profile. Eligible line draws use the same undocumented Metal selector `setLineWidth:` as the previous release and retain a triangle fallback. See the [release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.92) and the [source reconstruction guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.92/distribution/renderer-source-1.12.92/README.md).

## Previous 1.12.89 performance observations

**1.12.89 is the validated C11 cumulative renderer baseline.** The tested optional paths are enabled automatically only on M1 Ultra Mac Studio hardware and macOS driver build (Mac13,2, build 26D5036l). Other hardware/OS builds and `BAR_METAL4_VERIFIED_PROFILE=off` use the conservative profile with the ordinary LOS correctness repair retained. No telemetry is used for the check. Other hardware has not been performance-certified.

The 1.12.89 measurements are actual OS per-layer on-glass drawable update intervals, cross-checked against native presented callbacks. Tested fullscreen 1920×1080, physical 60 Hz, VSync off, 3/1/5 complete interior 1-second bins (unselected/selected still/selected moving). Cells show **actual drawable updates/s / observed maximum interval (ms)**, not complete physical scanout FPS or whole-phase maxima.

| Scene | Native Metal4 | Ben Breen bundled app | MoltenVK 3 bundled app |
|---|---:|---:|---:|
| Far 200 unselected | 174.78 / 11.89 | 203.37 / 31.73 | 160.02 / 25.47 |
| Far 200 selected | 166.66 / 10.01 | 190.74 / 12.85 | 153.35 / 21.36 |
| Far 200 moving | 162.88 / 13.26 | 182.29 / 27.22 | 157.44 / 24.68 |
| Mixed 2,000 unselected | 137.51 / 14.69 | 133.12 / 14.44 | 132.79 / 24.06 |
| Mixed 2,000 selected | 128.23 / 11.93 | 125.58 / 13.91 | 136.90 / 24.26 |
| Mixed 2,000 moving | 123.57 / 17.50 | 119.18 / 21.72 | 137.19 / 20.23 |

Ben has the higher mean rate in the far 200 fixture; MVK has the higher rate in the 2,000-unit selected/moving fixture. Native's observed maximum interval is lower in most sampled cells. These are whole-app measurements, with older Ben synchronization/late movement and effective particle implementation caveats; not an isolated driver benchmark. See the [1.12.89 notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.89) and [exact corresponding source](https://github.com/yeojuny/BAR-Metal4/tree/v1.12.89/distribution/renderer-source-1.12.89). The packaged extracted .89 actual outer content-preparation entry and native Basic/PiP smoke both passed with ordinary LOS; the Electron Start-button flow was not exercised.

### Historical 1.12.88 observations (render-loop interval FPS, not OS display updates)

M1 Ultra Mac Studio, actual fullscreen 1920×1080. Compared with the fixed **local 086 baseline**, the combined radar/jammer build measured +23.8–26.6% moving FPS in PiP and +23.53–27.21% in Basic in a controlled 200-unit scene with both overlays active. Stationary results were mixed; the checked graphics output was identical. This is not a general FPS guarantee or a comparison against released 1.12.86.

**Additional ARM Commander 100 whole-app observations (FPS ranges across repeated runs):**

| Minimap / selection | MVK app | Ben Breen bundled app | Native Metal4 combined |
|---|---:|---:|---:|
| Basic / selected | 47.98–48.15 | 66.26–66.64 | 97.35–97.50 |
| Basic / unselected | 49.42–50.19 | 67.88–68.18 | 106.09–106.12 |
| PiP / selected | 47.74–48.52 | 66.21–66.33 | 93.23–93.31 |
| PiP / unselected | 49.35–50.10 | 67.77–67.99 | 105.57–106.16 |

Whole applications differ in engine/sync version and long-movement trajectory; these are not driver-only measurements or full graphics-equivalence proof. Separate moving mixed-200 observations were essentially tied (MVK ~93, native 92.93 FPS).

## Test releases and source

- [v1.12.96 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.96): current experimental single-player release, qualified automatic configuration and conservative fallback.
- [v1.12.95 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.95): exact rollback and the historical explicit experimental profile.

- [v1.12.94 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.94): guarded graphics preparation and scheduling updates; final matched windowed GPU validation only.

- [v1.12.93 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.93): five cumulative graphics resource improvements.

- [v1.12.92 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.92) cover UI line drawing and per-frame resource reuse.
- [v1.12.91 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.91) cover circle rendering and display compositing.
- [v1.12.90 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.90) cover the cumulative renderer and optional hardware profile.
- [v1.12.89 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.89): cumulative C11 renderer, actual display-update measurement and precise corresponding source.
- [v1.12.88 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.88): combined radar and jammer preview optimization and benchmark conditions.
- [v1.12.87 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.87).

- [v1.12.44 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.44) cover HAPFS stability, engine archive streaming, and the Electron 45 lobby update.
- [v1.12.43 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.43) cover lobby low-space download guidance. The native engine is unchanged from 1.12.42.

- [v1.12.42 release notes and source archive](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.42) cover unit selection sound handling and lobby authentication refresh. The native renderer is unchanged from 1.12.41.

- [v1.12.23 changelog and corresponding source](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.23/docs/RELEASE-1.12.23.md) describes reduced particle geometry copying and a shorter first-combat shader stall on Starwatcher.
- [v1.12.22 changelog and corresponding source](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.22/docs/RELEASE-1.12.22.md) covers verified content-path, lobby, and native resource-lifetime fixes.
- [v1.12.21 changelog and corresponding source](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.21/docs/RELEASE-1.12.21.md) restores the native macOS lobby Edit menu and retains separate Download and Start actions.
- [v1.12.2 changelog and corresponding source](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.2/docs/RELEASE-1.12.2.md) describes the crash fix, map compatibility, and loader and memory changes.
- [v1.12.1 release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.1) cover archive DDS buffer reuse.
- [v1.11.82 release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.82) cover Raptor Lua lifecycle and underwater beam-length fixes.
- [v1.11.8 test release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.8) documents the memory fixes.
- [v1.11.72 official-data startup fix](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.72) documents the Rapid transport repair.
- [Data preparation and provenance](distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md) · [Lobby media notices](distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt) · [Project notices](NOTICE.md) · [English performance research](docs/research/mvk3-native220/README.md)

This is not an official Beyond All Reason release. The underlying engine, game, and media remain subject to their original licenses.


### Optional 1.12.95 experimental profile

In 1.12.95, default Auto retains 1.12.94 hardware gating. On Apple M1 Ultra or M4 Pro, see [1.12.95 release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.95) for the explicit `experimental95` launcher command, measured scope and rollback. No full-screen visual parity or multiplayer certification is implied.


### Qualified 1.12.96 profile

The generic high profile is enabled automatically on the tested M1 Ultra (Mac13,2) and M4 Pro (Mac16,8) configurations on OS build 26D5036l. Other configurations retain conservative Auto; explicit Off remains available. See [1.12.96 release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.96) for exact scope, incremental measurements, conservative off mode and rollback. No full-application pixel or multiplayer certification is implied.
