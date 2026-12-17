"""Canonicalize Godot 4.6.3 Windows pack layout and x86-64 D3D12 reflection padding."""

import hashlib
from pathlib import Path
import struct
import sys


ADVANCED_3D = (b'.godot/shader_cache/SceneForwardClusteredShaderRD/'
               b'cb9170726728c08dc698861873bcf2c044b0f42ba767496a6fb9315fd7d62b58/')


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
    source = path.read_bytes()
    view = memoryview(source)
    header = struct.unpack_from('<4s5IQQ', source)
    base, directory = header[-2:]
    if header[:-2] != (b'GDPC', 3, 4, 6, 3, 2) or not 112 <= base <= directory:
        raise ValueError('Expected standalone Godot 4.6.3 relative-offset pack')
    count, = struct.unpack_from('<I', source, directory)
    pos = directory + 4
    entries = []
    for _ in range(count):
        length, = struct.unpack_from('<I', source, pos)
        pos += 4
        name = source[pos:pos + length].rstrip(b'\0')
        pos += length
        offset, size, checksum, flags = struct.unpack_from('<QQ16sI', source, pos)
        start = base + offset
        if flags or start + size > directory or digest(view[start:start + size]) != checksum:
            raise ValueError(f'Invalid pack entry {name!r}')
        entries.append((start, size, name, pos))
        pos += 36
    if pos != len(source):
        raise ValueError('Unexpected trailing pack data')

    # Require exactly the layout we can relocate, including zero alignment bytes.
    end = base
    for start, size, name, _ in sorted(entries):
        end_aligned = start + size + (-size % 16)
        if start != end or any(source[start + size:end_aligned]):
            raise ValueError(f'Unexpected alignment or overlap at {name!r}')
        end = end_aligned
    if end != directory:
        raise ValueError('Unexpected gap before pack directory')

    data = bytearray(source[:base])
    records = {}
    changed = 0

    def archive_order(entry):
        name = entry[2]
        return name.rsplit(b'.', 1)[-1], name

    for start, size, name, record in sorted(entries, key=archive_order):
        span = size + (-size % 16)
        checksum = source[record + 16:record + 32]
        payload = view[start:start + span]
        if name.startswith(b'.godot/shader_cache/') and name.endswith(b'.d3d12.cache'):
            payload = bytearray(payload)
            cache = memoryview(payload)[:size]
            clear_padding(cache)
            if name.startswith(ADVANCED_3D):
                continue
            updated = digest(cache)
            if updated != checksum:
                checksum = updated
                changed += 1
        records[record] = struct.pack('<QQ16sI', len(data) - base, size, checksum, 0)
        data.extend(payload)

    struct.pack_into('<Q', data, 32, len(data))
    data.extend(struct.pack('<I', len(records)))
    pos = directory + 4
    for _, _, _, record in entries:
        if record in records:
            data.extend(view[pos:record])
            data.extend(records[record])
        pos = record + 36
    if data != source:
        path.write_bytes(data)
    return changed


if __name__ == '__main__':
    print(f'Ordered Windows pack and normalized padding in {normalize(Path(sys.argv[1]))} D3D12 caches')
