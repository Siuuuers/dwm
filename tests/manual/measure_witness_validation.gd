extends SceneTree

const PROFILE := preload("res://scripts/profile/ProfileFile.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var parsed := preload("res://scripts/validation/StrictJson.gd").parse_object(FileAccess.get_file_as_string(OS.get_environment("DAY7_FILE")))
	if not parsed.ok:
		quit(1)
		return
	var raw: Dictionary = parsed.value
	var expanded := PROFILE.decode(raw)
	if not expanded.ok:
		quit(1)
		return
	var ledger: Dictionary = expanded.value.witnessed_caption_variants
	if ledger.size() != 836:
		quit(1)
		return
	for id: String in ledger:
		if WRITER.sha256(ledger[id]) != id or LEDGER.describe(ledger[id]).value.witness_id != id:
			quit(1)
			return
	for sample in 12:
		var start := Time.get_ticks_usec()
		var valid := LEDGER.validate(ledger)
		var elapsed := Time.get_ticks_usec() - start
		if not valid.ok:
			quit(1)
			return
		print("LEDGER ", elapsed)
	print("EXACT ", ledger.size())
	quit()
