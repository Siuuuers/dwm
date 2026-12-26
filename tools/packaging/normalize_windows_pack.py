"""Canonicalize Godot 4.6.3 Windows pack layout and x86-64 D3D12 reflection padding."""

from collections import Counter
import hashlib
from itertools import product
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import zlib


ADVANCED_3D = (b'.godot/shader_cache/SceneForwardClusteredShaderRD/'
               b'cb9170726728c08dc698861873bcf2c044b0f42ba767496a6fb9315fd7d62b58/')


OPTIONAL_3D_CACHES = frozenset({
    b'.godot/shader_cache/Fsr2AccumulatePassShaderRD/59eaf5aa5dab2091f9920fd2cd38d17b2ebcab91baa70d1238410844bbecbb5b/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2AutogenReactivePassShaderRD/ec5d678440f2691e5fbe9f077b20a0af3ac3b7c57459658136fe928187f8dc45/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2ComputeLuminancePyramidPassShaderRD/fcbae19c9e34620536c2ff16b1c22459d168d05f8f04ee0408268eac446353db/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2DepthClipPassShaderRD/6b9a59f55a7acc18aef6c6065544923fc586af3364f631a64dd6335e5a1f5085/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2LockPassShaderRD/6ba09946c77cf589f8525522562375ceabd82a1bd0e28cdaa6da7d5afe48777a/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2RcasPassShaderRD/b2b9c2dbcf61b422fa22aadbfefd75dcf73120ffcc9b6d6b3ae251a1c3b091a7/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2ReconstructPreviousDepthPassShaderRD/696549826dfa212243f6aaca43553fe1b4e35f3b0f848a30cac71af75c979104/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/Fsr2TcrAutogenPassShaderRD/1ddf023abd1d246190d528e8d06b38da222148c759ca42852bd25aa4d9dc48cb/087916079fba7c625e62b0c2cca570e0fb87c99a.d3d12.cache',
    b'.godot/shader_cache/SkyShaderRD/21f924306eb18caac3ace30e495c78ba40ae7b2f490d5e4f3b13a79479216b9c/6b847b83944af8d9a9af91a0871566e6070998ca.d3d12.cache',
    b'.godot/shader_cache/SkyShaderRD/21f924306eb18caac3ace30e495c78ba40ae7b2f490d5e4f3b13a79479216b9c/e105b1e014f9523daf8d734c2f2dc115ba341902.d3d12.cache',
})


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


def player_uids(cache, files):
    """Rebuild Godot 4.6.3's UID index in UID order, omitting excluded scripts and assets."""
    count, = struct.unpack_from('<I', cache)
    pos = 4
    rows = {}
    for _ in range(count):
        uid, length = struct.unpack_from('<QI', cache, pos)
        pos += 12
        path = cache[pos:pos + length]
        pos += length
        if len(path) != length or not path.startswith(b'res://') or uid in rows:
            raise ValueError('Invalid UID cache entry')
        rows[uid] = path
    if pos != len(cache):
        raise ValueError('Unexpected trailing UID data')

    result = bytearray(4)
    kept = 0
    for uid, path in sorted(rows.items()):
        # Imported resources and compiled scripts retain their source UID.
        name = path[6:]
        if name.startswith(b'art/environments/paintings/') and name.endswith(b'.jpg') and name + b'.import' not in files:
            continue
        # A pack exported after an editor scan may still index development files.
        if (name.startswith((b'addons/', b'scripts/', b'assets/', b'tests/', b'tools/', b'docs/'))
                and name not in files and name + b'.remap' not in files and name + b'.import' not in files):
            continue
        result.extend(struct.pack('<QI', uid, len(path)))
        result.extend(path)
        kept += 1
    struct.pack_into('<I', result, 0, kept)
    return result


def player_classes(cache, files):
    """Keep Godot 4.6.3 global classes backed by scripts in this pack."""
    cache = cache.replace(b'\r\n', b'\n')
    if not cache.startswith(b'list=[') or not cache.endswith(b']\n'):
        raise ValueError('Unexpected global class cache layout')
    kept = []
    for row in re.split(rb'(?<=\}), *(?=\{)', cache[6:-2]):
        # The editor emits one flat dictionary per class. Preserve quoted spaces.
        compact = row.replace(b'\n', b'').replace(b'": ', b'":')
        match = re.fullmatch(
            rb'\{"base":&"[^"\\]*","class":&"[^"\\]+",(?:"icon":"[^"\\]*",)?'
            rb'"is_abstract":(?:true|false),"is_tool":(?:true|false),'
            rb'"language":&"GDScript","path":"res://([^"\\]+\.gd)"\}', compact)
        if not match:
            raise ValueError('Unexpected global class cache entry')
        name = match[1]
        if name in files or name + b'.remap' in files:
            # Godot 4.6.3 registers classes without consulting the editor icon.
            kept.append(compact.replace(b'"icon":"",', b''))
    if not kept:
        raise ValueError('No packed global classes')
    return b'list=[' + b','.join(kept) + b']\n'


