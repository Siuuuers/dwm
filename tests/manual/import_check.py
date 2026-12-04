from pathlib import Path
import sys
game=Path(sys.argv[1])
files=sorted((game/'.godot/imported').glob('source-han*.fontdata'))
assert len(files)==4
for file in files:
    with file.open('rb') as f:assert f.read(4)==(b'RSCC' if sys.argv[2]=='base' else b'RSRC'), file
