import base64,hashlib,io,json,csv,re
from pathlib import Path
from PIL import Image,ImageChops
p=Path(__file__).resolve().parent
physical=[];cross={};cross_rows=[];rows=[];images_dir=p/'captures';images_dir.mkdir(exist_ok=True)
def rect(s):
 vals=list(map(float,re.findall(r'-?\d+(?:\.\d+)?',s)))
 x,y,w,h=map(int,vals);return (x,y,x+w,y+h)
for host,num in [('linux',2),('windows',4)]:
 for lang in ['en','dual']:
  for i in range(1,num+1):
   contents=[]
   for v in ['base','plain']:
    trial=f'{v}-{lang}-{i}';d=p if host=='linux' else p/'windows';ls=(d/(trial+'.log')).read_text().splitlines()
    assert 'LIBRARY_DONE '+str(lang=='dual').lower() in ls
    errors=[x for x in ls if x.startswith(('ERROR:','SCRIPT ERROR:'))]
    assert not any(host!='linux' or x!='ERROR: Parameter "synth" is null.' for x in errors)
    def rec(k):return [json.loads(x[len(k)+1:]) for x in ls if x.startswith(k+' ')]
    geom=rec('CROP_GEOMETRY');assert len(geom)==2 and geom[0]==geom[1];geom=geom[0]
    px=rec('PAPER_DRAW');assert len(px)==10
    assert all(s[1]==geom[-1] for s in px)
    png=base64.b64decode(''.join(x[11:] for x in ls if x.startswith('FULL_FRAME ')),validate=True)
    image=Image.open(io.BytesIO(png)).convert('RGBA')
    patch=image.crop(rect(geom[-1]));assert patch.size[0]>0 and patch.size[1]>0
    assert hashlib.sha256(patch.tobytes()).hexdigest()==px[0][2],(host,lang,v,i,geom)
    logical_rect=rect(geom[2]);lw,lh=image.size
    logical_crop=(logical_rect[0],logical_rect[1],min(lw,logical_rect[2]),min(lh,logical_rect[3]))
    view=rect(geom[1])
    rect_in_frame=tuple(round((n-view[j%2])*(lw if j%2==0 else lh)/(view[2+j%2]-view[j%2])) for j,n in enumerate(logical_rect))
    pixels=image.crop(rect_in_frame)
    assert len(pixels.getcolors(pixels.width*pixels.height))>1
    physical.append([host,lang,i,v,str(rect_in_frame),hashlib.sha256(pixels.tobytes()).hexdigest()])
    stamp=(host,lang)
    if stamp not in cross:cross[stamp]=image.copy()
    diff=ImageChops.difference(image.convert('RGB'),cross[stamp].convert('RGB'))
    cross_rows.append([host,lang,trial,str(diff.getbbox()),str(diff.crop(logical_crop).getbbox()),str(diff.crop(rect(geom[-1])).getbbox())])
    if i==1:(images_dir/f'{host}-{trial}.png').write_bytes(png)
    (d/(trial+'.compact')).write_text('\n'.join(x for x in ls if not x.startswith('FULL_FRAME '))+'\n')
    contents.append((geom,px,image,rec('LIBRARY_STATE')))
   (ga,a,ia,sa),(gb,b,ib,sb)=contents
   assert ga==gb and sa==sb
   diff=ImageChops.difference(ia.convert('RGB'),ib.convert('RGB')).getbbox()
   rows.append([host,lang,i,*ga,sum(ra[2]==rb[2] for ra,rb in zip(a,b)),len(a),str(diff)])
with (p/'regions.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow('host language block physical_frame visible_viewport logical_rectangle transformed_rectangle captured_rectangle matches comparisons full_frame_difference_bounds'.split());w.writerows(rows)

with (p/'across-frames.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow('host language trial full_difference old_crop_difference corrected_crop_difference'.split());w.writerows(cross_rows)

for host in ['linux','windows']:
 for lang in ['en','dual']:
  assert len({r[-1] for r in physical if r[:2]==[host,lang]})==1
with (p/'first-passage.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow('host language pair build frame_rectangle pixel_hash'.split());w.writerows(physical)
