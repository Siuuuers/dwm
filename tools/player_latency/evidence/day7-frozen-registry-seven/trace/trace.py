from pathlib import Path
p=Path(__file__).resolve().parent
import sys
variant=sys.argv[1]
s=(p.parent/'src'/f'solo-{variant}.txt').read_text()
for func,marks in {
'expanded_checkpoint_view':['var session:', 'var configured:', 'var restored:', 'var frontier', 'var captured:', 'if not captured.ok:'],
'_configure_scene_observed_body':['var selected', 'if not selected.ok:', 'var checked :=', 'prepared["registration"]', 'compiled_catalogue.make_read_only()', 'family ='],
'_ensure_scene_programme':['var compiled', 'if not compiled.ok:', 'if _scene_programmes.is_read_only()'],
}.items():
 a=s.index('func '+func+'(');b=s.index('\nfunc ',a); part=s[a:b]
 for i,m in enumerate(marks):
  line=next(l for l in part.splitlines() if l.lstrip().startswith(m))
  ws=line[:len(line)-len(line.lstrip())];part=part.replace('\n'+line,'\n'+ws+'if Engine.has_meta("restore_clock"): Engine.get_meta("restore_clock").call("'+func+'.'+str(i)+'")\n'+line,1)
 s=s[:a]+part+s[b:]
(p/f'solo-{variant}.txt').write_text(s)
