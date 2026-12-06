# BAR Metal4 1.12.22

Experimental single-player build for Apple Silicon on macOS 27.2 or later. This is a set of fixes to 1.12.21; these changes do not enable a new rendering mode or establish a general FPS increase.

## Launcher and lobby

- **Copy and switch assets** verifies the copy, records the destination and opens that same folder next time. If the configured drive is unavailable, the launcher stops rather than silently downloading into the default folder. The old folder is kept. Homebrew does not move or delete user game data.
- Look up the requested Rapid archive filenames before testing whether their data is on disk. Verify the engine executable once per checksum operation rather than reading it three times. When preparing Raptor and the base game under the same lock, reuse a successful base check for that invocation only.
- A failed scenario-thumbnail cache write no longer takes the entire scenario list down with it. When two installed archives identify the same map, removing one no longer makes the map disappear while the other is still available. The established map-name parser remains in use.
- Missing skirmish map: **Download**, then **Start the game**. The lobby's macOS text-editing shortcuts are unchanged from 1.12.21.

## Native renderer

- Release the DevIL image handle when loading a grayscale image fails. Successful images and their normal fallback are unchanged.
- Release the last model-shatter geometry and the soft-particle depth texture at world teardown, while keeping resources needed by in-flight GPU work alive until completion. This is a last-world retention fix, not a claim of an unbounded map-by-map leak.
- An idle screen-copy texture at the wrong size no longer monopolizes the bounded cache. The replacement can evict only a retired, unreferenced entry, never an entry with a pending reader or GPU use. Cache capacity has not been raised.
- Reuse terrain-upload scratch storage during a single map build instead of allocating fresh temporary storage for each terrain region. Output texture data and mip sizes are unchanged.
- Bound the wait for GPU resource registration before command submission. On timeout, log a diagnostic, mark the affected path unusable and do not submit unready resources. A timeout does not cancel an already-running driver call. This is not a claim about the cause of any previously observed gameplay hitch.

## Scope of measurements

On M1 Ultra, six repeated comparisons of isolated preparation stages gave median times of **1,198.4 → 34.3 ms** for a pair of Rapid configuration lookups, **103.9 → 34.1 ms** for preparing a checksum operation, and **585.5 → 460.7 ms** for a base-plus-Raptor check. They are not additive measures of startup time or gameplay FPS. With a deliberately failed preview write, all **24 of 24** scenario entries were retained. A separate isolated GPU texture-cache test switching between 1080p and 4K recorded **24 → 1** new texture allocations in the measured post-fill sequence, using the same cache limit. Isolated terrain scratch allocations fell from **768 to 4**; texture data was checked separately. These are test workloads, not a promise about every map or display.

The UI-sharpness experiment, static map-name parser experiment, LTO, PGO and model-specific CPU tuning are **not** included. Online multiplayer and cross-version replay compatibility are not certified.

The source records the baseline, changed inputs and file checksums in [the 1.12.22 reproducibility manifest](releases/v1.12.22/INPUTS.json). The runtime uses the existing bundled libraries and unchanged official content, not a new map or game-asset archive.
