#!/usr/bin/env python3
"""Restore exactly pinned upstream source assets, locally, on a build machine."""
# SPDX-License-Identifier: GPL-2.0-or-later
import argparse, collections, hashlib, json, pathlib, tempfile, urllib.request, zipfile
p=argparse.ArgumentParser()
p.add_argument('source_root',type=pathlib.Path)
p.add_argument('--manifest',type=pathlib.Path,default=pathlib.Path(__file__).with_name('source-omitted-assets.json'))
a=p.parse_args(); root=a.source_root.resolve()
rows=json.loads(a.manifest.read_text())
groups=collections.defaultdict(list)
for r in rows:
    if 'repository' in r: groups[r['repository'],r['commit']].append(r)
for (repository,commit),members in groups.items():
    with tempfile.TemporaryDirectory() as td:
        archive=pathlib.Path(td)/'source.zip'
        url=f'https://github.com/{repository}/archive/{commit}.zip'
        print(f'Fetching {repository}@{commit}',flush=True)
        urllib.request.urlretrieve(url,archive)
        with zipfile.ZipFile(archive) as z:
            prefix=repository.split('/')[-1]+'-'+commit+'/'
            for r in members:
                dest=(root/r['path']).resolve()
                if root not in dest.parents: raise ValueError('Unsafe source path')
                data=z.read(prefix+r['upstreamPath'])
                digest=hashlib.sha1(f'blob {len(data)}\0'.encode()+data).hexdigest()
                if digest!=r['gitBlob']: raise ValueError(f'Upstream blob mismatch: {r["path"]}')
                if dest.exists() and dest.read_bytes()!=data: raise ValueError(f'Existing file would be overwritten: {r["path"]}')
                dest.parent.mkdir(parents=True,exist_ok=True)
                dest.write_bytes(data)
                dest.chmod(int(r['mode'][-3:],8))
print('Restored exact upstream asset blobs. Historical comparison screenshots are intentionally excluded.')
