// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// Checks the store material in docs/store/ the way Play and the playbook want it:
//   - the name, short description, full description and release notes, against Google's limits
//   - the upload texts equal the blocks of listing.md
//   - plain ASCII, no double hyphens in prose, no other game named, no placeholder left
//   - the privacy policy says what the code does (every outbound address, every saved place)
//   - the site loads nothing, links only to fixed addresses, has no broken local link, and its
//     policy page says what privacy-policy.md says
//   - the pictures: sizes, bit depth, no alpha where Play wants none
//   - every file named in backticks in the texts exists
// It fills the sources first (tools/store/fill_name.js) into a temporary folder.
//
//   node tools/store/check_store.js [--text-only] [--site=<checkout of the web site>]
//        [--name=X --package=Y --repo=Z] [--play=live]
//   --text-only  skip the pictures (they are made by another tool)
//   --play=live  the app is on Google Play: the site and the README link to it (default: coming soon)
//   --name= ...  check the texts for a name the project files do not hold yet. The checks of src/app/links.gd
//                then only warn, because the rename is still to be done
//   --site=      also run `git apply --check` of the finished patch against that checkout
// Exit 0 when everything passes, 1 otherwise. Warnings do not fail the run.
"use strict";
const fs = require("fs");
const os = require("os");
const path = require("path");
const cp = require("child_process");
const fill = require("./fill_name.js");

const ROOT = fill.ROOT;
let failed = 0;
let warned = 0;
/** True when --name, --package or --repo tries values the project files do not hold yet. */
let pendingRename = false;
const ok = (m) => console.log("ok:   " + m);
const fail = (m) => { failed++; console.log("FAIL: " + m); };
const warn = (m) => { warned++; console.log("WARN: " + m); };
const check = (cond, good, bad) => (cond ? ok(good) : fail(bad));

function args() {
	const out = { over: {}, textOnly: false, site: "" };
	for (const a of process.argv.slice(2)) {
		const m = a.match(/^--([a-z-]+)(?:=(.*))?$/);
		if (!m) throw new Error("unknown argument: " + a);
		if (m[1] === "text-only") out.textOnly = true;
		else if (m[1] === "site") out.site = m[2] || "";
		else if (m[1] === "play" && (m[2] === "live" || m[2] === "soon")) out.over.play = m[2];
		else if (["name", "package", "repo"].includes(m[1])) { out.over[m[1]] = m[2]; pendingRename = true; }
		else throw new Error("unknown argument: " + a);
	}
	return out;
}

// ---- names that must never appear ---------------------------------------------------------
// Spelled in pieces so this file does not hold the names it forbids.
const gap = "[\\s_-]*";
const SERIES = new RegExp("(" + ["coaster", "tycoon"].join(gap) + "|\\bR" + "CT\\d?\\b|open" + gap + "R" + "CT|park" + "itect|planet" + gap + "coaster|thrill" + "ville)", "i");
const SIBLINGS = [["Up", "draft"], ["Sum", "Up"], ["Sud", "oku"], ["Wood", "Logic"], ["Fork", "line"], ["Fair", "Deal"], ["Fair", " Deal"],
	["Board Game", " Collector"], ["Scale", "Connect"], ["Shelf", "Ready"], ["Day", "book"], ["Map", "App"]].map((p) => new RegExp("\\b" + p.join("") + "\\b", "i"));

// ---- helpers -------------------------------------------------------------------------------
const len = fill.length;
const nonAscii = (text) => /[^\x00-\x7F]/.test(text);

