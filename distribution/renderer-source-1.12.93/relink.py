if not __debug__:raise SystemExit('Run without Python optimizations')
from pathlib import Path as P
import re,os,sys,subprocess as sp,json,hashlib,shutil,argparse,collections
from normalize import normalize
def sha(p):
 with P(p).open('rb')as f:return hashlib.file_digest(f,'sha256').hexdigest()
def pin(f,h):
 if sha(f)!=h:raise ValueError(str(f))
def put(p,d):P(p).write_text(json.dumps(d,indent=2)+'\n')
def j(f):return json.loads(P(f).read_text())
def cmd(a,**kw):return sp.check_output([str(z) for z in a],text=True,**kw).strip()
def split_members(path):
 data=path.read_bytes();assert data[:8]==b'!<arch>\n';pos=8;ret=[]
 while pos<len(data):
  hd=data[pos:pos+60];assert hd[58:]==b'`\n';n=int(hd[48:58]);s=hd[:16].strip().decode();blob=data[pos+60:pos+60+n];pos+=60+n+(n&1)
  if s.startswith('#1/'):
   m=int(s[3:]);s=blob[:m].rstrip(b'\x00').decode();blob=blob[m:]
  if s.startswith('__.SYMDEF'):continue
  ret.append((s,hashlib.sha256(blob).hexdigest()))
 return ret
def dylibs(path):return [s.strip().split(' (compatibility')[0] for s in cmd(['otool','-L',path]).splitlines()[1:]]
def sign(p):
 cmd(['codesign','--force','--sign','-','--identifier','io.github.yeojuny.bar-metal4.scene','--preserve-metadata=entitlements,flags,runtime',p],stderr=sp.STDOUT)
 cmd(['codesign','--verify','--strict',p],stderr=sp.STDOUT)
def buildlink(root,objectdir):
 env={**os.environ,'ZERO_AR_DATE':'1'}
 q={r['name']:dict(ref=r['reference'],obj=r['objectSHA256'])for r in recipe['translationUnits']};outrefs=dict(lib);changes={};ln=root/'link';ln.mkdir(exist_ok=True,parents=True)
 for a in link89['inputs']:
  ix=a['index'];pin(lib[ix],a['releaseSHA256'])
 assert len(lib)==len(link89['inputs'])==592
 print('592 baseline inputs pinned')
 for ref in sorted({r['ref']for r in q.values()}):
  files=[objectdir/(k+'.o')for k,r in q.items() if r['ref']==ref]
  for f in files:pin(f,q[f.name[:-2]]['obj'])
  before=lib[ref]
  if before.suffix=='.a':
   after=ln/before.name;shutil.copyfile(before,after)
   cmd(['ar','-r',after,*files],env=env);cmd(['ranlib',after],env=env)
   a,b=split_members(before),split_members(after)
   assert [n for n,h in a]==[n for n,h in b]
   touched={n for (n,u),(_,v) in zip(a,b)if u!=v}
   assert touched=={x.name for x in files},(touched,{x.name for x in files})
   for f in files:pin(f,dict(b)[f.name])
   print(ref,'members changed',len(touched),'of',len(a))
  else:
   after,=files;assert before.name==after.name
  outrefs[ref]=after;changes[str(ref)]=dict(old=sha(before),new=sha(after),objects={p.name:sha(p) for p in files})
 target=ln/'spring-metal4-scene'
 args=[]
 for z in link89['argv']:
  if z.startswith('@INPUT:'):z=str(outrefs[int(z[7:-1])])
  if z.startswith('-Wl,-rpath,'):continue
  if z=='@LINK_OUTPUT@':z=str(target)
  args.append(z.replace('@NATIVE_SDK@',str(sdk)))
 args[1:1]=['-Wl,-rpath,@loader_path/../lib']
 put(ln/'argv.json',args)
 with (ln/'result.log').open('wb') as f:
  code=sp.run(args,cwd=build,stdout=f,stderr=sp.STDOUT,env=env)
 if code.returncode:print((ln/'result.log').read_text()[-1190:]);raise SystemExit(code.returncode)
 baseline=dylibs(app89/enginefile);subs=[]
 for x in dylibs(target):
  if x not in baseline:
   y,=[v for v in baseline if P(v).name.split('.')[0]==P(x).name.split('.')[0]]
   subs+=['-change',x,y]
 if subs:cmd(['install_name_tool',*subs,target],stderr=sp.STDOUT)
 assert sorted(dylibs(target))==sorted(baseline)
 cmd(['strip','-S','-x',target]);metadata=normalize(target);sign(target)
 assert not re.search(r'/Users/|/opt/homebrew/',cmd(['otool','-l',target]).partition('\n')[2])
 # Test the signed image in its actual directory layout, after the portable loader conversion.
 probe=root/'runtime'/'development';(probe/'bin').mkdir(parents=True,exist_ok=True)
 if not(probe/'lib').exists():cmd(['/bin/cp','-cR',off/'lib',probe/'lib'])
 runtime=probe/'bin'/target.name;shutil.copy2(target,runtime);pin(runtime,sha(target))
 result=sp.run([runtime,'--sync-version'],cwd=ln,stdout=sp.PIPE,stderr=sp.PIPE,text=True)
 if result.returncode:print(result.stderr[:510]);raise SystemExit(2)
 sync=result.stdout.strip();s0=j(off/'manifest.json')['engine']['syncVersion'];assert sync==s0,(sync[-350:],s0)
 print('signed',sha(target),sync)
 put(ln/'link.json',dict(engine=sha(target),base=sha(app89/enginefile),sync=sync,changed=changes,metadata=metadata,validatedRefs=592,unchangedRefs=len(lib)-len(changes),libraries=dylibs(target)))

if __name__=='__main__':
 p=argparse.ArgumentParser()
 for z in ['app89','previous','sdk','refs','build','out']:p.add_argument('--'+z,required=True,type=P)
 a=p.parse_args();app89=a.app89;root=P(__file__).resolve().parent
 recipe=j(root/'compile-recipes.json');pin(a.previous/'link-recipe.json',recipe['baseLinkSHA256'])
 enginefile=P('Contents/Resources/BAR.app/Contents/Resources/native-engines/development/bin/spring-metal4-scene')
 pin(app89/enginefile,j(a.previous/'compile-recipes.json')['cleanEngineSHA256'])
 off=(app89/enginefile).parent.parent;link89=j(a.previous/'link-recipe.json')
 sdk=a.sdk;build=a.build;lib={i:P(z) for i,z in enumerate(j(a.refs))}
 buildlink(a.out,a.out/'objects')
