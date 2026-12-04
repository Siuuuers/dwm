extends SceneTree
const RNG := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd")
func _initialize() -> void:
	for bound: int in [1, 8, 324, 2147483649, 4294967296]:
		var rng:=RNG.new()
		var seeded:=rng.seed(&"minesweeper_placement_v1","comparison")
		if not seeded.ok:quit(2);return
		var sum:=0
		var start:=Time.get_ticks_usec()
		for i in 10000:
			var draw:=rng.sample_bounded(bound)
			if not draw.ok:quit(3);return
			sum+=int(draw.value.result)
		var elapsed:=Time.get_ticks_usec()-start
		print("RNG ",JSON.stringify([bound,elapsed,sum,rng.capture().value]))
	quit()
