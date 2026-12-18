"""Replay the authored seven-day benchmark in an isolated Godot user directory."""

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET


TEST = "res://tests/manual/benchmark_aged_scene_advance.gd"
DOCUMENTS = ("profile.json", "desktop-issuer-root.json", "desktop-publications.json")
REFERENCE = Path(__file__).with_name("authored_replay_reference.json")


def digest(value):
    encoded = json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()


def advance_timings(route, elapsed_us):
    """Summarize accept-to-line intervals, excluding setup and boundary captures."""
    if not elapsed_us:
        raise ValueError("Replay contains no timed advances")
    ordered = sorted(elapsed_us)
    slowest = route[elapsed_us.index(ordered[-1])]
    changes = [elapsed_us[i] for i in range(1, len(route)) if route[i][0] != route[i - 1][0]]
    return {
        "advances": len(ordered),
        "total_ms": sum(ordered) / 1000,
        "entry_changes": len(changes),
        "entry_change_ms": sum(changes) / 1000,
        "p50_ms": ordered[math.ceil(len(ordered) * 0.50) - 1] / 1000,
        "p95_ms": ordered[math.ceil(len(ordered) * 0.95) - 1] / 1000,
        "max_ms": ordered[-1] / 1000,
        "slowest_entry": slowest[0],
        "slowest_line": slowest[1],
    }


def replay(project, godot, fps, root):
    env = dict(os.environ)
    data = root / "data"
    if os.name == "nt":
        env.update(APPDATA=str(data), LOCALAPPDATA=str(root / "local"))
        (root / "local").mkdir()
        app = data / "Godot" / "app_userdata" / "DWM"
    else:
        env["XDG_DATA_HOME"] = str(data)
        app = data / "godot" / "app_userdata" / "DWM"
    app.mkdir(parents=True)
    test_root = root / "test"
    test_root.mkdir()
    env["DWM_TEST_ROOT"] = str(test_root)
    # A fresh installation normally creates a random namespace for challenge IDs.
    issuer = {"namespace": "01" * 32, "schema_version": 1, "next_counter": 1,
              "receipts": {}, "allocation_receipts": {}, "day_advance_allocation_receipts": {}}
    (app / "desktop-issuer-root.json").write_text(json.dumps(issuer), encoding="utf-8")
    report = root / "results.xml"
    log = root / "game.log"
    with log.open("wb") as output:
        result = subprocess.run(
            [godot, "--headless", "--fixed-fps", str(fps), "--path", str(project),
             "-s", "addons/gut/gut_cmdln.gd", "-gconfig=", "-gtest=" + TEST,
             "-gjunit_xml_file=" + report.as_posix(), "-gexit"],
            cwd=project, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=300)
    lines = log.read_text(encoding="utf-8-sig").splitlines()
    errors = [line for line in lines if "ERROR:" in line]
    if result.returncode or errors:
        details = "\n".join(errors[:5] or lines[-15:])
        raise RuntimeError(f"Godot replay failed. See {log}\n{details}")
    cases = ET.parse(report).findall(".//testcase")
    if (len(cases) != 1 or cases[0].get("name") != "test_natural_aged_day7_accept"
            or cases[0].get("status") != "pass" or int(cases[0].get("assertions", 0)) <= 0):
        raise RuntimeError(f"Incomplete replay. See {report}")

    return read_observations(lines, log, app)


def read_observations(lines, log, app):
    route = []
    elapsed_us = []
    observations = []
    for line in lines:
        if line.startswith("AUTHORED_WEEK_TIMING "):
            step = json.loads(line.split(" ", 1)[1])
            route.append([step["entry_id"], step["line_id"]])
            elapsed_us.append(step["elapsed_us"] if "elapsed_us" in step else step["elapsed_ms"] * 1000)
        elif line.startswith("AGED_SCENE_ADVANCE "):
            observations.append(json.loads(line.split(" ", 1)[1]))
    if len(observations) != 1:
        raise RuntimeError(f"Expected one final gameplay observation. See {log}")
    state = observations[0]
    for row in state.pop("measurements"):
        route.append(["Day7.A", row["line_id"]])
        elapsed_us.append(row["elapsed_us"])
    for key in ("revision", "process_id", "display_server"):
        del state[key]
    hashes = {name: digest(json.loads((app / name).read_text(encoding="utf-8")))
              for name in DOCUMENTS}
    observed = {"advances": len(route), "route": digest(route), "observed_state": digest(state), **hashes}
    return observed, advance_timings(route, elapsed_us)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[2])
    args = parser.parse_args()
    project = args.project.resolve()
    parent = project / ".godot" / "phase2r_tests"
    parent.mkdir(parents=True, exist_ok=True)
    reference = json.loads(REFERENCE.read_text(encoding="utf-8"))
    for fps in (30, 60, 144):
        root = Path(tempfile.mkdtemp(prefix=f"authored-replay-{fps}-", dir=parent))
        observed, timings = replay(project, args.godot, fps, root)
        print(f"AUTHORED_REPLAY {fps} {json.dumps(observed, sort_keys=True)}", flush=True)
        if observed != reference["result"]:
            different = [key for key in observed if observed[key] != reference["result"].get(key)]
            raise SystemExit(f"Replay differs from {reference['baseline']} at {fps} FPS "
                             f"in {', '.join(different)}. See {root}")
        print(f"AUTHORED_ADVANCE_TIMINGS {fps} {json.dumps(timings, sort_keys=True)}", flush=True)


if __name__ == "__main__":
    main()
