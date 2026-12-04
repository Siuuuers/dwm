from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
assert s.count('\t_roles = roles')==1
s=s.replace('\t_roles = roles','\tvar text_color_changed: bool = _roles.get(&"text") != roles[&"text"]\n\t_roles = roles')
old='''	for row: Node in _rows.get_children():
		if row is RichTextLabel:
			row.add_theme_color_override(&"default_color", _roles[&"text"])'''
assert s.count(old)==1
p.write_text(s.replace(old,'\tif text_color_changed:\n'+'\n'.join('\t'+x for x in old.splitlines())))
