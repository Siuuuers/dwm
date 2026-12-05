set -eu
python3 budget.py
python3 report.py
python3 phases.py
(cd trial && python3 verify-windows.py && python3 report.py && python3 verify-fonts.py)
