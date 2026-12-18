import hashlib
import json
from pathlib import Path
import re
import sys


NODE = re.compile(rb'^\[node name="([^"\r\n]+)"([^\r\n]*)\]\r?$', re.MULTILINE)
IDENTIFIER = re.compile(rb' unique_id=(\d+)\b')
PARENT = re.compile(rb' parent="([^"]+)"')


def stage_scene(path: str, source: bytes) -> bytes:
    used = {int(match[1]) for match in IDENTIFIER.finditer(source)}

    def assign(node: re.Match) -> bytes:
        fields = node[2]
        if IDENTIFIER.search(fields) or (b' type=' not in fields and b' instance=' not in fields):
            return node[0]
        parent = PARENT.search(fields)
        key = b'\0'.join((path.encode(), parent[1] if parent else b'', node[1]))
        identifier = int.from_bytes(hashlib.sha256(key).digest()[:4], 'big') & 0x7fffffff
        while not identifier or identifier in used:
            identifier = (identifier + 1) & 0x7fffffff
        used.add(identifier)
        return node[0].replace(b'[node ', b'[node unique_id=%d ' % identifier, 1)

    return NODE.sub(assign, source)


def unique_fields(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise ValueError('Duplicate JSON field')
    return fields


def encode_manifest(document: dict) -> bytes:
    return (json.dumps(document, ensure_ascii=False, separators=(',', ':')) + '\n').encode()


def stage_english_catalog(registration: bytes, source: bytes) -> bytes:
    entries = json.loads(registration, object_pairs_hook=unique_fields)['caption_registry']['entries']
    english = json.loads(source, object_pairs_hook=unique_fields)
    first_lines = {entry['lines'][0]['line_id']: i for i, entry in enumerate(entries)}
    order = [first_lines[key] for key in english if key in first_lines]
    choices = {key: text for key, text in english.items() if key.startswith('choice.')}
    captions = [(line['line_id'], line['text']) for i in order for line in entries[i]['lines']]
    if len(order) != len(entries) or captions + list(choices.items()) != list(english.items()):
        raise ValueError('English catalog differs from registered captions or passage order')
    return encode_manifest({'passages': order, 'choices': choices})


def stage_story_catalogs(root: Path, output: Path) -> None:
    source = root / 'localization/story'
    english = (source / 'en.json').read_bytes()
    registration = (root / 'data/manifests/scene_story_registration.json').read_bytes()
    output.mkdir(parents=True, exist_ok=True)
    (output / 'en.json').write_bytes(stage_english_catalog(registration, english))
    keys = list(json.loads(english))
    for path in sorted(source.glob('*.json')):
        if path.name == 'en.json':
            continue
        raw = path.read_bytes()
        table = json.loads(raw, object_pairs_hook=unique_fields)
        if list(table) == keys and all(isinstance(text, str) and '\n' not in text for text in table.values()):
            raw = ('lines-v1\n' + '\n'.join(table.values())).encode()
        (output / path.name).write_bytes(raw)


def validate_art_placements(source: bytes) -> None:
    manifest = json.loads(source, object_pairs_hook=unique_fields)
    if manifest['schema_version'] != 1:
        raise ValueError('Expected version 1 art placements')
    for field in ('assets', 'scenes'):
        for key, row in manifest[field].items():
            if not isinstance(row, dict):
                raise ValueError(f'Invalid art placement: {key}')


def stage_presentation_entries(source: bytes) -> tuple[bytes, bytes]:
    manifest = json.loads(source, object_pairs_hook=unique_fields)
    schemas = {}
    entries = {}
    for row in manifest['entries']:
        key = row['entry_id']
        if not isinstance(key, str) or not key or key in entries:
            raise ValueError(f'Invalid or duplicate presentation entry: {key}')
        if key == 'ending.alone.normal':
            entries[key] = row
            continue
        role = row['role']
        schema = row.get('presentation_signature_schema')
        if not isinstance(schema, dict):
            raise ValueError(f'Invalid presentation schema for {role}')
        if encode_manifest(schemas.setdefault(role, schema)) != encode_manifest(schema):
            raise ValueError(f'Conflicting presentation schema for {role}')
        if 'ending_id' not in row or 'allowed_ending_forms' not in row:
            raise ValueError(f'Incomplete ending fields for {key}')
        values = [row['day'], role]
        if row['ending_id'] is not None or row['allowed_ending_forms'] != []:
            values.extend((row['ending_id'], row['allowed_ending_forms']))
        entries[key] = values
    if 'ending.alone.normal' not in entries:
        raise ValueError('Missing ending.alone.normal presentation')
    reference = {'entries': [entries['ending.alone.normal']]}
    return encode_manifest(reference), encode_manifest({'entries': entries, 'schemas': schemas})


def stage_ending_context(source: bytes) -> bytes:
    registry = json.loads(source, object_pairs_hook=unique_fields)
    rows = [row for row in registry['schemas'] if row['entry_id'] == 'ending.alone.normal']
    if len(rows) != 1:
        raise ValueError('Expected one ending.alone.normal context')
    registry['schemas'] = rows
    return encode_manifest(registry)


def stage_ui_catalog(source: bytes) -> dict:
    catalog = json.loads(source, object_pairs_hook=unique_fields)
    if catalog['schema_version'] != 1 or not isinstance(catalog['messages'], list):
        raise ValueError('Expected a version 1 UI catalog')
    texts = {}
    for row in catalog['messages']:
        key = row['id']
        if not isinstance(key, str) or not key or key in texts or not isinstance(row['text'], str):
            raise ValueError('Duplicate or invalid UI message')
        texts[key] = row['text']
    return {'locale': catalog['locale'], 'schema_version': 2, 'messages': texts}


def pack_ui_tables(tables: dict) -> dict:
    orders = []
    rows = {}
    for locale, table in tables.items():
        messages = table['messages']
        if not messages or any('\x1f' in key or '\x1f' in value for key, value in messages.items()):
            return tables
        keys = '\x1f'.join(messages)
        if keys not in orders:
            orders.append(keys)
        rows[locale] = [orders.index(keys), '\x1f'.join(messages.values())]
    return {'orders': orders, 'rows': rows}


def stage(root: Path, output: Path) -> tuple[bytes, bytes]:
    output.mkdir()
    manifests = Path('data/manifests')
    (output / manifests).mkdir(parents=True)
    validate_art_placements((root / manifests / 'art_placements.json').read_bytes())
    contexts = manifests / 'dialogic_contexts.json'
    (output / contexts).write_bytes(stage_ending_context((root / contexts).read_bytes()))
    entries = manifests / 'dialogic_entries.json'
    reference, index = stage_presentation_entries((root / entries).read_bytes())
    (output / entries).write_bytes(reference)
    localization = root / 'localization'
    catalogs = {path.relative_to(localization).as_posix(): path for path in (localization / 'ui').glob('*.json')}
    tables = {}
    for record in json.loads((localization / 'manifest.json').read_bytes(), object_pairs_hook=unique_fields)['locales']:
        table = stage_ui_catalog(catalogs[record['ui_file']].read_bytes())
        locale = record['id']
        if locale in tables or table['locale'] != locale:
            raise ValueError(f'Duplicate or mismatched UI locale: {locale}')
        tables[locale] = table
    for folder in ('scenes', 'addons'):
        for scene in (root / folder).rglob('*.tscn'):
            relative = scene.relative_to(root)
            if relative.parts[:2] == ('addons', 'gut'):
                continue
            source = scene.read_bytes()
            prepared = stage_scene(relative.as_posix(), source)
            if prepared != source:
                destination = output / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(prepared)
    return encode_manifest(pack_ui_tables(tables)), index


if __name__ == '__main__':
    root = Path(__file__).resolve().parents[2]
    bundle, presentations = stage(root, Path(sys.argv[1]))
    Path(sys.argv[2]).write_bytes(bundle)
    Path(sys.argv[3]).write_bytes(presentations)
    stage_story_catalogs(root, Path(sys.argv[4]))
