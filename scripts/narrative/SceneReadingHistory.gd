extends RefCounted

static func project_blocks(sections: Array, beats_by_line: Dictionary, scene_tables: Dictionary,
		programme: Callable) -> Dictionary:
	var captions: Array[Dictionary] = []
	for section: Dictionary in sections:
		if not beats_by_line.has(section.checkpoint_id) or not beats_by_line.has(section.last_line_id): continue
		var entry_id: String = beats_by_line[section.checkpoint_id].owning_entry_id
		var last_line_id: String = section.last_line_id
		var visits_by_entry := {}
		var reached := false
		while not reached:
			var loaded: Dictionary = programme.call(entry_id)
			if not loaded.ok: return loaded
			var nodes: Array = loaded.value.nodes
			var texts: Dictionary = loaded.value.text_by_line
			var index: int = loaded.value.caption_nodes.get(section.checkpoint_id, -1) if visits_by_entry.is_empty() else 0
			var visited: PackedByteArray = visits_by_entry.get_or_add(entry_id, PackedByteArray())
			visited.resize(nodes.size())
			var transition := false
			while index >= 0 and index < nodes.size() and not visited[index]:
				visited[index] = 1
				var node: Dictionary = nodes[index]
				if node.kind == "caption":
					for part: int in (2 if node.has("self_talk") else 1):
						var line_id: String = node.line_id if part == 0 else node.self_talk.line_id
						var beat: Variant = beats_by_line.get(line_id)
						if beat == null: continue
						var caption := {"line_id": line_id, "entry_id": entry_id, "beat_id": beat.beat_id,
							"text": texts[line_id], "publication_id": "history:" + line_id}
						if part == 1: caption["self_talk"] = true
						captions.append(caption)
						if line_id == last_line_id: reached = true; break
					if reached: break
					index = node.next
				elif node.kind == "jump": index = node.next
				elif node.kind == "control":
					var marker: Dictionary = scene_tables.markers.get(node.marker_id, {}).get("marker", {})
					if marker.get("kind") == "scene.transition":
						entry_id = scene_tables.targets.get(marker.payload.target_id, {}).get("target", {}).get("entry_id", "")
						transition = true
						break
					index += 1
				else: break
			if not reached and not transition: return {"ok": false, "code": &"history_path_unavailable"}
	return {"ok": true, "value": {"captions": captions}}
