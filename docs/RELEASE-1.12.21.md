# BAR Metal4 1.12.21

A lobby-only hotfix for the experimental Apple Silicon single-player build.

- **macOS lobby:** Restores the native Edit menu and its standard text-editing shortcuts without re-enabling browser reload or developer shortcuts.
- **Offline skirmish:** Keeps the original two-step flow. If the selected map is missing, **Download** fetches it without launching the game. Once it is available, choose **Start the game**.
- The gameplay engine, in-game keybindings, and lobby renderer are unchanged from 1.12.2. The sharp-UI experiment remains excluded.

Requires Apple Silicon and macOS 27.2 or later. This is an experimental single-player build, not an official multiplayer client.

    brew update
    brew upgrade --cask yeojuny/bar-metal4/bar-metal4
