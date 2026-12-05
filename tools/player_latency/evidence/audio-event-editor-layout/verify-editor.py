from pathlib import Path
import json
p=Path(__file__).resolve().parent
out=[]
for v in ['base','three']:
    lines=(p/'editor'/f'{v}.log').read_text().splitlines()
    assert lines.count('EDITOR_COMPLETE')==1 and not any(x.startswith(('ERROR:', 'SCRIPT ERROR:')) for x in lines)
    rows=[json.loads(s.partition(' ')[2]) for s in lines if s.startswith('EDITOR_FIELDS ')]
    assert [r[0] for r in rows]==[0,1,2]
    for _,fields in rows:
        assert len(fields)==15
        button,=[r for r in fields if r.get('name')=='Button']
        info=button['display_info']
        assert info['callable']==['callable','event','_open_audio_settings',True] and info['icon'][1:3]==[16,16]
        for r in fields:
            for v2 in r.get('display_info',{}).values():
                if isinstance(v2,list) and v2 and v2[0]=='callable': assert v2[-1] is True
    out.append(rows)
assert out[0]==out[1]
