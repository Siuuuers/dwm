from report import trial,records
from pathlib import Path
from collections import Counter
counts=Counter()
rare=set()
for i in range(6):
    lang='dual' if i%2 else 'ja'
    path=Path('shape',f'{i}-{lang}.log')
    reference=Path('linux',('1' if lang=='dual' else '0')+'-plain.log')
    actual=trial(path)
    assert actual[:3]==trial(reference)[:3]
    cap,=records(path,'CAPTION')
    leaves=records(path,'CHAIN')
    assert [r[0] for r in leaves]==(['Caption','SecondaryCaption'] if lang=='dual' else ['Caption'])
    for label,digest,size,chain_count,index,source,cp,stress in leaves:
        assert digest==(cap[1] if label=='Caption' else cap[3])
        counts[(lang,label,tuple(source),size,chain_count,index)]+=1
        if label=='Caption':
            assert index>=0 and cp>=0 and stress==[1,0,0]
            rare.add(cp)
for key,count in sorted(counts.items()):print('shaped source counts',key,count,'runs')
print('Positive control codepoints',*[f'U+{cp:04X}' for cp in sorted(rare)])