/** Prose of a markdown file without fenced blocks, inline code and table rules. */
function prose(md) {
	const out = [];
	let fence = false;
	for (const line of md.split("\n")) {
		if (line.startsWith("```")) { fence = !fence; continue; }
		if (fence || /^[|: -]+$/.test(line)) continue;
		out.push(line.replace(/`[^`]*`/g, ""));
	}
	return out.join("\n");
}

function words(text) {
	return text.replace(/&quot;/g, "\"").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").replace(/[^A-Za-z0-9]/g, "").toLowerCase();
}
function pageWords(html) {
	const m = html.match(/<main>([\s\S]*)<\/main>/);
	return m ? words(m[1].replace(/<[^>]*>/g, "")) : "";
}
function mdWords(md) {
	return words(md.split("\n").map((l) => l.replace(/^#{1,6} /, "").replace(/^- /, "").replace(/\*\*/g, "")).join(""));
}

function luminance(hex) {
	const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)));
	return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}
function ratio(a, b) {
	const la = luminance(a), lb = luminance(b);
	return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

function pngInfo(file) {
	const b = fs.readFileSync(file);
	if (b.length < 33 || b.readUInt32BE(0) !== 0x89504e47 || b.readUInt32BE(4) !== 0x0d0a1a0a) return null;
	let trns = false;
	for (let o = 8; o + 8 <= b.length;) {
		const n = b.readUInt32BE(o);
		const type = b.toString("latin1", o + 4, o + 8);
		if (type === "tRNS") trns = true;
		if (type === "IDAT") break;
		o += 12 + n;
	}
	return { w: b.readUInt32BE(16), h: b.readUInt32BE(20), depth: b[24], ctype: b[25], bytes: b.length, trns };
}

// ---- the checks ----------------------------------------------------------------------------

function checkListing(made) {
	const listing = made.files["listing.md"];
	const blocks = fill.listingBlocks(listing);
	const title = blocks.app_name, short = blocks.short_description, full = blocks.full_description, notes = blocks.whats_new;
	check(title !== null && len(title) <= 30, "App name '" + title + "': " + (title ? len(title) : 0) + " of 30", "App name is missing or over 30 characters");
	check(title === made.id.title, "App name is the title fill_name.js made", "App name block is not {APP_TITLE}");
	check(short !== null && len(short) <= 80 && len(short) > 0, "Short description: " + (short ? len(short) : 0) + " of 80", "Short description is missing or over 80 characters");
	check(full !== null && len(full) <= 4000 && len(full) > 0, "Full description: " + (full ? len(full) : 0) + " of 4000", "Full description is missing or over 4000 characters");
	check(notes !== null && len(notes) <= 500 && len(notes) > 0, "Release notes: " + (notes ? len(notes) : 0) + " of 500", "Release notes are missing or over 500 characters");
	if (short === null || full === null || notes === null || title === null) return;

	check(!/no ads/i.test(short), "Short description does not say 'No ads'", "Short description says 'No ads', which Play rejected on the other Play, Inc. apps");
	check(!/\b(free|best|new|top|discount|sale|download|install|play now|try now|#1)\b/i.test(short), "Short description has no price, ranking or call to action words", "Short description has a price, ranking or call to action word (Google's short description rules)");
	check(!/(--|\.\.\.|!!|\?\?|\n)/.test(short) && !nonAscii(short), "Short description has no special characters, repeated punctuation or line breaks", "Short description has a special character or repeated punctuation");
	check(!/\b(best|#1|greatest|ultimate)\b/i.test(full), "Full description makes no 'best' claim", "Full description has a 'best' claim");

	for (const phrase of ["no ads", "no in-app purchases", "no accounts", "no tracking", "fully offline", "free software under the GNU GPL version 3", "github.com/bartbasi/" + made.id.repo, "feedback", "open source"]) {
		check(full.toLowerCase().includes(phrase.toLowerCase()), "Full description has '" + phrase + "'", "Full description lacks '" + phrase + "'");
	}
	const opening = full.slice(0, 400).toLowerCase();
	check(opening.includes("open source") && opening.includes("offline") && opening.includes("feedback"), "Full description leads with open source and offline, and asks for feedback in its first lines", "Full description must lead with open source, offline and the ask for feedback");
	const lastLine = full.trim().split("\n").pop();
	check(lastLine === made.id.name + " is free software under the GNU GPL version 3. The source code is at github.com/bartbasi/" + made.id.repo + ".", "Full description ends with the playbook's license sentence", "Full description does not end with the playbook's license sentence: '" + lastLine + "'");
	check(full.includes("Copyright 2026 Play, Inc.") && full.includes("Made by Bart Basi"), "Full description has the copyright line and the credit", "Full description lacks the copyright line or 'Made by Bart Basi'");
	check(full.includes("Galaxy Z Fold5") && !/smooth|60 ?fps|60 frames/i.test(full), "Full description names the one phone it was tried on and claims no smoothness", "Full description must name the one tested phone and must not claim smoothness");
	check(!SERIES.test(made.id.name), "The name does not read like another game's title", "The name reads like another game's title (brief section 4)");
	// The numbers in the claims table and the release notes are counted from data/, so stale text cannot happen.
	check(listing.includes(String(made.n.N_COASTER_TYPES) + " kinds of roller coaster"), "The listing states the counted coaster types (" + made.n.N_COASTER_TYPES + ")", "The listing's coaster count is not the counted one");
	for (const w of made.warnings) warn(w);
}

function checkUpload(made) {
	const srcListing = fs.readFileSync(path.join(fill.STORE, "listing.md"), "utf8");
	const srcBlocks = fill.listingBlocks(srcListing);
	for (const key of Object.keys(fill.BLOCKS)) {
		const f = path.join(fill.STORE, "upload", key + ".txt");
		if (!fs.existsSync(f)) { fail("docs/store/upload/" + key + ".txt is missing. Run: node tools/store/fill_name.js --sync"); continue; }
		const text = fs.readFileSync(f, "utf8");
		check(text === srcBlocks[key], "upload/" + key + ".txt equals its block in listing.md", "upload/" + key + ".txt differs from listing.md. Run: node tools/store/fill_name.js --sync");
		check(!text.includes("\r") && !text.endsWith("\n"), "upload/" + key + ".txt has no carriage return and no trailing line break", "upload/" + key + ".txt has a carriage return or a trailing line break");
		const finished = made.files["upload/" + key + ".txt"];
		check(finished === fill.listingBlocks(made.files["listing.md"])[key], "the finished upload/" + key + ".txt equals the finished listing block", "the finished upload/" + key + ".txt differs from the finished listing");
	}
	check(fs.existsSync(path.join(fill.STORE, "upload", "GUIDE.md")), "upload/GUIDE.md exists", "upload/GUIDE.md is missing");
	const guide = made.files["upload/GUIDE.md"] || "";
	for (const phrase of [made.id.pkg, "https://bartbasi.github.io/" + made.id.repo + "/privacy-policy/", made.id.title, "bartbasi@gmail.com"]) {
		check(guide.includes(phrase), "GUIDE.md has '" + phrase + "'", "GUIDE.md lacks '" + phrase + "'");
	}
}

function checkText(made) {
	for (const rel of Object.keys(made.files)) {
		const text = made.files[rel];
		const ext = path.extname(rel);
		if (nonAscii(text)) {
			const line = text.split("\n").findIndex((l) => nonAscii(l)) + 1;
			fail(rel + " has a character outside plain ASCII (line " + line + ")");
		} else if (text.includes("\r")) {
			fail(rel + " has a carriage return");
		} else {
			ok(rel + " is plain ASCII with line feeds");
		}
		if (ext === ".md" && /\bTODO\b|\bTBD\b|\bFIXME\b|Lorem/.test(text)) fail(rel + " has draft text");
		let hy = false;
		if (ext === ".md") hy = /--/.test(prose(text));
		else if (ext === ".html" || ext === ".txt") hy = /--/.test(text);
		if (hy) fail(rel + " has a double hyphen in prose");
		if (ext !== ".patch" && SERIES.test(text)) fail(rel + " names another game's series");
		if (!rel.startsWith("freeplayinc/")) {
			for (const re of SIBLINGS) if (re.test(text)) fail(rel + " names another app or game (" + re.source + ")");
		}
	}
	ok("name checks done");
}

/** Every outbound address and every saved place in the code is in the policy. */
function checkPolicyAgainstCode(made) {
	const policy = made.files["privacy-policy.md"];
	const links = fs.readFileSync(path.join(ROOT, "src", "app", "links.gd"), "utf8");
	const consts = Array.from(links.matchAll(/^const (\w+): String = "([^"]*)"/gm)).map((m) => [m[1], m[2]]);
	const want = { COFFEE_URL: "buymeacoffee.com/playinc", COMPANY_URL: "freeplayinc.org", SOURCE_SHOWN: "github.com/bartbasi/" + made.id.repo, FEEDBACK_EMAIL: "bartbasi@gmail.com" };
	for (const key of Object.keys(want)) {
		const found = consts.find((c) => c[0] === key);
		const same = found !== undefined && found[1].includes(want[key]);
		if (!same && pendingRename) warn("src/app/links.gd " + key + " does not hold '" + want[key] + "' yet: part of the rename that is still to be done (CLAUDE.md, Renaming)");
		else check(same, "src/app/links.gd " + key + " matches the policy's '" + want[key] + "'", "src/app/links.gd " + key + " does not match the policy ('" + want[key] + "'). Name or repo may have changed");
		check(policy.includes(want[key]), "the policy names " + want[key], "the policy does not name " + want[key]);
	}
	const addressConsts = consts.filter((c) => /_URL$|EMAIL$/.test(c[0])).map((c) => c[0]).sort().join(",");
	check(addressConsts === "COFFEE_URL,COMPANY_URL,FEEDBACK_EMAIL,SOURCE_URL", "links.gd holds exactly four addresses", "links.gd holds addresses the policy does not name: " + addressConsts);
	// One place opens addresses, and no network class is used.
	const opens = [], net = [];
	(function walk(dir) {
		for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
			const p = path.join(dir, e.name);
			if (e.isDirectory()) walk(p);
			else if (e.name.endsWith(".gd")) {
				const t = fs.readFileSync(p, "utf8");
				if (/\bshell_open\b/.test(t) && !/^\s*#/.test(t.split("\n").find((l) => /shell_open/.test(l)) || "")) opens.push(path.relative(ROOT, p).replace(/\\/g, "/"));
				if (/\b(HTTPRequest|HTTPClient|StreamPeer\w*|PacketPeer\w*|UDPServer|TCPServer|WebSocket\w*|ENetMultiplayerPeer|WebRTC\w*|JavaScriptBridge)\b/.test(t.replace(/#.*$/gm, ""))) net.push(path.relative(ROOT, p).replace(/\\/g, "/"));
			}
		}
	})(path.join(ROOT, "src"));
	check(opens.length === 1 && opens[0] === "src/app/links.gd", "OS.shell_open is called only in src/app/links.gd", "OS.shell_open is called in: " + opens.join(", "));
	check(net.length === 0, "no network class is used in src/", "network classes are used in: " + net.join(", "));
	// Every place the game saves to is named by the policy.
	const places = new Set();
	(function walk(dir) {
		for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
			const p = path.join(dir, e.name);
			if (e.isDirectory()) walk(p);
			else if (e.name.endsWith(".gd")) {
				for (const m of fs.readFileSync(p, "utf8").matchAll(/user:\/\/([A-Za-z0-9_.\/]*)/g)) {
					const where = m[1].replace(/\/$/, "");
					if (where && !where.startsWith("dev")) places.add(where);
				}
			}
		}
	})(path.join(ROOT, "src"));
	const known = new Set(["parks", "settings.json", "designs", "scenarios", "cache/audio", "cache"]);
	const unknown = Array.from(places).filter((p) => !known.has(p) && !Array.from(known).some((k) => p.startsWith(k + "/")));
	check(unknown.length === 0, "every user:// place in src/ is one the policy describes (" + Array.from(places).sort().join(", ") + ")", "src/ saves somewhere the policy may not describe: " + unknown.join(", ") + ". Read privacy-policy.md and add it");
	// The files named in code beside those folders (campaign.json, tutorial.json, editor_work.json) are in the same
	// private folder. The policy names the progress, the tutorial and the scenario in work.
	for (const phrase of ["Effective date: ", "https://bartbasi.github.io/" + made.id.repo + "/privacy-policy/", "made by Play, Inc.", "Copyright 2026 Play, Inc.", "buymeacoffee.com/playinc", "Send feedback", "Source code", "no Android permissions", "ages 13 and over", "never sends them anywhere", "campaign progress", "tutorial progress", "cache of sounds", "Clear data"]) {
		check(policy.includes(phrase), "the policy has '" + phrase + "'", "the policy lacks '" + phrase + "'");
	}
}

function checkSite(made) {
	const site = Object.keys(made.files).filter((r) => r.startsWith("site/")).sort().join(" ");
	check(site === "site/.nojekyll site/index.html site/privacy-policy/index.html", "site/ holds exactly .nojekyll, index.html and privacy-policy/index.html", "site/ holds: " + site);
	check(made.files["site/.nojekyll"] === "", "site/.nojekyll is empty", "site/.nojekyll must be empty");
	const playUrl = "https://play.google.com/store/apps/details?id=" + made.id.pkg;
	const repoUrl = "https://github.com/bartbasi/" + made.id.repo;
	const policyUrl = "https://bartbasi.github.io/" + made.id.repo + "/privacy-policy/";
	const pages = {
		"site/index.html": [playUrl, repoUrl, "https://freeplayinc.org/", "mailto:bartbasi@gmail.com"],
		"site/privacy-policy/index.html": [repoUrl, "https://freeplayinc.org/", "https://buymeacoffee.com/playinc", "mailto:bartbasi@gmail.com"],
	};
	for (const rel of Object.keys(pages)) {
		const html = made.files[rel];
		if (html === undefined) { fail(rel + " is missing"); continue; }
		const bad = html.match(/src=|@import|url\(|<script|<link|<img|<iframe|<form|<object|<embed|<base|<svg|<video|<audio|http-equiv|javascript:|\son[a-z]+=/i);
		check(bad === null, rel + " loads nothing and runs no script", rel + " loads or may load something: " + (bad && bad[0]));
		check(/^<html lang="en">$/m.test(html) && /^<title>.+<\/title>$/m.test(html) && html.includes('name="viewport"') && (html.match(/^<h1>/gm) || []).length === 1, rel + " has lang, title, viewport and one h1", rel + " lacks lang, title, viewport or has not exactly one h1");
		check(html.includes("Copyright 2026 Play, Inc."), rel + " has the copyright line", rel + " lacks the copyright line");
		// Links: external ones only from the allowed list, local ones must lead to a file.
		for (const m of html.matchAll(/href="([^"]*)"/g)) {
			const href = m[1];
			if (/^(https?:|mailto:)/.test(href)) {
				check(pages[rel].includes(href), rel + " links to " + href, rel + " links to '" + href + "', which is not an allowed address");
			} else {
				const target = path.posix.normalize(path.posix.join(path.posix.dirname(rel), href));
				const file = target.endsWith("/") ? target + "index.html" : target;
				check(made.files[file] !== undefined || made.files[target + "/index.html"] !== undefined, rel + " local link '" + href + "' leads to " + file, rel + " has a broken local link '" + href + "'");
			}
		}
		for (const m of html.matchAll(/https?:\/\/[^"<> ]*/g)) {
			if (m[0] === policyUrl) continue;
			if (!pages[rel].includes(m[0]) && !pages[rel].includes(m[0].replace(/[.,]$/, ""))) fail(rel + " writes the address '" + m[0] + "', which is not allowed");
		}
		// Contrast of text, links and small text, light and dark.
		const css = html.match(/<style>([\s\S]*?)<\/style>/)[1];
		const rules = (sel) => Array.from(css.matchAll(new RegExp("^" + sel.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + " \\{([^}]*)\\}", "gm"))).map((x) => x[1]);
		const color = (rule, prop) => { const m = rule.match(new RegExp("(?:^|[ ;{])" + prop + ": (#[0-9a-f]{6})")); return m ? m[1] : null; };
		const body = rules("html, body"), links = rules("a"), small = rules("nav, footer");
		for (const idx of [0, 1]) {
			const scheme = idx === 0 ? "light" : "dark";
			const bg = body[idx] && color(body[idx], "background"), fg = body[idx] && color(body[idx], "color");
			const ln = links[idx] && color(links[idx], "color"), sm = small[idx] && color(small[idx], "color");
			if (!bg || !fg || !ln || !sm) { fail(rel + ": could not read the " + scheme + " colors"); continue; }
			for (const [what, c] of [["text", fg], ["link", ln], ["small text", sm]]) {
				const r = ratio(c, bg);
				check(r >= 4.5, rel + " " + scheme + " " + what + " contrast " + r.toFixed(2), rel + " " + scheme + " " + what + " contrast " + r.toFixed(2) + " is under 4.5");
			}
		}
	}
	check(pageWords(made.files["site/privacy-policy/index.html"] || "") === mdWords(made.files["privacy-policy.md"]) && mdWords(made.files["privacy-policy.md"]).length > 0, "the policy page says what privacy-policy.md says", "the policy page text differs from privacy-policy.md");
}

function checkGraphics() {
	const dir = path.join(fill.STORE, "graphics");
	const icon = path.join(ROOT, "icons", "icon_512.png");
	const test = (file, w, h, ctype, maxBytes, label) => {
		if (!fs.existsSync(file)) { fail(label + " is missing: " + path.relative(ROOT, file).replace(/\\/g, "/")); return null; }
		const i = pngInfo(file);
		if (!i) { fail(label + " is not a PNG"); return null; }
		const rel = path.relative(ROOT, file).replace(/\\/g, "/");
		if (w && (i.w !== w || i.h !== h)) { fail(rel + " is " + i.w + "x" + i.h + ", not " + w + "x" + h); return i; }
		if (i.depth !== 8 || i.ctype !== ctype) { fail(rel + " must be " + (ctype === 6 ? "32 bit RGBA" : "24 bit RGB with no alpha channel") + " (bit depth " + i.depth + ", color type " + i.ctype + ")"); return i; }
		if (ctype === 2 && i.trns) { fail(rel + " has a transparency chunk"); return i; }
		if (i.bytes > maxBytes) { fail(rel + " is " + i.bytes + " bytes, over " + maxBytes); return i; }
		ok(rel + " is " + i.w + "x" + i.h + ", " + (ctype === 6 ? "32 bit" : "24 bit, no alpha") + ", " + i.bytes + " bytes");
		return i;
	};
	test(icon, 512, 512, 6, 1048576, "App icon");
	test(path.join(dir, "feature_graphic.png"), 1024, 500, 2, 15728640, "Feature graphic");
	const shots = fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => /^phone_[1-8]_.*\.png$/.test(f)).sort() : [];
	let wide = 0;
	for (const f of shots) {
		const i = test(path.join(dir, f), 0, 0, 2, 8388608, "Phone screenshot");
		if (!i) continue;
		const long = Math.max(i.w, i.h), short = Math.min(i.w, i.h);
		if (short < 320 || long > 3840) fail("docs/store/graphics/" + f + " has a side outside 320 to 3840 pixels");
		else if (long > 2.3 * short) fail("docs/store/graphics/" + f + " is longer than 2.3 times its short side");
		if (i.w === 1920 && i.h === 1080) wide++;
	}
	if (fs.existsSync(dir)) {
		for (const f of fs.readdirSync(dir)) {
			if (f !== "feature_graphic.png" && !/^phone_[1-8]_.*\.png$/.test(f)) warn("docs/store/graphics/" + f + " is not one of the files the listing uses (feature_graphic.png, phone_N_name.png)");
		}
	}
	check(shots.length >= 2 && shots.length <= 8, shots.length + " phone screenshots (Play takes 2 to 8)", shots.length + " phone screenshots; Play takes 2 to 8");
	if (shots.length > 0 && wide < 3) warn("only " + wide + " phone screenshots are 1920 x 1080; Google asks games for at least three 16:9 ones for the larger promotion slots");
}

/** Every file named in backticks in the texts exists. */
function checkPaths(made) {
	const root = /^(src|docs|data|tests|tools|scripts|icons|shaders|scenes|prototypes)\//;
	const skip = /^(docs\/store\/graphics\/|build\/)/;
	const exists = (p) => {
		if (p.includes("*")) {
			const dir = path.join(ROOT, p.slice(0, p.lastIndexOf("/", p.indexOf("*"))));
			const pat = new RegExp("^" + path.basename(p).replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*") + "$");
			return fs.existsSync(dir) && fs.readdirSync(dir).some((f) => pat.test(f));
		}
		return fs.existsSync(path.join(ROOT, p));
	};
	const seen = new Set();
	for (const rel of ["listing.md", "data-safety.md", "privacy-policy.md", "upload/GUIDE.md", "README_public.md", "README.md"]) {
		const text = rel === "README.md" ? fs.readFileSync(path.join(fill.STORE, rel), "utf8") : made.files[rel];
		if (text === undefined) { fail(rel + " is missing"); continue; }
		for (const m of text.matchAll(/`([^`\n]+)`/g)) {
			const p = m[1].replace(/[.,;]$/, "");
			if (!root.test(p) || skip.test(p) || /[<> ]/.test(p) || seen.has(rel + p)) continue;
			seen.add(rel + p);
			if (!exists(p)) fail(rel + " names '" + p + "', which does not exist");
		}
		// Markdown links to local files.
		for (const m of text.matchAll(/\]\(([^)]+)\)/g)) {
			const target = m[1];
			if (/^(https?:|mailto:|#)/.test(target)) continue;
			if (!fs.existsSync(path.resolve(rel === "README_public.md" ? ROOT : path.join(fill.STORE, path.dirname(rel)), target.split("#")[0]))) fail(rel + " has a broken local link '" + target + "'");
		}
	}
	ok("named files checked");
}

/** The play switch, the gh-pages folder and the public README. */
function checkPages(made, live) {
	const index = made.files["site/index.html"] || "";
	const readme = made.files["README_public.md"];
	const playUrl = "https://play.google.com/store/apps/details?id=" + made.id.pkg;
	if (live) {
		check(index.includes(playUrl) && !/coming to Google Play/.test(index), "site/index.html links to Google Play (live)", "site/index.html must link to Google Play when --play=live");
		check(readme !== undefined && readme.includes(playUrl), "README_public.md links to Google Play (live)", "README_public.md must link to Google Play when --play=live");
	} else {
		check(!index.includes("play.google.com") && /coming to Google Play/.test(index), "site/index.html says coming to Google Play and has no store link", "site/index.html must say coming to Google Play and have no store link before the release");
		check(readme !== undefined && !readme.includes("play.google.com") && /not on Google Play yet/.test(readme), "README_public.md says it is not on Google Play yet", "README_public.md must say it is not on Google Play yet, with no store link");
	}
	check(!/<!--\/?(live|soon)-->/.test(Object.values(made.files).join("\n")), "no play marker is left in a finished text", "a play marker is left in a finished text");
	if (readme !== undefined) {
		for (const phrase of ["Copyright 2026 Play, Inc.", "GNU General Public License, version 3", "Based on " + made.id.name + ", designed and written by Bart Basi, with assistance from Claude.", "https://bartbasi.github.io/" + made.id.repo + "/privacy-policy/", "buymeacoffee.com/playinc"]) {
			check(readme.includes(phrase), "README_public.md has '" + phrase + "'", "README_public.md lacks '" + phrase + "'");
		}
	}
	// make_pages.js writes exactly the site.
	const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "store_pages_"));
	const out = path.join(tmp, "pages");
	const extra = [];
	if (live) extra.push("--play=live");
	for (const k of ["name", "package", "repo"]) if (made.over[k]) extra.push("--" + k + "=" + made.over[k]);
	const r = cp.spawnSync(process.execPath, [path.join(__dirname, "make_pages.js"), "--out=" + out].concat(extra), { encoding: "utf8" });
	if (r.status !== 0) fail("make_pages.js failed: " + (r.stderr || "").trim());
	else {
		const want = { ".nojekyll": made.files["site/.nojekyll"], "index.html": made.files["site/index.html"], "privacy-policy/index.html": made.files["site/privacy-policy/index.html"] };
		const all = [];
		(function walkDir(d, rel) {
			for (const e of fs.readdirSync(d, { withFileTypes: true })) {
				if (e.isDirectory()) walkDir(path.join(d, e.name), rel + e.name + "/");
				else all.push(rel + e.name);
			}
		})(out, "");
		check(all.sort().join(" ") === Object.keys(want).sort().join(" "), "make_pages.js writes exactly .nojekyll, index.html and privacy-policy/index.html", "make_pages.js wrote: " + all.join(", "));
		check(all.every((f) => fs.readFileSync(path.join(out, f), "utf8") === want[f]), "the pages folder holds the finished site texts", "the pages folder differs from the finished site texts");
	}
	fs.rmSync(tmp, { recursive: true, force: true });
}

