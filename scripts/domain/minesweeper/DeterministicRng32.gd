class_name DeterministicRng32
extends RefCounted


const ALGORITHM := &"xorshift32-v1"

const _MASK_32 := 0xFFFFFFFF
const _ZERO_REPLACEMENT := 0x6D2B79F5
const _CAPTURE_KEYS := ["algorithm", "stream_id", "nonce", "state", "draw_count"]

var _seeded := false
var _stream_id: StringName = &""
var _nonce: String = ""
var _state: int = 0
var _draw_count: int = 0


func seed(stream_id: StringName, nonce: String) -> Dictionary:
	if String(stream_id).strip_edges().is_empty():
		return _fail(&"invalid_stream_id", "stream_id must be nonblank", {})
	var digest: String = (String(stream_id) + "\n" + nonce).sha256_text()
	var word: int = _seed_word_from_hex8(digest.substr(0, 8))
	_seeded = true
	_stream_id = stream_id
	_nonce = nonce
	_state = word
	_draw_count = 0
	return capture()


func next_u32() -> Dictionary:
	if not _seeded:
		return _fail(&"rng_not_seeded", "seed() must be called before next_u32()", {})
	return {"ok": true, "code": &"ok", "value": {"word": _draw_word()}, "receipt": {}}


func _draw_word() -> int:
	var x: int = _state
	x = (x ^ (x << 13)) & _MASK_32
	x = (x ^ (x >> 17)) & _MASK_32
	x = (x ^ (x << 5)) & _MASK_32
	_state = x
	_draw_count += 1
	return x


func sample_bounded(exclusive_max: int) -> Dictionary:
	if not _seeded:
		return _fail(&"rng_not_seeded", "seed() must be called before sample_bounded()", {})
	if exclusive_max > _MASK_32 + 1:
		return _fail(&"invalid_bound", "exclusive_max exceeds the 32-bit range", {"exclusive_max": exclusive_max})
	if exclusive_max < 1:
		return _fail(&"invalid_bound", "exclusive_max must be >= 1", {"exclusive_max": exclusive_max})
	return {"ok": true, "code": &"ok", "value": {"result": draw_bounded(exclusive_max)}, "receipt": {}}


func draw_bounded(exclusive_max: int) -> int:
	if not _seeded or exclusive_max < 1 or exclusive_max > _MASK_32 + 1:
		return -1
	var limit: int = (4294967296 / exclusive_max) * exclusive_max
	var word := _draw_word()
	while word >= limit:
		word = _draw_word()
	return word % exclusive_max


func capture() -> Dictionary:
	if not _seeded:
		return _fail(&"rng_not_seeded", "seed() must be called before capture()", {})
	var state := {
		"algorithm": ALGORITHM, "stream_id": _stream_id, "nonce": _nonce,
		"state": _state, "draw_count": _draw_count,
	}
	state.make_read_only()
	return {"ok": true, "code": &"ok", "value": state, "receipt": {}}


func prepare_restore(state: Dictionary) -> Dictionary:
	if not _seeded:
		return _fail(&"rng_not_seeded", "seed() must be called before prepare_restore()", {})
	return restore_stream(_stream_id, _nonce, state)


func restore_stream(stream_id: StringName, nonce: String, state: Dictionary) -> Dictionary:
	if String(stream_id).strip_edges().is_empty():
		return _fail(&"invalid_stream_id", "stream_id must be nonblank", {})
	if state.size() != _CAPTURE_KEYS.size():
		return _fail(&"rng_state_shape_invalid",
			"captured state must have exactly %d members" % _CAPTURE_KEYS.size(), {"size": state.size()})
	if not state.has_all(_CAPTURE_KEYS):
		for key: String in _CAPTURE_KEYS:
			if not state.has(key):
				return _fail(&"rng_state_shape_invalid", "missing member: %s" % key, {"missing": key})
	var saved_algorithm: Variant = state["algorithm"]
	if not (saved_algorithm is StringName or saved_algorithm is String) or saved_algorithm != ALGORITHM:
		return _fail(&"rng_state_algorithm_mismatch", "captured state algorithm does not match", {})
	var saved_stream_id: Variant = state["stream_id"]
	if not (saved_stream_id is StringName or saved_stream_id is String) or saved_stream_id != stream_id:
		return _fail(&"rng_state_stream_mismatch",
			"captured state belongs to a different stream_id than this instance's own", {})
	var saved_nonce: Variant = state["nonce"]
	if not (saved_nonce is StringName or saved_nonce is String) or saved_nonce != nonce:
		return _fail(&"rng_state_nonce_mismatch",
			"captured state belongs to a different nonce than this instance's own", {})
	var word: Variant = state["state"]
	if typeof(word) != TYPE_INT or int(word) < 0 or int(word) > _MASK_32:
		return _fail(&"rng_state_word_invalid", "captured state word must be an integer in 0..0xFFFFFFFF", {})
	var draw_count: Variant = state["draw_count"]
	if typeof(draw_count) != TYPE_INT or int(draw_count) < 0:
		return _fail(&"rng_state_draw_count_invalid", "captured draw_count must be a nonnegative integer", {})
	_seeded = true
	_stream_id = stream_id
	_nonce = nonce
	_state = int(word)
	_draw_count = int(draw_count)
	return capture()


static func _seed_word_from_hex8(hex8: String) -> int:
	var word: int = ("0x" + hex8).hex_to_int()
	if word == 0:
		return _ZERO_REPLACEMENT
	return word


func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
