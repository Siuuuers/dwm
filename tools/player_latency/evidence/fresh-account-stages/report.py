import csv
import json
from pathlib import Path
from statistics import median
from collections import defaultdict

root = Path(__file__).resolve().parent
rows=[]
outcomes={}
pictures={}
pairs={
    'button_to_draw':('input','drawn'),
    'busy_presentation':('busy_enter','busy_finished'),
    'compiler_parse':('parse_enter','parse_exit'),
    'checkpoint':('initial_checkpoint','build_snapshot'),
    'narrative_activation':('begin_narrative','session_ready'),
    'session_ready_to_draw':('session_ready','drawn'),
    'style':('style_enter','style_exit'),
    'install_return_to_native_parse':('frontier_returned','native_parse'),
    'dialogic_native_parse':('native_parse','native_parsed'),
    'art_publication':('art_changed','reading_changed'),
    'base_layer_lookup':('base_info','base_instantiate'),
    'base_instantiation':('base_instantiate','base_instantiated'),
    'picture1':('load_picture1','loaded_picture1'),
    'picture2':('load_picture2','loaded_picture2'),
}
for cohort in ['overview','detail','assets','prefetch','early']:
    directory=root if cohort=='overview' else root/cohort
    for host in ['windows','linux']:
        for variant in (['base','trace'] if cohort in ['overview','prefetch','early'] else ['trace']):
            for trial in range(1,7):
                log=(directory/host/f'{variant}-{trial}.log').read_text().splitlines()
                assert not any(l.startswith(('SCRIPT ERROR:','ERROR:')) for l in log)
                def get(prefix):
                    value,=[l[len(prefix):] for l in log if l.startswith(prefix)]
                    return value
                outcome=json.loads(get('OUTCOME '))
                assert outcome==['line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True,'History',0]
                stamps=json.loads(get('MARKS '))
                assert stamps[0][0]=='input' and stamps[-1][0]=='drawn' and all(x[1]<=y[1] for x,y in zip(stamps,stamps[1:]))
                marks=dict(stamps)
                assert len(marks)==len(stamps)
                if variant=='trace' and cohort not in ['prefetch','early']:
                    assert all(x in marks for x in ['begin_route','begin_narrative','session_ready','parse_exit'])
                    if cohort in ['detail','assets']: assert 'native_parsed' in marks
                    if cohort=='assets': assert 'base_instantiated' in marks and 'loaded_picture2' in marks
                for name,(a,b) in pairs.items():
                    if a in marks and b in marks:
                        rows.append([cohort,host,variant,trial,name,(marks[b]-marks[a])/1000])
                if cohort in ['prefetch','early']:
                    pix=get('ART ')
                    assert pictures.setdefault((cohort,host),pix)==pix,(host,variant,trial,pix)
                    if cohort=='early': assert get('RUNTIME_AT_CLICK ')=='false'
                    assert int(get('READY_US '))==marks['input']
                    rows.extend([cohort,host,variant,trial,n,marks[k]/1000] for n,k in [('engine_to_input','input'),('engine_to_draw','drawn')])
def write(name,header,data):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(data)
write('trials.csv',['cohort','host','variant','trial','interval','ms'],rows)
group=defaultdict(list)
for cohort,host,variant,trial,name,t in rows:
    group[cohort,host,variant,name].append(t)
summary=[]
for key,values in sorted(group.items()):
    assert len(values)==6
    summary.append([*key,round(min(values),3),round(median(values),3),round(max(values),3)])
write('summary.csv',['cohort','host','variant','interval','min_ms','median_ms','max_ms'],summary)
for r in summary:
    if (r[0]=='assets' and r[3] in ['base_layer_lookup','base_instantiation','picture1','picture2','style','art_publication','session_ready_to_draw','dialogic_native_parse']) or r[0] in ['prefetch','early']:print(*r)
