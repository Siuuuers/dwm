import json
from pathlib import Path
import tempfile
import unittest

from authored_replay import DOCUMENTS, advance_timings, read_observations


class AuthoredReplayTest(unittest.TestCase):
    def observe(self, last_us, first_us=None):
        lines = [
            "AUTHORED_WEEK_TIMING " + json.dumps(
                {"entry_id": "Day1", "line_id": str(i), "elapsed_ms": i})
            for i in range(1, 20)
        ]
        if first_us is not None:
            lines[0] = "AUTHORED_WEEK_TIMING " + json.dumps(
                {"entry_id": "Day1", "line_id": "1", "elapsed_ms": 1, "elapsed_us": first_us})
        lines.append("AGED_SCENE_ADVANCE " + json.dumps({
            "revision": "", "process_id": 1, "display_server": "headless",
            "measurements": [{"line_id": "final", "elapsed_us": last_us}],
        }))
        with tempfile.TemporaryDirectory() as root:
            app = Path(root)
            for name in DOCUMENTS:
                (app / name).write_text("{}", encoding="utf-8")
            return read_observations(lines, app / "game.log", app)

    def test_empty_replay_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "no timed advances"):
            advance_timings([], [])

    def test_combines_milliseconds_and_microseconds_using_nearest_rank(self):
        _, timings = self.observe(20500)
        self.assertEqual(timings, {
            "advances": 20, "total_ms": 210.5, "p50_ms": 10, "p95_ms": 19,
            "entry_changes": 1, "entry_change_ms": 20.5,
            "max_ms": 20.5, "slowest_entry": "Day7.A", "slowest_line": "final",
        })

    def test_precise_advance_replaces_rounded_duration_without_changing_identity(self):
        result, timings = self.observe(20500, first_us=1234)
        self.assertEqual(timings["total_ms"], 210.734)
        self.assertEqual(result, self.observe(20500)[0])

    def test_timings_do_not_change_replay_identity(self):
        result, timings = self.observe(19000)
        self.assertEqual(timings["slowest_line"], "19")
        self.assertEqual(result, self.observe(20500)[0])


if __name__ == "__main__":
    unittest.main()
