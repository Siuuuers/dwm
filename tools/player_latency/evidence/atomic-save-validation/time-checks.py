from pathlib import Path
p=Path('autoload/SaveManager.gd');s=p.read_text()
needle='func _document_text_validator(text: String) -> Dictionary:'
assert s.count(needle)==1
s=s.replace(needle,'''var bench_validation_spans := []
var bench_validation_enabled := false

'''+needle+'''
	if not bench_validation_enabled: return _bench_validate_impl(text)
	var start := Time.get_ticks_usec()
	var checked := _bench_validate_impl(text)
	var end := Time.get_ticks_usec()
	bench_validation_spans.append([text.sha256_text(),end-start,checked.get("ok",false)])
	return checked

func _bench_validate_impl(text: String) -> Dictionary:''')
p.write_text(s)
