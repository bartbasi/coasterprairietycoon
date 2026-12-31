// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// Writes the finished store texts from the sources in docs/store/. The sources hold
// placeholders, because the game's name is not final. This fills them in.
//
//   node tools/store/fill_name.js                 write the finished texts to build/store/
//   node tools/store/fill_name.js --out=<folder>  write them somewhere else
//   node tools/store/fill_name.js --sync          rewrite docs/store/upload/*.txt from listing.md
//   node tools/store/fill_name.js --name=X --package=Y --repo=Z   try other values
//   node tools/store/fill_name.js --play=live     the app is on Google Play (default: it is not yet)
//
// Text between <!--live--> and <!--/live--> stays only with --play=live. Text between <!--soon--> and
// <!--/soon--> stays only without it. The markers are always removed.
//
// Placeholders (all in curly braces, capital letters):
//   {APP_NAME}    the name from project.godot
//   {APP_TITLE}   the name plus a short tail, 30 characters at most (Play's name field)
//   {PACKAGE}     package/unique_name of the first Android preset in export_presets.cfg
//   {REPO}        the repo name at the end of SOURCE_URL in src/app/links.gd
//   {N_COASTER_TYPES} {N_RIDES} {N_FLAT_RIDES} {N_TRACKED_RIDES} {N_STALLS} {N_SCENERY} {N_DESIGNS} {N_PARKS}
//                 counted from data/ here, so a text can never be out of date
//   {EFFECTIVE_DATE}  the privacy policy date (the constant below)
//   {COUNT_TITLE} {COUNT_SHORT} {COUNT_FULL} {COUNT_NOTES}  the counted lengths of the listing blocks (any text may use them)
//
// The finished files are written as they are in docs/store/, one folder deep and so on.
// graphics/ is not copied. Run from anywhere. Exit 0 when it wrote everything, 1 otherwise.
"use strict";
const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..", "..");
const STORE = path.join(ROOT, "docs", "store");
/** The date the privacy policy takes effect. Change it on the day the policy goes live. */
const EFFECTIVE_DATE = "December 31, 2026";
/** Play's name field holds 30 characters. The first tail that fits is used, or none. */
const NAME_LIMIT = 30;
const TAILS = [": Theme Park Builder", ": Theme Park Game", ": Theme Park"];
const TEXT_EXT = new Set([".md", ".txt", ".html", ".patch", ".sh", ".js"]);
const SKIP_DIRS = new Set(["graphics"]);
/** Files at the top of docs/store/ that are notes for people and are not filled. */
const SKIP_FILES = new Set(["README.md"]);

function read(rel) {
	return fs.readFileSync(path.join(ROOT, rel), "utf8");
}

function readJsonDir(rel) {
	const dir = path.join(ROOT, rel);
	return fs.readdirSync(dir).filter((f) => f.endsWith(".json")).sort().map((f) => {
		return { file: f, json: JSON.parse(fs.readFileSync(path.join(dir, f), "utf8")) };
	});
}

/** The name, package and repo the sources are filled with. */
function identity(over) {
	const name = over.name || (read("project.godot").match(/^config\/name="([^"]*)"/m) || [])[1];
	const preset = read("export_presets.cfg").match(/^package\/unique_name="([^"]*)"/m);
	const pkg = over.package || (preset ? preset[1] : "");
	const link = read("src/app/links.gd").match(/SOURCE_URL: String = "https:\/\/github\.com\/bartbasi\/([A-Za-z0-9._-]+)"/);
	const repo = over.repo || (link ? link[1] : "");
	if (!name) throw new Error("no config/name in project.godot");
	if (!/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/i.test(pkg)) throw new Error("bad package name: '" + pkg + "'");
	if (!/^[A-Za-z0-9._-]+$/.test(repo)) throw new Error("bad repo name: '" + repo + "'");
	let title = name;
	for (const tail of TAILS) {
		if ((name + tail).length <= NAME_LIMIT) {
			title = name + tail;
			break;
		}
	}
	if (title.length > NAME_LIMIT) throw new Error("the name '" + name + "' is longer than " + NAME_LIMIT + " characters");
	const warnings = [];
	if (pkg.split(".").pop() !== repo.toLowerCase().replace(/[^a-z0-9]/g, "")) {
		warnings.push("package '" + pkg + "' and repo '" + repo + "' do not end in the same word");
	}
	if (name.toLowerCase().replace(/[^a-z0-9]/g, "") !== repo.toLowerCase().replace(/[^a-z0-9]/g, "")) {
		warnings.push("name '" + name + "' and repo '" + repo + "' differ: SOURCE_URL in src/app/links.gd may still hold the old name");
	}
	return { name, title, pkg, repo, warnings };
}

