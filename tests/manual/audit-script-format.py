"""Compare GDScript tokenizer contents across three Godot 4 PCK v3 exports."""
import ctypes
import ctypes.util
import hashlib
import json
import struct
import sys
from pathlib import Path


def unpack_scripts(pack):
    scripts = {}
    with pack.open("rb") as stream:
        assert stream.read(4) == b"GDPC"
        version, _, _, _, flags, base, directory = struct.unpack("<5I2Q", stream.read(36))
        assert version == 3 and flags == 2
        stream.seek(directory)
        count, = struct.unpack("<I", stream.read(4))
        for _ in range(count):
            length, = struct.unpack("<I", stream.read(4))
            name = stream.read(length).rstrip(b"\0").decode()
            offset, size, _, entry_flags = struct.unpack("<QQ16sI", stream.read(36))
            if name.endswith((".gd", ".gdc")):
                assert entry_flags == 0
                scripts[name] = (base + offset, size)
        for name, (offset, size) in scripts.items():
            stream.seek(offset)
            yield name, stream.read(size)


def summarize(pack):
    hashes = {}
    compressed = 0
    stored = 0
    for name, data in unpack_scripts(pack):
        stored += len(data)
        if name.endswith(".gdc"):
            assert data[:4] == b"GDSC"
            size, = struct.unpack("<I", data[8:12])
            body = data[12:]
            if size:
                compressed += 1
                buf = ctypes.create_string_buffer(size)
                assert zstd.ZSTD_decompress(buf, size, body, len(body)) == size
                body = buf.raw
            data = data[:8] + body
            name = name[:-1]
        hashes[name] = hashlib.sha256(data).hexdigest()
    return hashes, dict(files=len(hashes), compressed=compressed, stored_bytes=stored)


if __name__ == "__main__":
    library = ctypes.util.find_library("zstd") or "C:/Program Files/Git/mingw64/bin/libzstd.dll"
    zstd = ctypes.CDLL(library)
    zstd.ZSTD_decompress.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
    zstd.ZSTD_decompress.restype = ctypes.c_size_t
    base, tokens, source = [summarize(Path(arg)) for arg in sys.argv[1:]]
    paths = set(base[0]) | set(tokens[0])
    different = sorted(path for path in paths if base[0].get(path) != tokens[0].get(path))
    result = dict(base=base[1], tokens=tokens[1], text=source[1],
                  token_differences=different, source_path_differences=sorted(set(source[0]) ^ paths))
    print("AUDIT " + json.dumps(result))
