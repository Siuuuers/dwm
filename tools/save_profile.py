from pathlib import Path
p=Path('autoload/SaveManager.gd');s=p.read_text();a=s.index('func _write_latest(');b=s.index('\nfunc ',a+1);body=s[a:b]
body=body.replace('\tvar bundle:', '\tbench_save_phases.clear()\n\tvar tick := Time.get_ticks_usec()\n\tvar bundle:')
for needle,label in [('if not built.get','build'),('var relative_path','profile flush'),('var canonical','inspect revision'),('var written','serialize'),('if not written.get','atomic write and verification'),('if not re_read.get','reread'),('if not parsed.get','reread parse'),('if not validated.get','reread schema'),('var result :=','locator and hashes')]:
    assert body.count('\n\t'+needle)==1,needle
    body=body.replace('\n\t'+needle,'\n\tbench_save_phases["'+label+'"] = Time.get_ticks_usec()-tick\n\ttick = Time.get_ticks_usec()\n\t'+needle)
p.write_text(s[:a]+'var bench_save_phases := {}\n'+body+s[b:])
