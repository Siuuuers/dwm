import json
from itertools import product
from pathlib import Path
root=Path(__file__).resolve().parent
records=json.loads((root/'windows-access.json').read_text())
assert [(r['locale'],r['version'],r['trial']) for r in records]==list(product(('en','dual'),('base','draft'),range(4)))
for record in records:
    assert record['labels']==record['expected'] and len(record['labels'])==9 and record['back']==1
    assert record['labels']==next(r['labels'] for r in records if r['locale']==record['locale'])
print(f'{len(records)} Windows UI Automation observations verified')
