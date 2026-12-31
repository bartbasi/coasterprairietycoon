#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Works out the ride camera's seat for each choice on flat rides and writes
# them into src/render/seat_picks.gd. Run it from the repo root after a flat
# ride's seats or motion change. With no ids it does every flat ride in
# data/rides (boat hire rides left out), about fifteen minutes headless. A ride
# with no seats (walk through, show) gets no row.
#
#   bash tools/capture/seat_picks/picks.sh [ride id ...]
#   PICKS_LOG=<file> bash tools/capture/seat_picks/picks.sh
set -u
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [ $# -gt 0 ]; then
	ids="$*"
else
	ids=$(node -e '
const fs = require("fs");
const out = [];
for (const f of fs.readdirSync("data/rides").sort()) {
	const d = JSON.parse(fs.readFileSync("data/rides/" + f, "utf8"));
	if (d.kind === "flat" && d.mode !== "boat_hire") out.push(d.id);
}
console.log(out.join(" "));')
fi

set -- $ids
k=0
: > "$work/all.log"
failed=0
while [ $# -gt 0 ]; do
	group="$1"; shift
	for j in 1 2 3; do [ $# -gt 0 ] && { group="$group,$1"; shift; }; done
	k=$((k + 1))
	for i in $(seq 1 30); do
		BATCH_OFF=1 bash scripts/cpu.sh 300 --path . -s res://tests/render/seat_views.gd -- ids="$group" picks=1 > "$work/$k.log" 2>&1
		grep -q "try again" "$work/$k.log" || break
		sleep 20
	done
	grep "^PICK \|^SHUT \|^TURN \|^DOWN \|^PICKNOTE " "$work/$k.log" >> "$work/all.log"
	got=$(grep -c "^PICK " "$work/$k.log")
	echo "batch $k ($group): picks for $got"
	if ! grep -q "^SEAT done" "$work/$k.log"; then
		echo "batch $k did not finish: see the run below"
		tail -20 "$work/$k.log"
		failed=1
	fi
done
node "$here/gen_picks.js" "$work/all.log" src/render/seat_picks.gd
# PICKS_LOG=<file> keeps the lines, with a PICKNOTE line per ride: for each
# choice the seat and look, then fill, share of the ride in the picture and
# eye height, each as now/before.
if [ -n "${PICKS_LOG:-}" ]; then
	cp "$work/all.log" "$PICKS_LOG"
fi
if [ "$failed" -ne 0 ]; then
	echo "a batch did not finish: the rows of its rides were kept as they were"
	exit 1
fi
