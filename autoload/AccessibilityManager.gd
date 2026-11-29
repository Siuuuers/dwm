extends Node


var _profile: Node
var _mutation_gate: Object

func configure_mutation_gate(gate: Object) -> Dictionary:
	if gate == null or not gate.has_signal("capability_changed"): return {"ok": false, "code": &"invalid_mutation_gate", "details": {}, "receipt": {}}
	for method in [&"acquire", &"release", &"guard_external", &"is_active", &"get_active_owner", &"is_internal_owner_active", &"latch_fatal", &"is_fatal_latched"]:
		if not gate.has_method(method): return {"ok": false, "code": &"invalid_mutation_gate", "details": {}, "receipt": {}}
	if _mutation_gate != null and _mutation_gate.get_instance_id() != gate.get_instance_id(): return {"ok": false, "code": &"mutation_gate_already_configured", "details": {}, "receipt": {}}
	var already := _mutation_gate != null
	_mutation_gate = gate
	return {"ok": true, "code": &"ok", "value": {"gate_instance_id": gate.get_instance_id(), "already_configured": already}, "receipt": {}}

func initialize(profile: Node) -> Dictionary:
	if profile == null or not profile.has_method("get_preference"): return {"ok": false, "code": &"invalid_profile_manager"}
	_profile = profile
	return {"ok": true}


func should_reduce_motion() -> bool:
	return _profile != null and bool(_profile.get_preference(&"preferences.accessibility.reduced_motion", false))


func get_text_delay() -> float:
	var speed: String = str(_profile.get_preference(&"preferences.reading.reveal_speed","normal")) if _profile != null else "normal"
	return {"instant":0.0,"fast":0.015,"normal":0.03,"slow":0.06}.get(speed,0.03)
