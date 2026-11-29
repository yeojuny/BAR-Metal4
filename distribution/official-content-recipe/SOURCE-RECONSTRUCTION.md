# Corresponding source and official resources

The executable instructions and engine/AI module hashes are unchanged from the independently reviewed v1.11.71 candidate. The source snapshot omits upstream media, prebuilt Windows plugins, and unrelated binary test fixtures; it includes all engine and AI program code, build inputs, dependency source and notices, and the fresh-install scripts. This separation avoids republishing source-tree media whose individual distribution terms are unclear.

The original upstream engine source is RecoilEngine commit `01efdf43121dfd40d105649ef7eb89a8804662d9`. All 443 omitted upstream source files have byte-identical Git blob IDs at that commit or its pinned vendor submodule commits; the manifest records repository, commit, path and blob identity. Two historical comparison screenshots are deliberately excluded, not needed to build the program.

Build-machine restoration (not required for the Homebrew app):
```sh
python3 distribution/official-content-recipe/restore-official-source-assets.py .
```
The exact reconstructed engine subtree Git hash is `84d8c37019a9cd01ba5af82374e375b5bf6e884d` (same code and restored original assets as the reviewed compiled source). The app does not distribute these source media; the first-run importer downloads original Recoil resources directly on the user's Mac.

The app uses a new independently generated neutral globe and Metal4 icon (CC0-1.0); see `distribution/official-content-recipe/replace-restricted-lobby-art.py`. Original unmodified music is attributed separately, with the noncommercial/no-derivatives license conditions. The original IFOPE flag is not included in this build.

Game identity: official a617 Rapid `a7b2df69815a696e59ced8c58ae2c3f1`, patched target `c01da4fc5d8da54d49fed89168cac647`. No mirror of game artwork or modified map is required or distributed.
