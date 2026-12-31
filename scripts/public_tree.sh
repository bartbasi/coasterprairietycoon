#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Writes the clean tree for the public repo from a commit into a folder, and proves it is clean.
#   scripts/public_tree.sh <folder>                 from HEAD
#   scripts/public_tree.sh <folder> --ref <ref>     from a branch, tag or commit
#   scripts/public_tree.sh <folder> --no-engine     skip the import, the tests and the open check
#   scripts/public_tree.sh <folder> --live          the texts say the game is on Google Play (default: not yet)
# The folder must not exist yet (or be empty), and must be outside this repo. Nothing in this
# repo is changed. The tree comes from `git archive`, so it holds only committed files, and the
# folder has no .git: the public repo starts from one fresh commit of this tree. Do not push this
# repo's history: it holds the kickoff brief and the dated working records.
#
# What stays out (the lists are the variables below, change them here and nowhere else):
#   1. the kickoff brief and kickoff prompt: they name another game (docs/BRIEF.md is left out,
#      tests/project does not need the file, only its name in an exemption list);
#   2. the stop reports and the name search records (docs/stops, docs/names): private decisions
#      and other companies' trademark records;
#   3. .claude/ (agent files), docs/PROGRESS.md and docs/DECISIONS.md: working diaries;
#   4. docs/store/ except privacy-policy.md (the filled one). Before it goes, node
#      tools/store/fill_name.js fills docs/store/CLAUDE_public.md and README_public.md, and they
#      become CLAUDE.md and README.md of the public tree. scripts/ and tools/store stay;
#   5. raw logs, bench logs and pictures, soak runs (the README stays), QA reports;
#   6. every picture in docs/ except a short list of small ones, and none over 200 KB;
#   7. keys, signing files, build output, local settings, session notes (never committed anyway).
# Then it proves: none of those is present, no file over 600 KB (the biggest are test fixtures),
# no private path, no mail address but the two allowed, no phone serial, no key text, no diary
# words (see DIARY below), no leftover {PLACEHOLDER}, no markdown link to a file that is not in
# the tree (every other path that points nowhere is listed), and then (unless --no-engine) the
# project imports, tests/project passes, and the project opens.
# Exit 0: clean. Exit 1: a problem was found (printed). Warnings do not fail the run.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out=""
ref="HEAD"
engine=1
play_flag=""

fail() {
	echo "STOP: $1"
	exit 1
}

while [ $# -gt 0 ]; do
	case "$1" in
		--ref) ref="${2:-}"; [ -n "$ref" ] || fail "--ref needs a value."; shift ;;
		--no-engine) engine=0 ;;
		--live) play_flag="--play=live" ;;
		-*) fail "unknown option '$1'." ;;
		*) [ -z "$out" ] || fail "only one folder."; out="$1" ;;
	esac
	shift
done
[ -n "$out" ] || fail "usage: scripts/public_tree.sh <folder> [--ref <ref>] [--no-engine] [--live]"

# ---- the lists ------------------------------------------------------------------------------

# Whole files and folders, relative to the repo root.
EXCLUDE_PATHS=(
	docs/BRIEF.md
	COASTER_KICKOFF_PROMPT.md
	resume.txt
	docs/stops
	docs/names
	docs/PROGRESS.md
	docs/DECISIONS.md
	docs/reviews
	.claude
	build
	android
	.godot
)
# Folders in docs/ that keep only the files that match the pattern after the colon (names, no path).
KEEP_ONLY=(
	"docs/soak:README.md"
	"docs/bench:*.md"
)
# File name patterns that never go in, anywhere.
NEVER_NAMES=( '*.log' '*.tmp' '*.bak' '*.swp' '*.keystore' '*.jks' '*.p12' '*.pfx' '*.pk8' '*.pem' '*.key'
	'*-password.txt' '*.password' '*.csr' 'keystore.properties' 'export_credentials.cfg' '.env'
	'*.apk' '*.aab' '*.idsig' '*.exe' '*.pck' '*.zip' '*.7z' '*.mp4' '*.mov' 'Thumbs.db' '.DS_Store' 'nul' )
