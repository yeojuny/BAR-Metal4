# BAR Metal4 v1.11.72 — official-data fresh install

Experimental single-player native Metal 4 BAR for macOS 27.2 or later, Apple Silicon. CAP2/PREPARE remains the release default; FlyingPiece and DOF trials are off.

Install:
```sh
brew tap yeojuny/bar-metal4
brew trust --tap yeojuny/bar-metal4
brew install --cask yeojuny/bar-metal4/bar-metal4
open "/Applications/BAR Metal4.app"
```

This hotfix restores the official BAR Rapid transport settings: literal `PRD_RAPID_USE_STREAMER=false`, official repo master and HTTP finder. The engine and pinned game identity are unchanged from v1.11.71.

The first launch downloads the pinned official BAR game directly from the official BAR CDN (a617033, Rapid a7b2df69815a696e59ced8c58ae2c3f1), applies the bundled code-only patch and verified delta, then validates every target Rapid object. Recoil's unchanged original base resources are fetched directly from the official Recoil GitHub source. No separate content formula or old game archive is required. Allow at least 10 GB free and a stable internet connection; first preparation may take several minutes. Maps are downloaded from official sources in the lobby. No old modified map is bundled.

The corrected first-run downloader and content preparation are tested independently from the game and lobby. No fresh-install gameplay acceptance run has been performed. The iMac installation and game launch are a user acceptance test. Ad-hoc signed; if macOS blocks opening, use Privacy & Security to approve. Single-player only.

See [release](https://github.com/yeojuny/BAR-Metal4/releases/tag/v1.11.72), [reconstruction and provenance](../../../distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md), [lobby media notices](../../../distribution/official-content-recipe/LOBBY-MEDIA-NOTICES.txt), and NOTICE.md.
