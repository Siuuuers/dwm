import json
from pathlib import Path
import re
import tempfile
import unittest

from stage_export_inputs import (pack_ui_tables, stage, stage_ending_context, stage_english_catalog, stage_presentation_entries,
                                 stage_scene, stage_story_catalogs, stage_ui_catalog, validate_art_placements)


class ExportInputsTest(unittest.TestCase):
    def test_english_passages_follow_catalog_order_and_keep_choices(self):
        entries = [{'lines': [{'line_id': key, 'text': key.upper()} for key in keys]} for keys in ('c', 'ab')]
        registration = json.dumps({'caption_registry': {'entries': entries}}).encode()
        english = b'{"a":"A","b":"B","c":"C","choice.x":"Yes"}'
        self.assertEqual(json.loads(stage_english_catalog(registration, english)),
                         {'passages': [1, 0], 'choices': {'choice.x': 'Yes'}})
        for damaged in (english.replace(b'"B"', b'"Z"'), english.replace(b'"c":"C",', b''),
                        english.replace(b'"a":"A","b":"B"', b'"b":"B","a":"A"')):
            with self.subTest(damaged=damaged), self.assertRaises(ValueError):
                stage_english_catalog(registration, damaged)

    def test_story_lines_share_ids_only_for_matching_single_line_catalogs(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            manifests = root / 'data/manifests'
            manifests.mkdir(parents=True)
            source = root / 'localization/story'
            source.mkdir(parents=True)
            output = root / 'packed'
            (manifests / 'scene_story_registration.json').write_bytes(
                b'{"caption_registry":{"entries":[{"lines":[{"line_id":"a","text":"A"}]}]}}')
            (source / 'en.json').write_bytes(b'{"a":"A","choice.x":"Yes"}')
            (source / 'ja.json').write_text('{"a":"朝","choice.x":"はい"}', encoding='utf-8')
            (source / 'ko.json').write_bytes(b'{"choice.x":"Y","a":"A"}')
            (source / 'zh_CN.json').write_bytes(b'{"a":"A\\nB","choice.x":"Y"}')
            stage_story_catalogs(root, output)
            self.assertEqual((output / 'ja.json').read_bytes(), 'lines-v1\n朝\nはい'.encode())
            for name in ('ko.json', 'zh_CN.json'):
                self.assertEqual((output / name).read_bytes(), (source / name).read_bytes())

    def test_art_validation_rejects_duplicate_keys_and_invalid_rows_before_encoding(self):
        source = b'{"schema_version":1,"assets":{"a":{},"b":{}},"scenes":{}}'
        validate_art_placements(source)
        for invalid in (source.replace(b'"a":{}', b'"a":0'), source.replace(b'"a"', b'"b"'),
                        source.replace(b'version":1', b'version":2')):
            with self.assertRaises(ValueError):
                validate_art_placements(invalid)

    def test_ui_tables_preserve_every_message_in_source_order(self):
        root = Path(__file__).resolve().parents[2] / 'localization'
        for record in json.loads((root / 'manifest.json').read_bytes())['locales']:
            with self.subTest(locale=record['id']):
                source = (root / record['ui_file']).read_bytes()
                table = stage_ui_catalog(source)
                self.assertEqual(table['locale'], record['id'])
                self.assertEqual(table['schema_version'], 2)
                self.assertEqual(list(table['messages'].items()),
                                 [(row['id'], row['text']) for row in json.loads(source)['messages']])

    def test_ui_tables_share_matching_orders_only_and_keep_separator_text(self):
        tables = {'a': {'messages': {'x': 'X', 'y': 'Y'}},
                  'b': {'messages': {'y': '2', 'x': '1'}},
                  'c': {'messages': {'x': 'one', 'y': ''}}}
        self.assertEqual(pack_ui_tables(tables), {
            'orders': ['x\x1fy', 'y\x1fx'],
            'rows': {'a': [0, 'X\x1fY'], 'b': [1, '2\x1f1'], 'c': [0, 'one\x1f']}})
        tables['a']['messages']['x'] = 'x\x1fy'
        self.assertEqual(pack_ui_tables(tables), tables)

    def test_ui_tables_reject_ambiguous_or_invalid_messages(self):
        row = b'{"id":"key","text":"hello"}'
        for rows in (row + b',' + row, b'{"id":"x","id":"y","text":"hello"}',
                     b'{"id":"","text":"hello"}', b'{"id":"key","text":null}'):
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                stage_ui_catalog(b'{"locale":"en","schema_version":1,"messages":[' + rows + b']}')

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
            bundle, index = stage(root, output)
            self.assertEqual((root / art).read_bytes(), placements)
            self.assertFalse((output / art).exists())
            self.assertEqual((root / ui).read_bytes(), catalog)
            self.assertFalse((output / ui).exists())
            self.assertEqual(json.loads(bundle), pack_ui_tables({'en': stage_ui_catalog(catalog)}))
            self.assertEqual(stage(root, root / 'repeat'), (bundle, index))
            for ids in (['en', 'en'], ['ja']):
                manifest = {'locales': [{'id': locale, 'ui_file': 'ui/en.json'} for locale in ids]}
                (root / 'localization/manifest.json').write_text(json.dumps(manifest))
                with self.assertRaises(ValueError):
                    stage(root, root / '-'.join(ids))
            self.assertEqual((root / entries).read_bytes(), original)
            self.assertEqual(((output / entries).read_bytes(), index), stage_presentation_entries(original))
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
        reference, packed = stage_presentation_entries(source)
        self.assertEqual(stage_presentation_entries(source), (reference, packed))
        self.assertLess(len(reference) + len(packed), len(source))
        before, after = json.loads(source), json.loads(packed)
        rows = after['entries']
        self.assertEqual(list(rows), [item['entry_id'] for item in before['entries']])
        self.assertEqual(json.loads(reference), {'entries': [rows['ending.alone.normal']]})
        for original in before['entries']:
            key = original['entry_id']
            if key == 'ending.alone.normal':
                self.assertEqual(rows[key], original)
                continue
            expected = [original['day'], original['role']]
            if original['ending_id'] is not None or original['allowed_ending_forms'] != []:
                expected.extend((original['ending_id'], original['allowed_ending_forms']))
            self.assertEqual(rows[key], expected)
            self.assertEqual(after['schemas'][original['role']], original['presentation_signature_schema'])

    def test_only_complete_empty_ending_pairs_are_omitted(self):
        row = dict(entry_id='entry', role='test', day=1, presentation_signature_schema={})
        ending = {'entry_id': 'ending.alone.normal'}
        for fields in ({}, {'ending_id': None}, {'allowed_ending_forms': []}):
            with self.subTest(fields=fields), self.assertRaises(ValueError):
                stage_presentation_entries(json.dumps({'entries': [ending, dict(row, **fields)]}).encode())
        for identity, forms in ((None, ['custom']), ('ending', []), (None, None)):
            row.update(ending_id=identity, allowed_ending_forms=forms)
            _, packed = stage_presentation_entries(json.dumps({'entries': [ending, row]}).encode())
            self.assertEqual(json.loads(packed)['entries']['entry'], [1, 'test', identity, forms])
        for entries in ([ending, ending], [row], [ending, row, row]):
            with self.subTest(entries=entries), self.assertRaises(ValueError):
                stage_presentation_entries(json.dumps({'entries': entries}).encode())

    def test_missing_or_conflicting_role_schemas_are_rejected(self):
        path = Path(__file__).resolve().parents[2] / 'data/manifests/dialogic_entries.json'
        row = json.loads(path.read_bytes())['entries'][0]
        other = dict(row, entry_id='other')
        other.pop('presentation_signature_schema')
        with self.assertRaises(ValueError):
            stage_presentation_entries(json.dumps({'entries': [{'entry_id': 'ending.alone.normal'}, row, other]}).encode())
        other['presentation_signature_schema'] = {'schema_version': 1, 'fields': {}}
        with self.assertRaises(ValueError):
            stage_presentation_entries(json.dumps({'entries': [{'entry_id': 'ending.alone.normal'}, row, other]}).encode())
