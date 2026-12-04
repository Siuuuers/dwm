from pathlib import Path
import json
p=Path(__file__).resolve().parent
proof=[]
for locale in ['en','ja','ko','zh_CN','zh_HK']:
 rows={}
 for v in ['base','draft']:
  ls=(p/f'{v}-{locale}.log').read_text().splitlines()
  assert not any('SCRIPT ERROR:' in l or l.startswith('ERROR:') for l in ls)
  assert 'Verified original manual slot bytes' in ls
  prefs,=[json.loads(l[12:]) for l in ls if l.startswith('PREFERENCES ')]
  assert prefs==[locale.replace('_','-'),150,'readable',True]
  rs=[json.loads(l[5:]) for l in ls if l.startswith('MODE ')]
  assert len(rs)==10 and {r['key'] for r in rs}=={'slot:1','quick','autosave','slot:7'}
  assert all(r['actions']['load'][0] for r in rs if r['mode']=='load' and r['key'] in ('slot:7','quick','autosave'))
  assert all(r['actions']['save'][0] for r in rs if r['mode']=='save' and r['key']=='autosave')
  rows[v]=[{k:x for k,x in r.items() if k not in ('drawn_us','dispatch_us')} for r in rs]
 assert rows['base']==rows['draft'],locale
 proof.append(dict(locale=locale,matched=len(rows['base']),mode_labels=rows['draft'][0]['mode_labels']))
(p/'proof.json').write_text(json.dumps(proof,ensure_ascii=False,indent=2)+'\n')
