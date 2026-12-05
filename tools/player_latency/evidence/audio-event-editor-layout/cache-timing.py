from pathlib import Path
from statistics import median
import csv,json
p=Path(__file__).resolve().parent
samples=[]; summaries=[]
for host in ('linux','windows'):
    ref=None
    for policy,orders in [('early',[0,2,4]),('ready',[1,3,5])]:
        pairs={}
        for order in orders:
            for repeat in (1,2):
                for v in ('base','three'):
                    lines=(p/host/f'{v}-{order}-{repeat}.log').read_text().splitlines()
                    def val(key):
                        result,=[s.partition(' ')[2] for s in lines if s.startswith(key+' ')]
                        return result
                    assert val('WAIT_POLICY')==policy
                    if policy=='ready': assert val('RUNTIME_AT_CLICK')=='true'
                    events=json.loads(val('EVENTS'))
                    assert events[0].endswith('/event_end_branch.gd') and events[-1].endswith('/event_text.gd') and len(events)>10
                    if ref is None:ref=events
                    assert events==ref
                    title=int(val('TITLE_READY_US')); click=int(val('READY_US')); opening=int(val('OPEN_US'))
                    assert click>=title
                    samples_ms=[ms/1000 for ms,_ in json.loads(val('FRAME_SAMPLES'))]
                    assert samples_ms and min(samples_ms)>0
                    vals={'engine_to_title':title/1000,'title_to_click':(click-title)/1000,
                          'click_to_caption':opening/1000,'engine_to_caption':(click+opening)/1000,
                          'max_observed_interval':max(samples_ms)}
                    for key,x in vals.items():
                        pairs[order,repeat,v,key]=x
                    samples.append([host,policy,order,repeat,v,len(events),len(samples_ms),*vals.values()])
        for metric in vals:
            measurements=[tuple(pairs[o,r,v,metric] for v in ('base','three')) for o in orders for r in (1,2)]
            a,b=zip(*measurements)
            summaries.append([host,policy,metric,median(a),median(b),median(y-x for x,y in measurements),sum(y<x for x,y in measurements),len(measurements)])
for name,headers,rows in [
    ('cache-samples','host policy order repeat variant event_count interval_count engine_to_title title_to_click click_to_caption engine_to_caption max_observed_interval',samples),
    ('cache-summary','host policy metric base_ms candidate_ms paired_delta_ms shorter_pairs pairs',summaries)]:
    with (p/f'{name}.csv').open('w',newline='') as f:
        w=csv.writer(f);w.writerow(headers.split());w.writerows(rows)
