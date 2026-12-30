# BAR Metal4 1.12.92

This experimental single-player release for Apple Silicon reduces repeated CPU work in the general UI. The renderer can draw eligible minimap guides, resource area outlines, placement grids and blueprint outlines as lines. Small buffers and argument tables can be reused after the GPU finishes with them. Existing masks, fills, game rules, simulation, content and lobby behavior are preserved.

On the qualified system, rotating the reuse setting during a placement preview reduced median CPU preparation time for the grid from 8.00 to 3.52 microseconds and the blueprint outlines from 4.98 to 2.27 microseconds. These measurements cover individual UI preparation calls in an instrumented build. The GPU test showed no consistent gain from reuse. Overall frame rates vary with the scene.

## Installation

Use the arm64 ZIP on this release or the existing Homebrew cask.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
```

For an existing Homebrew installation, use `brew update` followed by `brew upgrade --cask yeojuny/bar-metal4/bar-metal4`. Open **BAR Metal4.app** normally. The application is ad hoc signed and has no Developer ID notarization. macOS may require approval in Privacy & Security. Allow at least 10 GB of free space and an internet connection for first-time preparation. The app obtains pinned resources from official BAR and Recoil sources. Download maps through the lobby.

## Hardware and display behavior

The tested profile is limited to Mac Studio with Apple M1 Ultra, Mac13,2, OS build 26D5036l. Other configurations retain conservative settings. Eligible line draws use the undocumented Metal selector `setLineWidth:` already present in 1.12.91. The renderer checks availability and keeps the triangle path for unsupported draws. OS updates may change behavior. Minor edge differences are possible. Set `BAR_METAL4_VERIFIED_PROFILE=off` before launch to disable optional renderer settings.

## Verification and source

The synchronization string remains `2026.09.01-24-g01efdf4 master`. The corresponding source archive includes the cumulative build recipe. Exact engine reproduction requires matching prerequisite objects, libraries and Apple toolchain. Both downloads are listed in `SHA256SUMS.txt`.

See the [renderer build guide](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.92/distribution/renderer-source-1.12.92/README.md), [licenses and provenance](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.92/NOTICE.md) and [previous 1.12.91 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.91).
