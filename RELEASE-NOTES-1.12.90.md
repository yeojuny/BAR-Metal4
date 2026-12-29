# BAR Metal4 1.12.90

This experimental single-player release for Apple Silicon requires macOS 27.2 or later. It carries forward the 1.12.89 renderer and updates terrain and viewport reuse, screen index checks, UI panels and geometry, water grid indices, immutable SSAO storage and decorative ground rendering. Game content, simulation behavior and the lobby code are unchanged.

## Installation

Use the arm64 ZIP on this release or the existing Homebrew cask.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
```

For an existing Homebrew installation, use `brew update` followed by `brew upgrade --cask yeojuny/bar-metal4/bar-metal4`. Open **BAR Metal4.app** normally. The application is ad hoc signed and has no Developer ID notarization. macOS may require approval in Privacy & Security. Allow at least 10 GB of free space and an internet connection for first-time preparation. The app obtains pinned resources from official BAR and Recoil sources. Download maps through the lobby.

## Hardware and display behavior

The additional automatic profile settings are qualified on Mac Studio with M1 Ultra, Mac13,2, OS build 26D5036l. Other configurations use the conservative profile. Set `BAR_METAL4_VERIFIED_PROFILE=off` to disable the optional profile. Other Macs and higher resolutions need separate validation.

Eligible independent 5 px solid UI segments use the private Metal line width selector when supported. The triangle path remains available for unsupported encoders and ineligible draws. Edge coverage can differ. In a separate 16-position fixture, the fixed white lines matched the recorded Mac GL/MoltenVK reference and moving orange lines differed by six more pixel samples than the triangle version. A separate earlier test of the guarded 512-byte graphics allocation change showed a 331-pixel difference. These observations do not establish exact Linux rendering parity. No overall frame-rate or multiplayer compatibility claim is made.

## Verification and source

The signed engine ran a local 1920 × 1080 replay. Its synchronization string remains `2026.09.01-24-g01efdf4 master`. The renderer overlay was rebuilt and linked against the pinned prerequisite inputs. The release includes the corresponding source archive and SHA-256 checksums. See [renderer reconstruction](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.90/distribution/renderer-source-1.12.90/README.md) and [licenses and provenance](https://github.com/yeojuny/BAR-Metal4/blob/v1.12.90/NOTICE.md). The [previous 1.12.89 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.89) remains available.
