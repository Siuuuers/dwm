"""Reproduce the Godot 4.6.3 pixel font resources with zstandard==0.25.0.

Run without arguments to check the committed resources. To rebuild, supply a
directory containing the original compressed FontFile resources. Each rebuilt
file must match the registered SHA-256 before it can replace a project file.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

import zstandard as zstd


FONTS = Path(__file__).resolve().parents[2] / "assets/ui/gallery/fonts"
BLOCK = 2 * 1024 * 1024
HEADER = struct.Struct("<4sIII")


def unpack(raw: bytes) -> bytes:
    magic, mode, block, length = HEADER.unpack_from(raw)
    if magic != b"RSCC" or mode != 2 or not block:
        raise ValueError("Expected a Zstandard-compressed Godot resource")
    # FileAccessCompressed includes a final block even for an exact multiple.
    count = length // block + 1
    sizes = struct.unpack_from(f"<{count}I", raw, HEADER.size)
    offset = HEADER.size + 4 * count
    decoder = zstd.ZstdDecompressor()
    data = bytearray()
    for size in sizes:
        chunk = decoder.decompress(raw[offset:offset + size], max_output_size=block)
        if len(chunk) != min(block, length - len(data)):
            raise ValueError("Unexpected decompressed block length")
        data.extend(chunk)
        offset += size
    if raw[offset:] != magic:
        raise ValueError("Invalid resource footer")
    return bytes(data)


def pack(data: bytes) -> bytes:
    encoder = zstd.ZstdCompressor(level=19)
    chunks = [encoder.compress(data[i:i + BLOCK]) for i in range(0, len(data) + 1, BLOCK)]
    sizes = b"".join(struct.pack("<I", len(chunk)) for chunk in chunks)
    return HEADER.pack(b"RSCC", 2, BLOCK, len(data)) + sizes + b"".join(chunks) + b"RSCC"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild-from", type=Path)
    source = parser.parse_args().rebuild_from
    if zstd.ZSTD_VERSION != (1, 5, 7):
        parser.error("Use libzstd 1.5.7 for byte-identical compression")
    manifest = json.loads((FONTS / "sources.json").read_text(encoding="utf-8"))
    for entry in manifest["selected_files"]:
        name = entry["file"]
        if not name.endswith(".res"):
            continue
        raw = ((source or FONTS) / name).read_bytes()
        payload = unpack(raw)
        packed = pack(payload)
        if len(packed) != entry["bytes"] or hashlib.sha256(packed).hexdigest() != entry["sha256"]:
            raise ValueError(f"{name} does not reproduce the registered font")
        if unpack(packed) != payload:
            raise ValueError(f"{name} changed during compression")
        if source is not None:
            (FONTS / name).write_bytes(packed)
        elif packed != raw:
            raise ValueError(f"{name} differs from the reproducible output")
        print(name, len(packed))


if __name__ == "__main__":
    main()
