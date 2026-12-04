extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var prototypes := {}
	for variant in ["base","lazy"]:
		var script: Script = load(OS.get_environment("ALLOC_SCRIPTS").path_join(variant+"-standalone.gd"))
		prototypes[variant] = script.new()
	for pair in 11:
		for variant in (["base","lazy"] if pair%2 == 0 else ["lazy","base"]):
			var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			var memory := OS.get_static_memory_usage()
			var held := []
			var start := Time.get_ticks_usec()
			for i in 1666: held.append(prototypes[variant].duplicate())
			print("ALLOC ",JSON.stringify({"pair":pair,"variant":variant,"us":Time.get_ticks_usec()-start,"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects,"bytes":OS.get_static_memory_usage()-memory}))
			held.clear()
	await boot.request_quit()
