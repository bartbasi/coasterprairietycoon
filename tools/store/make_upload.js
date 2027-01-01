// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// Puts everything for Google Play into one folder, as the other Play, Inc. games have it:
// the texts, the signed bundle, the icon, the feature graphic, the screenshots, the answers
// for the forms, and the upload guide as a web page with copy buttons.
//
//   node tools/store/make_upload.js --out=<folder> --aab=<signed .aab>
//
// The folder must be new or one this script made (it holds made_by_make_upload.txt); its old
// files are replaced. Check the bundle first with scripts/check_release.sh. Nothing is uploaded.
"use strict";
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const fill = require("./fill_name.js");

const MARK = "made_by_make_upload.txt";

function esc(t) {
	return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function inline(t) {
	return esc(t)
		.replace(/`([^`]+)`/g, "<code>$1</code>")
		.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>")
		.replace(/(^|[\s(])(https:\/\/[^\s<)]+[^\s<).,])/g, '$1<a href="$2">$2</a>');
}

/** The few markdown forms the guide uses: headings, tables, lists, check boxes and paragraphs. */
function html(md) {
	const out = [];
	let list = "";
	const close = () => { if (list) { out.push("</" + list + ">"); list = ""; } };
	const open = (kind) => { if (list !== kind) { close(); out.push("<" + kind + ">"); list = kind; } };
	const lines = md.replace(/\r\n/g, "\n").split("\n");
	for (let i = 0; i < lines.length; i++) {
		const line = lines[i];
		let m;
		if ((m = line.match(/^(#{1,4}) (.*)$/))) {
			close();
			out.push("<h" + m[1].length + ">" + inline(m[2]) + "</h" + m[1].length + ">");
		} else if (line.startsWith("|")) {
			close();
			const rows = [];
			while (i < lines.length && lines[i].startsWith("|")) rows.push(lines[i++]);
			i--;
			const cells = (r, tag) => "<tr>" + r.trim().replace(/^\||\|$/g, "").split("|").map((c) => "<" + tag + ">" + inline(c.trim()) + "</" + tag + ">").join("") + "</tr>";
			out.push("<table>" + cells(rows[0], "th") + rows.slice(2).map((r) => cells(r, "td")).join("") + "</table>");
		} else if ((m = line.match(/^- \[ \] (.*)$/))) {
			open("ul");
			out.push('<li><label><input type="checkbox"> ' + inline(m[1]) + "</label></li>");
		} else if ((m = line.match(/^- (.*)$/))) {
			open("ul");
			out.push("<li>" + inline(m[1]) + "</li>");
		} else if ((m = line.match(/^(\d+)\. (.*)$/))) {
			if (list !== "ol") { close(); out.push('<ol start="' + m[1] + '">'); list = "ol"; }
			out.push("<li>" + inline(m[2]) + "</li>");
		} else if (line.trim() !== "") {
			close();
			out.push("<p>" + inline(line) + "</p>");
		}
	}
	close();
	return out.join("\n");
}

const STYLE = `:root{color-scheme:light dark;--bg:#f7f5f0;--card:#fff;--ink:#1d1b18;--line:#d9d2c2;--acc:#0b5a3c}
@media (prefers-color-scheme:dark){:root{--bg:#14181a;--card:#1f2528;--ink:#ececec;--line:#3a4347;--acc:#86d4a8}}
*{box-sizing:border-box}body{margin:0 auto;max-width:60rem;padding:24px 16px 64px;background:var(--bg);color:var(--ink);font:16px/1.55 system-ui,"Segoe UI",Roboto,sans-serif}
h1,h2{line-height:1.25}h2{margin-top:2.2rem;border-top:1px solid var(--line);padding-top:1.2rem}a{color:var(--acc)}li{margin:6px 0}
table{border-collapse:collapse;width:100%;margin:12px 0}th,td{border:1px solid var(--line);padding:8px;text-align:left;vertical-align:top}
code{background:rgba(127,127,127,.18);padding:1px 5px;border-radius:5px;overflow-wrap:anywhere}
.field{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px;margin:12px 0}.field textarea{width:100%;font:inherit;background:var(--bg);color:var(--ink);border:1px solid var(--line);border-radius:6px;padding:8px}
button{font:inherit;font-weight:600;padding:8px 16px;min-height:44px;border:0;border-radius:8px;background:var(--acc);color:var(--bg);cursor:pointer}`;

function field(label, file, text, rows) {
	return '<div class="field"><b>' + esc(label) + "</b> (" + esc(file) + ", " + Array.from(text).length + ' characters)<br><textarea readonly rows="' + rows + '">' + esc(text) + "</textarea><button>Copy</button></div>";
}

function main() {
	const args = {};
	for (const a of process.argv.slice(2)) {
		const m = a.match(/^--(out|aab)=(.+)$/);
		if (!m) throw new Error("unknown argument: " + a);
		args[m[1]] = path.resolve(m[2]);
	}
	if (!args.out || !args.aab) throw new Error("usage: make_upload.js --out=<folder> --aab=<signed .aab>");
	if (!fs.existsSync(args.aab)) throw new Error("no bundle at " + args.aab);
	if (fs.existsSync(args.out) && fs.readdirSync(args.out).length > 0 && !fs.existsSync(path.join(args.out, MARK))) {
		throw new Error("the folder holds files this script did not make: " + args.out);
	}
	const made = fill.build({});
	fs.rmSync(args.out, { recursive: true, force: true });
	fs.mkdirSync(path.join(args.out, "screenshots"), { recursive: true });
	const put = (name, data) => fs.writeFileSync(path.join(args.out, name), data);
	const text = (key) => made.files["upload/" + key + ".txt"];
	for (const key of Object.keys(fill.BLOCKS)) put(key + ".txt", text(key));
	put("data-safety.md", made.files["data-safety.md"]);
	const bundle = fs.readFileSync(args.aab);
	put(made.id.repo + ".aab", bundle);
	fs.copyFileSync(path.join(fill.ROOT, "icons", "icon_512.png"), path.join(args.out, "icon_512.png"));
	const graphics = path.join(fill.STORE, "graphics");
	fs.copyFileSync(path.join(graphics, "feature_graphic.png"), path.join(args.out, "feature_1024x500.png"));
	const shots = fs.readdirSync(graphics).filter((f) => /^phone_\d_.*\.png$/.test(f)).sort();
	if (shots.length < 2 || shots.length > 8) throw new Error("Play takes 2 to 8 phone screenshots, found " + shots.length);
	for (const f of shots) fs.copyFileSync(path.join(graphics, f), path.join(args.out, "screenshots", f.replace(/^phone_/, "")));
	const fields = [
		field("App name", "app_name.txt", text("app_name"), 1),
		field("Package name", "typed when the app is created", made.id.pkg, 1),
		field("Short description", "short_description.txt", text("short_description"), 2),
		field("Full description", "full_description.txt", text("full_description"), 12),
		field("Release notes", "whats_new.txt", text("whats_new"), 5),
		field("Privacy policy", "App content", "https://bartbasi.github.io/" + made.id.repo + "/privacy-policy/", 1),
	].join("\n");
	put("GUIDE.html", "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>" + esc(made.id.name) + ": Google Play upload guide</title><style>" + STYLE + "</style></head><body>\n" +
		html(made.files["upload/GUIDE.md"]) + "\n<h2>Texts to paste</h2>\n" + fields + "\n<h2>Answers and reasons for the forms</h2>\n" + html(made.files["data-safety.md"].replace(/^# /m, "### ").replace(/^## /gm, "### ")) +
		"\n<script>document.addEventListener('click',function(e){if(e.target.tagName!=='BUTTON')return;var t=e.target.parentNode.querySelector('textarea');t.select();var ok=document.execCommand('copy');e.target.textContent=ok?'Copied':'Press Ctrl+C';});</script>\n</body></html>\n");
	put(MARK, "This folder is made by tools/store/make_upload.js and is replaced when it runs again.\n" + made.id.repo + ".aab SHA-256: " + crypto.createHash("sha256").update(bundle).digest("hex") + "\n");
	for (const w of made.warnings) console.log("WARNING: " + w);
	console.log("Wrote " + args.out + ": " + made.id.repo + ".aab (" + (bundle.length / 1e6).toFixed(1) + " MB), " + shots.length + " screenshots, texts and GUIDE.html.");
}

try {
	main();
} catch (e) {
	console.error("make_upload.js failed: " + e.message);
	process.exitCode = 1;
}
