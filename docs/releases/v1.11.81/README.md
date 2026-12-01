# BAR Metal4 1.11.81 test release

Retains the v1.11.8 memory fixes and v1.11.72 official-data preparation. Automatic Retina in fullscreen or borderless uses the window backing pixels when supported. HUD and mouse remain in logical coordinates. Automatic Retina defaults off; custom resolution and windowed presets are unchanged.

For larger backing sizes, the renderer fits the input aspect ratio to the Metal device capabilities and a fixed pixel and working-set budget. 4.5K and 5K can render natively when that budget allows. 8K is scaled; the current automatic area ceiling is 16,777,216 pixels. The menu shows the available render size. The budget is not a guarantee against memory pressure.

Corresponding engine source in this commit matches the compiled candidate. The inherited 1.11.72 reconstruction instructions describe the original asset/reconstruction base, not the candidate engine hash. Candidate reconstructed engine tree: a1826ac0eb154dc8e213b8d22520eb7682667b04. Application code only; no original game data or private diagnostics are included.

4.5K iMac, 5K and 8K live display acceptance is pending; do not treat CPU policy tests as hardware display results.
