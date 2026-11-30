extends "res://scripts/domain/narrative/SceneEventContract.gd"

## Creates historical receipt documents for compatibility tests.

static func make_scene_admission(identity: Dictionary, root_issuer_receipt: Dictionary,
		target_id: String, source_checkpoint: Dictionary, trigger_command_id: Variant,
		return_to: Variant, bundle: Dictionary, issuer: Object) -> Dictionary:
	var identity_ok := _validate_scene_admission_identity(identity, root_issuer_receipt, issuer)
	if not identity_ok.ok: return identity_ok
	var registered := validate_bundle_structure(bundle)
	if not registered.ok: return registered
	return _scene_admission_receipt(identity, root_issuer_receipt, target_id,
		source_checkpoint, trigger_command_id, return_to, registered, issuer)


static func prepare_scene_initial_admission(allocation_candidate: Dictionary,
		profile_material: Dictionary, target_id: String, bundle: Dictionary, issuer: Object) -> Dictionary:
	var materials := _validate_initial_materials(allocation_candidate, profile_material, issuer)
	if not materials.ok: return materials
	var registered := validate_bundle_structure(bundle)
	if not registered.ok: return registered
	return _prepare_scene_initial_admission_registered(allocation_candidate, profile_material, target_id, registered, issuer)


static func validate_scene_initial_admission_candidate(receipt: Dictionary,
		allocation_candidate: Dictionary, profile_material: Dictionary,
		bundle: Dictionary, issuer: Object) -> Dictionary:
	var shaped := _validate_scene_initial_receipt_shape(receipt)
	if not shaped.ok: return shaped
	var materials := _validate_initial_materials(allocation_candidate, profile_material, issuer)
	if not materials.ok: return materials
	var registered := validate_bundle_structure(bundle)
	if not registered.ok: return registered
	return _validate_scene_initial_admission_registered(receipt, allocation_candidate, profile_material, registered, issuer)


static func make_scene_round_completion(identity: Dictionary, root_issuer_receipt: Dictionary,
		source_id: String, completion: Dictionary, issuer: Object) -> Dictionary:
	return _scene_round_receipt(identity, root_issuer_receipt, source_id, completion, issuer)
