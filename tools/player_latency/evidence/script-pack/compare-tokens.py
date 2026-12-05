"""Compare the decoded Godot 4.6.3 script token streams from two export-pack ZIPs."""
import ctypes
import hashlib
import sys
from zipfile import ZipFile

zstd = ctypes.CDLL("libzstd.so.1")
zstd.ZSTD_decompress.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
zstd.ZSTD_decompress.restype = ctypes.c_size_t

def token_bytes(data, compressed):
    assert data[:4] == b"GDSC"
    size = int.from_bytes(data[8:12], "little")
    assert (size > 0) == compressed
    if compressed:
        output = ctypes.create_string_buffer(size)
        assert zstd.ZSTD_decompress(output, size, data[12:], len(data)-12) == size
        return data[:8] + output.raw
    return data[:8] + data[12:]

with ZipFile(sys.argv[1]) as baseline, ZipFile(sys.argv[2]) as candidate:
    names = sorted(baseline.namelist())
    assert len(names) == len(set(names))
    assert names == sorted(candidate.namelist())
    scripts = [n for n in names if n.endswith(".gdc")]
    assert any(n.endswith("/MinesweeperApp.gdc") for n in scripts)
    manifest = hashlib.sha256()
    for name in scripts:
        a = token_bytes(baseline.read(name), True)
        b = token_bytes(candidate.read(name), False)
        assert a == b, name
        manifest.update(name.encode()+b"\0"+hashlib.sha256(a).digest())
    print(f"Matching decoded scripts: {len(scripts)}")
    print(f"Sorted name and token digest: {manifest.hexdigest()}")
    print(f"Matching archive member names: {len(names)}")
    other = [n for n in names if n not in scripts and baseline.read(n) != candidate.read(n)]
    assert other == ["export_presets.cfg"], other
    expected = baseline.read(other[0]).replace(b"script_export_mode=2", b"script_export_mode=1")
    assert candidate.read(other[0]) == expected
    print("Only other difference: export_presets.cfg script_export_mode changed from 2 to 1")
