#!/usr/bin/env python3
"""Stage the checked-in native Options adapter into a candidate engine before app signing."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
WRAPPER = "LuaUI/NativeWidgets/gui_options.lua"
HELPER = "LuaUI/NativeWidgets/Include/native_display_options.inc"
PATCH = "LuaUI/NativeWidgets/Include/native_display_patch.inc"


def digest(data, algorithm="sha256"):
    return hashlib.new(algorithm, data).hexdigest()


def checked_sources():
    files = {name: (ROOT / "display-overlays" / name).read_bytes() for name in (WRAPPER, HELPER, PATCH)}
    registry = (ROOT / "engine/rts/Lua/NativeWidgetAdapters.h").read_text()
    record = re.search(r'"LuaUI/NativeWidgets/gui_options\.lua", "([0-9a-f]{128})"', registry)
    if not record or record[1] != digest(files[WRAPPER], "sha512"):
        raise ValueError("NativeWidgetAdapters.h does not identify the checked-in Options wrapper")
    wrapper = files[WRAPPER].decode()
    for name in (HELPER, PATCH):
        pin = re.search(r'\b' + Path(name).stem + r' = "([0-9a-f]{128})"', wrapper)
        if not pin or pin[1] != digest(files[name], "sha512"):
            raise ValueError(f"The Options wrapper does not identify {name}")
    return files


def update_file(path, data):
    if path.read_bytes() == data:
        return
    with NamedTemporaryFile(dir=path.parent, delete=False) as f:
        temporary = Path(f.name)
        try:
            f.write(data)
            f.flush()
            temporary.chmod(path.stat().st_mode & 0o777)
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def stage(native, verify):
    native = native.resolve()
    sources = checked_sources()
    manifest_path = native / "manifest.json"
    manifest = json.loads(manifest_path.read_bytes())
    missing = []
    for name, data in sources.items():
        target = native / "data" / name
        # Do not overwrite a shared directory when staging a run from a symlinked data tree.
        if not target.parent.resolve().is_relative_to(native):
            raise ValueError(f"Stage into a private copy of the runtime data directory: {target.parent}")
        if not target.is_file():
            raise FileNotFoundError(target)
        if target.read_bytes() != data:
            missing.append(name)
    metadata_changed = False
    for entry in manifest.get("nativeUIAdapters", []):
        name = entry.get("path", "").removeprefix("data/")
        if name in sources and entry.get("sha256") != digest(sources[name]):
            entry["sha256"] = digest(sources[name])
            metadata_changed = True
    for entry in manifest.get("productIntegration219", {}).get("gameAndAIAdapters", []):
        name = entry.get("destination", "").split("/data/")[-1]
        if name in sources and entry.get("sha256") != digest(sources[name]):
            entry["sha256"] = digest(sources[name])
            entry["updatedBy"] = "automatic-retina"
            metadata_changed = True
    if verify and (missing or metadata_changed):
        raise ValueError(f"Runtime Options files or manifest differ: files={missing}, manifest={metadata_changed}")
    for name in missing:
        update_file(native / "data" / name, sources[name])
    if metadata_changed:
        update_file(manifest_path, (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode())
    print(json.dumps({n: digest(b) for n, b in sources.items()}, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("native", type=Path, help="private native runtime containing data/ and manifest.json")
    parser.add_argument("--verify", action="store_true", help="compare the staged files and manifest without changing them")
    args = parser.parse_args()
    stage(args.native, args.verify)
