"""Bind a signed engine to its manifest; verify again after ZIP extraction.

Usage: python3 distribution/finalize-native-macos-package.py APP VERSION [--verify]
Run after all native executable transformations and signing. Never sign or
modify the engine again after this step. Verify the app extracted from the exact
distribution ZIP before publishing it. The launcher continues to enforce SHA-256.
"""
import hashlib,json,os,plistlib,re,subprocess,sys,tempfile
from pathlib import Path
app=Path(sys.argv[1]).resolve(strict=True)
version=sys.argv[2]
assert re.fullmatch(r'1\.12\.\d+',version)
lobby=app/'Contents/Resources/BAR.app'
root=lobby/'Contents/Resources/native-engines/development'
p=root/'manifest.json'
def digest(p):return hashlib.file_digest(p.open('rb'),'sha256').hexdigest()
def engines(p):
 m=json.loads(p.read_text()); e=m['engine']
 b=(root/e['binary']).resolve(strict=True)
 assert b.is_relative_to(root) and os.access(b,os.X_OK)
 return m,e,b
def sign(app):
 subprocess.run(['codesign','--force','--sign','-','--preserve-metadata=identifier,entitlements,flags,runtime',app],check=True)
if '--verify' not in sys.argv:
 m,e,b=engines(p)
 subprocess.run(['codesign','--verify','--strict',b],check=True)
 assert subprocess.check_output([b,'--sync-version'],text=True,timeout=20).strip()==e['syncVersion']
 e['sha256']=digest(b)
 e['releaseVersion']=version
 p.write_text(json.dumps(m,ensure_ascii=False,indent=2)+'\n')
 info=app/'Contents/Info.plist'
 with info.open('rb') as f: outer=plistlib.load(f)
 outer.update(CFBundleShortVersionString=version,CFBundleVersion=version.replace('.',''))
 with info.open('wb') as f:plistlib.dump(outer,f,sort_keys=False)
 sign(lobby)
 sign(app)
m,e,b=engines(p)
if digest(b)!=e['sha256']:
 raise SystemExit('Packaged engine SHA-256 is stale: finalize after the last engine modification/signature, then rebuild the ZIP.')
assert e['releaseVersion']==version
assert plistlib.loads((app/'Contents/Info.plist').read_bytes())['CFBundleVersion']==version.replace('.','')
assert plistlib.loads((app/'Contents/Info.plist').read_bytes())['CFBundleShortVersionString']==version
assert subprocess.check_output([b,'--sync-version'],text=True,timeout=20).strip()==e['syncVersion']
subprocess.run(['codesign','--verify','--deep','--strict',app],check=True)
print('READY',version,e['sha256'],e['syncVersion'])
