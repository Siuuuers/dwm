from pathlib import Path
from fontTools.ttLib import TTFont
from hashlib import sha256
import sys
p=Path(sys.argv[1])
font=TTFont(p,lazy=True,recalcTimestamp=False)
font.flavor='woff'
font.save('font/fallback.woff',reorderTables=False)
encoded=TTFont('font/fallback.woff',lazy=True)
assert set(font.reader.keys())==set(encoded.reader.keys())
for tag in font.reader.keys():
    a,b=font.reader[tag],encoded.reader[tag]
    if tag=='head':
        a,b=a[:8]+a[12:],b[:8]+b[12:]
    assert a==b,tag
    print(tag,sha256(a).hexdigest())
print('OTF bytes',p.stat().st_size,'WOFF bytes',Path('font/fallback.woff').stat().st_size)
