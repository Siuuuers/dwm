extends SceneTree

const ART := preload("res://scripts/data/ArtManifest.gd")
const VIEW := preload("res://scripts/ui/art/SceneArtView.gd")

class DiscoveryProbe extends RefCounted:
	var observed: Array[String] = []
	var calls := 0

	func get_preference(_key: StringName, fallback: Variant) -> Variant: return fallback
	func set_preference(_key: StringName, _value: Variant) -> Dictionary: return {"ok": true}
	func has_displayed_artwork(_id: String) -> bool: return false

	func record_displayed_artwork(ids: Array[String]) -> Dictionary:
		observed = ids
		calls += 1
		return {"ok": true}


func _initialize() -> void:
	if DisplayServer.get_name() != "headless":
		push_error("Synthetic draw notifications require a headless process")
		quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var probe := DiscoveryProbe.new()
	var view := VIEW.new()
	view.bind_view_preferences(probe)
	root.add_child(view)
	var first := ART.get_texture("picture1")
	var second := ART.get_texture("picture2")
	var icon := load("res://icon.svg") as Texture2D
	var passed := first != null and second != null and icon != null \
		and _measure(view, probe, "pair", second, [first], ["picture2", "picture1"]) \
		and _measure(view, probe, "none", icon, [], []) \
		and _measure(view, probe, "repeat", first, [first], ["picture1"])
	view.free()
	if not passed:
		push_error("Unexpected artwork discovery result")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure(view: VIEW, probe: DiscoveryProbe, label: String, background: Texture2D,
		portraits: Array[Texture2D], expected: Array[String]) -> bool:
	view.configure_textures(background, portraits)
	RenderingServer.frame_post_draw.emit()
	for sample in 23:
		probe.observed = []
		probe.calls = 0
		var start := Time.get_ticks_usec()
		for i in 1500:
			view._queue_artwork_observation()
			RenderingServer.frame_post_draw.emit()
		var elapsed := Time.get_ticks_usec() - start
		if probe.calls != (0 if expected.is_empty() else 1500) or probe.observed != expected: return false
		print("%s sample=%d discovery_1500_us=%d" % [label, sample, elapsed])
	return true
