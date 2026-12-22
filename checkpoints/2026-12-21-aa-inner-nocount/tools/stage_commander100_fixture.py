#!/usr/bin/env python3
"""Recreate the Commander100 test-only package from intact official .87 resources."""
import argparse,gzip,hashlib,json,shutil,zlib
from pathlib import Path
root=Path(__file__).resolve().parents[1]
m=json.loads((root/'source/BUILD-MANIFEST.json').read_text())['fixed_ATH_fixture']
p=argparse.ArgumentParser();p.add_argument('stock_package',type=Path)
p.add_argument('--existing-pool',type=Path);p.add_argument('--existing-engine-base',type=Path);p.add_argument('--existing-map',type=Path)
p.add_argument('--out',type=Path);p.add_argument('--verify-only',action='store_true')
a=p.parse_args()
def sha(b):return hashlib.sha256(b).hexdigest()
b=a.stock_package.read_bytes();assert sha(b)==m['base_game_package_sha256'],'wrong original game package'
b=gzip.decompress(b);items={};i=0
while i<len(b):
 k=b[i];i+=1;key=b[i:i+k];i+=k;assert key not in items,k;items[key]=b[i:i+24];i+=24
assert i==len(b) and len(items)==m['fixture_archive_members']-1
script=(root/'benchmark/fixture/zzz_cost_attribution.lua').read_bytes()
assert m['widget_sha256']==sha(script)
path=m['extra_authored_widget_relative_path'].encode();md=hashlib.md5(script).digest()
assert path not in items
items[path]=md+zlib.crc32(script).to_bytes(4,'big')+len(script).to_bytes(4,'big')
data=b''.join(bytes([len(k)])+k+v for k,v in sorted(items.items()))
# Gzip level 6/mtime 0 matches the reproducible historical recipe.
# Python's gzip.GzipFile sets OS=255; older gzip.compress can choose OS=3.
image=gzip.compress(data,compresslevel=6,mtime=0)
if image[9]!=255:image=image[:9]+bytes([255])+image[10:]
assert sha(image)==m['fixture_package_sha256'],'fixture compressor/asset mismatch; do not benchmark with a different fixture'
print('Verified exact historical local QA package SHA-256:',sha(image))
if a.verify_only:raise SystemExit
assert all((a.existing_pool,a.existing_engine_base,a.existing_map,a.out))
assert a.existing_pool.is_dir() and a.existing_engine_base.is_dir() and a.existing_map.is_file()
assert hashlib.file_digest(a.existing_map.open('rb'),'sha256').hexdigest()==m['map_sha256'],'map SHA mismatch'
q=a.out.resolve();q.mkdir(parents=True,exist_ok=False)
(q/'packages').mkdir();(q/'maps').mkdir();(q/'pool').mkdir()
(q/'base').symlink_to(a.existing_engine_base.resolve());(q/'maps'/a.existing_map.name).symlink_to(a.existing_map.resolve())
(q/'packages'/'9109531fdd1d2b9405f15bc0c3a6416c.sdp').write_bytes(image)
he=md.hex();branch=he[:2];entry=he[2:]+'.gz'
for s in a.existing_pool.iterdir():
 dest=q/'pool'/s.name
 if s.name==branch:
  dest.mkdir()
  for f in s.iterdir():
   if f.name!=entry:(dest/f.name).symlink_to(f.resolve())
 else:dest.symlink_to(s.resolve())
b=q/'pool'/branch;b.mkdir(exist_ok=True)
assert not (b/entry).exists()
(b/entry).write_bytes(gzip.compress(script,compresslevel=6,mtime=0))
for k,e in items.items():
 d=e[:16].hex();assert (q/'pool'/d[:2]/(d[2:]+'.gz')).is_file(),k
shutil.copyfile(root/'benchmark/fixture/Commander100-start-script.txt',q/'Commander100-start-script.txt')
print('Created isolated fixture without changing its input archives.')
