#!/usr/bin/env python3
"""Materialize public source inputs. Compile an unbundled development build only on explicit request."""
import argparse,hashlib,json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Run Python without -O so all checks are enabled')
D=Path(__file__).resolve().parent
PREV=D.parent/'renderer-source-1.12.89'
def load(p):return json.loads(p.read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def run(*args,**kw):subprocess.run(list(map(str,args)),check=True,**kw)
def materialize(out,sdk):
 m=load(D/'compile-recipes.json')
 for rel,pin in [('compile-recipes.json','baseRecipeSHA256'),('link-recipe.json','baseLinkSHA256'),('stock-source.json','stockSourceHash')]:
  assert sha(PREV/rel)==m[pin]
 for key,h in m['stockInputs'].items():
  assert sha(out/'engine'/key)==h,key
 for f in (D/'files').glob('*/*'):assert sha(f)==f.parent.name
 delta=out/'renderer-95'
 for rel in ('include','overlays','objects','cache'): (delta/rel).mkdir(parents=True)
 mapping={'@ENGINE@':out/'engine','@BUILD@':out/'build','@SDK@':sdk,'@PATCH@':D,'@PREVIOUS@':PREV,'@OUT@':delta,'@USER_ROOT@':Path.home()}
 def path(x):
  for key,val in mapping.items():x=x.replace(key,str(val))
  return x
 def remap(x):
  if type(x)==dict:return {k:remap(v)for k,v in x.items()}
  if type(x)==list:return [remap(v)for v in x]
  return path(x)if type(x)==str else x
 for ident,entries in m['headers'].items():
  for name,p in entries.items():
   dest=delta/'include'/ident/name;assert dest.resolve().is_relative_to(delta)
   dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(Path(path(p)).read_bytes())
 commands={}
 for row in m['translationUnits']:
  name=row['name']
  assert sha(Path(path(row['effective'])))==row['sha256'],name
  overlay=remap(row['overlay'])
  for entry in overlay['roots']:
   f=Path(entry['external-contents']);assert f.is_file()
   if Path(entry['name']).is_relative_to(delta/'virtual'):
    v=Path(entry['name']);v.parent.mkdir(parents=True,exist_ok=True);v.write_bytes(f.read_bytes())
  (delta/'overlays'/(name+'.json')).write_text(json.dumps(overlay,indent=2))
  commands[name]=remap(row['options'])
 (delta/'actual-compile-commands.json').write_text(json.dumps(commands,indent=2))
 print('Verified public inputs and prepared',len(commands),'renderer commands')
 return delta,m,commands
def compile_local(out,delta,m,commands,sdk):
 # A fresh stock/toolchain build has distinct machine-code hashes. This output stays unbundled.
 B=out/'build';L=load(PREV/'link-recipe.json');prior=load(out/'actual-compile-commands.json')
 refs={x['index']:B/x['stockRelativePath'] for x in L['inputs']}
 assert len(refs)==592
 for item in prior.values():
  idx=item['referenceIndex']
  refs[idx]=Path(item['object']) if item['archiveMember'] is None else out/'archives'/refs[idx].name
 assert all(f.is_file() for f in refs.values())
 (delta/'prior-link-inputs.json').write_text(json.dumps([str(refs[i])for i in range(592)],indent=2))
 changes={}
 for row in m['translationUnits']:
  name=row['name'];run(*commands[name],cwd=B)
  obj=delta/'objects'/(name+'.o');assert obj.is_file()
  changes.setdefault(row['reference'],[]).append(obj)
 for idx,objects in sorted(changes.items()):
  old=refs[idx]
  if old.suffix!='.a':
   obj,=objects;assert old.name==obj.name;refs[idx]=obj;continue
  dest=delta/old.name;dest.write_bytes(old.read_bytes())
  def members():return subprocess.check_output(['/usr/bin/ar','-t',dest],text=True).splitlines()
  before=members();assert all(before.count(o.name)==1 for o in objects)
  run('/usr/bin/ar','-r',dest,*objects,env={**os.environ,'ZERO_AR_DATE':'1'})
  run('/usr/bin/ranlib',dest);assert before==members();refs[idx]=dest
 exe=delta/'spring-metal4-scene';args=[]
 for arg in L['argv']:
  if arg.startswith('@INPUT:') and arg.endswith('@'):arg=str(refs[int(arg[7:-1])])
  args.append(arg.replace('@NATIVE_SDK@',str(sdk)).replace('@LINK_OUTPUT@',str(exe)))
 run(*args,cwd=B)
 print('Local development executable',exe)
def main():
 p=argparse.ArgumentParser()
 p.add_argument('output',type=Path);p.add_argument('--execute-build',action='store_true')
 p.add_argument('--native-sdk',type=Path);p.add_argument('--stock-content-root',type=Path)
 p.add_argument('--jobs',type=int,default=3);a=p.parse_args()
 out=a.output.resolve()
 if out.exists() or out.is_relative_to(D.parent.parent):p.error('Choose a fresh working directory outside the archive')
 sdk=a.native_sdk.resolve()if a.native_sdk else Path('@NATIVE_SDK_REQUIRED@')
 args=[sys.executable,'-B',PREV/'reconstruct.py',out]
 if a.execute_build:
  if not(a.native_sdk and a.stock_content_root):p.error('Provide --native-sdk and --stock-content-root')
  args+=['--execute-build','--native-sdk',sdk,'--stock-content-root',a.stock_content_root.resolve(),'--jobs',a.jobs]
 run(*args)
 d,m,c=materialize(out,sdk)
 if a.execute_build:compile_local(out,d,m,c,sdk)
if __name__=='__main__':main()
