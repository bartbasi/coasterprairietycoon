#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Runs the store check (tools/store/check_store.js, needs Node). Same arguments:
#   bash tools/store/check_store.sh [--text-only] [--site=<checkout of the web site>]
exec node "$(dirname "${BASH_SOURCE[0]}")/check_store.js" "$@"
