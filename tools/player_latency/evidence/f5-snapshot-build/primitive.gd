extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot=root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready:await process_frame
	var schema = load("res://scripts/domain/run/RunSnapshotSchema.gd")
	var failures: Array = [NAN, INF, -INF, Vector2.ONE, &"engine_name", {7: "integer key"}, {&"engine_key": true}, PackedByteArray([1])]
	var count:=0
	for depth in range(9):
		for kind in failures.size()+1:
			for variant in range(4):
				var tree:Variant = {"valid": [true, null, 4.5, 10, "text"]} if kind==failures.size() else failures[kind]
				for level in depth:
					if (level+variant)%2 == 0:
						tree=[{"先": 1},tree,null]
					else:
						tree={"prefix":[1,2], "field.%d[値]" % level:tree, "tail":[]}
				var prefix: String=["$", "$.save", "", "custom[0]"][variant]
				var result:Dictionary=schema.validate_primitive_tree(tree,prefix)
				print("CASE ", JSON.stringify([depth,kind,variant,result]))
				count+=1
	for tree:Variant in [[INF, NAN], {"first":INF, "second":Vector2.ZERO}, [[], {}], null]:
		print("CASE ", JSON.stringify([count,schema.validate_primitive_tree(tree)]));count+=1
	print("CASES ",count)
	await boot.request_quit()