# Words of a working diary, a plan or a chat. None of them may be in the public tree. The check
# ignores case.
DIARY='Bart (said|told|asked|answered|played|wrote|wants|wanted|approved|saw|connected|gave|lifted|had|has|will|likes|chose|says|tried|asks)\b|Claude in Chrome|Play Console|uninstalled|installed over|starting fresh|[Rr]einstall|(his|Bart.s) (Fold5|phone)|on Bart.s|GitHub before|before (the |a )?(first )?push|[Nn]othing is on GitHub|until Bart|asked for by Bart|by Bart.s decision|Bart.s (wishes|decisions?|words|answers?|playtest|first)|for Bart at Stop|Bart plays'
# Case matters here ("the train stops 1 m short" is fine).
DIARY_CASE='\bStops? [1-7]\b'
# Quoted chat, in prose only (.md files).
DIARY_MD='(he|she) (said|wrote|told [a-z ]*)[:,]? *["“]|said: *["“]'
# Pictures in docs/ that may stay (each at most 200 KB). Everything else picture-shaped in docs/ goes.
KEEP_IMAGES=( 'docs/design/beta_screens/windows_*.png' 'docs/art/icons_land.png' )
IMAGE_CAP_KB=200
FILE_CAP_KB=600

# ---- make the tree --------------------------------------------------------------------------

