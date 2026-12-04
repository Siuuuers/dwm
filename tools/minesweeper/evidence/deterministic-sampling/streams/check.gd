extends SceneTree
const BASE=preload("res://base.gd")
const TRIAL=preload("res://trial.gd")
func _initialize() -> void:
	for bound: int in [0,1,8,324,2147483649,4294967296]:
		for source in [BASE,TRIAL]:
			var other:GDScript=TRIAL if source==BASE else BASE
			var original:RefCounted=source.new()
			var counterpart:RefCounted=other.new()
			original.seed(&"minesweeper_placement_v1","comparison")
			counterpart.seed(&"minesweeper_placement_v1","comparison")
			var digest:=HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			for i in 10000:
				var a:Dictionary=original.next_u32() if bound==0 else original.sample_bounded(bound)
				var b:Dictionary=counterpart.next_u32() if bound==0 else counterpart.sample_bounded(bound)
				if not a.ok or a!=b:quit(2);return
				var word:int=a.value.word if bound==0 else a.value.result
				digest.update(("%d\n"%word).to_utf8_buffer())
				if i==4999:
					var resumed:RefCounted=other.new()
					resumed.seed(&"minesweeper_placement_v1","comparison")
					if not resumed.prepare_restore(original.capture().value).ok:quit(3);return
					counterpart=resumed
			if original.capture()!=counterpart.capture():quit(4);return
			print("STREAM ",bound," ",source==BASE," ",digest.finish().hex_encode()," ",JSON.stringify(original.capture().value))
	for pair in 8:
		for i in 2:
			var trial:bool=(pair+i)%2==1
			var writer:GDScript=TRIAL if trial else BASE
			var rng:RefCounted=writer.new()
			rng.seed(&"minesweeper_placement_v1","comparison")
			var sum:=0
			var start:=Time.get_ticks_usec()
			for draw in 10000:
				sum+=int(rng.next_u32().value.word)
			print("RAW ",JSON.stringify([pair,trial,Time.get_ticks_usec()-start,sum]))
	quit()
