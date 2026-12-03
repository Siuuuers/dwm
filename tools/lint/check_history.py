import argparse
import subprocess
from pathlib import Path

from gdscript_calls import call_names, code_only, forbidden_calls

ROOT = Path(__file__).resolve().parents[2]
SESSION = 'scripts/narrative/SoloReadingSession.gd'
HISTORY = 'scripts/narrative/SceneReadingHistory.gd'
FORBIDDEN = ('snapshot', '_capture_scene', 'capture_reading_checkpoint', 'restore', 'publish_caption',
             'publish_line', 'append_player_caption', 'mark_caption_variant_witnessed')


def violations(session, history):
    errors = [f'History projection: {error}' for error in
              forbidden_calls(session, 'project_scene_day_history', FORBIDDEN)]
    if call_names(code_only(history)).intersection(FORBIDDEN) or 'res://autoload/' in history:
        errors.append('History catalogue projection must not depend on gameplay or Profile owners')
    return errors


def source(path):
    local = ROOT / path
    if local.is_file():
        return local.read_text()
    return subprocess.check_output(['git', 'show', 'HEAD:' + path], cwd=ROOT, text=True)


def selected_owners(owners, checker, base=None):
    if base is None:
        return owners
    guards = {'.github/workflows/source-lint.yml', 'tools/lint/check_history.py',
              'tools/lint/gdscript_calls.py', 'tools/lint/' + checker}
    changed = set(subprocess.check_output(
        ['git', 'diff', '--no-renames', '--name-only', '-z', base, 'HEAD', '--', *guards, *owners],
        cwd=ROOT, text=True,
    ).split('\0'))
    return owners if changed & guards else owners & changed


def comparison_base():
    parser = argparse.ArgumentParser()
    parser.add_argument('--base')
    return parser.parse_args().base


if __name__ == '__main__':
    owners = selected_owners({SESSION, HISTORY}, 'check_history.py', comparison_base())
    errors = violations(source(SESSION), source(HISTORY)) if owners else []
    for error in errors:
        print(error)
    raise SystemExit(bool(errors))
