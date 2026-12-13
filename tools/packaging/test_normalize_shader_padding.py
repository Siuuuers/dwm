from pathlib import Path
import struct
import tempfile
import unittest

from normalize_shader_padding import digest, normalize


def fixture(padding, payload=b'code', version=1, extra=b''):
    header = struct.pack('<4sI4sII', b'GRSC', 2, b'D3DC', version, 1)
    variant = header + b'R' * 60 + padding + payload
    record = struct.pack('<I', len(variant)) + variant
    cache = struct.pack('<4sII', b'GDSC', 4, 3) + record + bytes(4) + record + extra
    files = [(b'.godot/shader_cache/A/1.d3d12.cache', cache), (b'other', b'unchanged')]
    data = bytearray(112)
    directory = bytearray(struct.pack('<I', len(files)))
    for name, content in files:
        name += bytes(-len(name) % 4)
        directory += struct.pack('<I', len(name)) + name
        directory += struct.pack('<QQ16sI', len(data) - 112, len(content), digest(content), 0)
        data += content
    struct.pack_into('<4s5IQQ', data, 0, b'GDPC', 3, 4, 6, 3, 2, 112, len(data))
    return data + directory


class ShaderPaddingTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name) / 'test.pck'

    def test_only_padding_and_checksums_change(self):
        for payload in (b'code', b'cOde'):
            self.path.write_bytes(fixture(b'junk', payload))
            self.assertEqual(normalize(self.path), 1)
            self.assertEqual(normalize(self.path), 0)
            self.assertEqual(self.path.read_bytes(), fixture(bytes(4), payload))

    def test_invalid_packs_are_untouched(self):
        bad_digest = fixture(b'junk')
        bad_digest[140] ^= 1
        wrong_engine = fixture(b'junk')
        wrong_engine[16] = 4
        for data in (bad_digest, wrong_engine, fixture(b'junk', version=2),
                     fixture(b'junk', extra=b'?'), fixture(b'junk')[:-1]):
            self.path.write_bytes(data)
            with self.assertRaises((ValueError, struct.error)):
                normalize(self.path)
            self.assertEqual(self.path.read_bytes(), data)
