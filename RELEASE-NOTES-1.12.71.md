# BAR Metal4 1.12.71

Release numbering follows the date-based series. This is the same tested game content and engine as 1.12.62; only distribution version metadata changed.

- Reduce first-game startup and spawn stalls with bounded Metal shader preparation, overlapped before play where available.
- Fix an in-game crash when turning shadows off and back on; the fix does not add a wait when shadows stay enabled. Shadow-map size/color changes were not certified by this check.
- Save icon, model, decal, and shadow debug textures through the native Metal path; do not assume every debug capture option was exercised on every scene.
- Use Poppins Medium as the macOS default only when a font was not previously selected.
- Retain the previous release's adaptive terrain decals, exclusive fullscreen density behavior, and pinned official-content downloads. Existing public standalone setup still downloads official BAR/Recoil content and applies the bundled verified code updates. No private playtest game data or new experimental shader prewarm changes are included.

Apple Silicon, macOS 27.2 or later. Ad-hoc signed, not notarized. Experimental offline single-player; no new multiplayer or hardware-wide/FPS performance claims.
