from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
assignment='\tlabel.text = preload("res://scripts/localization/StoryLocalization.gd").display_markup(text)'
mount='\t_rows.add_child(label)'
before=assignment+'\n'+mount
assert s.count(before)==1
p.write_text(s.replace(before,mount+'\n'+assignment))