/** What a player of the release gets, counted from data/. */
function counts() {
	const rides = readJsonDir("data/rides");
	const coasters = readJsonDir("data/coasters");
	const stalls = readJsonDir("data/stalls");
	const scenery = readJsonDir("data/scenery");
	const designs = readJsonDir("data/designs");
	const scenarios = readJsonDir("data/scenarios");
	const warnings = [];
	// The campaign: park 1 is clover_meadow_slice, parks 2 to 20 are sNN_ (s00 is the tutorial).
	const parks = scenarios.filter((s) => {
		const id = s.json.id;
		if (id === "clover_meadow_slice") return true;
		const m = id.match(/^s(\d\d)_/);
		return m !== null && Number(m[1]) >= 2;
	});
	// Everything must be offered by some park, or by a scenery theme. The sandbox opens it all.
	const offered = new Set();
	const themes = new Set();
	for (const p of parks) {
		for (const id of (p.json.available || []).concat(p.json.research || [])) {
			if (id.startsWith("theme_")) themes.add(id.slice(6));
			else offered.add(id);
		}
	}
	for (const group of [rides, coasters, stalls, scenery]) {
		for (const d of group) {
			const viaTheme = d.json.theme && themes.has(d.json.theme);
			if (!offered.has(d.json.id) && !viaTheme) warnings.push(d.json.id + " is offered by no campaign park");
		}
	}
	const coasterIds = new Set(coasters.map((c) => c.json.id));
	const rideIds = new Set(rides.map((r) => r.json.id));
	for (const d of designs) {
		if (!coasterIds.has(d.json.ride) && !rideIds.has(d.json.ride)) warnings.push("design " + d.file + " names an unknown ride");
	}
	for (const c of coasters) {
		if (!designs.some((d) => d.json.ride === c.json.id)) warnings.push(c.json.id + " has no ready made design");
	}
	return {
		N_COASTER_TYPES: coasters.length,
		N_RIDES: rides.length,
		N_FLAT_RIDES: rides.filter((r) => r.json.kind === "flat").length,
		N_TRACKED_RIDES: rides.filter((r) => r.json.kind === "tracked").length,
		N_STALLS: stalls.length,
		N_SCENERY: scenery.length,
		N_DESIGNS: designs.length,
		N_PARKS: parks.length,
		warnings,
	};
}

/** Keeps the live or the soon blocks, and drops the markers. */
function applyPlay(text, live) {
	const keep = live ? "live" : "soon";
	const drop = live ? "soon" : "live";
	return text.replace(new RegExp("<!--" + drop + "-->[\\s\\S]*?<!--/" + drop + "-->\\n?", "g"), "").replace(new RegExp("<!--/?" + keep + "-->", "g"), "");
}

function replaceTokens(text, table) {
	return text.replace(/\{([A-Z][A-Z0-9_]*)\}/g, (all, key) => (Object.prototype.hasOwnProperty.call(table, key) ? String(table[key]) : all));
}

/** The text of the first fenced block under the heading that starts with `heading`, or null. */
function blockUnder(text, heading) {
	const lines = text.split("\n");
	let inHeading = false;
	let inFence = false;
	const out = [];
	for (const line of lines) {
		if (!inHeading) {
			if (line.startsWith(heading)) inHeading = true;
			continue;
		}
		if (line.startsWith("```")) {
			if (inFence) return out.join("\n");
			inFence = true;
			continue;
		}
		if (inFence) out.push(line);
		else if (line.startsWith("## ")) return null;
	}
	return null;
}

/** The four blocks of listing.md that the store form takes. */
const BLOCKS = {
	app_name: "## App name",
	short_description: "## Short description",
	full_description: "## Full description",
	whats_new: "## Release notes",
};

function listingBlocks(listing) {
	const out = {};
	for (const key of Object.keys(BLOCKS)) out[key] = blockUnder(listing, BLOCKS[key]);
	return out;
}

function length(text) {
	return Array.from(text).length;
}

function walk(dir, rel, files) {
	for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
		const sub = rel ? rel + "/" + entry.name : entry.name;
		if (entry.isDirectory()) {
			if (!SKIP_DIRS.has(entry.name)) walk(path.join(dir, entry.name), sub, files);
		} else {
			files.push(sub);
		}
	}
}

