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


def read_sources(paths):
    result = {}
    missing = []
    for path in sorted(paths):
        local = ROOT / path
        if local.is_file():
            result[path] = local.read_text()
        else:
            missing.append(path)
    if len(missing) > 1:
        # Diffing against the empty tree batches lazy fetches even for unchanged owners.
        empty = subprocess.check_output(
            ['git', 'hash-object', '-t', 'tree', '--stdin'], cwd=ROOT, input='', text=True,
        ).strip()
        subprocess.run(
            ['git', 'diff', '--no-renames', '--no-ext-diff', '--no-textconv', '--numstat',
             empty, 'HEAD', '--', *missing], cwd=ROOT, stdout=subprocess.DEVNULL, check=True,
        )
    for path in missing:
        result[path] = subprocess.check_output(['git', 'show', 'HEAD:' + path], cwd=ROOT, text=True)
    return result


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
    errors = []
    if owners:
        files = read_sources([SESSION, HISTORY])
        errors = violations(files[SESSION], files[HISTORY])
    for error in errors:
        print(error)
    raise SystemExit(bool(errors))
