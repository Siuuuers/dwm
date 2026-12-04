from pathlib import Path
p=Path('scripts/ui/minesweeper/MinesweeperCell.gd')
s=p.read_text()
s=s.replace('func _draw() -> void:', '''var bench_total := 0
var bench_calls := 0
var bench_metrics := 0
var bench_name := 0
var bench_text := 0

func _draw() -> void:
	var start := Time.get_ticks_usec()
	_draw_contents()
	bench_total += Time.get_ticks_usec() - start
	bench_calls += 1

func _draw_contents() -> void:''')
s=s.replace('var measure: Vector2', 'var metrics_start := Time.get_ticks_usec()\n\t\tvar measure: Vector2').replace('if font.get_font_name()', 'var name_start := Time.get_ticks_usec()\n\t\tif font.get_font_name()').replace('\n\t\tdraw_string(font,baseline', '\n\t\tvar draw_start := Time.get_ticks_usec()\n\t\tdraw_string(font,baseline')
needle='draw_string(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,ink)'
assert needle in s
p.write_text(s.replace(needle,needle+'''
		var finish := Time.get_ticks_usec()
		bench_metrics += name_start - metrics_start
		bench_name += draw_start - name_start
		bench_text += finish - draw_start'''))
