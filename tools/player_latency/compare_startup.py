"""Compare two exported DWM packs in alternating fresh Linux processes.

Use the Godot 4.6.3 editor with the Linux gd_libvgm library beside it.
The probe measures headless title and runtime readiness without clearing OS caches.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys

PROBE = Path(__file__).resolve().parents[2] / "tests/manual/benchmark_player_startup.gd"
DESTINATIONS = ("new_acc", "gallery", "settings", "login")
METRICS = ("title_us", "ready_us", "after_title_us", "longest_gap_us") + tuple(
    f"{name}_prefetch_us" for name in DESTINATIONS
)


def observe(engine, pack, directory):
    directory.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith("DWM_")}
    env.update(DWM_STARTUP_AUDIT="1", XDG_DATA_HOME=str(directory))
    log = directory / "startup.log"
    with log.open("w") as stream:
        result = subprocess.run(
            [engine, "--headless", "--main-pack", pack, "--script", PROBE],
            cwd=directory, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=150,
        )
    text = log.read_text()
    lines = [line.removeprefix("PLAYER_STARTUP ") for line in text.splitlines()
             if line.startswith("PLAYER_STARTUP ")]
    if result.returncode or "ERROR:" in text or len(lines) != 1:
        raise RuntimeError(f"Startup failed, inspect {log}")
    sample = json.loads(lines[0])
    title, ready = sample["title_ticks_us"], sample["engine_ticks_us"]
    gap = sample["longest_gap_us"]
    if sample["display"] != "headless" or not 0 < title <= ready or not 0 <= gap <= ready - title:
        raise ValueError(f"Invalid startup observation in {log}")
    prefetch = {f"{name}_prefetch_us": sample["prefetched_us"][name] for name in DESTINATIONS}
    if any(not 0 <= elapsed <= ready - title for elapsed in prefetch.values()):
        raise ValueError(f"Invalid title prefetch timing in {log}")
    return dict(title_us=title, ready_us=ready, after_title_us=ready - title,
                longest_gap_us=gap, validation_at_title=sample["validation_at_title"],
                validation_at_ready=sample["validation_at_ready"], **prefetch)


def summarize(pairs):
    summary = {}
    for metric in METRICS:
        before = [pair["base"][metric] for pair in pairs]
        after = [pair["candidate"][metric] for pair in pairs]
        deltas = [new - old for old, new in zip(before, after)]
        summary[metric] = dict(base_median=statistics.median(before),
                               candidate_median=statistics.median(after),
                               median_paired_change=statistics.median(deltas),
                               faster_pairs=sum(delta < 0 for delta in deltas))
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("engine", "base", "candidate", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--pairs", type=int, default=8)
    args = parser.parse_args()
    if sys.platform != "linux" or args.pairs < 2 or args.pairs % 2:
        parser.error("Use Linux and an even number of measured pairs of at least two")
    engine = args.engine.resolve(strict=True)
    packs = {name: getattr(args, name).resolve(strict=True) for name in ("base", "candidate")}
    report = {
        "engine": subprocess.check_output([engine, "--version"], text=True).strip(),
        "packs": {},
        "pairs": [],
    }
    for name, path in packs.items():
        with path.open("rb") as source:
            if source.read(4) != b"GDPC":
                parser.error(f"Expected a standalone Godot pack at {path}")
            source.seek(0)
            digest = hashlib.file_digest(source, "sha256").hexdigest()
        report["packs"][name] = {"bytes": path.stat().st_size, "sha256": digest}
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    for index in range(args.pairs + 1):
        order = ("base", "candidate") if index % 2 else ("candidate", "base")
        pair = {name: observe(engine, packs[name], output / f"{index}-{name}") for name in order}
        if index == 0:
            report["warmup"] = pair
        else:
            report["pairs"].append(pair)
    report["summary"] = summarize(report["pairs"])
    (output / "results.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report["summary"], indent=2))


if __name__ == "__main__":
    main()
