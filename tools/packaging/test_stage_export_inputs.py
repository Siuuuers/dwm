import json
from pathlib import Path
import re
import tempfile
import unittest

from stage_export_inputs import stage, stage_art_placements, stage_ending_context, stage_presentation_entries, stage_scene, stage_ui_catalog


class ExportInputsTest(unittest.TestCase):
    def test_art_references_preserve_order_and_restart_for_each_table(self):
        source = b'{"schema_version":1,"assets":{"a":{"x":1},"b":{"x":1},"c":{"x":2},"d":{"x":2}},"scenes":{"s":{"x":2},"t":{"x":2}}}'
        packed = stage_art_placements(source)
        self.assertEqual(packed, stage_art_placements(source))
        self.assertEqual(json.loads(packed), {
            'schema_version': 2, 'assets': ['a', {'x': 1}, 'b', 0, 'c', {'x': 2}, 'd', 1],
            'scenes': ['s', {'x': 2}, 't', 0]})
        with self.assertRaises(ValueError):
            stage_art_placements(source.replace(b'"a":{"x":1}', b'"a":0'))

    def test_ui_tables_preserve_every_message_in_source_order(self):
        root = Path(__file__).resolve().parents[2] / 'localization'
        shared_keys = {}
        tables = {}
        for record in json.loads((root / 'manifest.json').read_bytes())['locales']:
            with self.subTest(locale=record['id']):
                source = (root / record['ui_file']).read_bytes()
                packed = stage_ui_catalog(source, shared_keys.copy())
                self.assertEqual(packed, stage_ui_catalog(source, shared_keys))
                self.assertLess(len(packed), len(source))
                table = json.loads(packed)
                self.assertEqual(table['locale'], record['id'])
                if table['schema_version'] in (3, 4):
                    keys = tables[table['keys_from']]
                    if table['schema_version'] == 4:
                        self.assertEqual(sorted(table['key_indices']), list(range(len(keys))))
                        keys = [keys[i] for i in table['key_indices']]
                    items = list(zip(keys, table['messages'], strict=True))
                else:
                    self.assertEqual(table['schema_version'], 2)
                    items = list(table['messages'].items())
                tables[record['id']] = [key for key, _ in items]
                self.assertEqual(items,
                                 [(row['id'], row['text']) for row in json.loads(source)['messages']])

    def test_small_reordered_tables_keep_inline_keys(self):
        shared = {}

        def pack(locale, keys):
            rows = [{'id': key, 'text': locale + key} for key in keys]
            source = json.dumps({'schema_version': 1, 'locale': locale, 'messages': rows})
            return json.loads(stage_ui_catalog(source.encode(), shared))

        self.assertEqual(pack('a', 'xy')['schema_version'], 2)
        self.assertEqual(pack('b', 'yx')['schema_version'], 2)
        self.assertEqual(pack('c', 'xy')['keys_from'], 'a')
        self.assertEqual(pack('d', 'yx')['keys_from'], 'b')
        self.assertEqual(pack('e', 'x')['schema_version'], 2)

    def test_reordered_catalog_can_supply_keys_to_the_next_locale(self):
        shared = {}
        keys = ['menu.accessibility.preference.' + str(i) for i in range(10)]

        def pack(locale, order):
            rows = [{'id': key, 'text': locale + key} for key in order]
            source = json.dumps({'schema_version': 1, 'locale': locale, 'messages': rows})
            return json.loads(stage_ui_catalog(source.encode(), shared))

        self.assertEqual(pack('a', keys)['schema_version'], 2)
        indexed = pack('b', reversed(keys))
        self.assertEqual(indexed['schema_version'], 4)
        self.assertEqual(indexed['keys_from'], 'a')
        self.assertEqual(indexed['key_indices'], list(reversed(range(10))))
        self.assertEqual(pack('c', reversed(keys))['keys_from'], 'b')
        self.assertEqual(pack('d', keys[:-1] + ['different'])['schema_version'], 2)

    def test_ui_tables_reject_ambiguous_or_invalid_messages(self):
        row = b'{"id":"key","text":"hello"}'
        for rows in (row + b',' + row, b'{"id":"x","id":"y","text":"hello"}',
                     b'{"id":"","text":"hello"}', b'{"id":"key","text":null}'):
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                stage_ui_catalog(b'{"locale":"en","schema_version":1,"messages":[' + rows + b']}', {})

    def test_identity_survives_reordering_and_property_changes(self):
        name = 'scenes/Title.tscn'
        first = b'[node name="Label" type="Label" parent="Left"]\r\n'
        second = first.replace(b'Left', b'Right')
        result = stage_scene(name, first + second)
        self.assertEqual(result, stage_scene(name, result))
        a, b = result.splitlines(keepends=True)
        self.assertEqual(stage_scene(name, second + b'text = "Title"\r\n' + first),
                         b + b'text = "Title"\r\n' + a)
        self.assertEqual(re.sub(rb' unique_id=\d+', b'', result), first + second)
        self.assertEqual(len(set(re.findall(rb'unique_id=\d+', result))), 2)
        self.assertNotEqual(stage_scene('scenes/Other.tscn', first), a)

    def test_existing_ids_and_inherited_overrides_are_preserved(self):
        instance = b'[node name="App" instance=ExtResource("1")]\n'
        override = b'[node name="Existing" parent="." index="0"]\n'
        assigned = stage_scene('a', instance)
        identifier = re.search(rb'unique_id=(\d+)', assigned)[1]
        reserved = b'[node name="B" type="Label" unique_id=' + identifier + b']\n'
        result = stage_scene('a', instance + reserved + override)
        self.assertTrue(result.endswith(reserved + override))
        self.assertEqual(len(set(re.findall(rb'unique_id=\d+', result))), 2)

    def test_staging_never_rewrites_sources_or_includes_gut(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            scene = b'[node name="Board" type="Control"]\n'
            for path in ('scenes/main.tscn', 'addons/gut/test.tscn'):
                (root / path).parent.mkdir(parents=True)
                (root / path).write_bytes(scene)
            registry = Path('data/manifests/dialogic_contexts.json')
            source = (Path(__file__).resolve().parents[2] / registry).read_bytes()
            (root / registry).parent.mkdir(parents=True)
            (root / registry).write_bytes(source)
            art = registry.with_name('art_placements.json')
            placements = (Path(__file__).resolve().parents[2] / art).read_bytes()
            (root / art).write_bytes(placements)
            entries = registry.with_name('dialogic_entries.json')
            original = (Path(__file__).resolve().parents[2] / entries).read_bytes()
            (root / entries).write_bytes(original)
            ui = Path('localization/ui/en.json')
            (root / ui).parent.mkdir(parents=True)
            catalog = (Path(__file__).resolve().parents[2] / ui).read_bytes()
            (root / ui).write_bytes(catalog)
            (root / 'localization/manifest.json').write_bytes(b'{"locales":[{"id":"en","ui_file":"ui/en.json"}]}')
            output = root / 'export'
            stage(root, output)
            self.assertEqual((root / art).read_bytes(), placements)
            self.assertEqual((output / art).read_bytes(), stage_art_placements(placements))
            self.assertEqual((root / ui).read_bytes(), catalog)
            self.assertEqual((output / ui).read_bytes(), stage_ui_catalog(catalog, {}))
            self.assertEqual((root / entries).read_bytes(), original)
            self.assertEqual((output / entries).read_bytes(), stage_presentation_entries(original))
            self.assertEqual((root / registry).read_bytes(), source)
            expected = json.loads(source)
            ending, = [row for row in expected['schemas'] if row['entry_id'] == 'ending.alone.normal']
            expected['schemas'] = [ending]
            staged = (output / registry).read_bytes()
            self.assertEqual(json.loads(staged), expected)
            self.assertEqual(stage_ending_context(staged), staged)
            self.assertLess(len(staged), len(source))
            self.assertEqual((root / 'scenes/main.tscn').read_bytes(), scene)
            self.assertIn(b'unique_id=', (output / 'scenes/main.tscn').read_bytes())
            self.assertFalse((output / 'addons').exists())

    def test_rejects_missing_or_ambiguous_ending_context(self):
        ending = b'{"entry_id":"ending.alone.normal"}'
        for rows in (b'', ending + b',' + ending, b'{"entry_id":"x","entry_id":"ending.alone.normal"}'):
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                stage_ending_context(b'{"schemas":[' + rows + b']}')

    def test_presentation_entries_preserve_profile_and_gallery_fields_and_the_ending_reference(self):
        path = Path(__file__).resolve().parents[2] / 'data/manifests/dialogic_entries.json'
        source = path.read_bytes()
        staged = stage_presentation_entries(source)
        before, after = json.loads(source), json.loads(staged)
        self.assertLess(len(staged), len(source))
        self.assertEqual(stage_presentation_entries(staged), staged)
        fields = {'entry_id', 'role', 'day', 'ending_id', 'allowed_ending_forms', 'presentation_signature_schema'}
        self.assertEqual(len(after['entries']), before['entry_count'])
        for original, packed in zip(before['entries'], after['entries'], strict=True):
            if original['entry_id'] == 'ending.alone.normal':
                self.assertEqual(packed, original)
            else:
                self.assertNotIn('presentation_signature_schema', packed)
                packed['presentation_signature_schema'] = after['presentation_schemas'][packed['role']]
                self.assertEqual(packed, {key: original[key] for key in fields})

    def test_missing_or_conflicting_role_schemas_are_rejected(self):
        path = Path(__file__).resolve().parents[2] / 'data/manifests/dialogic_entries.json'
        row = json.loads(path.read_bytes())['entries'][0]
        other = dict(row, entry_id='other')
        other.pop('presentation_signature_schema')
        with self.assertRaises(ValueError):
            stage_presentation_entries(json.dumps({'entries': [row, other]}).encode())
        other['presentation_signature_schema'] = {'schema_version': 1, 'fields': {}}
        with self.assertRaises(ValueError):
            stage_presentation_entries(json.dumps({'entries': [row, other]}).encode())
