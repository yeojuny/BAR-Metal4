# BAR Metal4 1.12.61 source

This build replaces the native engine; it reuses the signed 1.12.51 lobby, official-content recipes and bundled engine libraries. The release engine used the Apple Clang and macOS 27.2 SDK from the 1.12.51 baseline toolchain. The signed engine and exact source are pinned in RELEASE-SOURCE-PINS.json. Test-only frame and mouse instrumentation is not included.

For distribution, unused absolute build-only runtime search paths were removed, debug/local symbols were stripped, and checkout paths in compile-time diagnostic strings were replaced with a non-personal prefix of equal byte length before ad-hoc signing. The relative loader paths and compiled code are unchanged by path normalization.
