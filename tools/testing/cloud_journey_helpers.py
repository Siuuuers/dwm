"""Shared Linux process and capture helpers for the rendered journey probes."""

from __future__ import annotations

import hashlib
import json
import os
from collections import Counter
from pathlib import Path
import re
import shutil
import signal
import struct
import subprocess
import time
from datetime import datetime, timezone


TIMEOUT_SECONDS = 600
ERROR_PATTERN = re.compile(
    r"SCRIPT ERROR:|(?:^|\s)ERROR:|Unicode parsing error|Unexpected NUL character|"
    r"Parse Error:|\bPLAYABLE_[A-Z0-9_]*_FAIL:", re.MULTILINE,
)
ANSI_PATTERN = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def contained_path(root: Path, candidate: Path, *, strict: bool = True) -> Path:
    """Check lexical containment and every existing component before resolving links."""
    base = Path(os.path.abspath(root))
    path = Path(os.path.abspath(candidate))
    try:
        relative = path.relative_to(base)
    except ValueError as error:
        raise RuntimeError(f"PATH_OUTSIDE_ROOT: {path} is outside {base}") from error
    if strict and path == base:
        raise RuntimeError(f"PATH_NOT_STRICT_DESCENDANT: {path}")
    cursor = base
    for component in ("", *relative.parts):
        if component:
            cursor = cursor / component
        if cursor.is_symlink():
            raise RuntimeError(f"PATH_SYMLINK: {cursor}")
    return path


def make_directory(root: Path, directory: Path) -> Path:
    directory = contained_path(root, directory)
    directory.mkdir(parents=True, exist_ok=True)
    return contained_path(root, directory)


def write_json(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def stop_process_group(process: subprocess.Popen) -> None:
    """Retire Xvfb and Godot together so a timed-out case cannot affect its successor."""
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(process.pid, sig)
        except ProcessLookupError:
            return
        try:
            process.wait(timeout=5)
            # The leader can exit before a child. Retire any surviving group members.
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            return
        except subprocess.TimeoutExpired:
            continue
    raise RuntimeError("WATCHDOG_PROCESS_GROUP_DID_NOT_EXIT")


def run_process(argv: list[str], env: dict[str, str], repository: Path, folder: Path, phase: str) -> dict:
    stdout_path = folder / f"{phase}.stdout.txt"
    stderr_path = folder / f"{phase}.stderr.txt"
    receipt = {
        "argv": argv, "started_at_utc": utc_now(), "timeout_seconds": TIMEOUT_SECONDS,
        "stdout": str(stdout_path), "stderr": str(stderr_path), "timed_out": False,
    }
    started = time.monotonic()
    write_json(folder / f"{phase}.process.json", receipt)
    try:
        with stdout_path.open("wb") as stdout, stderr_path.open("wb") as stderr:
            process = subprocess.Popen(
                argv, cwd=repository, env=env, stdin=subprocess.DEVNULL,
                stdout=stdout, stderr=stderr, start_new_session=True,
            )
            try:
                receipt["exit_code"] = process.wait(timeout=TIMEOUT_SECONDS)
            except subprocess.TimeoutExpired:
                receipt["timed_out"] = True
                stop_process_group(process)
                receipt["exit_code"] = process.returncode
            except BaseException:
                stop_process_group(process)
                raise
    except Exception as error:
        receipt["process_error"] = str(error)
        raise
    finally:
        receipt["ended_at_utc"] = utc_now()
        receipt["elapsed_seconds"] = round(time.monotonic() - started, 3)
        write_json(folder / f"{phase}.process.json", receipt)
    return receipt


def read_log(path: Path) -> str:
    return ANSI_PATTERN.sub("", path.read_text(encoding="utf-8", errors="replace"))


def process_failures(receipt: dict, log_path: Path) -> list[str]:
    failures = []
    if receipt["timed_out"]:
        failures.append(f"WATCHDOG_TIMEOUT: {TIMEOUT_SECONDS} seconds")
    if receipt["exit_code"] != 0:
        failures.append(f"PROCESS_EXIT: {receipt['exit_code']}")
    for path in (Path(receipt["stdout"]), Path(receipt["stderr"]), log_path):
        if not path.is_file():
            failures.append(f"LOG_MISSING: {path.name}")
            continue
        lines = read_log(path).splitlines()
        for index, line in enumerate(lines):
            if ERROR_PATTERN.search(line):
                # Preserve bounded engine locations/backtraces in supported job logs.
                # Artifact downloads may be unavailable to the diagnosing client.
                context = "\n    ".join(item.strip() for item in lines[index:index + 6])
                failures.append(f"{path.name}: {context}")
        # Resource paths identify their owners. Summarize the opaque instances
        # and orphaned names separately so they cannot crowd paths out of logs.
        resource_paths = list(dict.fromkeys(line.strip() for line in lines if "Resource still in use:" in line))
        leaked_types = Counter(match.group(1) for line in lines
                               if (match := re.search(r"Leaked instance: ([^:]+):", line)))
        orphan_names = sum("Orphan StringName:" in line for line in lines)
        if resource_paths or leaked_types or orphan_names:
            counts = {"resources": len(resource_paths), "leaked_types": dict(leaked_types), "orphan_names": orphan_names}
            failures.append(f"{path.name}: LIFETIME_DIAGNOSTICS {json.dumps(counts, sort_keys=True)}\n    "
                            + "\n    ".join(resource_paths[:128]))
    return list(dict.fromkeys(failures))


def marker_count(text: str, marker: str) -> int:
    return len(re.findall(r"^" + re.escape(marker) + r":", text, re.MULTILINE))


def collect_captures(repository: Path, user_dir: Path, folder: Path, case: dict) -> tuple[list[dict], list[str]]:
    source = contained_path(user_dir, user_dir / "evidence" / case["evidence_folder"])
    target = make_directory(repository, folder / "captures")
    captures, failures = [], []
    for path in sorted(source.glob("*.png")):
        path = contained_path(user_dir, path)
        raw = path.read_bytes()
        if len(raw) < 24 or raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR":
            failures.append(f"INVALID_PNG: {path.name}")
            continue
        width, height = struct.unpack(">II", raw[16:24])
        if width == 0 or height == 0:
            failures.append(f"EMPTY_PNG: {path.name}")
            continue
        destination = contained_path(repository, target / path.name)
        shutil.copyfile(path, destination)
        captures.append({
            "file": str(destination), "source": str(path), "width": width, "height": height,
            "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest(),
        })
    actual = {Path(capture["file"]).name for capture in captures}
    expected = set(case["captures"])
    failures.extend(f"CAPTURE_MISSING: {name}" for name in sorted(expected - actual))
    failures.extend(f"CAPTURE_UNEXPECTED: {name}" for name in sorted(actual - expected))
    return captures, failures
