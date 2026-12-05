from hashlib import sha256
from pathlib import Path
from PIL import Image
from report import records,trial

for variant in ('full','omit'):
    original=Path('catalog',variant+'.log')
    replay=Path('images',variant+'.log')
    assert trial(original)[:3]==trial(replay)[:3]
    assert records(original,'RARE_IMAGE')==records(replay,'RARE_IMAGE')
    for lang,rect,digest in records(replay,'RARE_IMAGE'):
        img=Image.open(Path('images',f'{variant}-{lang}.png'))
        assert img.size==(96,96) and sha256(img.convert('RGBA').tobytes()).hexdigest()==digest
        print(variant,lang,'pixel bounds',img.convert('RGBA').getchannel('A').getbbox())
