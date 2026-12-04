from pathlib import Path
import sys
root=Path(sys.argv[1])
port=root/'scripts/application/lifecycle/PauseBackupPresentationPort.gd'
s=port.read_text()
i=s.index('func _project_record')
s=s[:i]+'''var _measured_save_us := 0
var _measured_load_us := 0
var _save_checks := 0
var _load_checks := 0

func get_projection() -> Dictionary:
	_measured_save_us = 0
	_measured_load_us = 0
	_save_checks = 0
	_load_checks = 0
	var began := Time.get_ticks_usec()
	var result := super.get_projection()
	print("PORT ", JSON.stringify({"projection_us":Time.get_ticks_usec()-began,"save_us":_measured_save_us,"load_us":_measured_load_us,"save_calls":_save_checks,"load_calls":_load_checks}))
	return result

'''+s[i:]
a=s.index('\trecord.actions.save =')
b=s.index('\treturn record',a)
s=s[:a]+'''	if record.actions.save:
		var start := Time.get_ticks_usec()
		record.actions.save = _pause.can_save_backup()
		_measured_save_us += Time.get_ticks_usec()-start
		_save_checks += 1
	if record.actions.load:
		var start := Time.get_ticks_usec()
		record.actions.load = _pause.can_load_backup()
		_measured_load_us += Time.get_ticks_usec()-start
		_load_checks += 1
'''+s[b:]
port.write_text(s)
