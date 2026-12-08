import json
import sys
from hashlib import sha256
from pathlib import Path

def witnesses(path):
    profile = json.loads(Path(path).read_text(encoding="utf-8"))
    assert profile["schema_version"] in (12, 13)
    visits = []
    for group in profile["visited_line_ids"]:
        if isinstance(group, str):
            visits.append(group)
        else:
            prefix, suffixes = group
            visits.extend(prefix + suffix for suffix in suffixes.split("|"))
    packed = profile["witnessed_caption_variants"]
    standard = set(packed.get("standard", visits)) - set(packed.get("without_standard", []))
    beats = list(packed["extra"])
    for line in standard:
        beat = "beat." + line
        beats.append([line, line[5:line.rfind(".")], beat, {"content_revision": "1", "variant_id": beat}])
    ids = set()
    for fields in beats:
        record = dict(zip(("line_id", "owning_entry_id", "beat_id", "presentation_signature"), fields))
        data = json.dumps(record, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        ids.add(sha256(data.encode()).hexdigest())
    assert sha256("".join(sorted(ids)).encode()).hexdigest() == packed["sha256"]
    return ids

before, after = map(witnesses, sys.argv[1:])
assert len(before) == 1000 and before <= after
print("HISTORY_VERIFIED", len(before), len(after))
