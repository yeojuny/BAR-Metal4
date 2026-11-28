#!/usr/bin/env python3
"""Apply the pinned cumulative patch and assemble an isolated, verified Rapid game."""
import argparse
import gzip
import hashlib
import json
import shutil
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent


def check(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def pool_path(root, digest):
    return root / "pool" / digest[:2] / (digest[2:] + ".gz")


def entry(data):
    return (hashlib.md5(data).hexdigest(), zlib.crc32(data), len(data))


def checksum_index(records):
    h = hashlib.md5()
    for name, (digest, _, _) in records.items():
        h.update(hashlib.md5(name.encode()).digest() + bytes.fromhex(digest))
    return h.hexdigest()


def load_index(root, ident, expected_sha):
    packed = (root / "packages" / (ident + ".sdp")).read_bytes()
    check(sha(packed) == expected_sha, "Unexpected Rapid index bytes")
    data = gzip.decompress(packed)
    pos = 0
    records = {}
    while pos < len(data):
        end = pos + 1 + data[pos]
        name = data[pos + 1:end].decode()
        check(name not in records, "Duplicate Rapid member")
        check(not name.startswith("/") and ".." not in Path(name).parts, "Unsafe Rapid member")
        records[name] = (data[end:end + 16].hex(), *struct.unpack(">II", data[end + 16:end + 24]))
        pos = end + 24
    check(pos == len(data) and checksum_index(records) == ident, "Invalid Rapid index")
    return records


def packed_bytes(data):
    # Match the deterministic .04 macOS gzip header, independently of the Python host OS.
    packed = gzip.compress(data, compresslevel=9, mtime=0)
    return packed[:9] + b"\x13" + packed[10:]


def encode_index(records):
    body = bytearray()
    for name, (digest, crc, size) in records.items():
        encoded = name.encode()
        body += bytes([len(encoded)]) + encoded + bytes.fromhex(digest) + struct.pack(">II", crc, size)
    return packed_bytes(body)


def build(original, destination, copy=False):
    original, destination = original.resolve(), destination.resolve()
    check(not destination.exists() and not destination.is_relative_to(original),
          "Choose a new private game directory outside the source pool")
    pins = json.loads((HERE / "pins.json").read_text())
    before = load_index(original, pins["source_sdp"], pins["source_sdp_sha256"])
    members = pins["changed_members"]
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as tmp:
        tree = Path(tmp) / "tree"
        tree.mkdir()
        # Materialize only the original changed files (not the entire game).
        for name, pin in members.items():
            if name not in before:
                check(pin["source_sha256"] is None, "Missing original member: " + name)
                continue
            data = gzip.decompress(pool_path(original, before[name][0]).read_bytes())
            check(entry(data) == before[name] and sha(data) == pin["source_sha256"],
                  "Incorrect original member: " + name)
            target = tree / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        # The cumulative patch is applied in isolation, even if the output path is in a Git worktree.
        # --no-index treats the temporary tree as ordinary files.
        patch = str(HERE / "content.patch")
        subprocess.run(["git", "apply", "--no-index", "--check", patch], cwd=tree, check=True)
        subprocess.run(["git", "apply", "--no-index", patch], cwd=tree, check=True)
        actual = {p.relative_to(tree).as_posix() for p in tree.rglob("*") if p.is_file()}
        check(actual == members.keys(), "Patched member list differs from pins")
        after = before.copy()
        blobs = {}
        for name, pin in members.items():
            data = (tree / name).read_bytes()
            rec = entry(data)
            check(sha(data) == pin["candidate_sha256"] and rec[0] == pin["candidate_pool_md5"],
                  "Patched member differs from pins: " + name)
            after[name] = rec
            blobs[rec[0]] = data
        after = dict(sorted(after.items()))
        check(len(after) == pins["files"] and len(after.keys() - before.keys()) == pins["added"] and
              {n for n in after if after[n] != before.get(n)} == members.keys(),
              "Unexpected content delta")
        ident = checksum_index(after)
        encoded = encode_index(after)
        check(ident == pins["candidate_sdp"] and sha(encoded) == pins["candidate_sdp_sha256"],
              "Repacked index differs from pins; use Python 3.12.4 with zlib 1.2.13")
        out = Path(tmp) / "game"
        (out / "packages").mkdir(parents=True)
        (out / "packages" / (ident + ".sdp")).write_bytes(encoded)
        for digest in {record[0] for record in after.values()}:
            target = pool_path(out, digest)
            target.parent.mkdir(parents=True, exist_ok=True)
            if digest in blobs:
                target.write_bytes(packed_bytes(blobs[digest]))
            else:
                source = pool_path(original, digest)
                check(source.is_file(), "Missing original pool object: " + digest)
                if copy:
                    shutil.copyfile(source, target)
                else:
                    target.symlink_to(source)
        check(load_index(out, ident, pins["candidate_sdp_sha256"]) == after,
              "Repacked index verification failed")
        out.rename(destination)
    print(pins["game"], ident, destination)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("original_assets", type=Path)
    p.add_argument("new_private_game_root", type=Path)
    p.add_argument("--copy", action="store_true", help="Copy unchanged pool objects instead of symlinking")
    args = p.parse_args()
    build(args.original_assets, args.new_private_game_root, args.copy)
