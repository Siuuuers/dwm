set -eu
r=$(cd "$(dirname "$0")" && pwd)
bash "$r/checks.sh" mount
