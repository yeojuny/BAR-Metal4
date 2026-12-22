#!/usr/bin/env python3
"""Read-only verifier: python3 tools/verify_sources.py /path/to/applied/source."""
from pathlib import Path
import argparse,hashlib,json
a=argparse.ArgumentParser();a.add_argument('root',type=Path);q=a.parse_args()
manifest=json.loads((Path(__file__).resolve().parents[1]/'source/BUILD-MANIFEST.json').read_text())
bad=[]
for f in manifest['files']:
 p=q.root/f['path']
 if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=f['leaf_checkpoint_sha256']:
  bad.append(f['path'])
if bad:
 for p in bad:print('MISSING OR DIFFERENT',p)
 raise SystemExit(1)
print(f"Verified {len(manifest['files'])} exact checkpoint source inputs.")
