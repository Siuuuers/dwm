from pathlib import Path
p=Path('scripts/ui/minesweeper/MinesweeperWorksheet.gd')
s=p.read_text();key='const SHEET := preload("res://scripts/ui/minesweeper/MinesweeperInformationSheet.gd")\n';assert key in s;s=s.replace(key,'')
s=s.replace('var information_sheet: Control','var _information_sheet_script: Script\nvar information_sheet: Control').replace('var sheet: Control = SHEET.new()','if _information_sheet_script == null:\n\t\t_information_sheet_script = load("res://scripts/ui/minesweeper/MinesweeperInformationSheet.gd")\n\tvar sheet: Control = _information_sheet_script.new()')
p.write_text(s)
