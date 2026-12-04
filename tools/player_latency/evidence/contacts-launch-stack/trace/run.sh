set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current)
cd "$d/trace-game"
export DISPLAY=:197 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :197 -screen 0 1920x1080x24 -nolisten tcp >"$p/display.log" 2>&1 &
xp=$!
trap 'kill "$xp" || true' EXIT
for trial in 1-base 2-parent 3-draft 4-draft 5-parent 6-base; do
 rev=86604a57
 if [[ $trial == *parent ]]; then rev=a7599a2; fi
 if [[ $trial == *draft ]]; then rev=26e9b80; fi
 git switch --detach "$rev"
 python "$p/instrument.py"
 data=$(mktemp -d)
 export XDG_DATA_HOME=$data DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/contacts65-XXXX")
 timeout 300 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/manual/probe_contacts_len65.gd -gexit -glog=1 >"$p/$trial.log" 2>&1
 git restore -- scripts/ui/ContactListApp.gd scripts/application/contact/ContactsPresentationPort.gd
 rg -q 'All tests passed!' "$p/$trial.log"
done
