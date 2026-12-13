"""Fill missing node IDs in temporary Godot export inputs only."""

import hashlib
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


def stage(root: Path, output: Path) -> None:
    output.mkdir()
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
