#!/usr/bin/env python3
"""Materialize the exact stock source baseline and per-TU historical overlay recipes.
Defaults to preparation only. --execute-build explicitly invokes local compiler and CMake.
No game launch, system setting, installed application or release is modified.
"""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess
H=Path(__file__).resolve().parent; RELEASE=H.parent.parent
sha=lambda b:hashlib.sha256(b).hexdigest()
def read(p):return json.loads(p.read_text())
def write(p,b):p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
def exact(p,h):
 b=p.read_bytes();assert sha(b)==h,(p,h,sha(b));return b
def run(a,**kw):subprocess.run([str(x) for x in a],check=True,**kw)
p=argparse.ArgumentParser();p.add_argument('output',type=Path,help='fresh output directory, outside the released source tree');p.add_argument('--native-sdk',type=Path,required=False,help='external native dependency SDK prefix');p.add_argument('--stock-content-root',type=Path,help='original stock engine asset root containing omitted non-source content, independently supplied; required for --execute-build');p.add_argument('--execute-build',action='store_true',help='configure/build a fresh stock engine and compile/relink actual changed objects');p.add_argument('--jobs',default=8,type=int);a=p.parse_args()
O=a.output.resolve();assert not O.exists() and not O.is_relative_to(RELEASE),O
EN=O/'engine';B=O/'build';V=O/'overlays'; OBJ=O/'objects'; O.mkdir(parents=True)
S=read(H/'stock-source.json');M=read(H/'compile-recipes.json');assert sha((H/'stock-source.json').read_bytes())==M['stockSourceManifestSHA256']
assert M['compileClosureStatus']=='complete',M['compileClosureStatus']
for name,desc in S['stockSourceFiles'].items():
 q=(H/desc['override']) if 'override' in desc else RELEASE/'engine'/name
 try:b=exact(q,desc['sha256'])
 except AssertionError:
  # Git's checkout filters can change newline bytes. Recover the exact tracked release blob,
  # only if this is a Git checkout and the blob matches the signed source manifest.
  assert 'override' not in desc
  b=subprocess.check_output(['git','-C',str(RELEASE),'show',S['basedOnOfficialSourceCommit']+':engine/'+name]);assert sha(b)==desc['sha256'],name
 write(EN/name,b)
 # Preserve executable source-script mode from the base tree where applicable.
 src=RELEASE/'engine'/name
 if src.exists() and src.stat().st_mode&0o111:(EN/name).chmod(0o755)
for ident,rows in M['privateIncludeDirectories'].items():
 for name,h in rows.items():exact(H/'include'/ident/name,h)
for name,desc in S['generated'].items():exact(H/desc['file'],desc['sha256'])
R={}; sdk=a.native_sdk.resolve() if a.native_sdk else Path('@NATIVE_SDK_REQUIRED@')
for row in M['translationUnits']:
 v=V/(row['id'].replace('/','__')+'.json');o=OBJ/row['id']/Path(row['source']).name
 o=o.with_name(o.name+'.o');o.parent.mkdir(parents=True,exist_ok=True)
 desc=row['effectiveSource'];exact(H/desc['file'],desc['sha256'])
 maps=[]
 for m in row['vfs']['mappings']:
  exact(H/m['file'],m['sha256']);maps.append({'type':'file','name':str(EN/m['virtual']),'external-contents':str(H/m['file'])})
 if maps:
  overlay={'version':0,'roots':maps}; external=row['vfs']['useExternalNames']
  if isinstance(external,bool):overlay['use-external-names']=external
  else:assert external=='default',external
  write(v,(json.dumps(overlay,indent=2)+'\n').encode())
 repl={'@ENGINE_ROOT@':str(EN),'@BUILD_ROOT@':str(B),'@SOURCE_CLOSURE@':str(H),'@VFS_OVERLAY@':str(v),'@OBJECT@':str(o),'@NATIVE_SDK@':str(sdk)}
 argv=[]
 for arg in row['argv']:
  for old,new in repl.items():arg=arg.replace(old,new)
  argv.append(arg)
 R[row['id']]={'argv':argv,'object':str(o),'referenceIndex':row.get('referenceIndex',574),'archiveMember':row.get('archiveMember',Path(row['source']).name+'.o') if row['group']!='direct' else None}
