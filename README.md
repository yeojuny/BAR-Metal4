# BAR Metal4 1.12.95

BAR Metal4 for Apple Silicon on macOS 27.2 or later. This is the normal release channel for the project’s experimental native Metal 4 single-player build. It does not certify multiplayer, cross-version replays, or Linux graphics parity.

```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

Use the [1.12.95 release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.12.95) for manual download, checksums, and release notes. The app is ad hoc signed and has no Apple notarization. Allow at least 10 GB of free space and a stable internet connection for first-time content preparation. The app retrieves pinned official BAR content and original Recoil resources, then applies the bundled verified code updates. Maps are downloaded separately in the lobby.

See [source reconstruction and provenance](distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md), [lobby media notices](distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt), and [NOTICE](NOTICE.md).

See the [renderer source and build steps](distribution/renderer-source-1.12.95/README.md) and [release notes](RELEASE-NOTES-1.12.95.md) for the tested profile, visual differences and fallback behavior.


### Experimental 1.12.95 profile

See [the release notes](RELEASE-NOTES-1.12.95.md) for the explicit opt-in launcher command, precisely controlled measurement scope, and rollback. Default Auto keeps .94 hardware gating.
