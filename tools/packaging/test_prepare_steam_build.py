import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile


SCRIPT = Path(__file__).with_name("prepare_steam_build.py")


class SteamStagingTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.files = {
            "DWM.exe": b"player",
            "DWM.pck": b"pack" * 300000,
            "licenses/Godot/LICENSE.txt": b"license",
            "gd_libvgm.windows.template_release.x86_64.single.dll": b"audio",
            "x86_64/D3D12Core.dll": b"renderer",
        }

    def stage(self, label, *, tamper=False, smoke=True):
        source = self.root / (label + ".zip")
        records = [{"path": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
                   for name, data in self.files.items()]
        with zipfile.ZipFile(source, "w") as archive:
            archive.writestr("licenses/Godot/", b"")
            for name, data in self.files.items():
                archive.writestr(name, b"wrong" if tamper and name == "DWM.exe" else data)
            archive.writestr("validation.json", json.dumps({
                "ok": True, "smoke": {"ok": smoke}, "files": records, "commit": "fixture",
            }))
        return subprocess.run([sys.executable, SCRIPT, source, self.root / label],
                              capture_output=True, text=True)

    def test_sorted_reproducible_zip_and_folder_preserve_runtime_bytes(self):
        first = self.stage("first")
        self.assertEqual(first.returncode, 0, first.stderr)
        self.files = dict(reversed(self.files.items()))
        second = self.stage("second")
        self.assertEqual(second.returncode, 0, second.stderr)
        output = self.root / "first" / "game-build.zip"
        self.assertEqual(output.read_bytes(), (self.root / "second" / "game-build.zip").read_bytes())
        with zipfile.ZipFile(output) as archive:
            self.assertEqual(archive.namelist(), sorted(self.files))
            for name, data in self.files.items():
                self.assertEqual(archive.read(name), data)
                self.assertEqual(archive.getinfo(name).date_time, (1980, 1, 1, 0, 0, 0))
                self.assertEqual((self.root / "first" / "game-build" / name).read_bytes(), data)

    def test_changed_executable_is_not_staged(self):
        self.assertIn("Validated bytes changed", self.stage("changed", tamper=True).stderr)
        self.assertFalse((self.root / "changed/game-build/DWM.exe").exists())

    def test_failed_smoke_and_unexpected_dll_are_refused(self):
        self.assertIn("did not pass validation", self.stage("failed", smoke=False).stderr)
        self.files["unexpected.dll"] = b"extra"
        self.assertIn("Unexpected runtime member", self.stage("extra").stderr)


if __name__ == "__main__":
    unittest.main()
