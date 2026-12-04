import sys
from pathlib import Path
p=Path(sys.argv[1])
s=p.read_text()
dock='\tvar probe_dock: Control = DOCK.new()\n\tvar probe_sheet: Control = SHEET.new()\n'
s=s.replace(dock,'')
mark='\tif valid: valid = probe_dock._configure_context'
assert s.count(mark)==1
s=s.replace(mark,'''\t# The dock and assignment sheet depend on the register only through its height.
\tif valid and not _measured_key.is_empty() and settings == _measured_key[0] \\
\t\t\tand claimed == _measured_key[2] and probe_register.size.y == _measured.register_height:
\t\tclaimed.make_read_only()
\t\t_measured_key = [settings,probe_register.public_view,claimed]
\t\t_measured = {"band":_measured.band,"register_height":probe_register.size.y}
\t\tprobe_register.free()
\t\treturn _measured
'''+dock+mark)
p.write_text(s)
