import sys,json,csv
from collections import defaultdict
from statistics import median
from pathlib import Path
p=Path(__file__).resolve().parent
def surface(s):return [x for x in s if x.startswith(('OUTCOME ','APP ','LAUNCHER '))]
expected=surface((p/'reference.log').read_text().splitlines())
samples=[];summaries=[];state_records=[];pixel_rows=[];pixel_pairs=[];cache=[]
for root,candidate,cohort in [(p,'reuse','pair'),(p/'overrides','reuse','three'),(p/'overrides','guard','three')]:
 for h in sys.argv[1:] or ['linux','windows']:
  home=root if h=='linux' else root/'windows'
  for lang in ['en','dual']:
   groups=defaultdict(dict)
   for i in range(1,7):
    pair=[];images=[]
    for v in ['base',candidate]:
     log=(home/f'{v}-{lang}-{i}.log').read_text().splitlines()
     assert surface(log)==expected and ('LIBRARY_DONE '+str(lang=='dual').lower()) in log
     errors=[l for l in log if l.startswith(('SCRIPT ERROR:','ERROR:'))];assert not any(l!='ERROR: Parameter "synth" is null.' or h!='linux' for l in errors),errors
     def records(prefix):return [json.loads(l[len(prefix)+1:]) for l in log if l.startswith(prefix+' ')]
     states=records('LIBRARY_STATE');actions=records('LIBRARY_ACTION');assert len(states)==len(actions)==11
     assert [s[0] for s in states]==['tab_2','passage_1','passage_0','passage_1','passage_0','tab_0','tab_2','passage_1','passage_0','passage_1','passage_0']
     for j,(s,(label,dispatch,draw)) in enumerate(zip(states,actions)):
      assert s[0]==label and s[-1]==(lang=='dual') and len(s[3])==2
      assert s[1]==('records' if j==5 else 'dialogue')
      assert s[2]==('TEST.library.unreached' if label=='passage_1' else 'TEST.library.reached')
      assert all(text==accessible for text,accessible,*_ in s[4])
      texts=[t[0] for t in s[4]]
      assert not any('TEST hidden' in x or 'TEST unseen thought.' in x for x in texts)
      if s[2]=='TEST.library.reached':assert ('測試已讀對白。' in texts)==(lang=='dual') and 'TEST read caption.' in texts
      samples.append([cohort,candidate,h,lang,i,v,j,label,dispatch/1000,draw/1000])
     pair.append(states)
     for key,index in [('dispatch',1),('draw',2)]:
      def put(k,u):groups[k+'_'+key][v,i]=u/1000
      put('first_dialogue',actions[0][index]);put('repeat_dialogue',actions[6][index])
      put('shorter_passage',median(actions[j][index] for j in [1,3,7,9]));put('longer_passage',median(actions[j][index] for j in [2,4,8,10]))
      put('all_actions_sum',sum(a[index] for a in actions))
    assert pair[0]==pair[1],(cohort,h,lang,i,'state')
    if images:pixel_pairs.append([h,lang,i, sum(a==b for a,b in zip(*images)),len(images[0])])
   for k,g in groups.items():
    a=[g['base',i] for i in range(1,7)];b=[g[candidate,i] for i in range(1,7)];ds=[j-x for x,j in zip(a,b)]
    summaries.append([cohort,candidate,h,lang,k,*[round(median(y),3) for y in [a,b,ds]],sum(x<0 for x in ds)])
def write(name,cols,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('samples.csv','cohort candidate host language pair variant visit action dispatch_ms draw_ms',samples)
write('summary.csv','cohort candidate host language metric baseline_ms candidate_ms paired_change_ms faster_pairs',summaries)
