from pathlib import Path
p=Path('autoload/GameState.gd')
s=p.read_text()
start=s.index('func _bench_commit_scene_challenge_checkpoint(')
end=s.index('\nfunc ',start+5)
body=s[start:end]
body=body.replace('\tvar admitted :=','\tbench_parts.clear()\n\tvar tick := Time.get_ticks_usec()\n\tvar admitted :=')
for needle,key in [('\tif not admitted.ok:', 'command'),('\tif not current.ok:', 'event context'),('\tvar candidate :=','record validation'),('\tvar checkpoint:', 'snapshot and compare'),('\t_scene_challenge_operation = {}','publication')]:
    assert body.count(needle)==1
    body=body.replace(needle,f'\tbench_parts["{key}"] = Time.get_ticks_usec()-tick\n\ttick = Time.get_ticks_usec()\n'+needle)
p.write_text(s[:start]+'var bench_parts := {}\n'+body+s[end:])
