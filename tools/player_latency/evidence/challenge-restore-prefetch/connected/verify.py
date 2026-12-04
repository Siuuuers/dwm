import json
from pathlib import Path

root = Path(__file__).resolve().parent
for build in ("base", "candidate"):
    created, restored = [json.loads((root / f"{build}-{stage}.json").read_text()) for stage in ("create", "load")]
    assert all(restored[k] == value for k, value in created.items())
    assert restored["loader_process_id"] != created["process_id"]
    assert restored["continued_board"]["revision"] > restored["board"]["revision"]
    print(build, "fresh-process restore matched the saved board, checkpoint, profile, caption and slot digest")
