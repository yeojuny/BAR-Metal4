# BAR Metal4 1.12.96

BAR Metal4 for Apple Silicon on macOS 27.2 or later. This is the normal release channel for the project’s experimental native Metal 4 single-player build. It does not certify multiplayer, cross-version replays, or Linux graphics parity.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

Use the [1.12.96 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.96) for manual download, checksums, and release notes. The app is ad hoc signed and has no Apple notarization. Allow at least 10 GB of free space and a stable internet connection for first-time content preparation. The app retrieves pinned official BAR content and original Recoil resources, then applies the bundled verified code updates. Maps are downloaded separately in the lobby.

See [source reconstruction and provenance](distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md), [lobby media notices](distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt), and [NOTICE](NOTICE.md).

See the [renderer source and build steps](distribution/renderer-source-1.12.96/README.md) and [release notes](RELEASE-NOTES-1.12.96.md) for the tested profile, visual differences and fallback behavior.


### Qualified high profile

Auto selects the generic 278-key high profile on the tested M1 Ultra and M4 Pro model/OS configurations only. The legacy 184-key off profile and conservative fallback for other configurations remain available. See the release notes for the exact scope, incremental comparison and rollback to [1.12.95](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.95).
