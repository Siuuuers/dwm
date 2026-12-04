from pathlib import Path
import sys
game=Path(sys.argv[1])
path=game/'scripts/profile/ProfileFile.gd'
src=path.read_text()
original='static func decode(raw: Dictionary) -> Dictionary:'
assert src.count(original)==1
path.write_text(src.replace(original,original+'''
	var start := Time.get_ticks_usec()
	var decoded := _measured_decode(raw)
	var duration := Time.get_ticks_usec() - start
	var phase: String = Engine.get_meta("restore_phase", "startup")
	var calls: Array = Engine.get_meta("restore_calls", [])
	calls.append([phase, raw.get("schema_version", -1), duration])
	Engine.set_meta("restore_calls", calls)
	return decoded


static func _measured_decode(raw: Dictionary) -> Dictionary:'''))
probe=game/'tests/manual/measure_history_decoder_journey.gd'
src=probe.read_text()
for key,phase in [('if not _setup_authored','setup'),('await _click(menu.get_node','load_menu'),('await _click(app.drawer_buttons','select_slot'),('await _click(app.action_buttons','load_checkpoint')]:
    assert src.count('\n\t'+key)==1
    src=src.replace('\n\t'+key,'\n\tEngine.set_meta("restore_phase", "'+phase+'")\n\t'+key)
probe.write_text(src+'\n\tprint("DECODE_TRACE ", JSON.stringify(Engine.get_meta("restore_calls", [])))\n')
