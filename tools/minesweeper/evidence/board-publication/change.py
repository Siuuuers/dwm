from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
old='\tpreload("res://scripts/domain/ReadOnlyData.gd").freeze(value.projection)\n\t_projection = value.projection'
assert s.count(old)==1
s=s.replace(old,'''	var projection: Dictionary = value.projection
	var cells: Array = projection.cells
	for cell: Dictionary in cells:
		cell.actions.make_read_only()
		cell.make_read_only()
	cells.make_read_only()
	projection.make_read_only()
	_projection = projection''')
p.write_text(s)
