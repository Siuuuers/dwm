extends SceneTree
const PANEL := preload("res://scripts/ui/minesweeper/MinesweeperPanel.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	while not is_instance_valid(current_scene) or not current_scene.has_node("%NewAccButton"):
		await process_frame
	await root.get_node("StartupLoader").shutdown()
	var panel := PANEL.new()
	for locale in ["en", "zh-CN", "zh-HK", "ja"]:
		for scale in [100, 125, 150]:
			for large in [false, true]:
				for height in [656, 96]:
					panel.layout_height = height
					var times: Array = []
					var outcomes: Array = []
					for i in 8:
						var claims := [i % 2 == 0, false, true, false, true, false, false, false, true]
						var value := {"assignments": claims}
						var start := Time.get_ticks_usec()
						var result: Dictionary = panel._measure(value, locale, scale, large, &"after_hours")
						times.append(Time.get_ticks_usec() - start)
						outcomes.append([str(result.get("band")), result.get("register_height"), claims.is_read_only()])
					print("MATRIX ",JSON.stringify([locale,scale,large,height,times,outcomes]))
	panel.free()
	quit()
