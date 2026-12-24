"""Reproduce the Godot 4.6.3 pixel font resources with zstandard==0.25.0.

Run without arguments to check the committed resources. To rebuild, supply a
directory containing the original individual compressed FontFile resources.
Use --build-collection to regenerate the shared resources with fonttools[woff]
4.61.1 and Godot 4.6.3 (GODOT_CONSOLE_PATH or godot). Each rebuilt
file must match the registered SHA-256 before it can replace a project file.
"""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile

import zstandard as zstd


FONTS = Path(__file__).resolve().parents[2] / "assets/ui/gallery/fonts"
BLOCK = 2816 * 1024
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


def pack(data: bytes, block: int = BLOCK, level: int = 19) -> bytes:
    encoder = zstd.ZstdCompressor(level=level)
    chunks = [encoder.compress(data[i:i + block]) for i in range(0, len(data) + 1, block)]
    sizes = b"".join(struct.pack("<I", len(chunk)) for chunk in chunks)
    return HEADER.pack(b"RSCC", 2, block, len(data)) + sizes + b"".join(chunks) + b"RSCC"


def font_source(entry: dict) -> io.BytesIO:
    name = entry["file"]
    data = (FONTS / name).read_bytes()
    if hashlib.sha256(data).hexdigest() != entry["sha256"]:
        raise ValueError(f"Unexpected source font {name}")
    if name.endswith(".res"):
        payload = unpack(data)
        offset = payload.index(b"OTTO")
        size, = struct.unpack_from("<I", payload, offset - 4)
        data = payload[offset:offset + size]
        if len(data) != size:
            raise ValueError(f"Truncated OpenType font in {name}")
    return io.BytesIO(data)


def build_collection(manifest: dict, filename: str) -> bytes:
    from fontTools.ttLib import TTCollection, TTFont

    files = {Path(item["file"]).name.split(".")[0]: item for item in manifest["selected_files"]}
    collection = TTCollection()
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "project.godot").write_text("config_version=5\n")
        for region in manifest["face_order"]:
            entry = files[f"{Path(filename).stem}-proportional-{region}"]
            face = TTFont(font_source(entry), lazy=True, recalcBBoxes=False, recalcTimestamp=False)
            face.flavor = None
            collection.fonts.append(face)
        collection.save(root / "faces.ttc")
        with TTCollection(root / "faces.ttc", lazy=True) as result:
            for original, rebuilt in zip(collection.fonts, result.fonts, strict=True):
                if set(original.keys()) != set(rebuilt.keys()):
                    raise ValueError(f"Changed table list in {filename}")
                for tag in original.reader.keys():
                    before, after = original.reader[tag], rebuilt.reader[tag]
                    if tag == "head":
                        before = before[:8] + before[12:]
                        after = after[:8] + after[12:]
                    if before != after:
                        raise ValueError(f"Changed table {tag} in {filename}")
        collection.close()
        script = Path(__file__).resolve().with_name("save_pixel_collection.gd")
        subprocess.run([os.environ.get("GODOT_CONSOLE_PATH", "godot"), "--headless", "--path", root,
                        "--script", script], check=True, timeout=60)
        return (root / "faces.res").read_bytes()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild-from", type=Path)
    parser.add_argument("--build-collection", action="store_true")
    args = parser.parse_args()
    source = args.rebuild_from
    if zstd.ZSTD_VERSION != (1, 5, 7):
        parser.error("Use libzstd 1.5.7 for byte-identical compression")
    manifest = json.loads((FONTS / "sources.json").read_text(encoding="utf-8"))
    collections = manifest["pixel_collections"]
    for entry in [*manifest["selected_files"], *collections]:
        name = entry["file"]
        if not name.endswith(".res"):
            continue
        if entry in collections:
            rebuild = args.build_collection
            raw = build_collection(manifest, name) if rebuild else (FONTS / name).read_bytes()
        else:
            rebuild = source is not None
            raw = ((source or FONTS) / name).read_bytes()
        payload = unpack(raw)
        packed = pack(payload, len(payload) + 1, level=22) if entry in collections else pack(payload)
        if len(packed) != entry["bytes"] or hashlib.sha256(packed).hexdigest() != entry["sha256"]:
            raise ValueError(f"{name} does not reproduce the registered font")
        if unpack(packed) != payload:
            raise ValueError(f"{name} changed during compression")
        if rebuild:
            (FONTS / name).write_bytes(packed)
        elif packed != raw:
            raise ValueError(f"{name} differs from the reproducible output")
        print(name, len(packed))


if __name__ == "__main__":
    main()
