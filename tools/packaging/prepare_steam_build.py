"""Stage an unchanged validated Windows export as a minimal Steam content folder.

Input is the inner DWM-windows-x86_64-validation.zip from Actions.
No engine run, upload, or Steam publication. Output directories must be new.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import struct
import tempfile
import zipfile


ZIP_LOCAL = struct.Struct("<4s5H3I2H")
ZIP_CENTRAL = struct.Struct("<4s6H3I5H2I")
ZIP_END = struct.Struct("<4s4H2IH")
DOS_EPOCH = 0x21
UNIX_VERSION_20 = 0x0314

RUNTIME_FILES = {
    "DWM.exe", "DWM.pck", "gd_libvgm.windows.template_release.x86_64.single.dll",
    "accesskit.x86_64.dll", "x86_64/D3D12Core.dll", "x86_64/d3d12SDKLayers.dll",
    "WinPixEventRuntime.dll",
}


def digest(stream, destination=None):
    result = hashlib.sha256()
    while chunk := stream.read(1024 * 1024):
        result.update(chunk)
        if destination is not None:
            destination.write(chunk)
    return result.hexdigest()


def copy_export_deflate(source_path, entries, archive):
    """Reuse only the exporter's fixed-date, plain Deflate ZIP32 records."""
    if len(entries) >= 65535 or source_path.stat().st_size >= 0xffffffff:
        return False
    directory = bytearray()
    spans = []
    offset = 0
    with source_path.open("rb") as source:
        for entry in entries:
            if (entry.compress_type != zipfile.ZIP_DEFLATED or entry.flag_bits or
                    not entry.filename.isascii() or entry.file_size >= 0xffffffff):
                return False
            name = entry.filename.encode("ascii")
            fields = (20, 0, zipfile.ZIP_DEFLATED, 0, DOS_EPOCH, entry.CRC,
                      entry.compress_size, entry.file_size, len(name), 0)
            header = ZIP_LOCAL.pack(b"PK\x03\x04", *fields) + name
            source.seek(entry.header_offset)
            if source.read(len(header)) != header:
                return False
            length = len(header) + entry.compress_size
            spans.append((entry.header_offset, length))
            directory.extend(ZIP_CENTRAL.pack(b"PK\x01\x02", UNIX_VERSION_20, *fields,
                                              0, 0, 0, 0o100644 << 16, offset))
            directory.extend(name)
            offset += length
        with archive.open("xb") as target:
            for start, remaining in spans:
                source.seek(start)
                while remaining:
                    chunk = source.read(min(remaining, 1024 * 1024))
                    if not chunk:
                        raise ValueError("Truncated export member")
                    target.write(chunk)
                    remaining -= len(chunk)
            target.write(directory)
            target.write(ZIP_END.pack(b"PK\x05\x06", 0, 0, len(entries), len(entries), len(directory), offset, 0))
    return True


def stage(validated_zip, output):
    game = output / "game-build"
    game.mkdir()
    archive = output / "game-build.zip"
    with zipfile.ZipFile(validated_zip) as source:
        names = source.namelist()
        if len(names) != len(set(names)):
            raise ValueError("Duplicate input members")
        receipt = json.loads(source.read("validation.json"))
        if receipt.get("ok") is not True or receipt.get("smoke", {}).get("ok") is not True:
            raise ValueError("Input export did not pass validation")
        expected = {row["path"]: row for row in receipt["files"]}
        if len(expected) != len(receipt["files"]):
            raise ValueError("Duplicate receipt members")
        files = {entry.filename for entry in source.infolist() if not entry.is_dir()}
        if files != set(expected) | {"validation.json"}:
            raise ValueError("Unexpected or missing export files")
        if not {"DWM.exe", "DWM.pck", "licenses/Godot/LICENSE.txt"} <= set(expected):
            raise ValueError("Required runtime or license file missing")
        for name, record in expected.items():
            path = PurePosixPath(name)
            if path.as_posix() != name or path.is_absolute() or ".." in path.parts or ":" in name or "\\" in name:
                raise ValueError("Unsafe member path")
            if name not in RUNTIME_FILES and not name.startswith("licenses/"):
                raise ValueError("Unexpected runtime member: " + name)
            destination = game / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            with source.open(name) as member, destination.open("xb") as staged:
                checksum = digest(member, staged)
                if staged.tell() != record["bytes"] or checksum != record["sha256"]:
                    raise ValueError("Validated bytes changed: " + name)
        entries = [source.getinfo(name) for name in sorted(expected)]
    if not copy_export_deflate(validated_zip, entries, archive):
        with zipfile.ZipFile(archive, "w") as target:
            for name in sorted(expected):
                entry = zipfile.ZipInfo(name)
                entry.create_system = 3
                entry.external_attr = 0o100644 << 16
                entry.compress_type = zipfile.ZIP_DEFLATED
                entry.file_size = expected[name]["bytes"]
                with (game / name).open("rb") as staged, target.open(entry, "w") as member:
                    shutil.copyfileobj(staged, member)
    with zipfile.ZipFile(archive) as check:
        if check.namelist() != sorted(expected):
            raise ValueError("Output member mismatch")
        for name, record in expected.items():
            with check.open(name) as member:
                if digest(member) != record["sha256"]:
                    raise ValueError("Output bytes changed: " + name)
    with archive.open("rb") as stream:
        archive_hash = digest(stream)
    summary = {"source_commit": receipt["commit"], "files": len(expected),
               "runtime_bytes_unchanged": True, "steam_review_approved": False,
               "zip_sha256": archive_hash, "zip_bytes": archive.stat().st_size,
               "removed": ["validation.json"], "launch_executable": "DWM.exe"}
    (output / "package-receipt.json").write_text(json.dumps(summary, indent=2) + "\n")
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("validated_zip", type=Path)
    parser.add_argument("output_directory", type=Path)
    args = parser.parse_args()
    output = args.output_directory
    output.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(dir=output) as work:
        staging = Path(work)
        summary = stage(args.validated_zip, staging)
        for name in ("game-build", "game-build.zip", "package-receipt.json"):
            (staging / name).rename(output / name)
    print(json.dumps(summary))


if __name__ == "__main__":
    main()