git -C "$root" rev-parse --verify --quiet "$ref^{commit}" > /dev/null || fail "'$ref' is not a commit of this repo."
mkdir -p "$out" || fail "cannot make $out."
out="$(cd "$out" && pwd)"
case "$out/" in "$root"/*) fail "the folder must be outside the repo." ;; esac
[ -z "$(ls -A "$out")" ] || fail "$out is not empty."

echo "Writing $(git -C "$root" rev-parse --short "$ref") into $out ..."
git -C "$root" archive --format=tar "$ref" | tar -x -C "$out" || fail "git archive failed."
cd "$out" || fail "cannot enter $out."

# The public CLAUDE.md, README.md and privacy policy come from docs/store, filled in (name,
# package, repo, counts). This needs node and nothing else. docs/store is dropped right after.
command -v node > /dev/null 2>&1 || fail "node is needed to fill the texts (tools/store/fill_name.js)."
filled="$(mktemp -d)"
[ -f docs/store/CLAUDE_public.md ] || fail "docs/store/CLAUDE_public.md is not in $ref."
[ -f docs/store/README_public.md ] || fail "docs/store/README_public.md is not in $ref."
node tools/store/fill_name.js --out="$filled" $play_flag > "$filled/fill.log" 2>&1 || { tail -n 5 "$filled/fill.log"; fail "tools/store/fill_name.js failed."; }
for need in CLAUDE_public.md README_public.md privacy-policy.md; do
	[ -f "$filled/$need" ] || fail "fill_name.js did not write $need."
done
cp "$filled/CLAUDE_public.md" CLAUDE.md
cp "$filled/README_public.md" README.md
cp "$filled/privacy-policy.md" "$filled/privacy-policy.keep"
rm -rf docs/store
mkdir -p docs/store
cp "$filled/privacy-policy.keep" docs/store/privacy-policy.md
rm -rf "$filled"

for p in "${EXCLUDE_PATHS[@]}"; do rm -rf "./$p"; done

for rule in "${KEEP_ONLY[@]}"; do
	dir="${rule%%:*}"
	pats="${rule#*:}"
	[ -d "$dir" ] || continue
	args=()
	read -r -a parr <<< "$pats"
	for pat in "${parr[@]}"; do args+=( ! -name "$pat" ); done
	find "$dir" -type f "${args[@]}" -delete
done

for pat in "${NEVER_NAMES[@]}"; do find . -type f -name "$pat" -delete; done

# Pictures in docs/: only the short list, and only small ones.
while IFS= read -r f; do
	keep=0
	for pat in "${KEEP_IMAGES[@]}"; do
		# shellcheck disable=SC2053
		[[ "${f#./}" == $pat ]] && keep=1
	done
	size_kb=$(( ($(wc -c < "$f") + 1023) / 1024 ))
	if [ "$keep" -ne 1 ] || [ "$size_kb" -gt "$IMAGE_CAP_KB" ]; then rm -f "$f"; fi
done < <(find docs -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.svg' \) 2> /dev/null)

find . -type d -empty -delete 2> /dev/null

# ---- prove it -------------------------------------------------------------------------------

problems=0
warnings=0
bad() { echo "PROBLEM: $1"; problems=$(( problems + 1 )); }
warn() { echo "warning: $1"; warnings=$(( warnings + 1 )); }
ok() { echo "ok: $1"; }

# Every file, as a list (text files for the greps).
tmpd="$(mktemp -d)"
trap 'rm -rf "$tmpd"' EXIT
listing="$tmpd/files"
find . -type f | sed 's|^\./||' | sort > "$listing"
grep -vE '\.(png|jpg|jpeg|webp|gif|ogg|wav|ttf|otf)$' "$listing" > "$listing.text"

count="$(wc -l < "$listing")"
size_kb="$(du -sk . | cut -f1)"
echo "Tree: $count files, $(( size_kb / 1024 )) MB."

# 1. nothing that must stay out
leftover=0
for p in "${EXCLUDE_PATHS[@]}"; do
	[ -e "./$p" ] && { bad "$p is in the tree."; leftover=1; }
done
for p in docs/store/*; do
	[ "$p" = "docs/store/privacy-policy.md" ] || { bad "$p is in the tree."; leftover=1; }
done
for pat in "${NEVER_NAMES[@]}"; do
	hit="$(find . -type f -name "$pat" | head -n 3)"
	[ -z "$hit" ] || { bad "files named $pat: $hit"; leftover=1; }
done
[ -d .git ] && { bad ".git is in the tree."; leftover=1; }
[ "$leftover" -eq 0 ] && ok "none of the excluded files is present"

# 2. sizes
big="$(find . -type f -size +"${FILE_CAP_KB}"k | head -n 5)"
if [ -n "$big" ]; then bad "files over ${FILE_CAP_KB} KB: $big"; else ok "no file over ${FILE_CAP_KB} KB"; fi
bigimg="$(find docs -type f \( -iname '*.png' -o -iname '*.jpg' \) -size +"${IMAGE_CAP_KB}"k | head -n 3)"
if [ -n "$bigimg" ]; then bad "pictures in docs/ over ${IMAGE_CAP_KB} KB: $bigimg"; else ok "no picture in docs/ over ${IMAGE_CAP_KB} KB"; fi
imgs="$(grep -cE '^docs/.*\.(png|jpg)$' "$listing")"
echo "   pictures kept in docs/: $imgs"

grep_text() { # description, extended regex (keeps the matching lines, file:line)
	xargs -d '\n' grep -nIE -e "$2" < "$listing.text" 2> /dev/null
}

# 3. private paths. The account folder name comes from this PC at run time, never written here.
acct="$(basename "${USERPROFILE:-$HOME}")"
short=""
command -v cygpath > /dev/null 2>&1 && short="$(basename "$(cygpath -d "${USERPROFILE:-$HOME}" 2> /dev/null)" 2> /dev/null)"
pathhits="$(grep_text paths '(^|[^A-Za-z])([A-Za-z]:)?[\\/]+(Users|home)[\\/]+[A-Za-z0-9_~][A-Za-z0-9_~ .-]*' | grep -vE 'Users[\\/]+(\*|%|<|\$|\{|Public|Default|All)' | grep -vE '(/home/(runner|user|name)|home/\$)' | head -n 8)"
for needle in "$acct" "$short"; do
	[ -n "$needle" ] || continue
	case "$needle" in *"~"*|*" "*) ;; *) continue ;; esac
	for form in "Users\\$needle" "Users/$needle"; do
		more="$(xargs -d '\n' grep -nIF -e "$form" < "$listing.text" 2> /dev/null | head -n 3)"
		[ -z "$more" ] || pathhits="$pathhits"$'\n'"$more"
	done
	[ "$needle" = "$short" ] && [[ "$short" == *"~"* ]] && {
		more="$(xargs -d '\n' grep -nIF -e "$short" < "$listing.text" 2> /dev/null | head -n 3)"
		[ -z "$more" ] || pathhits="$pathhits"$'\n'"$more"
	}
done
pathhits="$(printf '%s\n' "$pathhits" | sed '/^$/d')"
if [ -n "$pathhits" ]; then bad "private paths:"; printf '%s\n' "$pathhits" | cut -c1-170 | sed 's/^/   /'; else ok "no path into a user folder"; fi

dev="$(grep_text devpaths '[A-Za-z]:[\\/]+bart[\\/]|/c/bart/' | grep -v '^scripts/public_tree.sh:' | cut -c1-150)"
if [ -n "$dev" ]; then
	warn "the dev machine's project folder is named in $(printf '%s\n' "$dev" | wc -l) line(s) (harmless, but the lead may want to reword):"
	printf '%s\n' "$dev" | sed 's/^/   /'
else
	ok "no dev machine folder named"
fi

# 4. mail addresses
mails="$(xargs -d '\n' grep -noIE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' < "$listing.text" 2> /dev/null | awk -F: '{ print $1 ": " $3 }' | grep -vE ': (bartbasi@gmail\.com|noreply@anthropic\.com)$' | head -n 5)"
if [ -n "$mails" ]; then bad "mail addresses other than the two allowed:"; printf '%s\n' "$mails" | sed 's/^/   /'; else ok "mail addresses: only the two allowed"; fi

# 5. phone serials (an adb device list line, a serial assignment with a value)
serials="$(grep_text serials '(^|[[:space:]])[0-9A-Z]{8,16}[[:space:]]+device([[:space:]]|$)|ANDROID_SERIAL=[A-Za-z0-9]{6,}|ro\.serialno[=: ]+[A-Za-z0-9]{6,}|adb -s [A-Z0-9]{8,}' | head -n 5)"
if [ -n "$serials" ]; then bad "phone serial numbers:"; printf '%s\n' "$serials" | sed 's/^/   /'; else ok "no phone serial number"; fi

# 6. keys and passwords
keys="$(grep_text keys 'BEGIN ([A-Z]+ )?PRIVATE KEY|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|(storepass|keypass|password)[[:space:]]*[:=][[:space:]]*[^[:space:]$<{(%"'"'"'`*][^[:space:]]{5,}' | grep -vE 'GODOT_ANDROID_KEYSTORE|password:/alias|password_file|-password\.txt|storepass:env|keypass:env|:[0-9]+:#|storepass android' | head -n 8)"
if [ -n "$keys" ]; then bad "possible key or password text (check each):"; printf '%s\n' "$keys" | cut -c1-170 | sed 's/^/   /'; else ok "no key or password text"; fi

# 7. the cert pin file holds no secret
if [ -f scripts/release_cert.sha256 ]; then ok "scripts/release_cert.sha256 is present (a public value)"; fi

# 8. the three public texts: no placeholder left, CLAUDE.md short, one README
left="$(grep -nE '\{[A-Z_]{3,}\}' CLAUDE.md README.md docs/store/privacy-policy.md 2> /dev/null | head -n 5)"
if [ -n "$left" ]; then bad "unfilled placeholders:"; printf '%s\n' "$left" | sed 's/^/   /'; else ok "no unfilled {PLACEHOLDER} in CLAUDE.md, README.md and the privacy policy"; fi
claude_lines="$(wc -l < CLAUDE.md)"
if [ "$claude_lines" -le 125 ]; then ok "CLAUDE.md has $claude_lines lines"; else bad "CLAUDE.md has $claude_lines lines (125 at most)"; fi

# 9. diary words: a chat, a plan, a phone, an account. Whatever the pattern matches is a problem.
diary="$( {
	xargs -d '\n' grep -nIiE -e "$DIARY" < "$listing.text" 2> /dev/null
	xargs -d '\n' grep -nIE -e "$DIARY_CASE" < "$listing.text" 2> /dev/null
	grep -E '\.md$' "$listing.text" | xargs -d '\n' grep -nIiE -e "$DIARY_MD" 2> /dev/null
} | grep -v '^scripts/public_tree.sh:' | sort -t: -k1,1 -k2,2n -u | cut -c1-230)"
if [ -n "$diary" ]; then
	bad "diary words in $(printf '%s\n' "$diary" | wc -l) line(s):"
	printf '%s\n' "$diary" | sed 's/^/   /'
else
	ok "no diary words"
fi

# 10. pointers: every link or path in a public .md file that names a file the tree does not have.
dead="$(node - "$out" << 'JS'
"use strict";
const fs = require("fs");
const path = require("path");
const root = process.argv[2];
const files = [];
(function walk(dir) {
	for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
		if (e.name === ".git" || e.name === ".godot") continue;
		const p = path.join(dir, e.name);
		if (e.isDirectory()) walk(p);
		else if (e.name.endsWith(".md")) files.push(p);
	}
})(root);
const links = new Map();
const paths = new Map();
const mention = /(?:res:\/\/|(?<![\w.\/-]))((?:docs|src|tests|tools|scripts|data|shaders|scenes|icons|prototypes)\/[A-Za-z0-9_.\/*<>{}\[\]-]*[A-Za-z0-9_\/*>}\]]|(?:CLAUDE\.md|README\.md|LICENSE|NOTICE|project\.godot|export_presets\.cfg))/g;
for (const file of files) {
	const rel = path.relative(root, file).split(path.sep).join("/");
	const text = fs.readFileSync(file, "utf8");
	for (const m of text.matchAll(/\]\(([^)\s]+)\)/g)) {
		let t = m[1];
		if (/^(https?:|mailto:|#)/.test(t)) continue;
		t = t.split("#")[0];
		if (!t || !/[\/.]/.test(t)) continue;
		const target = t.startsWith("/") ? path.join(root, t) : path.resolve(path.dirname(file), t);
		if (!fs.existsSync(target)) {
			const k = rel + " -> " + m[1];
			links.set(k, true);
		}
	}
	for (const m of text.matchAll(mention)) {
		let t = m[1].replace(/[.,;:]+$/, "");
		if (/[*<>{}\[\]%]/.test(t)) continue;
		if (fs.existsSync(path.join(root, t))) continue;
		if (!paths.has(t)) paths.set(t, new Set());
		paths.get(t).add(rel);
	}
}
for (const k of [...links.keys()].sort()) console.log("LINK " + k);
for (const k of [...paths.keys()].sort()) {
	const who = [...paths.get(k)].sort();
	console.log("PATH " + k + "  <- " + who.slice(0, 3).join(", ") + (who.length > 3 ? " (+" + (who.length - 3) + ")" : ""));
}
JS
)"
dead_links="$(printf '%s\n' "$dead" | grep -c '^LINK ' || true)"
dead_paths="$(printf '%s\n' "$dead" | grep -c '^PATH ' || true)"
if [ "$dead_links" -gt 0 ]; then
	bad "$dead_links markdown link(s) point at a file that is not in the tree:"
	printf '%s\n' "$dead" | grep '^LINK ' | sed 's/^LINK /   /'
else
	ok "every markdown link points at a file in the tree"
fi
if [ "$dead_paths" -gt 0 ]; then
	echo "info: $dead_paths path(s) named in .md files are not in the tree (each with up to three files that name it):"
	printf '%s\n' "$dead" | grep '^PATH ' | sed 's/^PATH /   /'
fi

# ---- the engine -----------------------------------------------------------------------------

if [ "$engine" -eq 1 ]; then
	echo "Importing in the tree (a minute) ..."
	if ! bash scripts/cpu.sh 900 --path "$out" --import > "$tmpd/import.txt" 2>&1; then
		bad "godot --import failed: see the tail below"
		tail -n 8 "$tmpd/import.txt" | sed 's/^/   /'
	else
		ok "the project imports"
	fi
	echo "Running tests/project in the tree ..."
	res="$(bash scripts/cpu.sh 600 --path "$out" --script res://tests/run_tests.gd -- --only=project 2>&1)"
	status=$?
	printf '%s\n' "$res" | tail -n 3 | sed 's/^/   /'
	if [ "$status" -eq 0 ] && printf '%s' "$res" | grep -q ' 0 failed'; then ok "tests/project passes"; else bad "tests/project failed (exit $status)"; fi
	echo "Opening the project ..."
	if bash scripts/cpu.sh 180 --path "$out" --quit > /dev/null 2>&1; then ok "the project opens"; else bad "godot --quit failed"; fi
	# The run made .godot/ in the tree. A tree to commit must not carry it.
	rm -rf "$out/.godot"
fi

echo
if [ "$problems" -eq 0 ]; then
	echo "CLEAN: $out ($warnings warning(s)). Make the repo from this folder with one fresh commit."
	exit 0
fi
echo "NOT CLEAN: $problems problem(s), $warnings warning(s)."
exit 1
