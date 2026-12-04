from pathlib import Path
p=Path('scripts/ui/minesweeper/MinesweeperCell.gd')
s=p.read_text().replace('func _draw() -> void:', '''var draw_calls := 0
var draw_usec := 0

func _draw() -> void:
	var before := Time.get_ticks_usec()
	_draw_contents()
	draw_usec += Time.get_ticks_usec() - before
	draw_calls += 1

func _draw_contents() -> void:''')
p.write_text(s)
