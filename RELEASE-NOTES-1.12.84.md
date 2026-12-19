# BAR Metal4 1.12.84

**Faster range-circle rendering in Basic, PiP, and the battlefield without dropping lines or reducing minimap refresh cadence.**

- Included: validated exact Basic and PiP line paths and the battlefield inner-outline optimization. Circles retain their original shape and style; guarded paths fall back to the original rendering where needed.
- In the controlled Seths stress scene (100 selected commanders, Mac Studio M1 Ultra, 1920×1080), the battlefield inner outline alone raised average FPS from **83.5 to 89.3 with Basic** and **82.0 to 85.8 with PiP**, versus the same cumulative build with that step off. Not a comparison against 1.12.83 and not a general FPS claim.
- The experimental radar/sonar tile optimization and revised outer outline are not included. No new multiplayer support; the underlying game content and lobby are unchanged.
