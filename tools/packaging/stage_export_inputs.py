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


def stage_art_placements(source: bytes) -> bytes:
    manifest = json.loads(source, object_pairs_hook=unique_fields)
    if manifest['schema_version'] != 1:
        raise ValueError('Expected version 1 art placements')
    for field in ('assets', 'scenes'):
        indices = {}
        items = []
        for key, row in manifest[field].items():
            if not isinstance(row, dict):
                raise ValueError(f'Invalid art placement: {key}')
            encoded = encode_manifest(row)
            items.append(key)
            if encoded in indices:
                items.append(indices[encoded])
            else:
                indices[encoded] = len(indices)
                items.append(row)
        manifest[field] = items
    manifest['schema_version'] = 2
    return encode_manifest(manifest)


def stage_presentation_entries(source: bytes) -> bytes:
    manifest = json.loads(source, object_pairs_hook=unique_fields)
    fields = ('entry_id', 'day', 'role', 'ending_id', 'allowed_ending_forms')
    staged = 'presentation_schemas' in manifest
    schemas = manifest.setdefault('presentation_schemas', {})
    for index, row in enumerate(manifest['entries']):
        if row['entry_id'] == 'ending.alone.normal':
            continue
        role = row['role']
        schema = schemas.get(role) if staged else row.get('presentation_signature_schema')
        if not isinstance(schema, dict) or (staged and 'presentation_signature_schema' in row):
            raise ValueError(f'Invalid presentation schema for {role}')
        if encode_manifest(schemas.setdefault(role, schema)) != encode_manifest(schema):
            raise ValueError(f'Conflicting presentation schema for {role}')
        manifest['entries'][index] = {key: row[key] for key in fields}
    return encode_manifest(manifest)


def stage_ending_context(source: bytes) -> bytes:
    registry = json.loads(source, object_pairs_hook=unique_fields)
    rows = [row for row in registry['schemas'] if row['entry_id'] == 'ending.alone.normal']
    if len(rows) != 1:
        raise ValueError('Expected one ending.alone.normal context')
    registry['schemas'] = rows
    return encode_manifest(registry)


def stage_ui_catalog(source: bytes, shared_keys: dict) -> bytes:
    catalog = json.loads(source, object_pairs_hook=unique_fields)
    if catalog['schema_version'] != 1 or not isinstance(catalog['messages'], list):
        raise ValueError('Expected a version 1 UI catalog')
    texts = {}
    for row in catalog['messages']:
        key = row['id']
        if not isinstance(key, str) or not key or key in texts or not isinstance(row['text'], str):
            raise ValueError('Duplicate or invalid UI message')
        texts[key] = row['text']
    keys = tuple(texts)
    if keys in shared_keys:
        return encode_manifest({'locale': catalog['locale'], 'schema_version': 3,
                                'keys_from': shared_keys[keys], 'messages': list(texts.values())})
    packed = encode_manifest({'locale': catalog['locale'], 'schema_version': 2, 'messages': texts})
    for previous, locale in shared_keys.items():
        if texts.keys() != set(previous):
            continue
        positions = {key: index for index, key in enumerate(previous)}
        indexed = encode_manifest({'locale': catalog['locale'], 'schema_version': 4,
                                   'keys_from': locale, 'key_indices': [positions[key] for key in keys],
                                   'messages': list(texts.values())})
        if len(indexed) < len(packed):
            packed = indexed
        break
    shared_keys[keys] = catalog['locale']
    return packed


def stage(root: Path, output: Path) -> None:
    output.mkdir()
    manifests = Path('data/manifests')
    (output / manifests).mkdir(parents=True)
    for name, prepare in (('art_placements.json', stage_art_placements),
                          ('dialogic_contexts.json', stage_ending_context),
                          ('dialogic_entries.json', stage_presentation_entries)):
        relative = manifests / name
        (output / relative).write_bytes(prepare((root / relative).read_bytes()))
    localization = root / 'localization'
    catalogs = {path.relative_to(localization).as_posix(): path for path in (localization / 'ui').glob('*.json')}
    shared_keys = {}
    for record in json.loads((localization / 'manifest.json').read_bytes(), object_pairs_hook=unique_fields)['locales']:
        catalog = catalogs[record['ui_file']]
        destination = output / catalog.relative_to(root)
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(stage_ui_catalog(catalog.read_bytes(), shared_keys))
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


if __name__ == '__main__':
    stage(Path(__file__).resolve().parents[2], Path(sys.argv[1]))
