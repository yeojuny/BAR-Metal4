# Licenses and provenance

The engine derives from [RecoilEngine](https://github.com/beyond-all-reason/RecoilEngine), itself derived from Spring. See `engine/LICENSE.html`, original copyright headers and bundled third-party licenses. Engine modifications follow its GPL v2-or-later terms; individual bundled dependencies retain their licenses.

The lobby derives from [bar-lobby](https://github.com/beyond-all-reason/bar-lobby). See `lobby/LICENSE.md`, `lobby/LICENSES`, `lobby/REUSE.toml` and file-level SPDX identifiers. It has mixed licensing; do not assume all files or upstream assets use MIT. Lobby images, fonts, audio and video are omitted from this initial publication. Their metadata is retained for attribution and review, not as permission to redistribute excluded media.

This repository preserves source attribution but uses a new public Git history. It is an export, not a complete upstream history or an official upstream fork. The engine baseline is the October 23 cumulative25 source reconstruction, with paired naval AI26 changes, pinned in `docs/BASELINE.json`. Lobby source remains the earlier October 19 export; a complete current app build is not claimed. Personal local path prefixes have been replaced where present; local IDE private settings, agent instructions and inherited CI workflows are excluded. No game packages, maps, SDKs, private backups, raw conversations or personal runtime state are included.

Development and these publication documents used OpenAI Codex extensively. Human authorization is not equivalent to human verification of every change. Experimental status and validation gaps are disclosed. New documentation in the repository root and `docs/` is available under CC0-1.0; this does not relicense any upstream code or assets.

## November 2026 release

v1.11.0 publishes frozen candidate204 engine changes, available source-map originals from its packaged lobby, the distribution bootstrap/defaults, and the immutable local26 Rapid identity. The earlier October baseline description above is historical. Private backup histories and conversations remain private.

## v1.11.2

The release uses the Native 220 lineage with verified display and startup defaults, and BARbarIAn from its pinned upstream commit. The engine, lobby, game overlay and dependency licenses remain with their original sources. See `UPSTREAM-CONTRIBUTIONS.json` for contributor credit and `RELEASE-SOURCE-PINS.json` for the exact build and package identities. The earlier October and v1.11.0 source descriptions above refer to their original releases.

## v1.11.71 official-data fresh install

No whole game, modified map, or four stock Recoil base media archives are republished. See distribution/official-content-recipe/SOURCE-RECONSTRUCTION.md, source-omitted-assets.json and LOBBY-MEDIA-NOTICES.txt. The exact upstream resource files are acquired directly on the user/build machine and verified; the original music is unchanged, with noncommercial/no-derivatives attribution.

## 1.12.90

The updated engine renderer sources are under `distribution/renderer-source-1.12.90`, together with the corresponding 1.12.89 base. They retain the engine license and upstream notices. The packaged lobby is derived from the preceding public release. `distribution/normalize-lobby-map.py` replaces a generated temporary prefix in the embedded source text of one JavaScript debugging map and refreshes its integrity metadata. Executable JavaScript, source-map positions and media are unchanged. No game or map is added. The private macOS line width selector used for eligible UI draws is an experimental runtime feature with a triangle fallback.

## 1.12.91

This release updates circle rendering, the graphics pipeline dependency and a display compositing setting. The cumulative renderer sources and build recipe are in `distribution/renderer-source-1.12.91` and use the adjacent 1.12.89 and 1.12.90 sources. They retain the engine license and upstream notices. The lobby, game and map content are unchanged.

## 1.12.92

This release updates general UI drawing and the reuse of small UI resources. The cumulative renderer files in `distribution/renderer-source-1.12.92` use the adjacent 1.12.89, 1.12.90 and 1.12.91 directories. The changes retain the engine license and upstream notices. The launcher profile uses the same optional undocumented Metal line-width selector already present in 1.12.91. No Apple SDK files are added. The lobby and content remain unchanged.

## 1.12.93

Five graphics resource-reuse changes are stored in `distribution/renderer-source-1.12.93`; the preceding source directories are retained. Engine license and upstream notices remain unchanged. The lobby and content are unchanged. No Apple SDK files or private build outputs are included.

## 1.12.94 candidate

Ordinary graphical resource/preparation changes are stored in distribution/renderer-source-1.12.94. Prior source, GPL terms, copyright and upstream notices remain unchanged. Lobby/content are unchanged. No SDK, raw diagnostic logs or private build artifacts are included.

## 1.12.95

The ordinary graphical preparation and bounded ground-decal payload journal source is in distribution/renderer-source-1.12.95. Existing upstream copyright and GPL terms, lobby and official game content are unchanged. No external SDK or raw private diagnostics are distributed.

1.12.96: ordinary graphical font-bound accumulation, sky uniform argument reuse and optional bump-water uniform reuse are carried in the corresponding renderer source. Existing license texts and upstream content are unchanged.
