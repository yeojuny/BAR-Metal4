#!/usr/bin/env python3
"""Read-only verification for the public audit. No network, compiler or app use."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--repo", type=Path, required=True, help="Git clone with the pinned official .89 base object")
parser.add_argument("--materialized-engine", type=Path, help="Optional fresh official stock reconstruction (only needed for stock-materialized references)")
args = parser.parse_args()
repo = args.repo.resolve()
def digest(b):
    return hashlib.sha256(b).hexdigest()
def check(path, expected):
    actual = digest(path.read_bytes())
    if actual != expected:
        raise SystemExit(f"SHA mismatch {path.name}: {actual} != {expected}")
def local(rel):
    p = (root / rel).resolve()
    if not p.is_relative_to(root):
        raise SystemExit("invalid audit path")
    return p
manifest = root / "ARTIFACTS.sha256"
indexed = set()
for line in manifest.read_text().splitlines():
    expected, rel = line.split("  ", 1)
    if rel in indexed:
        raise SystemExit("duplicate file in artifact list")
    indexed.add(rel)
    check(local(rel), expected)
actual = {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() and p.name != "ARTIFACTS.sha256"}
if actual != indexed:
    raise SystemExit("unexpected/missing audit artifact paths")
delta = json.loads((root / "source-delta.json").read_text())
for entry in delta["sourceFiles"]:
    check(local(entry["path"]), entry["sha256"])
for entry in delta["canonicalPatches"]:
    check(local(entry["path"]), entry["patchSHA256"])
    check(local("stages/" + entry["stage"] + "/source/" + entry["file"]), entry["afterSHA256"])
overlay = json.loads((root / "compile-overlay.json").read_text())
base = overlay["baseCommit"]
if base != "95ff097efcff6ac0873ae65f96e39af4b62f2241":
    raise SystemExit("unexpected base commit")
seen = {}
def public(rel, expected):
    if (rel, expected) in seen:
        return
    content = subprocess.check_output(["git", "-C", str(repo), "show", f"{base}:{rel}"])
    if digest(content) != expected:
        raise SystemExit("public base SHA mismatch: " + rel)
    seen[(rel, expected)] = True
public(overlay["baseRecipePath"], overlay["baseRecipeSHA256"])
public(overlay["baseLinkRecipePath"], overlay["baseLinkRecipeSHA256"])
public("distribution/renderer-source-1.12.89/stock-source.json", overlay["baseStockManifestSHA256"])
unverified = set()
def ref(entry):
    typ = entry["kind"]
    if typ == "audit-file":
        check(local(entry["path"]), entry["sha256"])
    elif typ == "public-base-file":
        public(entry["path"], entry["sha256"])
    elif typ == "public-base-materialized-engine":
        if args.materialized_engine is None:
            unverified.add(entry["path"])
        else:
            check(args.materialized_engine / entry["path"], entry["sha256"])
    else:
        raise SystemExit("unknown reference type " + typ)
for group in overlay["privateIncludeGroups"].values():
    for entry in group.values():
        ref(entry)
for row in overlay["translationUnits"]:
    check(local("stages/" + row["stage"] + "/source/" + row["source"]), row["effectiveSourceSHA256"])
    for entry in row["vfsOrderedMappings"]:
        ref(entry)
print(f"PASS: {len(indexed)} artifacts; {len(delta['canonicalPatches'])} patch/new-source hashes; "
      f"{len(overlay['translationUnits'])} TU recipes; {len(seen)} public base refs.")
if unverified:
    print(f"{len(unverified)} stock refs require --materialized-engine; not independently checked.")
print("This is provenance and source-byte verification, not a fresh build, output-equivalence, or performance certification.")
