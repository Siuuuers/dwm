extends RefCounted

## Test-only lifetime boundary for independent application graphs in one GUT
## process. Retain the outer graph's exact references and restore them on exit;
## production configuration still rejects replacement while a graph is alive.
const RUN := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const CONTACTS := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const SIGNATURE := preload("res://scripts/domain/narrative/PresentationSignature.gd")
const PRESENTATION := preload("res://scripts/narrative/FrozenPresentationContext.gd")
var _saved: Dictionary = {}

func install(select_registration: bool = false) -> void:
	assert(_saved.is_empty())
	_saved = {"run": [RUN._scene_issuer, RUN._scene_authority, RUN._scene_semantic_busy],
		"manifest": [MANIFEST._scene_bundle, MANIFEST._registration_used,
			MANIFEST._startup_selection_checked, MANIFEST._startup_selection_error, MANIFEST._first_target_id],
		"targets": MANIFEST._scene_targets_by_entry,
		"manifest_entries": MANIFEST._scene_manifest_entries, "lines": MANIFEST._scene_lines,
		"contract_tables": MANIFEST._scene_contract_tables, "contacts": CONTACTS._registered_definitions,
		"signatures": SIGNATURE._entries,
		"presentation": [PRESENTATION._schemas, PRESENTATION._ids]}
	SIGNATURE._entries = SIGNATURE._entries.duplicate(true)
	PRESENTATION._schemas = PRESENTATION._schemas.duplicate(true)
	PRESENTATION._ids = PRESENTATION._ids.duplicate(true)
	clear_validation_bindings()
	if select_registration:
		CONTACTS._registered_definitions = {}
		MANIFEST._scene_bundle = {}
		MANIFEST._scene_manifest_entries = {}
		MANIFEST._scene_lines = {}
		MANIFEST._scene_targets_by_entry = {}
		MANIFEST._scene_contract_tables = {}
		MANIFEST._registration_used = false
		MANIFEST._startup_selection_checked = true
		MANIFEST._startup_selection_error = {}
		MANIFEST._first_target_id = ""
		SIGNATURE._entries = {}
		PRESENTATION._schemas = {}
		PRESENTATION._ids = {}

func clear_validation_bindings() -> void:
	assert(not _saved.is_empty())
	RUN._scene_issuer = null
	RUN._scene_authority = null
	RUN._scene_semantic_busy = false

func restore() -> void:
	if _saved.is_empty(): return
	RUN._scene_issuer = _saved.run[0]
	RUN._scene_authority = _saved.run[1]
	RUN._scene_semantic_busy = _saved.run[2]
	MANIFEST._scene_bundle = _saved.manifest[0]
	MANIFEST._scene_manifest_entries = _saved.manifest_entries
	MANIFEST._scene_lines = _saved.lines
	MANIFEST._scene_targets_by_entry = _saved.targets
	MANIFEST._scene_contract_tables = _saved.contract_tables
	CONTACTS._registered_definitions = _saved.contacts
	MANIFEST._registration_used = _saved.manifest[1]
	MANIFEST._startup_selection_checked = _saved.manifest[2]
	MANIFEST._startup_selection_error = _saved.manifest[3]
	MANIFEST._first_target_id = _saved.manifest[4]
	SIGNATURE._entries = _saved.signatures
	PRESENTATION._schemas = _saved.presentation[0]
	PRESENTATION._ids = _saved.presentation[1]
	_saved.clear()
