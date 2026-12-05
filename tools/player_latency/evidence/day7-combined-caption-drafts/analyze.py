from pathlib import Path
import json
from statistics import median
root=Path(__file__).resolve().parent
for profile,job in [('English',root),('Japanese + English',root/'dual')]:
    ref=None
    for platform,expected in [('linux',8),('windows',12)]:
        by_version={}
        for version in ['base','three']:
            observations={}
            for f in sorted((job/platform).glob(version+'-*.log')):
                lines=f.read_text().splitlines()
                def rows(prefix):
                    return [json.loads(line[len(prefix)+1:]) for line in lines if line.startswith(prefix+' ')]
                assert 'ROUTE_DONE' in lines
                if platform=='linux':assert 'Verified original manual slot bytes' in lines
                (line,elapsed,accessible),=rows('RESTORE');assert line=='line.Day7.untouched.impulse.004'
                timeline,=rows('TIMELINE')
                ticks={event:t for event,t,_ in timeline}
                first_draw=next(t for event,t,_ in timeline if event=='frame.drawn' and t>=ticks['scene.changed'])
                journey,=rows('JOURNEY');assert journey[0]<=journey[1]<=journey[2]<=journey[3]
                speech,=rows('SPEECH_STATUS');assert speech[0]==speech[2] and speech[0] and speech[3]==0
                layout,=rows('LAYOUT');assert layout[3]==line and len(layout[2])==3
                bilingual=rows('BILINGUAL')
                if job!=root:
                    assert len(bilingual)==1
                    ui,primary,secondary,digest1,digest2,label_locale=bilingual[0]
                    assert ui==primary=='ja' and secondary==label_locale=='en'
                    assert digest1=='1507312930deee22d5386a22d187c0ffcfb5992b67d09a3534f9e828627bc83d'
                    assert digest2=='662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947'
                else: assert not bilingual
                clicks=rows('AUTO_CLICK');assert len(clicks)==8
                for i,row in enumerate(clicks):
                    assert row[:4]==[i,i%2==0,i%2==0,line] and row[6]>=row[5]>=0
                assert clicks[0][4]!=clicks[1][4] and all(row[4]==clicks[i%2][4] for i,row in enumerate(clicks))
                state=[bilingual,speech,layout,[x[4] for x in clicks]]
                if ref is None:ref=state
                assert state==ref,(platform,version,f)
                observations[f.stem.split('-',1)[1]]=[elapsed/1000,journey[1]/1000,journey[3]/1000,median(x[5] for x in clicks)/1000,median(x[6] for x in clicks)/1000,(ticks["load.dispatched"]-ticks["load.click"])/1000,(first_draw-ticks["scene.changed"])/1000]
            assert len(observations)==expected
            by_version[version]=observations
        a,b=by_version.values()
        assert a.keys()==b.keys()
        for i,metric in enumerate(['Load to drawn caption','Engine start to fully ready drawn title','Engine start to drawn caption','Auto dispatch','Auto click to drawn control','Load input dispatch','Scene change to first drawn frame']):
            xs=[v[i] for v in a.values()];ys=[b[k][i] for k in a]
            print(profile,platform,metric,'n',expected,'medians_ms',round(median(xs),2),round(median(ys),2),'paired_saving_ms',round(median(x-y for x,y in zip(xs,ys)),2),'paired_ratio',round(median(x/y for x,y in zip(xs,ys)),3),'faster',sum(x>y for x,y in zip(xs,ys)))
