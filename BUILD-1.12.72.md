# BAR Metal4 1.12.72

This is a packaging-only correction to 1.12.71. The renderer executable and game assets are unchanged; the manifest now records the SHA-256 of the final signed engine.

After all binary changes and signatures, run `python3 distribution/finalize-native-macos-package.py path/to/BAR.app 1.12.72`. Zip the staged app, extract that exact ZIP to a clean location, then run the same command against the extracted app with `--verify`. A mismatch must stop publication. Also launch an extracted app with an existing data directory and verify that it reaches the lobby without requesting initial setup. Do not bypass runtime validation.
