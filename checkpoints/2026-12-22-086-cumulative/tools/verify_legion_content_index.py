"""Recreate the content index in memory without adding game files or starting the game."""
from pathlib import Path as P
import argparse,gzip,hashlib,json,struct,zlib
p=argparse.ArgumentParser()
p.add_argument('--stock-package',type=P,required=True,help='exact already-owned official archive index .sdp')
p.add_argument('--pool',type=P,required=True,help='already-present corresponding official pool, read only')
a=p.parse_args()
fixture=P(__file__).resolve().parents[1]/'benchmark/fixtures'
refs=json.loads((fixture/'INPUTS.json').read_text())['loaded_AA174']
H=lambda b:hashlib.sha256(b).hexdigest()
stock=a.stock_package.read_bytes()
assert H(stock)==refs['stock_package_sha256'],'wrong official content revision'
raw=gzip.decompress(stock);i=0; table={}
while i<len(raw):
 n=raw[i];i+=1; assert n
 k=raw[i:i+n];i+=n;assert len(k)==n and k not in table
 table[k]=raw[i:i+24];i+=24
assert i==len(raw) and len(table)==18612
def rec(payload):return hashlib.md5(payload).digest()+struct.pack('>II',zlib.crc32(payload),len(payload))
original=dict(table)
def read(k):
 q=original[k][:16].hex()
 b=gzip.decompress((a.pool/q[:2]/(q[2:]+'.gz')).read_bytes())
 assert rec(b)==original[k]
 return b
old=refs['game_version_token_from'].encode();new=refs['game_version_token_to'].encode()
mod=read(b'modinfo.lua');assert mod.count(old)==1
table[b'modinfo.lua']=rec(mod.replace(old,new))
added={
 b'luarules/configs/equal400sync.lua':'Legion400-Scene.lua',
 b'luaui/widgets/zzz_local_mixed200_attribution.lua':'Legion400-UI.lua',
 b'luarules/gadgets/qa_equal400_sync.lua':'Legion400-Synced.lua'
}
for k,v in added.items():
 assert k not in table
 payload=(fixture/v).read_bytes()
 assert H(payload)==refs['script_files'][v]
 table[k]=rec(payload)
listing=b''.join(bytes([len(k)])+k+x for k,x in sorted(table.items()))
archive=gzip.compress(listing,mtime=0)
assert len(table)==18615 and sum(k in table and table[k]==v for k,v in original.items())==18611
assert hashlib.md5(listing).hexdigest()+'.sdp'==refs['fixture_package_filename']
assert H((fixture/'Legion400-start.txt').read_bytes())==refs['start_script_sha256']
# Python/zlib Gzip header encodings can differ even when raw index bytes are exactly identical.
print('Exact raw content-index name and original entries verified; gzip byte hash',H(archive),
      'matches historical compressed index:',H(archive)==refs['fixture_package_sha256'])
print('No content, install or cache written; gameplay not launched.')
