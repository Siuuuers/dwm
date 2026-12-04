"""Supply the nine Linux user data locations as arguments, in trial order."""
import csv,hashlib,json,sys
from pathlib import Path
r=Path(__file__).resolve().parent
def digest(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()).hexdigest()
trials='1-base 2-parent 3-draft 4-draft 5-base 6-parent 7-parent 8-draft 9-base'.split()
assert len(sys.argv[1:])==len(trials)
with (r/'save-checks.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['trial','normalized_save_sha256','normalized_proof_sha256','file_sha256'])
    ref=None
    for trial,data in zip(trials,sys.argv[1:]):
        root=Path(data)/'godot/app_userdata/DWM'
        raw=(root/'saves/slot_1.json').read_bytes();save=json.loads(raw)
        proof=json.loads((root/'scene-completion-proof.json').read_bytes())
        for key in ('hhmm','unix_seconds'):del save['saved_time'][key]
        del proof['process_id']
        checksum=proof.pop('slot_sha256')
        assert hashlib.sha256(raw).hexdigest()==checksum
        actual=(digest(save),digest(proof))
        if ref is None:ref=actual
        assert actual==ref,trial
        w.writerow([trial,*actual,checksum])
