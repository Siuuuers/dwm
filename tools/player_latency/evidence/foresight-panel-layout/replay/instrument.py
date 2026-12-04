from pathlib import Path
p=Path('scripts/ui/minesweeper/MinesweeperPanel.gd')
s=p.read_text()
needle='var settings := [locale,percent,large,palette,high_contrast,colour_preset,font_style,day,scene,worksheet.view_controls_external,layout_height]'
assert s.count(needle)==1
s=s.replace(needle,needle+'''
	var args := [facts,claimed,locale,percent,large,palette,high_contrast,colour_preset,font_style,day,scene,worksheet.view_controls_external,layout_height]
	print("LAYOUT_INPUT ", var_to_bytes(args).hex_encode())''')
# Mark cache returns and fresh measurements to preserve the input / result pairs.
s=s.replace('if [settings,facts,claimed] == _measured_key: return _measured','if [settings,facts,claimed] == _measured_key:\n\t\tprint("LAYOUT_VALUE ", var_to_bytes(_measured).hex_encode())\n\t\treturn _measured')
s=s.replace('_measured = result\n\treturn result','_measured = result\n\tprint("LAYOUT_VALUE ", var_to_bytes(result).hex_encode())\n\treturn result')
p.write_text(s)
