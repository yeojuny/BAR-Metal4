from pathlib import Path
import gzip, hashlib, struct, binascii, json, re, shutil, subprocess as sp, sys
D=Path(__file__).resolve().parent
BASE=D.parent/'release-1.11.81-packaging/QA-cac3e291376c/BAR Metal4.app'
RES=Path('Contents/Resources')
EP=Path('BAR.app/Contents/Resources/native-engines/development')
FIX=D/'runtime-fixed/bin/spring-metal4-scene'
Q=D/'release-prep'
F=Q/'files'
OLD='c01da4fc5d8da54d49fed89168cac647'
OLDVER='test-31691-a617033-native220-official-logfix07-jammer9794-widgetlibs01-optionalai-start01'
NEWVER=OLDVER+'-raptor-fix01'
RAPID=EP/'data/rapid/repos-cdn.beyondallreason.dev/byar/versions.gz'
def sha(b):return hashlib.sha256(b).hexdigest()
def w(rel,b):
 p=F/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
def parse(raw):
 i=0;entries={}
 while i<len(raw):
  n=raw[i]; name=raw[i+1:i+1+n]; rec=raw[i+1+n:i+25+n]; i+=25+n
  assert n and len(rec)==24 and name not in entries
  entries[name]=rec
 assert i==len(raw)
 return entries
def mk():
 Q.mkdir(); F.mkdir()
 p=BASE/RES/'pinned-content-delta/assets'; sd=p/'packages'/f'{OLD}.sdp'
 orig=sd.read_bytes()
 assert sha(orig)=='5ac794a004a8d3a60fd5a5455515c018828d1c29c5ecd2fbcb3bce948b50ea36'
 table=parse(gzip.decompress(orig))
 key=b'luarules/gadgets/gfx_raptor_scum_gl4.lua'
 assert table[key][:16]==hashlib.md5((D/'scum-original.lua').read_bytes()).digest()
 mkey=b'modinfo.lua'; x=table[mkey][:16].hex()
 body=gzip.decompress((p/'pool'/x[:2]/(x[2:]+'.gz')).read_bytes())
 assert hashlib.md5(body).hexdigest()==x and body.count(OLDVER.encode())==1
 newmod=body.replace(OLDVER.encode(),NEWVER.encode())
 newfiles={key:(D/'scum-candidate.lua').read_bytes(),mkey:newmod}
 code=Path('raptor-content-delta')
 dig=hashlib.md5()
 revised=[]
 closure={}
 for name,record in table.items():
  if name in newfiles:
   o=newfiles[name]; obj=hashlib.md5(o).digest(); keyhash=obj.hex()
   crc=binascii.crc32(o)
   packed=gzip.compress(o,mtime=0)
   path=Path('pool')/keyhash[:2]/(keyhash[2:]+'.gz')
   w(code/path,packed); closure[str(path)]={'sha256':sha(packed),'raw_md5':keyhash,'crc32':crc,'size':len(o),'member':name.decode()}
   record=obj+struct.pack('>II',crc,len(o))
  dig.update(hashlib.md5(name).digest()+record[:16]);revised.append(bytes([len(name)])+name+record)
 ident=dig.hexdigest()
 sdp=gzip.compress(b''.join(revised),mtime=0)
 pkg=Path('packages')/(ident+'.sdp')
 w(code/pkg,sdp)
 manifest={'baselineSDP':OLD,'targetSDP':ident,'targetSHA256':sha(sdp),'baseSHA256':sha(orig),'entryCount':len(table),'files':closure}
 payload=json.dumps(manifest,sort_keys=True,indent=2).encode()+b'\n'
 w(code/'MANIFEST.json',payload)
 sdpins=sha(payload)
 data=gzip.decompress((BASE/RES/RAPID).read_bytes())
 assert data.count(OLD.encode())==1
 row=f'byar:metal4-1.11.82-raptor-fix01,{ident},,Beyond All Reason {NEWVER}\n'.encode()
 w(RAPID,gzip.compress(data+row,mtime=0))
 cfg=json.loads((BASE/RES/'lobby-config.json').read_bytes());assert cfg['latestGameVersion']=='Beyond All Reason '+OLDVER
 cfg['latestGameVersion']='Beyond All Reason '+NEWVER
 w(Path('lobby-config.json'),(json.dumps(cfg,indent=2)+'\n').encode())
 print(ident,sha(sdp),sdpins)
if __name__=='__main__':mk()
