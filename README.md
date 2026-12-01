# BAR Metal4

An independent, experimental Apple Silicon port of Beyond All Reason with a native Metal 4 renderer. Requires Apple Silicon and macOS 27.2 or later. Intended for single-player testing; official multiplayer and cross-version replay compatibility are not certified.

## Install the current downloadable build

[Download v1.11.81](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.81), or install the same build with Homebrew:

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

Allow at least 10 GB of free disk space and a stable internet connection. On first launch the app downloads pinned game data from the official BAR CDN and original Recoil resources from the official Recoil repository, then applies and verifies the bundled code changes. Maps are downloaded in the lobby. You do not need an existing installation or the retired content formula.

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, use Privacy & Security to approve this app. Automatic Retina is off by default. v1.11.81 includes the earlier terrain, S3O model and SensorPreview memory fixes; high-resolution iMac, 5K and 8K gameplay validation remains pending.

## Test releases and source

- [v1.11.82 release notes](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.82) cover Raptor Lua lifecycle and underwater beam-length fixes. The signed package passed a local Mac Studio smoke test, but its application ZIP is not attached to the public release. Use v1.11.81 to install. The notes link the exact v1.11.82 source.
- [v1.11.8 test release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.8) documents the memory fixes.
- [v1.11.72 official-data startup fix](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.72) documents the Rapid transport repair.
- [Data preparation and provenance](distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md) · [Lobby media notices](distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt) · [Project notices](NOTICE.md) · [English performance research](docs/research/mvk3-native220/README.md)

This is not an official Beyond All Reason release. The underlying engine, game, and media remain subject to their original licenses.