INDEX_BUILDERS = {
    b'.godot/uid_cache.bin': player_uids,
    b'.godot/global_script_class_cache.cfg': player_classes,
}


TIMELINE_HEADER = b'\xffDTL'
MAX_TIMELINE_BYTES = 8 * 1024 * 1024


def pack_timeline(data):
    if data.startswith(TIMELINE_HEADER):
        if len(data) < 8:
            raise ValueError('Truncated timeline header')
        size, = struct.unpack_from('<I', data, 4)
        if 0 < size <= MAX_TIMELINE_BYTES:
            stream = zlib.decompressobj()
            try:
                raw = stream.decompress(data[8:], size + 1)
            except zlib.error as error:
                raise ValueError('Invalid timeline stream') from error
            if len(raw) == size and stream.eof and not stream.unused_data:
                return data
        raise ValueError('Invalid compressed timeline')
    if not data or len(data) > MAX_TIMELINE_BYTES:
        return data
    encoded = TIMELINE_HEADER + struct.pack('<I', len(data)) + zlib.compress(data, 9)
    return encoded if len(encoded) < len(data) else data


FALLBACK_FONT = re.compile(rb'\.godot/imported/dejavu-sans-fallback\.ttf-[0-9a-f]{32}\.fontdata')


def pack_fallback_font(data):
    """Replace the importer's 4 KiB blocks with a single verified Godot Zstd block."""
    if not data.startswith(struct.pack('<4sII', b'RSCC', 2, 4096)):
        return data
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / 'project.godot').write_text('config_version=5\n[compression]\nformats/zstd/compression_level=19\n')
        (root / 'input.bin').write_bytes(data)
        script = Path(__file__).resolve().with_name('pack_fallback_font.gd')
        subprocess.run([os.environ.get('GODOT_CONSOLE_PATH', 'godot'), '--headless', '--path', root,
                        '--script', script], check=True, timeout=60)
        packed = (root / 'output.bin').read_bytes()
        return packed if len(packed) < len(data) else data


def number_paths(aliases, paths):
    """Use hidden root files with fixed-width base-36 IDs to preserve sorted pack order."""
    digits = b'0123456789abcdefghijklmnopqrstuvwxyz'
    width = 1
    while len(digits) ** width < len(paths):
        width += 1
    for target, code in zip(sorted(paths), product(digits, repeat=width)):
        short = b'.' + bytes(code) + b'.' + target.rsplit(b'.', 1)[1]
        if len(short) < len(target):
            aliases[target] = short


PRIVATE_REFERENCES = re.compile(rb'\.gdc|\.godot/imported/|\.godot/exported/')


