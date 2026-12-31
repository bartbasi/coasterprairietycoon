// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// Writes the PICK, SHUT, TURN and DOWN lines of a seat_views.gd picks=1 log
// into src/render/seat_picks.gd (tables PICKS, SHUT, TURNS, DOWNS). A model
// in the log gets its rows replaced (a row it no longer has is dropped);
// every other model keeps its rows.
//
//   node tools/capture/seat_picks/gen_picks.js <log> src/render/seat_picks.gd
"use strict";
const fs = require("fs");

const [logPath, outPath] = process.argv.slice(2);
if (!logPath || !outPath) {
	console.error("usage: node gen_picks.js <log> <seat_picks.gd>");
	process.exit(2);
}

// Reads a const NAME: Dictionary = { "model": [n, a, b], ... } block.
function readTable(text, name) {
	const start = text.indexOf("const " + name + ": Dictionary = {");
	if (start < 0) throw new Error("no " + name + " table in " + outPath);
	const end = text.indexOf("}\n", start) + 2;
	const rows = new Map();
	for (const m of text.slice(start, end).matchAll(/"(\w+)": \[([-\d, ]*)\]/g)) {
		rows.set(m[1], m[2].split(",").map((x) => parseInt(x, 10)));
	}
	return { start, end, rows };
}

function writeTable(text, name, rows) {
	const t = readTable(text, name);
	const keys = [...rows.keys()].sort();
	const body = "const " + name + ": Dictionary = {\n" +
		keys.map((k) => '\t"' + k + '": [' + rows.get(k).join(", ") + "],\n").join("") + "}\n";
	return text.slice(0, t.start) + body + text.slice(t.end);
}

// The log line word for each table.
const TABLES = { PICK: "PICKS", SHUT: "SHUT", TURN: "TURNS", DOWN: "DOWNS" };
let text = fs.readFileSync(outPath, "utf8");
const rows = {};
for (const name of Object.values(TABLES)) rows[name] = readTable(text, name).rows;
const lines = fs.readFileSync(logPath, "utf8").split(/\r?\n/).map((l) => l.trim().split(/\s+/))
	.filter((p) => p.length === 4 && TABLES[p[0]] && /^\w+$/.test(p[1]) && /^\d+$/.test(p[2]) && /^-?\d+(,-?\d+)*$/.test(p[3]));
// Every model with a PICK line starts over in every table.
const seen = new Set(lines.filter((p) => p[0] === "PICK").map((p) => p[1]));
for (const name of Object.values(TABLES)) for (const m of seen) rows[name].delete(m);
for (const p of lines) {
	if (!seen.has(p[1])) continue;
	rows[TABLES[p[0]]].set(p[1], [parseInt(p[2], 10), ...p[3].split(",").map((x) => parseInt(x, 10))]);
}
for (const name of Object.values(TABLES)) text = writeTable(text, name, rows[name]);
fs.writeFileSync(outPath, text);
console.log("models in the log: " + seen.size + ", " + Object.values(TABLES).map((n) => n + " rows: " + rows[n].size).join(", "));
