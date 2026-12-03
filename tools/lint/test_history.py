import unittest
from unittest.mock import patch

from check_history import HISTORY, SESSION, selected_owners, violations


class HistoryDependencies(unittest.TestCase):
    def test_pure_projection(self):
        self.assertEqual(violations('func project_scene_day_history():\n\treturn project_blocks()\n', 'extends RefCounted'), [])

    def test_rejects_capture_and_profile_coupling(self):
        for call in ['snapshot', '_capture_scene', 'restore', 'publish_caption', 'append_player_caption']:
            with self.subTest(call=call):
                self.assertTrue(violations('func project_scene_day_history():\n\t' + call + '()\n', ''))
        self.assertTrue(violations('func project_scene_day_history():\n\treturn {}\n', 'preload("res://autoload/ProfileManager.gd")'))

    def test_other_session_operations_are_not_history(self):
        self.assertEqual(violations('func project_scene_day_history():\n\treturn {}\nfunc save():\n\tsnapshot()\n', ''), [])

    def test_scopes_owner_changes_and_runs_all_owners_for_guard_changes(self):
        owners = {SESSION, HISTORY}
        checker = 'check_live_transitions.py'
        self.assertEqual(selected_owners(owners, checker), owners)
        for path, expected in [(SESSION, {SESSION}), ('tools/unrelated.py', set()),
                               ('tools/lint/gdscript_calls.py', owners), ('tools/lint/' + checker, owners), ('tools/lint/check_history.py', owners),
                               ('.github/workflows/source-lint.yml', owners)]:
            with self.subTest(path=path), patch('check_history.subprocess.check_output', return_value=path + '\0'):
                self.assertEqual(selected_owners(owners, checker, 'HEAD^'), expected)
