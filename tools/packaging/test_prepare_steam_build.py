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

    def stage(self, label, *, tamper=None, smoke=True, deflated=False, year=1980):
        source = self.root / (label + ".zip")
        records = [{"path": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
                   for name, data in self.files.items()]
        with zipfile.ZipFile(source, "w") as archive:
            archive.writestr("licenses/Godot/", b"")
            for name, data in self.files.items():
                entry = zipfile.ZipInfo(name, (year, 1, 1, 0, 0, 0))
                if deflated:
                    entry.compress_type = zipfile.ZIP_DEFLATED
                archive.writestr(entry, b"wrong" if tamper == name else data, compresslevel=1)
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

    def test_export_records_survive_sorting_without_recompression(self):
        first = self.stage("export", deflated=True)
        self.assertEqual(first.returncode, 0, first.stderr)
        self.files = dict(reversed(self.files.items()))
        second = self.stage("reordered", deflated=True)
        self.assertEqual(second.returncode, 0, second.stderr)
        result = self.root / "export/game-build.zip"
        self.assertEqual(result.read_bytes(), (self.root / "reordered/game-build.zip").read_bytes())
        with zipfile.ZipFile(self.root / "export.zip") as source, zipfile.ZipFile(result) as output:
            self.assertEqual(output.namelist(), sorted(self.files))
            for name, data in self.files.items():
                self.assertEqual(output.read(name), data)
                self.assertEqual(output.getinfo(name).external_attr, 0o100644 << 16)
                self.assertEqual(output.getinfo(name).compress_size, source.getinfo(name).compress_size)
                self.assertEqual(output.getinfo(name).date_time, (1980, 1, 1, 0, 0, 0))

    def test_nonstandard_timestamps_use_the_canonical_writer(self):
        first = self.stage("dated", deflated=True, year=2025)
        second = self.stage("stored")
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual((self.root / "dated/game-build.zip").read_bytes(),
                         (self.root / "stored/game-build.zip").read_bytes())

    def test_changed_executable_is_not_staged(self):
        self.assertIn("Validated bytes changed", self.stage("changed", tamper="DWM.exe").stderr)
        self.assertFalse((self.root / "changed/game-build/DWM.exe").exists())

    def test_late_validation_failure_leaves_no_partial_game_or_archive(self):
        result = self.stage("late", tamper="x86_64/D3D12Core.dll", deflated=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Validated bytes changed: x86_64/D3D12Core.dll", result.stderr)
        self.assertEqual(list((self.root / "late").iterdir()), [])

    def test_failed_smoke_and_unexpected_dll_are_refused(self):
        self.assertIn("did not pass validation", self.stage("failed", smoke=False).stderr)
        self.files["unexpected.dll"] = b"extra"
        self.assertIn("Unexpected runtime member", self.stage("extra").stderr)


if __name__ == "__main__":
    unittest.main()
