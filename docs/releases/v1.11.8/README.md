# BAR Metal4 1.11.8 test release

Based on the official-data 1.11.72 distribution. The engine adds Metal 4 terrain history backing fixes, expired SensorPreview buffer cleanup, and S3O geometry backing release at world teardown. The public game/data download recipe is unchanged. Experimental single-player on Apple Silicon, macOS 27.2 or later.

Both packages reached simulation frame 300 on Mac Studio in a fresh Scav scene. The two fresh simulations diverged, so this is a boot smoke test, not a paired RAM benchmark. Late-game, repeated reload on this exact package, iMac gameplay, and Retina are not fully validated. Internal diagnostic logs, replays, build paths and installed assets are not distributed.

The patched engine was compiled from the source in this branch, with the upstream resource reconstruction described in the 1.11.72 source guide. The older engine-tree hash in that guide describes the baseline, not this candidate. No first-run content install was performed for this release test on Mac Studio.
