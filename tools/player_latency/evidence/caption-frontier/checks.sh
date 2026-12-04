set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "${HISTORY_GAME:?}"
git switch --detach "$(cat "$s/candidate.sha")"
trap 'git switch --quiet perf/backup-mode-details' EXIT
export XDG_DATA_HOME=$(mktemp -d "$s/test-profile-XXXX")
export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/frontier-XXXX")
export DWM_BENCHMARK_REVISION=$(git rev-parse HEAD)
for suite in tests/integration/test_dialogic_caption_variant_witness tests/integration/test_witnessed_caption_runtime tests/manual/benchmark_player_latency;do
 name=${suite##*/}
 timeout 240 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$s/$name.log" 2>&1 || echo "Suite exit $? $name"
 rg 'Tests +[0-9]+|Asserts +[0-9]+|All tests passed|Failing Tests|Risky/Pending|test\(s\) failed' "$s/$name.log" | tail -8 || true
done
