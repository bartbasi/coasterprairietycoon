#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# A gallery of every ride for the owner.
#
#   bash tools/capture/gallery.sh [out folder]
#
# The folder defaults to %TEMP%/coaster_gallery. It gets contact sheets of 12
# rides each, with the player's names and prices (not ids), cheapest first:
#   gallery_day_01.png, gallery_day_02.png, ...   one series by day
#   gallery_night_01.png, ...                      the same rides by night
#   gallery_report.txt                             every ride in order, and what is wrong
# A flat ride is drawn running. A coaster is drawn as its first ready-made
# design (by id), and its price is what that design costs. Whatever exists is
# listed: a ride that does not build gets a red cell and a line in the report,
# and the rest are still drawn. A coaster or track type with no ready-made
# design is named in the report as not shown.
#
# It goes through the photo studio (studio.sh), so it waits in the same line
# as everything else and gives way to ride sheets that builders asked for. It
# takes one to three starts of the studio, a few minutes each. Give the Bash
# call a long time limit or run it in the background. Exit code as studio.sh.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="${1:-${TEMP:-/tmp}/coaster_gallery}"
rm -f "$out"/gallery_day_*.png "$out"/gallery_night_*.png "$out"/gallery_report.txt 2>/dev/null
exec bash "$here/studio.sh" --gallery "$out"
