class_name SystemTtsPort
extends Node

signal utterance_finished(token: int, outcome: StringName)

const REQUIRED_METHODS: Array[StringName] = [
	&"has_feature", &"tts_get_voices", &"tts_set_utterance_callback",
	&"tts_speak", &"tts_stop",
]
const MIN_RATE := 0.1
const MAX_RATE := 10.0

var _display: Object
var _callbacks_bound := false
var _active_token := 0
var _highest_token := 0


func _init(display_backend: Object = null) -> void:
	_display = DisplayServer if display_backend == null else display_backend


func _ready() -> void:
	_ensure_callbacks()


func get_voices() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _speech_available(): return result
	for voice: Variant in _reported_voices():
		if _valid_voice(voice):
			result.append({"id": voice.id, "language": voice.language, "name": voice.name})
	return result


func find_voice(locale: String, availability_only: bool) -> String:
	if not _speech_available(): return ""
	return select_voice(_reported_voices(), locale, availability_only)


static func select_voice(voices: Array, locale: String, availability_only: bool) -> String:
	var regional := locale in ["en", "ja", "ko"]
	var prefix := locale + "_"
	var selected := ""
	for voice: Variant in voices:
		if not voice is Dictionary or not voice.get("language") is String: continue
		var language: String = voice.language.replace("-", "_").to_lower()
		if language != locale and not (regional and language.begins_with(prefix)): continue
		if not _valid_voice(voice): continue
		var id: String = voice.id
		if availability_only: return id
		if selected.is_empty() or id < selected: selected = id
	return selected


func speak(text: String, voice_id: String, rate: float, token: int) -> Dictionary:
	if not _speech_available(): return _failure(&"text_to_speech_unavailable")
	if text.strip_edges().is_empty(): return _failure(&"empty_speech_text")
	if voice_id.strip_edges().is_empty() or not _voice_exists(voice_id):
		return _failure(&"speech_voice_unavailable")
	if is_nan(rate) or is_inf(rate) or rate < MIN_RATE or rate > MAX_RATE:
		return _failure(&"invalid_speech_rate")
	if token <= 0: return _failure(&"invalid_utterance_token")
	if token <= _highest_token: return _failure(&"utterance_token_reused")
	if _active_token != 0: return _failure(&"utterance_active")
	if not _ensure_callbacks(): return _failure(&"text_to_speech_unavailable")

	_highest_token = token
	_active_token = token
	_display.tts_speak(text, voice_id, 100, 1.0, rate, token, false)
	return _success({"token": token})


func stop() -> Dictionary:
	var retired_token := _active_token
	_active_token = 0
	if not _display_contract_available(): return _failure(&"text_to_speech_unavailable")
	_display.tts_stop()
	return _success({"token": retired_token})


func _ensure_callbacks() -> bool:
	if _callbacks_bound: return true
	if not _speech_available(): return false
	_display.tts_set_utterance_callback(
		DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_ended)
	_display.tts_set_utterance_callback(
		DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_canceled)
	_callbacks_bound = true
	return true


func _on_utterance_ended(token: int) -> void:
	_finish_active(token, &"completed")


func _on_utterance_canceled(token: int) -> void:
	_finish_active(token, &"failed")


func _finish_active(token: int, outcome: StringName) -> void:
	if token <= 0 or token != _active_token: return
	_active_token = 0
	utterance_finished.emit(token, outcome)


func _voice_exists(voice_id: String) -> bool:
	for voice: Variant in _reported_voices():
		if voice is Dictionary and is_same(voice.get("id"), voice_id) and _valid_voice(voice): return true
	return false


func _reported_voices() -> Array:
	var reported: Variant = _display.tts_get_voices()
	return reported if reported is Array else []


static func _valid_voice(voice: Variant) -> bool:
	return voice is Dictionary and voice.get("id") is String and not voice.id.strip_edges().is_empty() \
		and voice.get("language") is String and not voice.language.strip_edges().is_empty() \
		and voice.get("name") is String and not voice.name.strip_edges().is_empty()


func _speech_available() -> bool:
	return _display_contract_available() \
		and _display.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


func _display_contract_available() -> bool:
	if not is_instance_valid(_display): return false
	for method: StringName in REQUIRED_METHODS:
		if not _display.has_method(method): return false
	return true


func _success(value: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value}


func _failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}
