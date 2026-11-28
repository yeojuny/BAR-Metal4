# BAR Metal4 v1.11.7

Experimental single-player native Metal 4 for Apple Silicon, macOS 27.2 or later.

## Display and screenshots

- Under Settings → Graphics → Resolution, **Retina for Automatic** uses the current display's backing pixels for Automatic fullscreen and borderless rendering. It defaults to off. Explicit fullscreen presets and windowed sizes keep their selected resolution. The preference persists across games.
- macOS supplies the safe area for each display. Only the render target scales. The HUD, camera and mouse use the same logical coordinates. A backing extent above the current 4,096-pixel limit falls back to the logical window. Larger logical windows fit proportionally within that limit.
- The screenshot command reads the final resolved Metal image, including the HUD and post-processing. It supports multiple requests in the same frame and preserves PNG and JPEG settings. Earlier M4 Pro tests covered MSAA Off, 2× and 4×.

## Rendering and startup

- Grow the glyph atlas when glyphs extend beyond its existing capacity. The earlier reproducible glyph warning count fell from 190 to zero.
- Initialize all six SMF sky faces before reflective terrain first reads them. Recognize the historical DNTS enable marker and keep loading the map's real detail normal textures. Baryon Tar Lake now reaches commander spawn.
- Create Metal argument descriptors on demand, reuse point-light noise across the accepted scattering and integration paths, reuse the single-cell particle program, the immutable ground-decal index buffer and matching Bloom pipeline profiles. The normal launcher uses PREPARE and CAP2.

## Game, AI and lobby

- Restore the Scavenger Apollyon's heap and the intended mounted weapons, including Scavenger shield, boss and Mists definitions. The Scavenger game test recorded zero occurrences of the 17 earlier definition warnings.
- Repair the Raptor Burrow and Green Worm build-picture references. The Green Worm uses the shipped XL Meteor portrait of the same mesh family. The public data update references artwork already in the base game.
- Restore amphibious raider choices, mode-appropriate Dragon production, Epic Raptor queen recognition and faction-specific naval defense in BARb. Keep the native BARb module and game configuration paired.
- Forward official map start-position suggestions through the lobby, retain their labels and circles on the native renderer, fix Legion contextual build pairs, and preserve real engine severity levels in lobby output. Report valid screenshot quality at info level and keep warnings for corrected values. Skip sound-file lookups for the null audio backend; the active OpenAL backend still diagnoses missing sounds.

The game-data adaptations and their original authors are recorded in [upstream contributions](../../../UPSTREAM-CONTRIBUTIONS.json). The app uses a pinned single-player game version.

## In-game validation

The 14-inch M4 Pro MacBook Pro reported a 1512 × 982-point window and a 32-point top safe inset. Baryon Tar Lake completed Off → On → Off → On in one game. The signed release app then opened Supreme Isthmus with the saved On preference and returned to Off during play.

| Built-in display | Retina off | Retina on |
| --- | ---: | ---: |
| Whole render target | 1512 × 982 px | 3024 × 1964 px |
| Playable area below the notch | 1512 × 950 px | 3024 × 1900 px |
| Logical HUD | 1512 × 950 pt | 1512 × 950 pt |
| In-game coordinates of the same physical PiP click | (115, 831) | (115, 831) |

The world point reprojected within one logical point at both settings. Both sessions returned to the lobby normally. These runs covered the MacBook Pro internal display. M1 Ultra, iMac and external 5K/8K display coverage remains open.

## Updating

```sh
brew update
brew upgrade --cask yeojuny/bar-metal4/bar-metal4
```

The app is ad-hoc signed. See the [local validation record](CHECKS.json) for the tested machine and display modes.
