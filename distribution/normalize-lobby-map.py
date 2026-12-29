#!/usr/bin/env python3
"""Normalize the historical temporary path in one debug map in an unsigned staging copy."""
import hashlib,struct,re,json,sys,plistlib
from pathlib import Path
def sha(data):return hashlib.sha256(data).hexdigest()
def entries(node,base=''):
 for label,record in node['files'].items():
  if 'files'in record:yield from entries(record,base+label+'/')
  elif 'offset'in record:yield base+label,record
def integrity(raw,size):
 return dict(algorithm='SHA256',hash=sha(raw),blockSize=size,blocks=[sha(raw[i:i+size])for i in range(0,len(raw),size)]or[sha(b'')])
def normalize(bundle):
 if not __debug__:raise SystemExit('Run without Python optimizations')
 archive=bundle/'Contents/Resources/app.asar';plist=bundle/'Contents/Info.plist'
 data=archive.read_bytes();info=plist.read_bytes()
 _,total,_,length=struct.unpack_from('<4I',data)
 header=data[16:16+length];start=8+total;directory=json.loads(header)
 assert json.dumps(directory,ensure_ascii=False,separators=(',',':')).encode()==header
 old=sha(header);assert plistlib.loads(info)['ElectronAsarIntegrity']['Resources/app.asar']['hash']==old
 path=re.compile(rb'/private/tmp/bar-u7-release\.[A-Za-z0-9]{6}/')
 payload=bytearray(data[start:]);changed=[]
 for filename,row in entries(directory):
  offset=int(row['offset']);end=offset+row['size'];assert end<=len(payload)
  raw=bytes(payload[offset:end]);entry=row['integrity'];size=entry['blockSize']
  assert integrity(raw,size)==entry
  matches=list(path.finditer(raw))
  if not matches:continue
  assert filename.endswith('.js.map') and len(matches)==29
  updated=path.sub(lambda m:b'/build/'.ljust(len(m.group())-1,b'_')+b'/',raw)
  assert len(updated)==len(raw)
  before=json.loads(raw);after=json.loads(updated)
  assert before['mappings']==after['mappings']and before['sources']==after['sources']
  assert all(before[k]==after[k]for k in before if k!='sourcesContent')
  row['integrity']=integrity(updated,size);payload[offset:end]=updated;changed.append(filename)
 assert len(changed)==1 and not path.search(payload)
 new=json.dumps(directory,ensure_ascii=False,separators=(',',':')).encode()
 assert len(new)==length
 assert info.count(old.encode())==1
 current=info.replace(old.encode(),sha(new).encode())
 assert plistlib.loads(current)['ElectronAsarIntegrity']['Resources/app.asar']['hash']==sha(new)
 archive.write_bytes(data[:16]+new+data[16+length:start]+payload);plist.write_bytes(current)
 print('Normalized one renderer source map. Re-sign the staging application after all packaging changes.')
if __name__=='__main__':normalize(Path(sys.argv[1]))
