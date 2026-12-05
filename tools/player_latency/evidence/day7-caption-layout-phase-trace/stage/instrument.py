from pathlib import Path
p=Path(__file__).resolve().parent
s=(p/'bridge-input.txt').read_text()
for method,marks in {
 'stage_scene_reading_restore':[('var expanded :=','expand'),('if not expanded.ok:','expanded'),('READ_ONLY.freeze(checkpoint)','freeze'),('var checked :=','candidate'),('if not checked.ok:','checked'),('_reading_restore_pending =','finish')],
 'prepare_scene_reading_candidate':[('var checkpoint:','begin'),('var selected :=','catalogue'),('var candidate:','session'),('var saved:','frame'),('var programmes:','programme'),('var path :=','path'),('if path.is_empty():','resolved'),('return {"ok": true','end')]
}.items():
 a=s.index('\nfunc '+method+'(');b=s.index('\nfunc ',a+1);part=s[a:b]
 for needle,label in marks:
  pos=part.index('\n\t'+needle)+1;part=part[:pos]+'\tif Engine.has_meta("restore_clock"): Engine.get_meta("restore_clock").call("'+method+'.'+label+'")\n'+part[pos:]
 s=s[:a]+part+s[b:]
(p/'bridge.txt').write_text(s)