/** Fills every text under docs/store/. Returns {files: {relative path: text}, id, n, warnings}. */
function build(over) {
	const id = identity(over || {});
	const n = counts();
	const table = Object.assign({
		APP_NAME: id.name, APP_TITLE: id.title, PACKAGE: id.pkg, REPO: id.repo, EFFECTIVE_DATE,
	}, n);
	const names = [];
	walk(STORE, "", names);
	const files = {};
	for (const rel of names.sort()) {
		const full = path.join(STORE, rel);
		if (SKIP_FILES.has(rel)) continue;
		if (!TEXT_EXT.has(path.extname(rel)) && path.basename(rel) !== ".nojekyll") continue;
		files[rel] = replaceTokens(applyPlay(fs.readFileSync(full, "utf8"), !!(over && over.play === "live")), table);
	}
	// The lengths of the listing blocks go into the listing itself, counted from the finished text.
	const listing = files["listing.md"];
	if (listing !== undefined) {
		const blocks = listingBlocks(listing);
		const lengths = {
			COUNT_TITLE: blocks.app_name === null ? 0 : length(blocks.app_name),
			COUNT_SHORT: blocks.short_description === null ? 0 : length(blocks.short_description),
			COUNT_FULL: blocks.full_description === null ? 0 : length(blocks.full_description),
			COUNT_NOTES: blocks.whats_new === null ? 0 : length(blocks.whats_new),
		};
		// Every text may name the lengths, the listing and the upload guide both do.
		for (const rel of Object.keys(files)) files[rel] = replaceTokens(files[rel], lengths);
		// The upload texts are the same blocks, written out as plain files.
		const finished = listingBlocks(files["listing.md"]);
		for (const key of Object.keys(BLOCKS)) {
			if (finished[key] !== null) files["upload/" + key + ".txt"] = finished[key];
		}
	}
	for (const rel of Object.keys(files)) {
		const left = files[rel].match(/\{[A-Z][A-Z0-9_]*\}/g);
		if (left) throw new Error(rel + " still has placeholders: " + Array.from(new Set(left)).join(" "));
	}
	return { files, id, n, over: over || {}, warnings: id.warnings.concat(n.warnings) };
}

/** Rewrites docs/store/upload/*.txt from the blocks of listing.md as they stand in the source. */
function sync() {
	const listing = fs.readFileSync(path.join(STORE, "listing.md"), "utf8");
	const blocks = listingBlocks(listing);
	for (const key of Object.keys(BLOCKS)) {
		if (blocks[key] === null) throw new Error("listing.md has no block under '" + BLOCKS[key] + "'");
		fs.mkdirSync(path.join(STORE, "upload"), { recursive: true });
		fs.writeFileSync(path.join(STORE, "upload", key + ".txt"), blocks[key]);
		console.log("wrote docs/store/upload/" + key + ".txt");
	}
}

function parseArgs(argv) {
	const out = { out: path.join(ROOT, "build", "store") };
	for (const a of argv) {
		const m = a.match(/^--([a-z]+)(?:=(.*))?$/);
		if (!m) throw new Error("unknown argument: " + a);
		if (m[1] === "out") out.out = path.resolve(m[2] || "");
		else if (m[1] === "name" || m[1] === "package" || m[1] === "repo") out[m[1]] = m[2];
		else if (m[1] === "play" && (m[2] === "live" || m[2] === "soon")) out.play = m[2];
		else if (m[1] === "sync") out.sync = true;
		else throw new Error("unknown argument: " + a);
	}
	return out;
}

function main() {
	const args = parseArgs(process.argv.slice(2));
	if (args.sync) {
		sync();
		return 0;
	}
	const made = build(args);
	for (const rel of Object.keys(made.files)) {
		const to = path.join(args.out, rel);
		fs.mkdirSync(path.dirname(to), { recursive: true });
		fs.writeFileSync(to, made.files[rel]);
	}
	console.log("Name: " + made.id.name + ". Title: " + made.id.title + " (" + made.id.title.length + "). Package: " + made.id.pkg + ". Repo: " + made.id.repo + ".");
	console.log("Counted from data/: " + Object.keys(made.n).filter((k) => k.startsWith("N_")).map((k) => k + "=" + made.n[k]).join(", ") + ".");
	for (const w of made.warnings) console.log("WARNING: " + w);
	console.log("Wrote " + Object.keys(made.files).length + " files to " + args.out + ".");
	return 0;
}

if (require.main === module) {
	try {
		process.exitCode = main();
	} catch (e) {
		console.error("fill_name.js failed: " + e.message);
		process.exitCode = 1;
	}
}

module.exports = { build, identity, counts, listingBlocks, blockUnder, length, replaceTokens, ROOT, STORE, BLOCKS };
