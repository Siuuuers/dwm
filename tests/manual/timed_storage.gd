extends JsonFileStorage
var write_us := 0
var writes := 0

func write_atomic(relative_path: String, text: String, validator: Callable, keep_backup: bool = true) -> Dictionary:
	var started := Time.get_ticks_usec()
	var result := super.write_atomic(relative_path, text, validator, keep_backup)
	write_us += Time.get_ticks_usec() - started
	writes += 1
	return result
