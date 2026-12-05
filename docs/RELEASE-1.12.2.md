# BAR Metal4 1.12.2

Experimental single-player pre-release for Apple Silicon on macOS 27.2 or later.

## Changes since 1.12.1

- Fixed a unit-rendering crash: after removal from a draw list, the moved entry now retains its own instance data. A Full Metal Plate Scavengers replay that previously stopped at 6:46 ran past that point in all three retests.
- Use the original OpenGL default for missing optional terrain detail-normal inputs. Pools of Ilys 1.1.2 loaded unchanged in three out of three tests. No map filenames or texture assignments are silently rewritten. Runtime replacement and reset of optional textures and broader map coverage remain unverified.
- Normalize the case of an Armada normal-map path to avoid requesting the same texture twice. Use the Apple Silicon SHA-512 implementation for Rapid archive validation without changing the digest or skipping integrity checks.
- Defer clearing unused texture-pool pages. The default 512 MiB limit is unchanged. Adopt [Recoil #3831](https://github.com/beyond-all-reason/RecoilEngine/pull/3831) to avoid updating previous transforms for unchanged map features.

On Mac Studio, isolated Altair Crossing patch tests reduced peak process memory with the texture-pool change and reduced the measured simulation segment from 1.258 s to 1.041 s with the terrain-update change. These are different controlled tests, not a claim of higher FPS across maps.

The archive-buffer reuse from 1.12.1 remains. The Legion DDS prewarm, sharp UI, and I-panel experiments are not included. Online multiplayer and replay compatibility across versions are not certified.

## Source and packaging

The corresponding source derives from the public 1.12.1 commit 7f2e764ee168ecd8589804028b1fffb6d46b585a. Use the Apple Silicon Metal4 target from [REPRODUCING.md](REPRODUCING.md). This build was incrementally linked from the verified 1.12.1 object graph with the changed native translation units and dependent objects rebuilt; an independent byte-identical clean build has not been established.

Build and stage using the 1.12.1 ARM64 release's launcher, libraries, and official content recipe. Replace the native engine and install the corresponding `distribution/native-adapters/1.12.2/LuaRules/Gadgets/cus_gl4.lua` at `data/LuaRules/Gadgets/cus_gl4.lua` in the native engine runtime. Record the actual engine SHA-256, source commit and engine tree in the runtime manifest; update the CUS adapter SHA-256 in the same manifest. Ad-hoc sign and verify the complete app, then create the ZIP using `ditto -c -k --keepParent`. No new map, full game asset archive or unrelated experiments are included.
