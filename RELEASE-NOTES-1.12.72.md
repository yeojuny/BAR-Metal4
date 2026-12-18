# BAR Metal4 1.12.72

- Fixed a packaged engine checksum mismatch that could incorrectly send an existing installation to Initial Setup with a game-folder error. Existing game files and folders do not need to be moved or downloaded again.
- The renderer executable, lobby application code, existing startup optimizations, and game content are unchanged from 1.12.71. Experimental shader changes are not included.
- Verified that the previously affected iMac reached the Scenarios lobby using its existing game files. The assembled distribution ZIP was extracted and checked against the launcher's native engine manifest.
- This remains an Apple Silicon offline single-player build; online multiplayer is not certified.
