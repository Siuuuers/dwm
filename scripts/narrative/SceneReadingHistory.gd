extends RefCounted

static func project_blocks(sections: Array, beats_by_line: Dictionary, scene_tables: Dictionary,
		programme: Callable) -> Dictionary:
	var captions: Array[Dictionary] = []
	for section: Dictionary in sections:
		if not beats_by_line.has(section.checkpoint_id) or not beats_by_line.has(section.last_line_id): continue
		var entry_id: String = beats_by_line[section.checkpoint_id].owning_entry_id
		var loaded: Dictionary = programme.call(entry_id)
		if not loaded.ok: return loaded
		var nodes: Array = loaded.value.nodes
		var index := -1
		for position: int in nodes.size():
			if nodes[position].get("line_id") == section.checkpoint_id: index = position; break
		var visited := {}
		var reached := false
		while index >= 0 and index < nodes.size():
			var key := entry_id + ":" + str(index)
			if visited.has(key): break
			visited[key] = true
			var node: Dictionary = nodes[index]
			if node.kind == "caption":
				var ids: Array = [node.line_id]
				if node.has("self_talk"): ids.append(node.self_talk.line_id)
				for line_id: String in ids:
					if not beats_by_line.has(line_id): continue
					var beat: Dictionary = beats_by_line[line_id]
					var caption := {"line_id": line_id, "entry_id": entry_id, "beat_id": beat.beat_id,
						"text": loaded.value.text_by_line[line_id], "publication_id": "history:" + line_id}
					if line_id != node.line_id: caption["self_talk"] = true
					captions.append(caption)
					if line_id == section.last_line_id: reached = true; break
				if reached: break
				index = node.next
			elif node.kind == "jump": index = node.next
			elif node.kind == "control":
				var marker: Dictionary = scene_tables.markers.get(node.marker_id, {}).get("marker", {})
				if marker.get("kind") == "scene.transition":
					entry_id = scene_tables.targets.get(marker.payload.target_id, {}).get("target", {}).get("entry_id", "")
					loaded = programme.call(entry_id)
					if not loaded.ok: return loaded
					nodes = loaded.value.nodes
					index = 0
				else: index += 1
			else: break
		if not reached: return {"ok": false, "code": &"history_path_unavailable"}
	return {"ok": true, "value": {"captions": captions}}
