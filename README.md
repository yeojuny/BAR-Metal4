# BAR Metal4

An independent, experimental Apple Silicon port of Beyond All Reason with a native Metal 4 renderer. Requires Apple Silicon and macOS 27.2 or later. Intended for single-player testing; official multiplayer and cross-version replay compatibility are not certified.

## Install the current downloadable build

[Download BAR Metal4 1.12.88](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.88). Homebrew installations follow the cask version, which may lag the direct download. Install the cask from this project’s tap:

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

## Performance in the tested scenes

The twelve new optional rendering switches are enabled by default only on the tested M1 Ultra Mac Studio hardware and macOS driver build (Mac13,2, build 26D5036g). Other hardware or OS builds leave these optional paths off. Set `BAR_METAL4_VERIFIED_PROFILE=off` to disable them on the tested configuration too. No telemetry is used for this check.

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
