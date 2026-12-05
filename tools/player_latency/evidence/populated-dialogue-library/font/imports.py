from pathlib import Path
import hashlib,sys,os,csv
root=Path(__file__).resolve().parent
original=Path(sys.argv[1]).resolve()
engine=root/'game/.godot';engine.mkdir(exist_ok=True)
def link(src,dst):
 if dst.is_symlink():dst.unlink()
 if not dst.exists():dst.symlink_to(src.resolve(),target_is_directory=src.is_dir())
for e in (original/'.godot').iterdir():
 if e.name not in ['imported','ci','phase2r_tests']:link(e,engine/e.name)
imports=engine/'imported';imports.mkdir(exist_ok=True)
for e in (original/'.godot/imported').iterdir():
 if not e.name.startswith('source-han-sans-'):link(e,imports/e.name)
receipts=[]
for line in (root/'paths.txt').read_text().splitlines():
 key,path=line.split();name=Path(path).name.replace('.import','');old,=(original/'.godot/imported').glob(name+'-*.fontdata')
 basis=Path(sys.argv[2]); current=sys.argv[3]
 for alias,v in [('compressed','base'),('plain','plain')]:
  src=basis/alias/old.name
  dig=hashlib.sha256(src.read_bytes()).hexdigest()
  if v=='base':assert dig==hashlib.sha256(old.read_bytes()).hexdigest()
  receipts.append([v,path,src.stat().st_size,dig])
  if v==current:
   link(src,imports/old.name)
   (root/'game'/path).write_bytes((root/f'src/{key}-{v}.txt').read_bytes())
with (root/'linux-imports.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['variant','import','bytes','sha256']);w.writerows(receipts)
