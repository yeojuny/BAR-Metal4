# BAR Metal4 1.12.81

**HUGE JUMP: 22.0 → 99.0 FPS (4.5×) with radar and sonar ranges visible in our Seths 100-commander stress test.** Metal4 now stops overlap calculations once their result cannot affect the visible range outline and skips unused sonar work above its existing height cutoff. The patch does not reduce circle geometry or line quality.

The game window now keeps the lobby's Dock icon rather than adding a second engine icon.

### Benchmark

Mac Studio (M1 Ultra), Seths Ravine Remake, 100 unselected Armada commanders, fixed camera, 1920×1080 internal render and output, VSync off. These are measured render FPS, not the panel's refresh rate.

| Build | World sensor overlays on | World sensor overlays off | Added sensor cost |
| :--- | ---: | ---: | ---: |
| BAR Metal4 1.12.73 (Homebrew) | 22.0 FPS | 148.3 FPS | 38.8 ms/frame |
| BAR Metal4 1.12.81 candidate | 99.0 FPS | 146.9 FPS | 3.3 ms/frame |
| MoltenVK / Metal 3 port | 54.4 FPS | 95.1 FPS | 7.9 ms/frame |
| Ben Breen's KosmicKrisp port (v0.13) | 67.8 FPS | 85.5 FPS | 3.1 ms/frame |

Both comparison ports rendered world sensor ranges when enabled. We did not establish which equivalent optimizations, if any, they apply. Different engine builds and render paths make this a whole-build comparison in one stress scene, not a general driver ranking. Selecting all 100 commanders is a different workload: the Metal4 candidate measured 26.0 FPS, versus 14.7 FPS on 1.12.73.

Existing maps, settings, and pinned BAR content can be reused. Apple Silicon offline single-player.
