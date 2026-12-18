# BAR Metal4 1.12.81

Build from the 1.12.73 ARM64 configuration. Keep pinned game data, the PiP adapter, lobby ASAR, and simulation sync version unchanged. Use the updated distribution/BAR-Metal4 launcher, which enables both sensor optimization switches and the managed game window's accessory activation policy.

Run distribution/finalize-native-macos-package.py against the staged app with version 1.12.81, then again with --verify against the exact ZIP readback. Verify the existing-data launcher entry point and exercise the sensor and fullscreen game-window paths.
