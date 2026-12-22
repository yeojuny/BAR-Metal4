"""Read-only verification of a prepared cumulative BAR Metal4 source checkout."""
from pathlib import Path as P
import argparse,hashlib,json
args=argparse.ArgumentParser();args.add_argument('checkout',type=P);args.add_argument('--state',choices=('stable','prior','candidate'),default='candidate');a=args.parse_args()
here=P(__file__).resolve().parents[1]
m=json.loads((here/'source/BUILD-MANIFEST.json').read_text())
col={'stable':'official_stable_sha256','prior':'prior_c371_sha256','candidate':'candidate_sha256'}[a.state]
for row in m['file_manifest']:
 path=P(row['path'])
 assert not path.is_absolute() and '..' not in path.parts
 p=a.checkout/path
 if row[col] is None:
  assert not p.exists(),p
 else:
  assert p.is_file() and hashlib.sha256(p.read_bytes()).hexdigest()==row[col],p
print(f"{a.state}: verified exact byte hashes of all {len(m['file_manifest'])} incremental engine source paths")
