import csv,json
from pathlib import Path
root=Path(__file__).resolve().parent
def rows(name): return list(csv.DictReader((root/name).open()))
r=rows('reconstruction.csv')
assert len(r)==28 and all(len(x['matched_minutes'].split())==1 for x in r)
r=rows('build-differences.csv')
assert len(r)==24 and all(int(x['full_image_pixels_changed'])==0 for x in r)
r=rows('clock-differences.csv')
assert len(r)==48 and all(int(x['outside_clock'])==0 for x in r)
r=rows('captures.csv')
for loc in ['en','ja']:
 assert len({x['records_hash'] for x in r if x['locale']==loc})==1
assert len({x['records_hash'] for x in r})==2
print('Verified earlier hashes, full screenshot equality, clock bounds, and corrected Records hashes.')
