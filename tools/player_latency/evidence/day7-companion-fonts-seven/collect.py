from pathlib import Path
import shutil,json
sources=[]
local=Path('archived')
for key,series,specs in [
    ('win676','font',[('windows','three-*.log',12),('goal-baseline','*-candidate.log',8),('linux','*-candidate.log',6)]),
    ('win7drafts','baseline',[('windows','three-*.log',12)]),
    ('frozen-seven','registry',[('windows','base-*.log',12),('linux','*-base.log',12)])]:
    root=Path(Path('/tmp/dwm-'+key+'-current').read_text().strip())
    rev=(root/'evidence.sha').read_text().strip()
    for folder,pattern,count in specs:
        items=sorted((root/folder).glob(pattern))
        assert len(items)==count
        host='windows' if folder=='windows' else 'linux'
        for source in items:
            name=f'{series}-{folder}-{source.name}'
            local.mkdir(exist_ok=True)
            shutil.copyfile(source,local/name)
            sources.append(dict(file=name,host=host,series=series+'-'+folder,commit=rev,path=f'{folder}/{source.name}'))
Path('sources.json').write_text(json.dumps(sources,indent=2)+'\n')
