"""Compare two fully imported game checkouts on the same Linux display."""
import argparse
import csv
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
for arg in ("baseline", "candidate", "engine", "output"):
    parser.add_argument("--" + arg, type=Path, required=True)
parser.add_argument("--verbose", action="store_true", help="Match the staged Linux comparison")
args = parser.parse_args()
manual = Path(__file__).resolve().parents[1]
probe = Path(__file__).with_name("frame-stages.gd")
with args.output.open("w", newline="") as f:
    writer = None
    for pair in range(5):
        for locale in ("en", "ja"):
            order = ["base","candidate"] if (pair + (locale == "ja")) % 2 == 0 else ["candidate","base"]
            for build in order:
                game = args.baseline if build.startswith("base") else args.candidate
                with tempfile.TemporaryDirectory() as home:
                    user = Path(home) / "godot/app_userdata/DWM"
                    user.mkdir(parents=True)
                    for name in ["profile.json", "profile.json.bak"]:
                        shutil.copyfile(manual / "empty-gallery-profile" / (locale + ".json"), user / name)
                    original = {p: p.read_bytes() for p in user.rglob("*") if p.is_file()}
                    env = dict(os.environ, XDG_DATA_HOME=home, TEST_LOCALE=locale, PROFILE_CASE="empty",
                               LIBGL_ALWAYS_SOFTWARE="1", GALLERY_LABELS=str(manual / "gallery-labels.json"))
                    flags = ["--verbose"] if args.verbose else []
                    proc = subprocess.run([args.engine,*flags,"--path",game,"--rendering-method","gl_compatibility",
                                           "--audio-driver","Dummy","-s",probe],
                                          env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                          text=True, timeout=60)
                    if proc.returncode or "SCRIPT ERROR:" in proc.stdout or "\nERROR:" in proc.stdout:
                        raise RuntimeError(proc.stdout)
                    assert all(p.read_bytes() == v for p,v in original.items())
                    row, = [json.loads(line[8:]) for line in proc.stdout.splitlines() if line.startswith("GALLERY ")]
                    row.update(pair=pair, profile="empty", build=build)
                    if writer is None:
                        writer = csv.DictWriter(f, fieldnames=row.keys())
                        writer.writeheader()
                    writer.writerow(row)
                    f.flush()
