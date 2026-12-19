# BAR Metal4

An independent, experimental Apple Silicon port of Beyond All Reason with a native Metal 4 renderer. Requires Apple Silicon and macOS 27.2 or later. Intended for single-player testing; official multiplayer and cross-version replay compatibility are not certified.

## Install the current downloadable build

[Download the latest BAR Metal4 release](https://github.com/yeojuny/BAR-Metal4/releases/latest), or install the same Apple Silicon build with Homebrew:

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

To upgrade an existing Homebrew installation, run `brew update` then `brew upgrade --cask yeojuny/bar-metal4/bar-metal4`.

Allow at least 10 GB of free disk space and a stable internet connection. On first launch the app downloads pinned game data from the official BAR CDN and original Recoil resources from the official Recoil repository, then applies and verifies the bundled code changes. Maps are downloaded in the lobby. You do not need an existing installation or the retired content formula.

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, use Privacy & Security to approve this app. Automatic Retina is off by default. The v1.12.2 package passed startup smoke tests on three maps on Mac Studio. The experimental sharp UI and unit-stat panel changes are not included.

## Test releases and source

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
