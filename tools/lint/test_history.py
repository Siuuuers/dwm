from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from check_history import HISTORY, SESSION, read_sources, selected_owners, violations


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

    def test_sparse_owner_reads_batch_missing_paths_and_keep_local_changes(self):
        with tempfile.TemporaryDirectory() as directory, patch('check_history.ROOT', Path(directory)):
            root = Path(directory)

            def git(*args):
                subprocess.run(['git', *args], cwd=root, check=True, capture_output=True)

            git('init', '-q')
            (root / 'scripts').mkdir()
            for path in ['scripts/a.gd', 'scripts/b.gd', 'local.gd']:
                (root / path).write_text(path)
            git('add', '.')
            git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'fixture')
            git('sparse-checkout', 'set', '--cone', 'tools')
            (root / 'local.gd').write_text('edited')
            expected = {'local.gd': 'edited', 'scripts/a.gd': 'scripts/a.gd', 'scripts/b.gd': 'scripts/b.gd'}
            with patch('check_history.subprocess.run', wraps=subprocess.run) as run:
                self.assertEqual(read_sources(expected), expected)
                batches = [call.args[0] for call in run.call_args_list if call.args[0][:2] == ['git', 'diff']]
                self.assertEqual(len(batches), 1)
                self.assertEqual(batches[0][-3:], ['--', 'scripts/a.gd', 'scripts/b.gd'])
            self.assertFalse((root / 'scripts').exists())