def compact_remaps(source, entries, names, indexes):
    targets = {}
    aliases = {}
    scripts = []
    imports = {}
    exported = []
    for start, size, name, _ in entries:
        if name.endswith(b'.import'):
            data = source[start:start + size]
            match = re.search(rb'\npath="res://(\.godot/imported/[^/"\r\n]+-[a-f0-9]{32}\.(?:ctex|fontdata))"\r?\n', data)
            if data.startswith(b'[remap]') and match and match[1] in names:
                imports[name] = (match[1], data)
            continue
        if not name.endswith(b'.remap'):
            continue
        match = re.fullmatch(rb'\[remap\]\r?\n(?:\r?\n)?path="res://([^"\r\n]+)"(?:\r?\n)?',
                             source[start:start + size])
        if not match:
            continue
        target = targets[name] = match[1]
        internal = re.fullmatch(rb'\.godot/exported/\d+/export-[0-9a-f]{32}-[^/]+\.(?:scn|res)', target)
        if internal and target in names:
            exported.append(target)
        elif target.endswith(b'.gdc') and target == name[:-6] + b'c' and target in names:
            scripts.append(target)
    if exported or scripts or imports:
        # Only references in retained file contents can require the original paths.
        references = Counter()
        for start, size, name, _ in entries:
            payload = indexes.get(name)
            if payload is None:
                payload = memoryview(source)[start:start + size]
            references.update(match[0] for match in PRIVATE_REFERENCES.finditer(payload))
        if references[b'.godot/exported/'] == len(exported):
            number_paths(aliases, set(exported))
        if references[b'.gdc'] == len(scripts):
            number_paths(aliases, scripts)
        if references[b'.godot/imported/'] == len(imports):
            number_paths(aliases, {target for target, _ in imports.values()})
    if len(set(aliases.values())) != len(aliases) or names.intersection(aliases.values()):
        raise ValueError('Conflicting exported resource paths')
    # Godot 4.6.3 ResourceLoader::_path_remap accepts the path assignment
    # as its first token. Leave multi-field files and import metadata intact.
    remaps = {name: b'path="res://' + aliases.get(target, target) + b'"'
              for name, target in targets.items()}
    for name, (target, data) in imports.items():
        if target in aliases:
            remaps[name] = data.replace(target, aliases[target])
    return aliases, remaps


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
    names = set()
    for _ in range(count):
        length, = struct.unpack_from('<I', source, pos)
        pos += 4
        name = source[pos:pos + length].rstrip(b'\0')
        pos += length
        if name in names:
            raise ValueError(f'Duplicate pack entry {name!r}')
        names.add(name)
        offset, size, checksum, flags = struct.unpack_from('<QQ16sI', source, pos)
        start = base + offset
        if flags or start + size > directory or digest(view[start:start + size]) != checksum:
            raise ValueError(f'Invalid pack entry {name!r}')
        entries.append((start, size, name, pos))
        pos += 36
    if pos != len(source):
        raise ValueError('Unexpected trailing pack data')

    # Accept only the exporter's zero-padded layout or our contiguous payloads.
    alignment = 1 if sum(size for _, size, _, _ in entries) == directory - base else 16
    end = base
    for start, size, name, _ in sorted(entries):
        end_aligned = start + size + (-size % alignment)
        if start != end or any(source[start + size:end_aligned]):
            raise ValueError(f'Unexpected alignment or overlap at {name!r}')
        end = end_aligned
    if end != directory:
        raise ValueError('Unexpected gap before pack directory')

    indexes = {name: INDEX_BUILDERS[name](source[start:start + size], names)
               for start, size, name, _ in entries if name in INDEX_BUILDERS}
    aliases, remaps = compact_remaps(source, entries, names, indexes)
    remaps.update(indexes)
    payloads = []
    offset = base
    payloads_changed = False
    records = {}
    changed = 0

    def archive_order(entry):
        name = aliases.get(entry[2], entry[2])
        return name.rsplit(b'.', 1)[-1], name

    for start, size, name, record in sorted(entries, key=archive_order):
        checksum = source[record + 16:record + 32]
        original = view[start:start + size]
        payload = original
        timeline = name.startswith(b'dialogic/timelines/authored_week/') and name.endswith(b'.dtl')
        fallback = FALLBACK_FONT.fullmatch(name)
        if timeline or fallback or name in remaps:
            data = source[start:start + size]
            if fallback:
                payload = pack_fallback_font(data)
            elif timeline:
                payload = pack_timeline(data)
            else:
                payload = remaps[name]
            size = len(payload)
            checksum = digest(payload)
        elif name.startswith(b'.godot/shader_cache/') and name.endswith(b'.d3d12.cache'):
            payload = bytearray(payload)
            clear_padding(payload)
            if name.startswith(ADVANCED_3D) or name in OPTIONAL_3D_CACHES:
                continue
            updated = digest(payload)
            if updated != checksum:
                checksum = updated
                changed += 1
        records[aliases.get(name, name)] = struct.pack('<QQ16sI', offset - base, size, checksum, 0)
        if offset != start or (payload is not original and payload != original):
            payloads_changed = True
        payloads.append(payload)
        offset += len(payload)

    index = bytearray(struct.pack('<I', len(records)))
    for name in sorted(records):
        index.extend(struct.pack('<I', len(name)))
        index.extend(name)
        index.extend(records[name])
    if payloads_changed or offset != directory or index != view[directory:]:
        header = bytearray(view[:base])
        struct.pack_into('<Q', header, 32, offset)
        with path.open('wb') as output:
            output.write(header)
            output.writelines(payloads)
            output.write(index)
    return changed


if __name__ == '__main__':
    print(f'Ordered Windows pack and normalized padding in {normalize(Path(sys.argv[1]))} D3D12 caches')
