import pathlib
import re
import zipfile

root = pathlib.Path(__file__).resolve().parent
for name in ["micro", "render"]:
    (root / name).mkdir(exist_ok=True)
with zipfile.ZipFile(root / 'job.zip') as archive:
    member, = [name for name in archive.namelist() if 'Compare dialogue parser' in name]
    lines = archive.read(member).decode('utf-8-sig').splitlines()
case = None
for line in lines:
    record = re.sub(r'^\d{4}-\S+ ', '', line)
    if record.startswith('START_TRIAL '):
        case = record.split()[1]
        records = []
    elif record.startswith('VERIFIED_TRIAL '):
        assert record.split()[1] == case
        (root / f'{case}.log').write_text('\n'.join(records) + '\n')
        case = None
    elif case:
        records.append(record)
assert case is None
