# BAR Metal4 1.12.62 source

This package is based on the public 1.12.61 release. This tag archives the updated renderer and lobby sources and retains the existing official-content bootstrap and pinned recipes. The corresponding binary is Apple Silicon and uses the same native bundled libraries and relative loader dependencies as 1.12.61. The release executable is the tested cumulative renderer with a local build-only runtime search path removed and the package ad-hoc re-signed; the executable code section is unchanged by packaging. See RELEASE-SOURCE-PINS.json and SOURCE-MANIFEST.json.

The bundled Electron archive uses the existing 1.12.61 build with only its macOS missing-defaults font entry changed; the matching source and test are in lobby/. The original game archives and public game/content recipe are unchanged.
