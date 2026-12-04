from pathlib import Path
import sys, json
import zipfile
here = Path(__file__).resolve().parent
with zipfile.ZipFile(here / 'samples.zip') as archive:
    for pair in range(1, 7):
        for version, label in [('base', 'base'), ('draft', 'candidate')]:
            for case, key in [('day1', '1'), ('day7', '7'), ('full', 'full')]:
                name = f'{case}-{label}-{pair}.log'
                path, = [path for path in archive.namelist() if Path(path).name == name]
                text = archive.read(path).decode('utf-8-sig')
                assert text.count('DRAWER {') == 4 and text.count('LOOKUP {') == 1
                (here / f'{version}-{key}-{pair}.log').write_text(text)
