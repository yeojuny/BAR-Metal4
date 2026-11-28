# Game data fixes for the v1.11.62 base

The v1.11.7 single-player game uses the v1.11.62 base. Its Rapid index is `711691d27b577726d52997e6c8666ba4`. Of 18,612 members, 27 replace original files, three are additions and 18,582 reuse the original entries.

Do not use this game with an unmodified BARb module: the game selects an optional per-side water-defence sequence, which needs the matching C++ reader. See [native-pins.json](native-pins.json) and the paired build procedure below.

| Change | Source |
| --- | --- |
| Register the Legion contextual build pair with the amphibious factory. | [BAR #9997, efrec](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/9997) |
| Select buildable naval units and align their roles in five BARb profiles. | [BAR #10154, kosh271](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/10154) |
| Reuse the official English cosmetic item name and description for eight items missing translations. | [BAR #9938, Damgam](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/9938) |
| Keep the original starting circles and role text when the optional Lua shader API is unavailable. The local widget change checks the API before its explicit shader reset. | [Original widget change, BAR #8638](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/8638/files), [Recoil API registration](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Lua/LuaOpenGL.cpp) |

Hard and Hard Aggressive use Salamander as the amphibious raider in the Cortex Advanced Vehicle Plant and Amphibious Complex. The Advanced Aircraft Plant uses Dragon in ordinary games and retains Archaic Dragon when `scavunitsforplayers` is enabled. Each change keeps the production slot, its weights and the original income thresholds. The older Alligator and Archaic Dragon behaviour definitions remain available to other consumers. The shipyard choices already come from the merged BAR #10154. This local adaptation selects the remaining changes from yeojuny's draft. [BAR #9814](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/9814)

The lobby change in this branch forwards the map catalog's suggested start positions. The game widget selects the arrangement for the active team sizes.

## Scavenger and Raptor changes

- Burrow T2 uses the stock Basic T2 portrait. They share a model, animation and normal map. Green Worm uses the stock dark-green Meteor portrait. Their meshes have the same topology and UVs, and share an albedo. Meteor is a 2.4× scale variant with a secondary material. A private render of Green Worm matched 99.90% of the Meteor silhouette by intersection over union. Both fixes only change the build-picture path. [Original unit definitions](https://github.com/beyond-all-reason/Beyond-All-Reason/tree/a61703336e586233f242376ec3b7855d00855ff5/units/other/raptors/Structures)
- Both Scavenger T3 shields retain their power and recharge cost. The six boss tiers now link turbo missile mount 8 to primary mount 5. In fights with multiple targets this can change target selection. The nine Mist spawn guns use the black projectile color specified by their authors. Their spawn payloads and land/water conditions are preserved. A Scav-enabled Baryon game read the expected shield, mount and projectile values from the live engine. [Boss design](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/3080) · [Mist introduction](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/3332) · [Recoil weapon mount parser](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Sim/Units/UnitDef.cpp#L31-L39)

The original Raptor portraits are attributed to LathanStanley in the official per-file ledger. The public data delta contains their reference names. Both DDS files remain in the original game content. [Official icon ledger](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/c6f1387e7f47c0743bb66a96d70d0652f8ff1b0e/unitpics/LICENSE_MANIFEST.md)

The paired Metal4 engine also reads screenshots from the resolved, presented drawable after HUD and effects rendering. In paused Supreme games on M4 Pro, native captures and independent captures of the game window agreed on image orientation, channel order and UI markers at 960×540 without MSAA, 1001×601 with 2× MSAA and 1221×733 with 4× MSAA. Two PNGs and one JPEG requested together at 2× produced three separate files. The legacy OpenGL capture still uses its own framebuffer.

The engine already defined the COB shield-charge conversion before this overlay. In .05 the original issue fixture ran all six initial charges with two hits each on a Scav Cortex level 9 commander. At 43,700 charge the first hit reduced HP from 22,500 to 20,458.587890625, matching the Windows reference reported in the issue. In a separate Raptors game with Evolving Commanders enabled, real Claws attacks dealt 60.014 damage at 43,700 charge and zero damage at about 13,519. The upstream PR proposes equivalent bounds; it remains open. [yeojuny’s report](https://github.com/beyond-all-reason/RecoilEngine/issues/3421) · [Engine proposal](https://github.com/beyond-all-reason/RecoilEngine/pull/3818)

## Gameplay04 changes

- Hard and Hard Aggressive resolve the Legion torpedo turret and epic Raptor queen by their actual UnitDef names. The queen retains its original super-unit strategy; the common fire-state list uses the valid torpedo turret spelling. The Legion-specific naval-balance option gate and overlay are selected from the open [BAR #9812](https://github.com/beyond-all-reason/Beyond-All-Reason/pull/9812) draft (head `18959790d17a1e165982d1886e3388c6d8c5fb95`), not the full PR. The ordinary and option-enabled Legion sequences retain the respective predecessor/successor policy for this scope.
- The shared Armada/Cortex defence arrays are retained. Legion alone uses its eight existing, resolvable water positions; the three repeated trailing index-33 references had no authored entry and are not assigned invented units. The underlying Legion chain came from Felnious's [Legion navy hotfix #6501](https://github.com/beyond-all-reason/Beyond-All-Reason/commit/cfcdaec04e9ddb92e5fcf8c66feb6809cfd1bd2e). The companion native reader preserves original numeric array positions even when a UnitDef cannot be resolved, skips missing or malformed selections, diagnoses invalid indices and times, and reads the optional side-specific sequence while maintaining legacy shared-array behavior. This adapts the earlier local AI26 correction (`6799c39be28d732bf01862ea007ace6b8b260ea6`) to the pinned .62 base.
- In Scavenger content, the Legion Apollyon heap refers to the already available six-by-six `Units/cor6X6C.s3o` model. Its existing footprint, collision, economy, health, feature chain and other properties are unchanged. This is a local correction, not a claim that official BAR has merged it.

## In-game checks on M4 Pro

- In matched Scav-enabled games, a 10% lethal hit on a weakened Apollyon left the original 9,000-metal wreck. On .04, damaging that wreck left a 3,750-metal heap at the same position. A 40% lethal hit left the heap directly. Both heaps were missing on .03. A 75% lethal hit left no wreck in either version. The final .04 game window showed the wreck and both heaps.
- On Supreme Isthmus, the Epic Raptors spawner hatched the queen at tick 6076. A diagnostic BARb build observed the enemy entering its super-unit threat category at that tick. The final module also completed the Epic game scenario through the spawn.
- With builders supplied at underwater metal spots, Legion BARb started an advanced naval anti-air turret at tick 6616. A separately ordered torpedo turret transferred to BARb fired at and destroyed a submerged target. With the naval balance option enabled, a Legion construction ship offered and completed Phorcys. All final module runs exited normally.

## Rebuild and verify the pair

### Game data

From the source checkout, choose a **new private** destination outside the installed content:

```sh
python3 game-overlays/v1.11.62-official-logfix/repack.py \
  "/path/to/pinned/v1.11.62/assets" "/path/to/private/logfix07-assets"
```

This reads and verifies the pinned original SDP, extracts only the old members needed by the cumulative patch, checks and applies that patch with Git, verifies every changed member, recreates the exact candidate SDP, and links untouched pool objects from the original read-only assets. Use `--copy` if the private game must be independent of that source pool (full copying may be substantial). The original game is never edited. Python 3.12.4 / zlib 1.2.13 produced the pinned SDP. Alternatively apply `content.patch` at the root of the unpacked original Rapid game.

The public source repack reproduced the pinned SDP and all 30 changed members from the release base.

### Native BARb module (Apple Silicon)

Use the source checkout containing the paired `engine/AI/Skirmish/BARb/src/circuit/module/MilitaryManager.cpp` change. The existing [standalone BARb build input](../../barb-build/README.md) includes the archived generated wrappers so the full engine does not need to be rebuilt. The candidate built successfully on Apple Silicon using Xcode 27.2 (macOS SDK 27.2), AppleClang 21.0.0, CMake 4.5.1 and Ninja 1.13.2. A clean scratch directory keeps all generated files outside the checkout:

```sh
SRC="$(pwd)"  # repository root
STANDALONE="$(mktemp -d)"
cp "$SRC/barb-build/CMakeLists.txt" "$STANDALONE/"
ln -s "$SRC/barb-build/generated" "$STANDALONE/generated"
ln -s "$SRC/engine/AI/Skirmish/BARb" "$STANDALONE/BARb"
ln -s "$SRC/engine/rts" "$STANDALONE/rts"
cmake -S "$STANDALONE" -B "$STANDALONE/build" -G Ninja \
  -DRECOIL_SOURCE="$SRC/engine" -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_C_FLAGS_RELWITHDEBINFO='-O2 -DNDEBUG' \
  -DCMAKE_CXX_FLAGS_RELWITHDEBINFO='-O2 -DNDEBUG'
cmake --build "$STANDALONE/build" --target BARb
MODULE="$STANDALONE/build/BARb/libSkirmishAI.dylib"
file "$MODULE"
otool -L "$MODULE"
otool -l "$MODULE" | grep -A6 LC_BUILD_VERSION
codesign --verify "$MODULE"
shasum -a 256 "$MODULE"
```

Select Xcode 27.2 before configuring (confirm with `xcrun --sdk macosx --show-sdk-version`). The resulting candidate must be an arm64 Mach-O bundle with minimum macOS 27.2, using only the system libc++ and libSystem dependencies; no Homebrew runtime dependency. The pinned hash identifies the actual built/tested module; a different build path or toolchain is not claimed to yield identical binary bytes. Use this native BARb module with the current overlay. In an isolated mirror of the compatible native engine data tree, replace only `AI/Skirmish/BARb/stable/libSkirmishAI.dylib` with the rebuilt module, add the staged v1.11.7 game to the engine data search path, and select `Beyond All Reason test-31691-a617033-native220-official-logfix07`. The release bundles this module with its matching single-player game. For independent builds, verify the loaded library path, game identity, AI configuration and UnitDefs in an isolated run.

### Bounded native diagnostics

Two isolated games used the exact final uninstrumented module and .04 game: Hard / Hard Aggressive on the same naval map with Legion, Armada and Cortex. In the naval-on case the construction ship exposed Phorcys instead of Gelasma, a controlled build completed Phorcys, and a completed advanced torpedo turret transferred to Legion BARb used fire state 3, fired and destroyed its target. In naval-off Epic Raptors, the real queen spawned through the mode's own gadget, and Legion BARb independently started an advanced naval AA turret with supplied constructors (no construction orders for the AI). An observer-only native diagnostic additionally verified the per-side arrays and epic-queen role; its instrumented module is not the paired production artifact. Ordinary games can still log correct Raptor UnitDef names as unavailable because the Raptor game mode is not active.

The Apollyon feature was tested through the actual synced Killed/FeatureDamage lifecycle in Scav-player mode. Matching .03/.04 controls isolate the one model-reference change; the exact final .04 and native module were then tested again through a dependent diagnostic game carrying only the observation/damage harness. Both the 40% destruction case and damage to the low-severity wreck created the intended 3,750-metal heap; the 75% no-wreck boundary and undamaged control stayed intact. The final run also captured the three visible wreck/heap stages from the game window without missing-model/feature errors.

These are bounded native gameplay diagnostics, not complete match-balance, long-term autonomous production, full BAR.app acceptance, or public multiplayer validation.
