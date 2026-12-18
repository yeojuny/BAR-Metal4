# BAR Metal4 1.12.73

Build from the 1.12.72 source and ARM64 build configuration. No change to game content or sync version. Bundle the updated PiP Lua adapter from distribution/native-adapters/1.12.73/LuaUI/NativeWidgets/gui_pip.lua at the engine data tree's LuaUI/NativeWidgets/gui_pip.lua. It must match the native adapter's compiled SHA-512 pin.

Sign the final renderer, run distribution/finalize-native-macos-package.py with the staged app and 1.12.73, then verify the extracted distribution ZIP with the same script and --verify. Check first-launch existing-data flow, both minimap modes with a selected radar tower, and native deferred-light/distortion draws.
