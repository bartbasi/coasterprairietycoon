// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// Writes the finished game site, ready to be the whole content of the gh-pages branch:
//   index.html, privacy-policy/index.html and an empty .nojekyll. Nothing else.
//
//   node tools/store/make_pages.js [--out=<folder>] [--play=live] [--name=X --package=Y --repo=Z]
//
// The default folder is build/store/pages. Without --play=live the page says the game is coming to
// Google Play and has no store link. Add --play=live on the day the game is on Google Play.
// The folder is emptied first, so removed files go too. This script never runs git or pushes.
"use strict";
const fs = require("fs");
const path = require("path");
const fill = require("./fill_name.js");

const WANT = ["site/.nojekyll", "site/index.html", "site/privacy-policy/index.html"];

function main() {
	const over = {};
	let out = path.join(fill.ROOT, "build", "store", "pages");
	for (const a of process.argv.slice(2)) {
		const m = a.match(/^--([a-z]+)(?:=(.*))?$/);
		if (!m) throw new Error("unknown argument: " + a);
		if (m[1] === "out") out = path.resolve(m[2] || "");
		else if (m[1] === "play" && (m[2] === "live" || m[2] === "soon")) over.play = m[2];
		else if (["name", "package", "repo"].includes(m[1])) over[m[1]] = m[2];
		else throw new Error("unknown argument: " + a);
	}
	const made = fill.build(over);
	const have = Object.keys(made.files).filter((r) => r.startsWith("site/")).sort();
	if (have.join(" ") !== WANT.join(" ")) throw new Error("docs/store/site/ must hold exactly " + WANT.join(", ") + ", found " + have.join(", "));
	fs.rmSync(out, { recursive: true, force: true });
	for (const rel of WANT) {
		const to = path.join(out, rel.slice("site/".length));
		fs.mkdirSync(path.dirname(to), { recursive: true });
		fs.writeFileSync(to, made.files[rel]);
		console.log("wrote " + path.relative(fill.ROOT, to).replace(/\\/g, "/"));
	}
	const live = over.play === "live";
	console.log("Name: " + made.id.name + ". Repo: " + made.id.repo + ". The page says " + (live ? "the game is on Google Play, with a store link" : "coming to Google Play, with no store link") + ".");
	console.log("This folder is the whole content of the gh-pages branch of github.com/bartbasi/" + made.id.repo + " (docs/release.md has the steps). Nothing was pushed.");
	return 0;
}

try {
	process.exitCode = main();
} catch (e) {
	console.error("make_pages.js failed: " + e.message);
	process.exitCode = 1;
}
