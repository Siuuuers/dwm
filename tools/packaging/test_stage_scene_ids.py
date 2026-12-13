from pathlib import Path
import re
import tempfile
import unittest

from stage_scene_ids import stage, stage_scene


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
            output = root / 'export'
            stage(root, output)
            self.assertEqual((root / 'scenes/main.tscn').read_bytes(), scene)
            self.assertIn(b'unique_id=', (output / 'scenes/main.tscn').read_bytes())
            self.assertFalse((output / 'addons').exists())
