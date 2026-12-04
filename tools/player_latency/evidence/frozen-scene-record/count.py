from pathlib import Path
p=Path('scripts/application/run/DatingPhysicalOwner.gd');s=p.read_text()
needle='ATTEMPTS.validate_record(value)';assert s.count(needle)==1
s=s.replace(needle,'_counted_structure(value)').replace('func _valid_record(','''var bench_record_checks := 0
func _counted_structure(value: Dictionary) -> bool:
	bench_record_checks += 1
	return ATTEMPTS.validate_record(value)

func _valid_record(''')
signature='func _valid_record(value: Dictionary, command: Dictionary) -> bool:'
assert s.count(signature)==1
s=s.replace(signature,'''var bench_validation_time := 0
func _valid_record(value: Dictionary, command: Dictionary) -> bool:
	var start := Time.get_ticks_usec()
	var valid := _bench_original_check(value,command)
	bench_validation_time += Time.get_ticks_usec()-start
	return valid
func _bench_original_check(value: Dictionary, command: Dictionary) -> bool:''')
p.write_text(s)
