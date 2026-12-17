import json
from pathlib import Path
import re
import tempfile
import unittest

from stage_export_inputs import stage, stage_ending_context, stage_scene


class SceneIdsTest(unittest.TestCase):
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
            output = root / 'export'
            stage(root, output)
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
