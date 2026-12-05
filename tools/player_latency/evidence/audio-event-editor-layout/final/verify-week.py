import json
from pathlib import Path
root=Path(__file__).resolve().parent
states=[]
for variant in ('base','three'):
    lines=(root/'week'/f'{variant}.log').read_text().splitlines()
    assert lines.count('ROUTE_DONE')==1 and not any(s.startswith(('ERROR:','SCRIPT ERROR:')) for s in lines)
    def rows(label):
        return [json.loads(s.partition(' ')[2]) for s in lines if s.startswith(label+' ')]
    week=rows('WEEK');examples=rows('EXAMPLE')
    assert [r[0] for r in week]==list(range(1,8)) and sum(r[1] for r in week)==2276
    assert [Path(r[1]).stem for r in examples]==['event_audio','event_call','event_variable']
    assert all(r[2] for r in examples)
    setting,=rows('SETTING')
    assert setting[0]=='example' and setting[2]=='setting "example" = 2'
    assert lines.count("LAYOUT_CACHED false") == 1
    states.append((week,examples,setting))
assert states[0]==states[1]