function checkPatch(made, site) {
	const patch = made.files["freeplayinc/add-game-card.patch"];
	if (patch === undefined) { fail("freeplayinc/add-game-card.patch is missing"); return; }
	check(fs.existsSync(path.join(fill.STORE, "freeplayinc", "README.md")), "freeplayinc/README.md exists", "freeplayinc/README.md is missing");
	check(made.files["freeplayinc/add-game-card.patch"].includes("/img/" + made.id.repo + "/icon.webp"), "the patch names the game's picture folder", "the patch does not name /img/" + made.id.repo + "/");
	if (!site) { warn("the patch was not tried against a checkout of the web site (pass --site=<folder> to run git apply --check)"); return; }
	const tmp = path.join(os.tmpdir(), "coaster_store_patch_" + process.pid + ".patch");
	fs.writeFileSync(tmp, patch);
	const r = cp.spawnSync("git", ["-C", site, "apply", "--check", tmp], { encoding: "utf8" });
	fs.rmSync(tmp, { force: true });
	check(r.status === 0, "the patch applies to " + path.basename(site), "git apply --check failed: " + (r.stderr || "").trim().split("\n")[0]);
}

function main() {
	const a = args();
	let made;
	try {
		made = fill.build(a.over);
	} catch (e) {
		fail("fill_name.js: " + e.message);
		return 1;
	}
	ok("name '" + made.id.name + "', title '" + made.id.title + "', package " + made.id.pkg + ", repo " + made.id.repo);
	checkListing(made);
	checkUpload(made);
	checkText(made);
	checkPolicyAgainstCode(made);
	checkSite(made);
	checkPaths(made);
	checkPages(made, a.over.play === "live");
	checkPatch(made, a.site);
	if (a.textOnly) warn("pictures not checked (--text-only)");
	else checkGraphics();
	console.log(failed > 0 ? "STORE CHECK FAILED: " + failed + " problem(s), " + warned + " warning(s)" : "Store check passed (" + warned + " warning(s)).");
	return failed > 0 ? 1 : 0;
}

try {
	process.exitCode = main();
} catch (e) {
	console.error("check_store.js failed: " + e.message);
	process.exitCode = 1;
}
