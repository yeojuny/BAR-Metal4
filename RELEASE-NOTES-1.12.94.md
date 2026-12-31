# BAR Metal4 1.12.94 release candidate

Experimental native Metal 4 single-player candidate. Seventeen optional ordinary graphics changes are enabled only in the qualified auto profile: local UI asset SIMD, decorative camera/terrain/cubemap/cloud and postprocess numeric helpers, Bloom vertex reuse, independent water initialization copies, corrected per-pass DOF history-copy grouping, Bloom precopy grouping and a redundant completion sink removal. The separately measured grass argument-table pool is compiled but default OFF. Original .93 conservative off profile and rollback are retained.

Prior matched .93-to-12-option ordinary comparison: GPU 13.359→13.289 ms, mean paired displayed FPS −0.188% (mixed). Prior 12-to-17-option comparison: ordinary DOF-OFF GPU 13.3934→13.3884 ms, paired FPS −0.159% (mixed); optional DOF ON GPU 15.0455→14.8649 ms, paired FPS +0.614% (mixed). Independent neutral output/cost controls support specific changes; the exact final 18-option binary with seventeen enabled lacks a new full-screen matched performance run and full-application pixel parity is unverified. Cold/rare optional paths are not asserted per-frame gains. No multiplayer, cross-version replay or Linux parity certification, no universal FPS claim.

Use 1.12.93 for rollback. Source recipes and exact matching-layout build evidence are provided. The candidate is ad hoc signed, not notarized.
