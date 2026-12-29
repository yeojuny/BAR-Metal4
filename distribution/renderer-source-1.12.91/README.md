# Renderer source for BAR Metal4 1.12.91

This directory supplements the complete 1.12.89 renderer materialization retained alongside it. The historical engine directory is unchanged. To obtain the effective renderer inputs, use the commands and per-file mappings here. Reading the engine directory alone omits these changes.

## Changes since 1.12.90

The cumulative recipe reuses 1.12.90 inputs from the adjacent directory. Extract the whole archive. The new source inputs are Metal4Sensor31657CircleNative.mm, NativeSensor31657CircleShaders.h and Metal4WorldRenderer.mm. They cover single-sample circle rendering and the dependency from compute to vertex and fragment reads. The R16 display intermediate uses existing renderer code. The launcher enables these paths only for the tested hardware and OS combination, as recorded in [the profile](../renderer-profile-1.12.91.json).

## Source preparation

Use the release source archive and Python 3.11 or newer. From this directory, choose a new working directory outside the source tree.

```sh
python3 -B reconstruct.py /path/to/new-work
```

The script verifies the preceding source, prepares the 1.12.89 commands and adds this release's 32 translation units, ordered header search paths and virtual file maps under `renderer-91`. Read `primary-delta.json` for 21 directly changed compiler inputs. Also use `compile-recipes.json` for the headers, unchanged dependents, compiler options and archive positions. Source files are stored by SHA-256. The retained 1.12.89 and 1.12.90 source directories provide the shared stock, generated and previously changed files. The two recipes together describe the 592 ordered link inputs.

## Local compilation

For a fresh, unbundled development build on Apple Silicon, use another empty output path. Follow [the dependency and stock content instructions](../renderer-source-1.12.89/README.md) and [the original resources guide](../official-content-recipe/SOURCE-RECONSTRUCTION.md). Have the compatible Clang and macOS SDK, developer libraries, native SDK, CMake, Ninja, Python, and original Recoil base content available locally.

```sh
python3 -B reconstruct.py /path/to/new-build --execute-build --native-sdk /path/to/native-sdk --stock-content-root /path/to/original-engine
```

This builds the prerequisite and replaces only the recorded objects in the correct order. It produces an unbundled development executable and writes `renderer-91/prior-link-inputs.json` with the ordered paths to that local prerequisite build. Compiler, platform and third-party versions affect binary hashes. A fresh dependency build has no byte-identity guarantee.

## Exact release verification

The following strict tools require matching original object files, development dependencies, build layout and Apple toolchain. They check the recorded object hashes, archive order, binary dependencies, sync version and signing inputs. Use the original 1.12.89 app as the reference for runtime libraries. A path list is a JSON array ordered by the indices in the earlier link recipe. `$PREVIOUS` is the 1.12.89 renderer source directory, `$ENGINE` and `$BUILD` are its prepared engine and build directories, and `$OUT` is a new output directory. Use absolute paths.

```sh
python3 -B recompile.py --previous "$PREVIOUS" --engine "$ENGINE" --build "$BUILD" --sdk "$SDK" --out "$OUT"
python3 -B relink.py --previous "$PREVIOUS" --app89 "$APP89" --build "$BUILD" --sdk "$SDK" --refs "$REFS" --out "$OUT"
```

Release packaging normalizes compiler paths in string metadata while preserving machine code. The release engine uses the app's private library directory and an ad hoc signature. Compare the output to `link-receipt.json`. The distribution launcher, profile and packaging verifier are in the parent directory.

The renderer changes retain the engine's GPL terms and upstream copyright notices. See [NOTICE](../../NOTICE.md) and the engine and component license files. No external SDK or private build outputs are shipped with the source.
