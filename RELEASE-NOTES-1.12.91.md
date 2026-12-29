# BAR Metal4 1.12.91

This experimental single-player release for Apple Silicon restores two graphics optimizations in distant views. Single-sample circles can skip work outside the visible line coverage. A screen compositing pass can use a smaller R16 intermediate. A GPU synchronization change makes the computed data available to both vertex and fragment shaders. Game rules, simulation, detection, multiplayer code, content and the lobby are unchanged.

## Installation

Use the arm64 ZIP on this release or the existing Homebrew cask.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
```

For an existing Homebrew installation, use `brew update` followed by `brew upgrade --cask yeojuny/bar-metal4/bar-metal4`. Open **BAR Metal4.app** normally. The application is ad hoc signed and has no Developer ID notarization. macOS may require approval in Privacy & Security. Allow at least 10 GB of free space and an internet connection for first-time preparation. The app obtains pinned resources from official BAR and Recoil sources. Download maps through the lobby.

## Hardware and display behavior

The launcher enables the restored paths automatically on Mac Studio with Apple M1 Ultra, Mac13,2, OS build 26D5036l. Other configurations keep the conservative profile. Set `BAR_METAL4_VERIFIED_PROFILE=off` when starting the app to disable the optional settings. Existing 5 px UI line rendering and its triangle fallback are unchanged. Other hardware, OS builds and resolutions require separate validation. Frame rates depend on the scene.

## Verification and source

The synchronization string remains `2026.09.01-24-g01efdf4 master`. The corresponding source archive includes the cumulative build recipe. Exact engine reproduction requires matching prerequisite objects, libraries and Apple toolchain. The two downloads are listed in `SHA256SUMS.txt`.

See the [renderer build guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.91/distribution/renderer-source-1.12.91/README.md), [licenses and provenance](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.91/NOTICE.md) and [previous 1.12.90 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.90).
