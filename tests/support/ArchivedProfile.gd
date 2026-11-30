extends RefCounted
## Seed historical data in an isolated Profile store for display and restore checks.
const FILE := preload("res://scripts/profile/ProfileFile.gd")
const JSON_READER := preload("res://scripts/validation/StrictJson.gd")
const SIGNATURE := preload("res://scripts/domain/narrative/PresentationSignature.gd")

static func document(profile: Node) -> Dictionary:
	var text: Dictionary = profile._storage.read_text("profile.json")
	return FILE.decode(JSON_READER.parse_object(text.value).value).value

static func visited_line(profile: Node, id: String) -> Dictionary:
	var archived := document(profile)
	archived.visited_line_ids.append(id)
	return profile.commit_prepared_profile(archived)

static func ending(profile: Node, id: String, transaction: String) -> Dictionary:
	var archived := document(profile)
	if id not in archived.gallery_unlocks: archived.gallery_unlocks.append(id)
	archived.gallery_transaction_receipts[transaction] = {"ending_id": id, "unlocked": true}
	return profile.commit_prepared_profile(archived)

static func presentation(profile: Node, signature: Dictionary) -> Dictionary:
	var archived := document(profile)
	var id: String = SIGNATURE.signature_id(signature).value
	archived.reached_presentations[id] = signature
	archived.reached_presentation_chronology.first_witnessed.append(id)
	return profile.commit_prepared_profile(archived)
