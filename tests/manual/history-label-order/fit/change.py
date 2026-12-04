from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
line='\tlabel.fit_content = true\n'
mount='\t_rows.add_child(label)\n'
assert s.count(line)==s.count(mount)==1
p.write_text(s.replace(line,'').replace(mount,mount+line))
