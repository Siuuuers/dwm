"""Audit the tracked tree at a Git revision. Use --sites to print matching source lines."""
import argparse
import io
from collections import Counter, defaultdict
from pathlib import PurePosixPath
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("revision")
parser.add_argument("--sites", action="store_true")
args = parser.parse_args()
revision = subprocess.check_output(["git", "rev-parse", "--verify", args.revision + "^{commit}"], text=True).strip()
entries = subprocess.check_output(["git", "ls-tree", "-rz", revision]).decode().split("\0")[:-1]

roots = {"addons", "art", "assets", "audio", "autoload", "data", "dialogic", "localization", "scenes", "schemas", "scripts"}
suffixes = {".gd", ".cs", ".gdshader", ".gdextension", ".dtl", ".tscn", ".tres", ".json", ".cfg", ".csv"}
patterns = {
    "random": r"\b(?:rand[if](?:_range)?|randfn|rand_from_seed|randomize|shuffle|pick_random|seed|generate_random_bytes)\s*\(|\bRandomNumberGenerator\b",
    "clock": r"\bTime\.get_|\bOS\.get_(?:ticks|unix|time|date)|\bTIME\b",
    "frames": r"\b(?:get_(?:process|physics)_frames|create_timer|call_deferred|set_deferred|load_threaded_request|_process|_physics_process)\s*\(|\b(?:process_frame|physics_frame|frame_post_draw|timeout|animation_finished|tween_completed)\b",
    "order": r"\b(?:sort(?:_custom)?|keys|values|get_children|get_nodes_in_group|get_files_at|get_directories_at|get_next|list_dir_begin)\s*\(|\bfor\s+\w+[^\n]*?\s+in\s+",
    "physical": r"\b(?:Input|DisplayServer|AudioServer)\.|\b(?:InputEvent\w*|Engine\.get_process_frames)\b",
    "identity_io": r"\b(?:get_instance_id|get_rid|load_threaded_get_status|is_instance_valid)\s*\(|\b(?:FileAccess|DirAccess)\.",
    "dispatch": r"\b(?:callv?|call_deferred|Callable|connect|emit_signal|load|instantiate|Expression|execute)\s*\(|\bExpression\.new\s*\(",
}
patterns = {k: re.compile(v) for k, v in patterns.items()}
tallies = defaultdict(Counter)
print(revision)
selected = []
for entry in entries:
    metadata, path = entry.split("\t", 1)
    object_id = metadata.split()[2]
    parts = PurePosixPath(path).parts
    group = "/".join(parts[:2]) if parts[0] == "addons" else (parts[0] if len(parts) > 1 else "(root)")
    counts = tallies[group]
    counts["tracked"] += 1
    if not (path in {"project.godot", "export_presets.cfg"} or (parts[0] in roots and PurePosixPath(path).suffix in suffixes)):
        continue
    counts["scanned"] += 1
    selected.append((group, path, object_id))

objects = "".join(object_id + "\n" for _, _, object_id in selected).encode()
stream = io.BytesIO(subprocess.check_output(["git", "cat-file", "--batch"], input=objects))
for group, path, object_id in selected:
    header = stream.readline().split()
    if header[:2] != [object_id.encode(), b"blob"]:
        raise RuntimeError(f"Missing source for {path}")
    content = stream.read(int(header[2])).decode("utf-8-sig")
    stream.read(1)  # Git terminates each blob with a newline.
    counts = tallies[group]
    for number, line in enumerate(content.splitlines(), 1):
        for tag, regex in patterns.items():
            if regex.search(line):
                counts[tag] += 1
                if args.sites:
                    print(f"{tag}\t{path}:{number}\t{line.strip()}")
columns = ["tracked", "scanned", *patterns]
print("directory\t" + "\t".join(columns))
for name, counts in sorted(tallies.items()):
    print(name, *(counts[col] for col in columns), sep="\t")
total = sum(tallies.values(), Counter())
print("TOTAL", *(total[col] for col in columns), sep="\t")
