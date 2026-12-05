import hashlib
import subprocess
import sys
from pathlib import Path
root=Path(__file__).resolve().parent
repo=sys.argv[1]
def git(*args):
    return subprocess.check_output(['git','-C',repo,*args])
base='86604a57'
pr='90f1b93f45a5f140b29867073c43210676840426'
assert git('rev-parse',pr+'^').strip()==git('rev-parse',base).strip()
listed=set(git('diff','--name-only',base,pr).decode().splitlines())
paths=dict(row.split() for row in (root/'paths.txt').read_text().splitlines())
assert listed==set(paths.values())
for k,path in paths.items():
    for rev,version in [(base,'base'),(pr,'three')]:
        for folder in [root,root/'linux',root/'tiers',root/'tiers/linux']:
            assert (folder/'src'/f'{k}-{version}.txt').read_bytes()==git('show',rev+':'+path)
    assert (root/'checkout'/path).read_bytes()==git('show',base+':'+path)
files=0
for obj in git('ls-tree','-r','-z',base,'--','project.godot','export_presets.cfg','autoload','scripts','scenes','dialogic','data','addons').split(b'\0'):
    if not obj:continue
    meta,path=obj.split(b'\t',1)
    _,kind,oid=meta.split()
    if kind!=b'blob':continue
    local=root/'checkout'/path.decode()
    content=local.read_bytes()
    assert hashlib.sha1(b'blob '+str(len(content)).encode()+b'\0'+content).hexdigest()==oid.decode(),path
    files+=1
print('Parent:',git('rev-parse',base).decode().strip())
print('PR head:',pr)
print('Changed production files:',', '.join(sorted(listed)))
print('Linux tracked source, data, scenes, add-ons and configuration blobs matched after restoration:',files)
