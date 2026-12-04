extends SceneTree

const QUERY=preload("res://scripts/application/minesweeper/MinesweeperBoardPresentationQuery.gd")
const STATE=preload("res://scripts/domain/minesweeper/DesktopBoardState.gd")
const PORT=preload("res://scripts/application/minesweeper/MinesweeperPresentationPort.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var bootstrap=root.get_node("ApplicationBootstrap")
	while not bootstrap.runtime_ready: await process_frame
	var port=PORT.new()
	var snapshot:Dictionary=STATE.new().read_state()
	for tier:String in ["beginner","intermediate","expert"]:
		var sample:Dictionary=QUERY.desktop(snapshot,tier,true)
		var public_hash:=JSON.stringify(sample.value,"",true).sha256_text()
		var elapsed:=0
		for i in 65:
			var projected:Dictionary=QUERY.desktop(snapshot,tier,true)
			if not projected.ok or projected.value.cells[0].is_read_only():quit(1);return
			var envelope:={"difficulty":tier,"phase":"NONE","active_board_token":null,"identity":null,"revision":0,"projection":projected.value,"configuration":{},"terminal_foresight":null}
			var start:=Time.get_ticks_usec()
			port._adopt(envelope)
			var duration:=Time.get_ticks_usec()-start
			if i>0: elapsed+=duration
			if not is_same(port._projection,projected.value) or not port._projection.is_read_only() or not port._projection.cells.is_read_only():quit(2);return
			for cell:Dictionary in port._projection.cells:
				if not cell.is_read_only() or not cell.actions.is_read_only():quit(3);return
			if i==64 and JSON.stringify(port._projection,"",true).sha256_text()!=public_hash:quit(4);return
		print("ADOPT ",JSON.stringify([tier,sample.value.cells.size(),elapsed,64,public_hash]))
	await bootstrap.request_quit()
