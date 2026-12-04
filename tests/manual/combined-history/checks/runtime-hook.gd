extends GutHookScript
func run():
	var tree = Engine.get_main_loop()
	while not tree.root.has_node("ApplicationBootstrap") or not tree.root.get_node("ApplicationBootstrap").runtime_ready:
		await tree.process_frame
