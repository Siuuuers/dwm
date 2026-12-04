from pathlib import Path
from PIL import Image, ImageChops
from collections import Counter
import sys,json
root=Path(__file__).resolve().parent
version=sys.argv[1] if len(sys.argv)>1 else 'draft'
for name in ('save','save-settled','load','load-settled'):
    a,b=(Image.open(root/v/(name+'.png')).convert('RGB') for v in ('base',version))
    dif=ImageChops.difference(a,b)
    area=(250,110,990,570)
    interior=dif.crop(area)
    bounds=interior.getbbox()
    if bounds: bounds=[bounds[0]+area[0],bounds[1]+area[1],bounds[2]+area[0],bounds[3]+area[1]]
    print(name,a.size,'entire frame',dif.getbbox(),'drawer region',bounds,'region changed pixels',sum(1 for px in interior.getdata() if any(px)))
