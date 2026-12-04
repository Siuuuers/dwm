"""Measure the saved Gallery journey on an already imported, unmodified checkout."""
import argparse,csv,json,os,shutil,subprocess,tempfile
from pathlib import Path
root=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--game',type=Path,required=True)
parser.add_argument('--engine',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--mode',choices=['early','ready','canvas','cycles','tabs'],default='ready')
parser.add_argument('--locale',choices=['en','ja'],required=True)
parser.add_argument('--runs',type=int,default=7)
args=parser.parse_args()
if args.runs<1:parser.error('--runs must be positive')
args.output.mkdir(parents=True,exist_ok=False)
test={'early':'gallery.gd','ready':'ready/gallery.gd','canvas':'font/gallery.gd','cycles':'hot/gallery.gd','tabs':'results/first-open/tabs/gallery.gd'}[args.mode]
seed=root.parent/'issuer-title-profile'
results=[]
for i in range(args.runs):
    with tempfile.TemporaryDirectory(dir=args.output) as h:
        user=Path(h)/'godot/app_userdata/DWM'
        shutil.copytree(seed,user,ignore=shutil.ignore_patterns('*.ja'))
        if args.locale=='ja':
            for name in ['profile.json','profile.json.bak']:
                shutil.copyfile(seed/(name+'.ja'),user/name)
        before={p:(user/p).read_bytes() for p in ['profile.json','saves/slot_1.json','desktop-issuer-root.json']}
        env=dict(os.environ,TEST_LOCALE=args.locale,XDG_DATA_HOME=str(Path(h).resolve()),LIBGL_ALWAYS_SOFTWARE='1',GALLERY_LABELS=str(seed.parent/'gallery-labels.json'))
        log=args.output/f'{i}.log'
        with log.open('w') as f:
            subprocess.run([args.engine.resolve(),'--path',args.game.resolve(),'--rendering-method','gl_compatibility','--audio-driver','Dummy','-s',root/test],stdout=f,stderr=subprocess.STDOUT,check=True,timeout=90,env=env)
        txt=log.read_text()
        assert 'SCRIPT ERROR:' not in txt and '\nERROR:' not in txt,log
        assert all((user/p).read_bytes()==b for p,b in before.items()),log
        row=json.loads(next(l[8:] for l in txt.splitlines() if l.startswith('GALLERY ')))
        results.append(dict(run=i,**row))
with (args.output/'observations.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=results[0]);w.writeheader();w.writerows(results)
