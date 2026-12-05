from pathlib import Path
import sys,json,hashlib
p=Path(sys.argv[1])
records=[]
for file in ['profile.json','profile.json.bak']:
    data=(p/file).read_bytes()
    value=json.loads(data)['preferences']['reading']['auto_enabled']
    records.append([file,value,hashlib.sha256(data).hexdigest()])
assert records[0][1] is False and records[1][1] is True,records
print('PROFILE_BYTES',json.dumps(records))
