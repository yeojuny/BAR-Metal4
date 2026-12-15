# BAR Metal4 1.12.61

- Adaptive terrain-decal upload reuse is enabled by default. It falls back to the original full upload when a compatible retired buffer cannot be safely reused. The adaptive pool has bounded allocations. To revert for testing, launch the engine with `BAR_R8_DECAL=0`.
- Exclusive fullscreen now prefers a real 1× mode for the requested resolution when Retina is off, and a matching 2× mode when Retina is on. If that density is unavailable, the game keeps a supported mode. Windowed and borderless defaults are unchanged. Original HUD drawing and hover behavior are unchanged.
- On the M1 Ultra Mac Studio's second display with Retina off, the combined test matched 1920×1080 render, window and output at 60 Hz. Three offline Seths replay pairs improved average draw-loop FPS by 1.46–2.38%; median +2.19%. Late 5% low median improved 1.81%; 1% low varied. This is not a general FPS claim or a measured Retina-on result.

Apple Silicon, macOS 27.2 or later. Ad-hoc signed, not notarized. Experimental offline single-player; multiplayer, iMac and other display configurations are not certified.
