extends GutTest

const CONTACTS := preload("res://tests/support/retained/CalendarContactFixture.gd")
const JSON_READER := preload("res://scripts/validation/StrictJson.gd")
const ARCHIVE := "res://tests/fixtures/saves/archived_sylvia_contact.json"

func test_hospital_can_read_the_archived_sylvia_acceptance() -> void:
	var state: Dictionary = JSON_READER.parse_object(FileAccess.get_file_as_string(ARCHIVE)).value.accepted
	var source_id: String = state.schedule_source_receipts.keys()[0]
	var found := CONTACTS.get_schedule_source_receipt(state, source_id)
	assert_true(found.ok, str(found))
	if not found.ok: return
	assert_eq(found.value.receipt.action_id, "solo:sylvia:day1")
	assert_eq(found.value.receipt.participants, ["sylvia"])
	assert_eq(found.value.receipt.receipt_id, source_id)
