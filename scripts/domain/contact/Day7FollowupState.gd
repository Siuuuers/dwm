class_name Day7FollowupState
extends RefCounted

static func pending_day7_followups(contacts: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for friend: String in ["priscilla", "lavinia"]:
		var watermark := int(contacts.get("read_watermarks", {}).get(friend, 0))
		for message: Dictionary in contacts.get("messages", {}).get(friend, []):
			if int(message.get("target_day", 0)) != 7 or str(message.get("visibility", "")) != "visible" \
					or str(message.get("type", "")) not in ["nevermind", "missed_question", "busy", "judge"] \
					or int(message.get("sequence", 0)) <= watermark:
				continue
			rows.append({"friend_id": friend, "message": message.duplicate(true)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.message.sequence) < int(b.message.sequence))
	return rows
