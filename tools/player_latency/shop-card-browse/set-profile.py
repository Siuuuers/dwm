import json,sys,os
from pathlib import Path
for name in ('profile.json','profile.json.bak'):
 f=Path(sys.argv[1])/name
 p=json.loads(f.read_text(encoding='utf-8'))
 p['preferences']['language'].update(primary_locale_id='ja',secondary_locale_id='en',dual_enabled=os.environ['HISTORY_LANGUAGE']=='dual')
 f.write_text(json.dumps(p,ensure_ascii=False),encoding='utf-8')
