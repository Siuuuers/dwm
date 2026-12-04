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
mode = parser.add_mutually_exclusive_group()
mode.add_argument("--archive-blocks", action="store_true")
mode.add_argument("--idle-frames", action="store_true")
args = parser.parse_args()
manual = Path(__file__).resolve().parents[1]
cases = [("archive", "en")] if args.archive_blocks else [("empty", "en"), ("empty", "ja"), ("archive", "en")]
if args.idle_frames:
    cases = [("empty","en"),("empty","ja")]
probe = Path(__file__).with_name("idle-frames.gd") if args.idle_frames else manual / "gallery-return.gd"
blocks = [
    ["base1","candidate1","candidate2","base2"], ["candidate1","base2","base1","candidate2"],
    ["base2","candidate2","candidate1","base1"], ["candidate2","base1","base2","candidate1"],
]
with args.output.open("w", newline="") as f:
    writer = None
    for pair in range(5):
        for case, locale in cases:
            order = ["base","candidate"] if (pair + (locale == "ja")) % 2 == 0 else ["candidate","base"]
            for build in blocks[pair % 4] if args.archive_blocks else order:
                game = args.baseline if build.startswith("base") else args.candidate
                with tempfile.TemporaryDirectory() as home:
                    user = Path(home) / "godot/app_userdata/DWM"
                    if case == "archive":
                        shutil.copytree(manual / "issuer-title-profile", user, ignore=shutil.ignore_patterns("*.ja"))
                    else:
                        user.mkdir(parents=True)
                        for name in ["profile.json","profile.json.bak"]:
                            shutil.copyfile(manual / "empty-gallery-profile" / (locale + ".json"), user / name)
                    original = {p: p.read_bytes() for p in user.rglob("*") if p.is_file()}
                    env = dict(os.environ, XDG_DATA_HOME=home, TEST_LOCALE=locale, PROFILE_CASE=case,
                               LIBGL_ALWAYS_SOFTWARE="1", GALLERY_LABELS=str(manual / "gallery-labels.json"))
                    proc = subprocess.run([args.engine,"--path",game,"--rendering-method","gl_compatibility",
                                           "--audio-driver","Dummy","-s",probe],
                                          env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                          text=True, timeout=60)
                    if proc.returncode or "SCRIPT ERROR:" in proc.stdout or "\nERROR:" in proc.stdout:
                        raise RuntimeError(proc.stdout)
                    assert all(p.read_bytes() == v for p,v in original.items())
                    row, = [json.loads(line[8:]) for line in proc.stdout.splitlines() if line.startswith("GALLERY ")]
                    row.update(pair=pair, profile=case, build=build)
                    if writer is None:
                        writer = csv.DictWriter(f, fieldnames=row.keys())
                        writer.writeheader()
                    writer.writerow(row)
                    f.flush()
