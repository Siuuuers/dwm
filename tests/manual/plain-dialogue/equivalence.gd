extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var values := []
	var tokens := ["", "a", " ", "　", "\t", "\n", "\r", "\u0085", "\u2028", "\u2029", "😽", "_", "\\", ":", "\\:", "<Empty Text Event>", "#id:", "()", "日"]
	for a: String in tokens:
		for b: String in tokens:
			for c: String in tokens:
				var event := DialogicTextEvent.new()
				event.from_text(a+b+c)
				values.append([event.text,event.portrait,event.character_identifier,event.character.display_name if event.character else null])
	print("EDGE ",values.size()," ",JSON.stringify(values).sha256_text())
	for n in [100,500,1000,4096,8192,16384,65536]:
		var source := "a".repeat(n)
		var result := DialogicTextEvent.regex.search(source)
		print("LENGTH ",n," ",result.get_string("text").length() if result else -1)
	await boot.request_quit()
