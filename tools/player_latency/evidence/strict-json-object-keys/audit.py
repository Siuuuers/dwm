from pathlib import Path
import sys,hashlib,subprocess
checkout=Path(sys.argv[1]);repo=sys.argv[2]
records=subprocess.check_output(['git','-C',repo,'ls-tree','-r','-z','86604a57']).split(b'\0')
checked=0;diff=[]
for line in records:
 if not line:continue
 meta,path=line.split(b'\t',1);path=path.decode()
 if path=='scripts/validation/StrictJson.gd' or not path.endswith(('.gd','.tres','.tscn','.gdshader','project.godot')):continue
 f=checkout/path
 if not f.is_file():diff.append(path+' missing');continue
 data=f.read_bytes();sha=hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()
 if sha!=meta.split()[2].decode():diff.append(path)
 checked+=1
print(checked,'tracked scripts and resources checked, excluding the parser under test')
print('\n'.join(diff) if diff else 'all matched baseline')
