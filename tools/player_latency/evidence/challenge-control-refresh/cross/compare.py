from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parent
def digest(value):return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
seed,base,candidate=[json.loads((root/f'{label}.json').read_text()) for label in ('seed','base','candidate')]
keys=('board','record','checkpoint','native_caption','profile','source_branch','slot_sha256','auto')
assert all(seed[k]==base[k]==candidate[k] for k in keys)
assert base['continued_board']==candidate['continued_board'] and base['continued_board']!=seed['board']
assert len({seed['process_id'],base['loader_process_id'],candidate['loader_process_id']})==3
result={k:digest(seed[k]) for k in keys if k!='slot_sha256'}
result['manual_slot_sha256']=seed['slot_sha256']
result['continued_board']=digest(base['continued_board'])
result['loaded_revision']=seed['board']['revision']
result['continued_revision']=base['continued_board']['revision']
(root/'digests.json').write_text(json.dumps(result,indent=2)+'\n')
