#!/bin/bash
# The layout audit of every park screen, in parts that stand alone. Run from the
# repo root, one part after the other (each opens a window, about 4 minutes):
#     bash tests/ui/audit.sh 1
#     bash tests/ui/audit.sh 2
#     bash tests/ui/audit.sh 3
#     bash tests/ui/audit.sh 4
#     bash tests/ui/audit.sh 5
#     bash tests/ui/audit.sh 6
# Each part runs a sixth of the screens at the Fold5 inner screen, the Fold5
# cover, a phone and a Windows window, at 100, 130 and 150 percent text, and ends
# with one line "audit problems: N". The exit code is 0 when N is 0.
# Pictures are left out (--quick). For pictures run tests/ui/shots.gd by hand.
part="${1:-1}"
limit="${AUDIT_SECONDS:-600}"
bash scripts/gpu.sh "$limit" --path . --script res://tests/ui/shots.gd -- --audit --quick --device=fold5,cover5,phone,windows --text=100,130,150 --part="$part/6" --out=user://audit/ 2>&1 | tr -d '\000' | grep -a "PROBLEM\|audit problems"
exit "${PIPESTATUS[0]}"
