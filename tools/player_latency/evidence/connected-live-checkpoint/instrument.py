from pathlib import Path
p=Path('autoload/GameState.gd')
s=p.read_text()
a='func commit_scene_challenge_checkpoint(record: Dictionary, reference: Dictionary, lease: String) -> Dictionary:'
assert s.count(a)==1
p.write_text(s.replace(a,'''var bench_checkpoint_calls := 0
var bench_checkpoint_usec := 0
var bench_publication := {}

'''+a+'''
	var start := Time.get_ticks_usec()
	var result := _bench_commit_scene_challenge_checkpoint(record, reference, lease)
	bench_checkpoint_usec = Time.get_ticks_usec()-start
	bench_checkpoint_calls += 1
	bench_publication = result
	return result

'''+a.replace('func commit','func _bench_commit')))
