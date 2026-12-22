#!/usr/bin/env python3
"""Read-only comparison with the frozen Commander100 baseline; no file writes."""
import argparse,csv,json,math,statistics as st
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('candidate',type=Path,help='CSV with mode,selection,arm,phase,source_sim,wall_ms, plus rig/pin manifest')
p.add_argument('--run-manifest',required=True,type=Path,help='Successful, independently qualified equal-condition run manifest')
args=p.parse_args()
root=Path(__file__).resolve().parents[1]
ref=json.loads((root/'benchmark/COMMANDER100-BASELINE.json').read_text())
claimed=json.loads(args.run_manifest.read_text())
assert claimed['rig_signature']==ref['rig_signature'],'different rig/profile/fixture: not a historical comparison'
assert claimed['all_states_camera_motion_fullscreen_validated'] is True
baseline={('Basic','selected'):98.56,('Basic','unselected'):107.96,('PiP','selected'):93.77,('PiP','unselected'):107.25}
assert ref['historical_fps']=={m+'_'+s:f for (m,s),f in baseline.items()}
current={}
with args.candidate.open() as f:
 for row in csv.DictReader(f):
  m,s=row['mode'],row['selection'];phase=row['phase'];frame=int(row['source_sim']);dt=float(row['wall_ms'])
  assert (m,s) in baseline and math.isfinite(dt) and dt>0
  assert phase in {'FULLS_A','FULLS_B'} if s=='selected' else phase in {'FULLU_A','FULLU_B'}
  starts={'FULLS_A':360,'FULLU_A':470,'FULLU_B':580,'FULLS_B':690}
  assert 26<=frame-starts[phase]<=84
  current.setdefault((m,s),{}).setdefault(row['arm'],[]).append(dt)
assert set(current)==set(baseline)
full=True
print('mode,selection,historical_fps,baseline_candidate_fps,new_fps_samples,new_p95_ms,all_new_meet_historical')
for (m,s),ath in baseline.items():
 seq=[]
 assert len(current[m,s])>=2
 for key,ms in sorted(current[m,s].items()):
  assert len(ms)>170
  seq.append((round(1000/st.mean(ms),2),round(st.quantiles(ms,n=100)[94],2)))
 meets=all(o[0]>=ath for o in seq);full&=meets
 old=ref['states'][m+'_'+s]['candidate_fps']
 print(f'{m},{s},{ath},{"/".join(map(str,old))},{"/".join(str(o[0]) for o in seq)},{"/".join(str(o[1]) for o in seq)},{meets}')
print('Historical threshold met on repeated samples for every cell:',full)
print('Use repeated same-condition evidence. Low-load noise is recorded separately; this checker never changes the baseline.')
