import os
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
import zlib

from normalize_windows_pack import ADVANCED_3D, OPTIONAL_3D_CACHES, digest, normalize


def fixture(padding, payload=b'code', version=1, extra=b'', reverse=False, alignment=1):
    header = struct.pack('<4sI4sII', b'GRSC', 2, b'D3DC', version, 1)
    variant = header + b'R' * 60 + padding + payload
    record = struct.pack('<I', len(variant)) + variant
    cache = struct.pack('<4sII', b'GDSC', 4, 3) + record + bytes(4) + record + extra
    files = [(b'.godot/shader_cache/A/1.d3d12.cache', cache), (b'other', b'unchanged')]
    return pack(files, [1, 0] if reverse else None, alignment)


def pack(files, order=None, alignment=1):
    data = bytearray(112)
    offsets = {}
    for index in (range(len(files)) if order is None else order):
        name, content = files[index]
        offsets[index] = len(data) - 112
        data += content + bytes(-len(content) % alignment)
    directory = bytearray(struct.pack('<I', len(files)))
    for index, (name, content) in enumerate(files):
        offset = offsets[index]
        if alignment == 16:
            name += bytes(-len(name) % 4)
        directory += struct.pack('<I', len(name)) + name
        directory += struct.pack('<QQ16sI', offset, len(content), digest(content), 0)
    struct.pack_into('<4s5IQQ', data, 0, b'GDPC', 3, 4, 6, 3, 2, 112, len(data))
    return data + directory


def path_only_pack(files, order=None):
    return pack([(name, data.removeprefix(b'[remap]\n') if name.endswith(b'.remap') else data)
                 for name, data in files], order)


class WindowsPackTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name) / 'test.pck'

    def test_unrelated_fonts_and_existing_single_blocks_remain_untouched(self):
        name = b'.godot/imported/dejavu-sans-fallback.ttf-' + b'0' * 32 + b'.fontdata'
        header = struct.pack('<4sII', b'RSCC', 2, 4096)
        original = pack([(name, header[:8] + struct.pack('<I', 761049)),
                         (name.replace(b'fallback', b'other'), header),
                         (name.replace(b'.godot/imported', b'assets'), header)])
        self.path.write_bytes(original)
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), original)

    @unittest.skipUnless(os.environ.get('GODOT_CONSOLE_PATH'), 'requires the Godot 4.6.3 editor')
    def test_fallback_blocks_repack_once_and_bad_input_leaves_the_pack_intact(self):
        name = b'.godot/imported/dejavu-sans-fallback.ttf-' + b'0' * 32 + b'.fontdata'
        first = bytes.fromhex('28b52ffd60000f45000008780100fcf78110')
        last = bytes.fromhex('28b52ffd201f450000107878010037c002')
        combined = bytes.fromhex('28b52ffd601f0f450000087801001bd00321')
        source = struct.pack('<4s5I', b'RSCC', 2, 4096, 4127, len(first), len(last)) + first + last + b'RSCC'
        expected = struct.pack('<4s4I', b'RSCC', 2, 4128, 4127, len(combined)) + combined + b'RSCC'
        self.path.write_bytes(pack([(name, source)], alignment=16))
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), pack([(name, expected)]))
        for bad in (source[:-1], source + b'?', source[:20] + bytes(4) + source[24:]):
            original = pack([(name, bad)])
            self.path.write_bytes(original)
            with self.assertRaises(subprocess.CalledProcessError):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), original)

    def test_imports_keep_metadata_and_number_the_original_paths_in_order(self):
        font = b'.godot/imported/Title.ttf-' + b'1' * 32 + b'.fontdata'
        texture = b'.godot/imported/banner.png-' + b'2' * 32 + b'.ctex'

        def files(a, b):
            return [(a, b'font'), (b, b'image'),
                    (b'Title.ttf.import', b'[remap]\n\ntype="FontFile"\npath="res://' + a + b'"\n\0'),
                    (b'banner.png.import', b'[remap]\nuid="uid://abc"\npath="res://' + b + b'"\nmetadata={}\n\0')]

        self.path.write_bytes(pack(files(font, texture)[::-1], alignment=16))
        expected = pack(files(b'.0.fontdata', b'.1.ctex'), [1, 0, 2, 3])
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_direct_import_reference_prevents_renaming(self):
        target = b'.godot/imported/icon.svg-' + b'a' * 32 + b'.ctex'
        data = b'[remap]\npath="res://' + target + b'"\n'
        original = pack([(target, b'icon'), (b'icon.svg.import', data), (b'other.res', target)])
        self.path.write_bytes(original)
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), original)

    def test_exported_paths_are_numbered_once_per_target_in_sorted_order(self):
        def files(scene, resource):
            return [(scene, b'room'), (resource, b'item'),
                    (b'A.tscn.remap', b'[remap]\npath="res://' + scene + b'"'),
                    (b'B.tscn.remap', b'[remap]\npath="res://' + scene + b'"'),
                    (b'C.tres.remap', b'[remap]\npath="res://' + resource + b'"')]

        prefix = b'.godot/exported/123/export-'
        original = files(prefix + b'a' * 32 + b'-Room name.scn', prefix + b'f' * 32 + b'-Item.res')
        expected = path_only_pack(files(b'.0.scn', b'.1.res'), [2, 3, 4, 1, 0])
        for entries in (original, original[::-1]):
            self.path.write_bytes(pack(entries, alignment=16))
            for _ in range(2):
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), expected)

    def test_exported_paths_with_additional_references_stay_intact(self):
        target = b'.godot/exported/123/export-' + b'a' * 32 + b'-Room.scn'
        remap = b'[remap]\npath="res://' + target + b'"'
        files = [(target, b'body'), (b'Room.tscn.remap', remap), (b'other.res', target)]
        order = [1, 2, 0]
        self.path.write_bytes(pack(files, order))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), path_only_pack(files, order))

    def test_compiled_scripts_use_sorted_internal_paths_only(self):
        def files(a, b):
            return [(a, b'first'), (b, b'second'),
                    (b'scripts/FirstScript.gd.remap', b'[remap]\npath="res://' + a + b'"'),
                    (b'scripts/SecondScript.gd.remap', b'[remap]\npath="res://' + b + b'"')]

        original = files(b'scripts/FirstScript.gdc', b'scripts/SecondScript.gdc')
        expected = path_only_pack(files(b'.0.gdc', b'.1.gdc'))
        self.path.write_bytes(pack(original[::-1], [2, 0, 3, 1], alignment=16))
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_script_ids_widen_together_and_keep_remaps_in_source_order(self):
        for count, last in [(36, b'z'), (37, b'10'), (1296, b'zz'), (1297, b'100')]:
            with self.subTest(count=count):
                sources = [b'scripts/Player%04d.gd' % i for i in range(count)]
                files = []
                for source in sources:
                    files.append((source + b'c', source))
                    files.append((source + b'.remap', b'[remap]\npath="res://' + source + b'c"'))
                self.path.write_bytes(pack(files[::-1], alignment=16))
                normalize(self.path)
                result = self.path.read_bytes()
                self.assertIn(b'path="res://.' + last + b'.gdc"', result)
                self.assertIn(b''.join(sources), result)
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), result)

    def test_removed_editor_uids_do_not_block_compiled_script_aliases(self):
        name = b'.godot/uid_cache.bin'
        path = b'res://tests/unused.gd'
        other = b'res://tests/other.gd'
        # The next little-endian UID starts with "c", forming ".gdc" across records.
        cache = (struct.pack('<IQI', 2, 1, len(path)) + path +
                 struct.pack('<QI', 99, len(other)) + other)
        script = b'scripts/Game.gdc'
        remap = b'scripts/Game.gd.remap'
        self.path.write_bytes(pack([(name, cache), (script, b'code'),
                                    (remap, b'[remap]\npath="res://' + script + b'"')]))
        expected = pack([(b'.0.gdc', b'code'), (name, bytes(4)), (remap, b'path="res://.0.gdc"')], [1, 0, 2])
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_literal_script_reference_disables_renaming(self):
        target = b'scripts/FirstScript.gdc'
        remap = b'[remap]\npath="res://' + target + b'"'
        files = [(b'config.cfg', b'res://' + target), (b'scripts/FirstScript.gd.remap', remap),
                 (target, b'code')]
        order = [0, 2, 1]
        self.path.write_bytes(pack(files, order))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), path_only_pack(files, order))

    def test_extra_references_only_block_their_own_group(self):
        scene = b'.godot/exported/1/export-' + b'b' * 32 + b'-Menu.scn'
        script = b'scripts/LongMenuName.gdc'

        def files(target):
            return [(target, b'code'), (scene, b'body'),
                    (b'Menu.tscn.remap', b'[remap]\npath="res://' + scene + b'"'),
                    (b'scripts/LongMenuName.gd.remap', b'[remap]\npath="res://' + target + b'"'),
                    (b'settings.cfg', b'\x00res://' + scene)]

        self.path.write_bytes(pack(files(script), alignment=16))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), path_only_pack(files(b'.0.gdc'), [4, 0, 2, 3, 1]))

    def test_exported_path_collision_fails_before_writing(self):
        uid = b'a' * 32
        target = b'.godot/exported/123/export-' + uid + b'-Room.scn'
        remap = b'[remap]\npath="res://' + target + b'"'
        original = pack([(target, b'body'), (b'Room.tscn.remap', remap), (b'.0.scn', b'other')])
        self.path.write_bytes(original)
        with self.assertRaisesRegex(ValueError, 'Conflicting exported resource paths'):
            normalize(self.path)
        self.assertEqual(self.path.read_bytes(), original)

    @unittest.skipUnless(os.environ.get('GODOT_CONSOLE_PATH'), 'requires the Godot 4.6.3 editor')
    def test_godot_loads_a_normalized_single_path_remap(self):
        self.path.write_bytes(pack([
            (b'public.tres.remap', b'[remap]\n\npath="res://.0.tres"\n'),
            (b'.0.tres', b'[gd_resource type="Resource" format=3]\n[resource]\nresource_name="fixture"\n'),
        ], alignment=16))
        normalize(self.path)
        root = self.path.parent
        (root / 'project.godot').write_text('config_version=5\n')
        (root / 'check.gd').write_text("""extends SceneTree
func _initialize():
    if not ProjectSettings.load_resource_pack("res://test.pck"):
        quit(1)
        return
    var item = load("res://public.tres")
    quit(0 if item != null and item.resource_name == "fixture" else 1)
""")
        subprocess.run([os.environ['GODOT_CONSOLE_PATH'], '--headless', '--path', root,
                        '--script', 'res://check.gd'], check=True, timeout=60)

    def test_only_single_path_remaps_reduce_to_the_assignment(self):
        name = b'scripts/story.gd.remap'
        target = 'path="res://scripts/Story  物語.gdc"'.encode()
        expected = pack([(name, target)])
        for newline in (b'\n', b'\r\n'):
            data = newline.join([b'[remap]', b'', target, b''])
            self.path.write_bytes(pack([(name, data)]))
            for _ in range(2):
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), expected)
            for path, content in [(b'story.import', data), (name, data + b'other=true\n')]:
                original = pack([(path, content)])
                self.path.write_bytes(original)
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), original)

    def test_authored_timelines_are_lossless_and_stable_at_their_original_paths(self):
        path = b'dialogic/timelines/authored_week/Day1.dtl'
        source = 'label Day1\n駅の前。 #id:line.one\nreturn\n'.encode() * 100
        encoded = b'\xffDTL' + struct.pack('<I', len(source)) + zlib.compress(source, 9)
        self.assertLess(len(encoded), len(source))
        self.path.write_bytes(pack([(path, source)], alignment=16))
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), pack([(path, encoded)]))
        for name, data in [(path, b'return'), (b'other/Day1.dtl', source), (path + b'.uid', source)]:
            original = pack([(name, data)])
            self.path.write_bytes(original)
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), original)

    def test_invalid_timeline_stream_cannot_be_renormalized(self):
        frame = b'\xffDTL' + struct.pack('<I', 8) + zlib.compress(b'12345678')
        for data in [frame[:7], frame[:8] + b'bad', frame[:-1], frame + b'x', frame[:4] + struct.pack('<I', 7) + frame[8:],
                     frame[:4] + struct.pack('<I', 8 * 1024 * 1024 + 1) + frame[8:]]:
            original = pack([(b'dialogic/timelines/authored_week/Day1.dtl', data)])
            self.path.write_bytes(original)
            with self.assertRaises(ValueError):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), original)

    def test_uid_index_keeps_runtime_paths_in_stable_order(self):
        def index(rows):
            return struct.pack('<I', len(rows)) + b''.join(
                struct.pack('<QI', uid, len(path)) + path for uid, path in rows)

        name = b'.godot/uid_cache.bin'
        files = [(b'addons/dialogic/a.gd.remap', b'script'),
                 (b'addons/dialogic/b.svg.import', b'image'),
                 (b'addons/dialogic/c.tres', b'raw')]
        rows = [(i, b'res://' + path) for i, path in enumerate(
            [b'addons/dialogic/a.gd', b'addons/dialogic/b.svg', b'addons/dialogic/c.tres',
             b'other.gd'], 1)]
        original = rows[::-1] + [(5, b'res://addons/dialogic/Editor/unused.gd'),
                                (6, b'res://scripts/unused.gd'), (7, b'res://assets/unused.otf')]
        original.extend(enumerate([
            b'res://addons/gut/gui/GutRunner.gd', b'res://addons/godot_state_charts/plugin.gd',
            b'res://tests/example.gd', b'res://tools/example.gd', b'res://docs/example.gd',
        ], 8))
        self.path.write_bytes(pack([(name, index(original))] + files))
        expected = pack([(name, index(rows))] + files, [0, 2, 1, 3])
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_raw_paintings_drop_editor_uids_but_imported_textures_keep_them(self):
        name = b'.godot/uid_cache.bin'
        painting = b'art/environments/paintings/panel.jpg'
        path = b'res://' + painting
        uid_cache = struct.pack('<IQI', 1, 9, len(path)) + path
        for suffix in (b'', b'.import'):
            image = (painting + suffix, b'data')
            self.path.write_bytes(pack([(name, uid_cache), image]))
            expected = uid_cache if suffix else struct.pack('<I', 0)
            for _ in range(2):
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), pack([(name, expected), image]))

    def test_invalid_uid_index_is_untouched(self):
        row = struct.pack('<QI', 1, 7) + b'res://a'
        for cache in (struct.pack('<I', 2) + row * 2, struct.pack('<I', 1) + row[:-1],
                      struct.pack('<I', 0) + row):
            data = pack([(b'.godot/uid_cache.bin', cache)])
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), data)

    def test_global_classes_keep_source_and_remapped_scripts_in_order(self):
        name = b'.godot/global_script_class_cache.cfg'
        source = (b'{\n"base": &"Node",\n"class": &"Window",\n"icon": "res://my icon.svg",\n'
                  b'"is_abstract": false,\n"is_tool": true,\n"language": &"GDScript",\n'
                  b'"path": "res://my window.gd"\n}')
        missing = source.replace(b'Window', b'Unused').replace(b'my window', b'unused')
        compiled = source.replace(b'Window', b'Board').replace(b'my window', b'board')
        compiled = compiled.replace(b'res://my icon.svg', b'')
        files = [(b'board.gd.remap', b'remap'), (b'my window.gd', b'source')]
        raw = b'list=[' + b', '.join([source, missing, compiled]) + b']\n'
        expected = (b'list=[{"base":&"Node","class":&"Window","icon":"res://my icon.svg",'
                    b'"is_abstract":false,"is_tool":true,"language":&"GDScript","path":"res://my window.gd"},'
                    b'{"base":&"Node","class":&"Board","is_abstract":false,'
                    b'"is_tool":true,"language":&"GDScript","path":"res://board.gd"}]\n')
        for cache in (raw, raw.replace(b'\n', b'\r\n'), expected):
            self.path.write_bytes(pack([(name, cache)] + files))
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), pack([(name, expected)] + files, [0, 2, 1]))

    def test_only_the_editor_icon_is_optional_in_a_class_record(self):
        name = b'.godot/global_script_class_cache.cfg'
        cache = (b'list=[{"base":&"Node","class":&"Board","is_abstract":false,'
                 b'"is_tool":false,"language":&"GDScript","path":"res://board.gd"}]\n')
        for invalid in (cache.replace(b'"is_tool":false,', b''),
                        cache.replace(b'"is_abstract":false,', b''),
                        cache.replace(b'"is_abstract"', b'"icon":false,"is_abstract"')):
            original = pack([(name, invalid), (b'board.gd.remap', b'remap')])
            self.path.write_bytes(original)
            with self.assertRaisesRegex(ValueError, 'global class'):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), original)

    def test_invalid_global_class_cache_does_not_rewrite_pack(self):
        for cache in (b'list=[]\n', b'list=[{"path":"res://a.gd"}]\n', b'unknown'):
            original = pack([(b'.godot/global_script_class_cache.cfg', cache)])
            self.path.write_bytes(original)
            with self.assertRaisesRegex(ValueError, 'global class'):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), original)

    def test_only_padding_and_checksums_change(self):
        for payload in (b'code', b'cOde'):
            self.path.write_bytes(fixture(b'junk', payload))
            self.assertEqual(normalize(self.path), 1)
            self.assertEqual(normalize(self.path), 0)
            self.assertEqual(self.path.read_bytes(), fixture(bytes(4), payload))

    def test_payload_order_does_not_affect_normalized_bytes(self):
        self.path.write_bytes(fixture(b'junk', reverse=True, alignment=16))
        self.assertEqual(normalize(self.path), 1)
        self.assertEqual(self.path.read_bytes(), fixture(bytes(4)))

    def test_directory_order_does_not_affect_normalized_bytes(self):
        files = [(b'a.txt', b'A'), (b'b.bin', b'B')]
        self.path.write_bytes(pack(files[::-1]))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), pack(files, [1, 0]))

    def test_duplicate_path_is_rejected_before_writing(self):
        data = pack([(b'a', b'A'), (b'a', b'B')])
        self.path.write_bytes(data)
        with self.assertRaisesRegex(ValueError, 'Duplicate pack entry'):
            normalize(self.path)
        self.assertEqual(self.path.read_bytes(), data)

    def test_group_by_suffix_then_path_even_without_shaders(self):
        files = [(b'a.txt', b'A' * 17), (b'b.bin', b'B' * 16), (b'c.bin', b'C')]
        self.path.write_bytes(pack(files, [2, 1, 0]))
        expected = pack(files, [1, 2, 0])
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_only_advanced_3d_group_is_omitted(self):
        cache = struct.pack('<4sII', b'GDSC', 4, 1) + bytes(4)
        suffix = b'example.d3d12.cache'
        other_group = ADVANCED_3D[:-2] + b'0/'
        kept = [(other_group + suffix, cache), (b'z.txt', b'keep'), (ADVANCED_3D + b'other.zzz', b'raw')]
        omitted = (ADVANCED_3D + suffix, cache)
        for index in range(4):
            files = kept.copy()
            files.insert(index, omitted)
            self.path.write_bytes(pack(files, [2, 0, 3, 1]))
            for _ in range(2):
                normalize(self.path)
                self.assertEqual(self.path.read_bytes(), pack(sorted(kept), [0, 2, 1]))

    def test_optional_shaders_match_only_known_versions(self):
        cache = struct.pack('<4sII', b'GDSC', 4, 1) + bytes(4)
        omitted = [(name, cache) for name in sorted(OPTIONAL_3D_CACHES)]
        self.assertEqual(len(omitted), 10)
        sky = b'.godot/shader_cache/SkyShaderRD/21f924306eb18caac3ace30e495c78ba40ae7b2f490d5e4f3b13a79479216b9c/'
        textured = b'6b847b83944af8d9a9af91a0871566e6070998ca.d3d12.cache'
        self.assertIn(sky + textured, OPTIONAL_3D_CACHES)
        groups = {name.rsplit(b'/', 1)[0] for name, _ in omitted}
        kept = [(group + b'/other.d3d12.cache', cache) for group in groups]
        kept.extend([
            (sky + b'de678811d1bad3cad4892a8db7b6ea0be197d51d.d3d12.cache', cache),
            (sky + b'03e3b11c69e24394b2d955a8c0ba85587bb70839.d3d12.cache', cache),
            (b'.godot/shader_cache/SkyShaderRD/other/' + textured, cache),
        ])
        kept.sort()
        self.path.write_bytes(pack(omitted + kept))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), pack(kept))

    def test_bad_advanced_cache_is_still_rejected(self):
        data = pack([(ADVANCED_3D + b'bad.d3d12.cache', bytes(12))])
        self.path.write_bytes(data)
        with self.assertRaises(ValueError):
            normalize(self.path)
        self.assertEqual(self.path.read_bytes(), data)

    def test_export_padding_removed_without_touching_payloads_or_empty_files(self):
        files = [(f'{n:02}.bin'.encode(), bytes(range(n))) for n in range(33)]
        original = pack(files, reversed(range(len(files))), alignment=16)
        expected = pack(files)
        self.assertEqual(len(original) - len(expected), 240 + 2 * len(files))
        self.path.write_bytes(original)
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), expected)

    def test_directory_lengths_use_utf8_bytes_without_export_padding(self):
        files = [(name, bytes(16)) for name in (b'a', b'bb', b'ccc', b'dddd', '物語'.encode())]
        self.path.write_bytes(pack(files, alignment=16))
        for _ in range(2):
            normalize(self.path)
            self.assertEqual(self.path.read_bytes(), pack(files))

    def test_compact_offsets_cannot_overlap_even_when_the_directory_size_matches(self):
        data = pack([(b'a', b'x'), (b'b', b'x')])
        directory, = struct.unpack_from('<Q', data, 32)
        struct.pack_into('<Q', data, directory + 4 + 41 + 5, 0)
        self.path.write_bytes(data)
        with self.assertRaisesRegex(ValueError, 'overlap'):
            normalize(self.path)
        self.assertEqual(self.path.read_bytes(), data)

    def test_mixed_alignment_is_not_a_valid_export_or_compact_pack(self):
        data = pack([(b'a', b'x'), (b'b', b'y')], alignment=16)
        directory, = struct.unpack_from('<Q', data, 32)
        del data[directory - 15:directory]
        struct.pack_into('<Q', data, 32, directory - 15)
        self.path.write_bytes(data)
        with self.assertRaises(ValueError):
            normalize(self.path)
        self.assertEqual(self.path.read_bytes(), data)

    def test_invalid_layout_is_untouched(self):
        original = pack([(b'a', b'x'), (b'b', b'x')], alignment=16)
        overlap = original.copy()
        directory, = struct.unpack_from('<Q', original, 32)
        # Both entries have the same checksum. Point the second at the first.
        struct.pack_into('<Q', overlap, directory + 4 + 44 + 8, 0)
        padding = original.copy()
        padding[113] = 1
        corrupt = original.copy()
        corrupt[112] = 0
        for data in (overlap, padding, corrupt, original + b'unknown'):
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), data)

    def test_canonical_pack_is_not_rewritten(self):
        files = [(b'a.bin', b'large' * 200000), (b'b.bin', b''), (b'c.res', b'end')]
        self.path.write_bytes(pack(files, [2, 0, 1]))
        normalize(self.path)
        self.assertEqual(self.path.read_bytes(), pack(files))
        os.utime(self.path, (1000000000, 1000000000))
        modified = self.path.stat().st_mtime_ns
        self.assertEqual(normalize(self.path), 0)
        self.assertEqual(self.path.stat().st_mtime_ns, modified)
        self.assertEqual(self.path.read_bytes(), pack(files))

    def test_invalid_packs_are_untouched(self):
        bad_digest = fixture(b'junk')
        bad_digest[140] ^= 1
        wrong_engine = fixture(b'junk')
        wrong_engine[16] = 4
        for data in (bad_digest, wrong_engine, fixture(b'junk', version=2),
                     fixture(b'junk', extra=b'?'), fixture(b'junk')[:-1]):
            self.path.write_bytes(data)
            with self.assertRaises((ValueError, struct.error)):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), data)
