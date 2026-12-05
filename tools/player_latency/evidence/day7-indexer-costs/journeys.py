from pathlib import Path
from statistics import median
from report import trial
import csv

metrics=['Early login to drawn caption','Engine start through restored caption','Load to drawn caption']
with open('journeys.csv','w') as f:
    out=csv.writer(f)
    out.writerow(['cohort','variant','pair',*metrics])
    for folder, variants in [('linux',('original','profiled')),('first',('baseclass','audio')),('independent',('script','resource'))]:
        for variant in variants:
            values=[]
            for i in range(6):
                recorded=trial(Path(folder,f'{i}-{variant}.log'))[3]
                times=[recorded[name]/1000 for name in metrics]
                out.writerow([folder,variant,i,*times])
                values.append(times)
            print(folder,variant,*(round(median(col),2) for col in zip(*values)))
