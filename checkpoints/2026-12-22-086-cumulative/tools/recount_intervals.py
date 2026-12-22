"""Recompute published per-arm cells from the sanitized immutable 086 interval CSV."""
from pathlib import Path as P
from collections import defaultdict
from math import ceil,isfinite
import csv,hashlib,json,statistics as s
bench=P(__file__).resolve().parents[1]/'benchmark'
raw=bench/'new-PiP-frame-intervals.csv'
q=json.loads((bench/'086-PiP-qualified.json').read_text())
assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['raw_sanitized_intervals_sha256']
groups=defaultdict(list);draws={}
with raw.open() as f:
 for r in csv.DictReader(f):
  scene,arm,channel,phase=[r[k] for k in ('scene','arm','profile','phase')]
  rule=q['published_cell_statistics'][scene][arm]
  assert rule['profile']==channel and phase in rule['cells']
  t=int(r['current_sim_tick']); x=float(r['wall_ms']); d=int(r['draw_ordinal'])
  assert isfinite(x) and x>0 and d>draws.get((scene,arm),0)
  draws[scene,arm]=d
  if scene=='loaded-AA174':
   lo,hi=next(j['sim'] for j in q['loaded_paired'] if j['phase']==int(phase))
   assert lo<=int(r['previous_sim_tick'])<=t<=hi
  else:
   lo,hi={'still':(610,760),'moving':(842,995)}[phase]
   assert lo<=t<=hi and not r['previous_sim_tick']
  groups[scene,arm,phase].append(x)
n=0
for scene,arms in q['published_cell_statistics'].items():
 for arm,v in arms.items():
  for phase,c in v['cells'].items():
   xx=groups[scene,arm,phase]; n+=1; m=s.mean(xx)
   if scene=='loaded-AA174':
    got=(len(xx),round(m,6),round(1000/m,6),round(sorted(xx)[ceil(.95*len(xx))-1],6),sum(a>50 for a in xx))
    assert got==tuple(c[k] for k in ('samples','mean_ms','FPS','p95_ms','over_50ms')),(scene,arm,phase,got)
   else:
    got=(len(xx),round(m,5),round(1000/m,2),round(s.quantiles(xx,n=100)[94],2))
    assert got==tuple(c[k] for k in ('frames','mean_ms','fps','p95_ms')),(scene,arm,phase,got)
assert n==len(groups)==68
print('All 68 public timing cells independently recomputed from sanitized values. No runtime launch.')
