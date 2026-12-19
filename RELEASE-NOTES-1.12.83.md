# BAR Metal4 1.12.83

**Faster range-circle rendering in both Basic and PiP, without lowering line quality or refresh cadence.**

- **Basic:** 81.9 → 84.8 FPS; GPU time on minimap refresh frames 16.37 → 13.56 ms.
- **PiP:** about 62 FPS in 1.12.82's rendering path → 74.7 FPS in the combined test build, across successive controlled optimization steps. Two mixed-unit trials of the final PiP step improved selected FPS by 3.7–4.8%.
- Primary workload: Seths, 100 selected commanders, Mac Studio M1 Ultra, 1920×1080 internal and output. Targeted benchmark results, not universal FPS gains.
- Offscreen parity checks matched Basic color and PiP color, depth and stencil. No settings or minimap features removed. Experimental single-player release; no multiplayer, iMac, or high-resolution certification.
