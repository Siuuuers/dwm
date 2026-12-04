from pathlib import Path
import csv,json
from statistics import median
root=Path(__file__).resolve().parent
with (root/'comparison.csv').open('w',newline='') as output:
    writer=csv.writer(output)
    writer.writerow(['host','manual_slots','action','baseline_ms','combined_ms','speedup','faster_pairs','pairs'])
    for host in ('linux','windows'):
        folder=root/host
        for row in json.loads((folder/'results.json').read_text()):
            if row['metric']!='open_ms': continue
            a,b=row['base'],row['draft']
            writer.writerow([host,{'1':0,'7':1,'full':7}[row['route']],row['opening'],round(a,2),round(b,2),round(a/b,2),row['wins'],6])
        for row in json.loads((folder/'lookup.json').read_text()):
            a,b=row['base_ms'],row['candidate_ms']
            writer.writerow([host,{'1':0,'7':1,'full':7}[row['route']],'list',round(a,2),round(b,2),round(a/b,2),row['faster_pairs'],6])
