import csv,json,statistics
from pathlib import Path
r=Path(__file__).resolve().parent
with (r/'panel-stages.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['trial','presentations','valid_ms','measure_and_configure_ms','register_ms','worksheet_ms','availability_ms','cell_validations','inclusive_cell_validation_ms'])
    reference=None
    for trial in ['1-parent','2-draft']:
        data=[line.split(' ',2) for line in (r/'trace'/f'{trial}.log').read_text().splitlines() if line.startswith('PANEL_COST ')]
        revisions=[v[1] for v in data]
        if reference is None:reference=revisions
        assert revisions==reference and len(data)>120
        values=[json.loads(row[2]) for row in data]
        w.writerow([trial,len(data),*[round(statistics.median(column)/(1 if i==5 else 1000),3) for i,column in enumerate(zip(*values))]])
for key in ['ROUND_STATE ', 'ROUND_LAYOUT ', 'ROUND_PIXELS ']:
    def select(name):
        return [line for line in (r/'trace'/name).read_text().splitlines() if line.startswith(key)]
    assert select('1-parent.log') == select('2-draft.log') and select('1-parent.log')
