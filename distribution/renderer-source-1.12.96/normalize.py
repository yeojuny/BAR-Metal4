"""Before local signing, canonicalize only build-root metadata from the reused compiler objects."""
import hashlib,re,subprocess as sp
from pathlib import Path
def _normalize_stock(p):
 p=Path(p);layout=sp.check_output(['otool','-l',str(p)],text=True)
 sections={n:(int(o),int(s,16)) for n,s,o in re.findall(r'sectname (\S+).*?\n +size (0x\w+)\n +offset (\d+)',layout,re.S)}
 def section(b,k):
  pos,size=sections[k];return b[pos:pos+size]
 a=p.read_bytes();text=section(a,'__text');ss=section(a,'__cstring');start,length=sections['__cstring']
 # Only a direct compiler filename, or a location in a compiler-generated lambda name.
 rx=re.compile(rb'(?:/Users/[^/\x00]+|/build)/[^/\x00]+/[^/\x00]+/(?=stock-source/)')
 items=list(rx.finditer(ss))
 assert len(items)>0
 for match in items:
  i=match.start()
  assert i==0 or ss[i-1:i]==b'\x00' or ss[i-10:i]==b'lambda at ',i
 pattern=b'/build/renderer/source-1.12.89/'
 def redact(m):
  assert len(m.group())>len(pattern)+10
  return pattern+b'macos-arm64'.ljust(len(m.group())-len(pattern)-1,b'_')+b'/'
 out=rx.sub(redact,ss)
 assert len(out)==len(ss)
 b=a[:start]+out+a[start+length:]
 assert len(a)==len(b) and section(b,'__text')==text
 assert b'/Users/' not in b and not rx.search(b[start:start+length])
 # Stable, content-derived build UUID before the final local signature.
 import struct,uuid
 assert struct.unpack_from('<I',b)[0]==0xfeedfacf
 offset=32;ids=[];ends=[]
 for _ in range(struct.unpack_from('<I',b,16)[0]):
  op,n=struct.unpack_from('<II',b,offset)
  if op==0x1b:ids.append(offset+8)
  if op==0x1d:ends.append(struct.unpack_from('<I',b,offset+8)[0])
  offset+=n
 loc,=ids;end,=ends
 assert loc+16<end<=len(b)
 raw=bytearray(hashlib.sha256(b[:loc]+bytes(16)+b[loc+16:end]).digest()[:16])
 raw[6]=(raw[6]&15)|128;raw[8]=(raw[8]&63)|128
 b=b[:loc]+bytes(raw)+b[loc+16:]
 assert section(b,'__text')==text
 p.write_bytes(b)
 return dict(buildUUID=str(uuid.UUID(bytes=bytes(raw))),replacedCompilerPathPrefixes=len(items),textSHA256=hashlib.sha256(text).hexdigest(),codeIdenticalAcrossPathNormalization=True)


def normalize(p):
 # The added specular translation unit may retain its absolute compiler filename.
 p=Path(p);a=p.read_bytes();layout=sp.check_output(['otool','-l',str(p)],text=True)
 sections={n:(int(o),int(z,16)) for n,z,o in re.findall(r'sectname (\S+).*?\n +size (0x\w+)\n +offset (\d+)',layout,re.S)}
 start,size=sections['__cstring'];tp,ts=sections['__text'];ss=a[start:start+size]
 # Constrain to an entire NUL-delimited filename, not any substring.
 matches=[v for v in ss.split(bytes(1)) if v.startswith(b'/') and v.endswith(b'/CubeMapHandler.cpp') and b'/stock-source/' not in v]
 assert len(matches)==1
 private,=matches;assert a.count(private)==1
 prefix=b'/build/renderer/local-specular93/';suffix=b'/CubeMapHandler.cpp'
 canonical=prefix+b'macos-arm64'.ljust(len(private)-len(prefix)-len(suffix),b'_')+suffix
 assert len(canonical)==len(private)
 b=a.replace(private,canonical);assert b[tp:tp+ts]==a[tp:tp+ts];p.write_bytes(b)
 return _normalize_stock(p)
