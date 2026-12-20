# BAR Metal4 1.12.85

**Less hitching the first time PiP draws movement orders.** The engine compiles a smaller shader library in the background when PiP is in use, with a synchronous fallback when needed. The Basic minimap does not start this precompile. Movement lines keep their existing appearance.

- On a Mac Studio M1 Ultra (1920×1080, Seths, 400 selected units), two cold diagnostic pairs testing precompile alone reduced the worst frame around the first move from **268 to 28 ms** and **312 to 20 ms**.
- In separate cold diagnostics with precompile off, the smaller shader reduced first-use compilation from **260–308 ms to 108–109 ms**. These are first-use diagnostics, not sustained FPS or release-binary benchmarks.
- Gameplay sync, the game content and the lobby are unchanged. The experimental Metal resource-registration and other unvalidated performance changes are not included.
