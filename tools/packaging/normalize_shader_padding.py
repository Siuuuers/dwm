"""Canonicalize Godot 4.6.3 x86-64 D3D12 reflection padding before Windows validation."""

import hashlib
from pathlib import Path
import struct
import sys


def digest(data):
    return hashlib.md5(data, usedforsecurity=False).digest()


def clear_padding(cache):
    magic, version, count = struct.unpack_from('<4sII', cache)
    if (magic, version) != (b'GDSC', 4):
        raise ValueError('Unsupported Godot shader cache')
    pos = 12
    for _ in range(count):
        size, = struct.unpack_from('<I', cache, pos)
        pos += 4
        if size == 0:
            continue
        if size < 84 or pos + size > len(cache):
            raise ValueError('Invalid shader variant length')
        if struct.unpack_from('<4sI4sI', cache, pos) != (b'GRSC', 2, b'D3DC', 1):
            raise ValueError('Unsupported D3D12 shader container')
        # RenderingShaderContainer::to_bytes copies ReflectionData after a 20-byte
        # header. Its uint64 and 13 uint32 fields use 60 of 64 bytes on x86-64.
        cache[pos + 80:pos + 84] = bytes(4)
        pos += size
    if pos != len(cache):
        raise ValueError('Unexpected trailing shader data')


def normalize(path):
    data = memoryview(bytearray(path.read_bytes()))
    header = struct.unpack_from('<4s5IQQ', data)
    base, directory = header[-2:]
    if header[:-2] != (b'GDPC', 3, 4, 6, 3, 2) or not 112 <= base <= directory:
        raise ValueError('Expected standalone Godot 4.6.3 relative-offset pack')
    count, = struct.unpack_from('<I', data, directory)
    pos = directory + 4
    changed = 0
    for _ in range(count):
        length, = struct.unpack_from('<I', data, pos)
        pos += 4
        name = bytes(data[pos:pos + length]).rstrip(b'\0')
        pos += length
        offset, size, checksum, flags = struct.unpack_from('<QQ16sI', data, pos)
        checksum_pos = pos + 16
        pos += 36
        if not (name.startswith(b'.godot/shader_cache/') and name.endswith(b'.d3d12.cache')):
            continue
        start = base + offset
        if flags or start + size > directory:
            raise ValueError(f'Invalid shader entry {name!r}')
        cache = data[start:start + size]
        if digest(cache) != checksum:
            raise ValueError(f'Shader checksum mismatch for {name!r}')
        clear_padding(cache)
        updated = digest(cache)
        if updated != checksum:
            data[checksum_pos:checksum_pos + 16] = updated
            changed += 1
    if changed:
        path.write_bytes(data)
    return changed


if __name__ == '__main__':
    print(f'Normalized padding in {normalize(Path(sys.argv[1]))} D3D12 caches')