write(O/'actual-compile-commands.json',(json.dumps(R,indent=2)+'\n').encode())
L=read(H/'link-recipe.json')
assert len(L['inputs'])==592
print(f'Prepared and verified {len(S["stockSourceFiles"])} stock files and {len(R)} exact changed-source compile recipes. No compiler has run.')
if not a.execute_build:raise SystemExit(0)
assert a.native_sdk and a.native_sdk.is_dir(),'Set the separately prepared dev SDK prefix.'
assert a.stock_content_root and a.stock_content_root.is_dir(),'CMake basecontent depends on original stock binary assets. Supply the exact independently obtained original stock engine asset directory.'
for name,desc in S['externalOriginalStockContent'].items():
 b=exact(a.stock_content_root/name,desc['sha256']);assert len(b)==desc['bytes'];write(EN/name,b)
assert 1<=a.jobs<=32
# Same recorded original configure features. No downloaded content or app process is started by this script.
env={**os.environ,'PKG_CONFIG_PATH':str(sdk/'lib/pkgconfig')+':/opt/homebrew/lib/pkgconfig'}
run(['/opt/homebrew/bin/cmake','-S',EN,'-B',B,'-G','Ninja','-DCMAKE_BUILD_TYPE=RelWithDebInfo','-DCMAKE_EXPORT_COMPILE_COMMANDS=ON','-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_SYSROOT:PATH=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk','-DBUILD_TESTING=ON','-DCMAKE_PREFIX_PATH='+str(sdk)+';/opt/homebrew','-DBUILD_spring-metal4-scene=ON','-DBUILD_METAL4_WINDOW_SURFACE=ON','-DRECOIL_USE_SDL3=ON','-DBUILD_TESTS=OFF','-DLTO=OFF','-DLIBUNWIND_INCLUDE_DIR:PATH=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/include','-DLIBUNWIND_LIBRARY:FILEPATH=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/lib/system/libunwind.tbd'],env=env)
# Preserve original generated source header bytes rather than inventing a new synchronization label.
for name,desc in S['generated'].items():write(B/name,exact(H/desc['file'],desc['sha256']))
run(['/opt/homebrew/bin/ninja','-C',B,'-j',str(a.jobs),'engine-metal4-scene'],env=env)
for ident,row in R.items():run(row['argv'],cwd=B,env=env)
# Original stock archive order is preserved, replacing only known member names from this release.
A={}
for idx in {v['referenceIndex'] for v in R.values() if v['archiveMember'] is not None}:
 ref=L['inputs'][idx];orig=B/ref['stockRelativePath'];dest=O/'archives'/orig.name;dest.parent.mkdir(exist_ok=True);shutil.copyfile(orig,dest)
 old=subprocess.check_output(['/usr/bin/ar','-t',dest],text=True).splitlines()
 for rec in R.values():
  if rec['referenceIndex']==idx and rec['archiveMember'] is not None:
   assert old.count(rec['archiveMember'])==1 and Path(rec['object']).name==rec['archiveMember'],rec
   run(['/usr/bin/ar','-r',dest,rec['object']]);
 run(['/usr/bin/ranlib',dest]);assert subprocess.check_output(['/usr/bin/ar','-t',dest],text=True).splitlines()==old
 A[idx]=dest
objects={v['referenceIndex']:v['object'] for v in R.values() if v['archiveMember'] is None}
args=[]
for arg in L['argv']:
 if arg.startswith('@INPUT:') and arg.endswith('@'):
  idx=int(arg[7:-1]);ref=L['inputs'][idx];arg=str(A.get(idx,objects.get(idx,B/ref['stockRelativePath'])))
 else:arg=arg.replace('@NATIVE_SDK@',str(sdk)).replace('@LINK_OUTPUT@',str(O/'spring-metal4-scene'))
 args.append(arg)
run(args,cwd=B,env=env)
print('Source rebuild completed to unbundled executable:',O/'spring-metal4-scene')
print('This is not a bit-identical binary or packaged app certification. See README.md for packaging and dependency notes.')
