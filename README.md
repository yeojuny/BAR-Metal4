# BAR Metal4 1.12.89

BAR Metal4 for Apple Silicon on macOS 27.2 or later. This is the normal release channel for the project’s experimental native Metal 4 single-player build. It does not certify multiplayer, cross-version replays, or Linux graphics parity.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

Use the [1.12.89 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.89) for manual download, checksums, and release notes. The app is ad-hoc signed, not notarized. Allow at least 10 GB of free space and a stable internet connection for first-time content preparation. The app retrieves pinned official BAR content and original Recoil resources, then applies the bundled verified code updates. Maps are downloaded separately in the lobby.

See [source reconstruction and provenance](distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md), [lobby media notices](distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt), and [NOTICE](NOTICE.md).

This release includes a [corresponding renderer source reconstruction](distribution/renderer-source-1.12.89/README.md) and [measured actual display-update observations](RELEASE-NOTES-1.12.89.md). The qualified cumulative profile and its conservative fallback are described in the release notes.
