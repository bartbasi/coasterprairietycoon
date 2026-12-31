// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
//
// The test clerk. Starting the engine costs more than most test files, so the
// clerk gathers the test files that wait and runs up to ten in one start. A
// file that several ask for runs once. Each asker gets the result as soon as
// the file is done. scripts/cpu.sh asks the clerk by itself for runs of the
// form `--path . --script res://tests/run_tests.gd -- --files=...` while the
// clerk is alive, and runs them the old way when it is not.
//   node scripts/batch.js [engines at once, default 2]
// Orders lie in %TEMP%/coaster_batch/req, one file each: the first line is
// "<limit> <file,file,...>", and every further line is a sign of life.
// What each test file printed last is kept in last/, ui/test_x.gd as
// ui_test_x.txt, so that a FAIL in clerk.log can be read without a new run.
// While a file named pause lies next to them nothing new starts, and the orders
// wait: the lead puts it there while scripts/test_all.sh needs the machine.
"use strict";
const fs = require("fs"), path = require("path"), os = require("os"), cp = require("child_process");
const repo = path.dirname(__dirname);
const base = path.join(os.tmpdir(), "coaster_batch"), reqDir = path.join(base, "req"), outDir = path.join(base, "out"), lastDir = path.join(base, "last");
const engines = Number(process.argv[2] || 2), MOST = 10, ROOM = 450 * 1024 * 1024;
for (const d of [reqDir, outDir, lastDir]) fs.mkdirSync(d, { recursive: true });
const orders = new Map();   // name -> { files, limit, left:Set, out:{}, tries }
const running = new Set();  // files that run now
let active = 0, lastStart = 0;
const say = (t) => { const line = new Date().toTimeString().slice(0, 8) + " " + t; console.log(line); fs.appendFileSync(path.join(base, "clerk.log"), line + "\n"); };

function readOrders() {
	const now = Date.now();
	for (const name of fs.readdirSync(reqDir).sort()) {
		const p = path.join(reqDir, name);
		let age; try { age = now - fs.statSync(p).mtimeMs; } catch { continue; }
		if (age > 180000) { try { fs.unlinkSync(p); } catch {} orders.delete(name); continue; }
		if (orders.has(name)) continue;
		let first; try { first = fs.readFileSync(p, "utf8").split("\n"); } catch { continue; }
		if (first.length < 2) continue; // still being written
		const [limit, list] = first[0].trim().split(" ");
		const files = [...new Set((list || "").split(",").filter(Boolean).map((f) => (f.startsWith("res://") ? f : "res://" + f)))];
		const o = { files, limit: Number(limit) || 115, left: new Set(files), out: {}, tries: {}, running: new Set(), since: Number(name.slice(0, 13)) || now };
		orders.set(name, o);
		// A wrong name is answered at once, so that it cannot spoil the run of others.
		for (const f of files) if (!/^res:\/\/tests\/.*\/test_[^\/]*\.gd$/.test(f) || !fs.existsSync(path.join(repo, f.slice(6)))) {
			o.running.add(f); deliver(f, { text: `No test file matches ${f}.\n`, ran: 1, failed: 1, code: 1 });
		}
	}
	for (const name of [...orders.keys()]) if (!fs.existsSync(path.join(reqDir, name))) orders.delete(name);
}

function deliver(file, res) {
	for (const [name, o] of orders) {
		if (!o.left.has(file) || !o.running.has(file)) continue;
		o.running.delete(file); o.left.delete(file); o.out[file] = res;
		if (o.left.size) continue;
		let ran = 0, failed = 0, code = 0, text = "";
		for (const f of o.files) {
			const r = o.out[f]; text += r.text; ran += r.ran; failed += r.failed;
			if (r.code) code = Math.max(code, r.code);
		}
		text += code === 124 ? "batch: stopped at the time limit, see above. No result for that file.\n"
			: `Ran ${ran} tests in ${o.files.length} files: ${ran - failed} passed, ${failed} failed.\n`;
		const tmp = path.join(outDir, name + ".tmp");
		fs.writeFileSync(tmp, code + "\n" + text); fs.renameSync(tmp, path.join(outDir, name));
		orders.delete(name); try { fs.unlinkSync(path.join(reqDir, name)); } catch {}
	}
}

function again(file) { // not reached: wait for the next start, three times at most
	let worst = 0;
	for (const o of orders.values()) if (o.running.has(file)) worst = Math.max(worst, o.tries[file] = (o.tries[file] || 0) + 1);
	if (worst >= 3) return deliver(file, { text: `batch: ${file} was not reached in three starts\n`, ran: 0, failed: 0, code: 70 });
	for (const o of orders.values()) o.running.delete(file);
}

function start() {
	// A file taken away while its order waited: say so, or the runner refuses the
	// whole start and the blame falls on the file next to it.
	for (const o of [...orders.values()]) for (const f of [...o.left]) if (!running.has(f) && !fs.existsSync(path.join(repo, f.slice(6)))) {
		o.running.add(f); say(`  gone ${f}`);
		deliver(f, { text: `No test file matches ${f}.\n`, ran: 1, failed: 1, code: 1 });
	}
	const pick = []; let limit = 240;
	// Small orders first, so that nobody waits for one file behind a sweep of a
	// hundred. Each minute of waiting counts like one file less.
	const place = (o) => o.left.size - (Date.now() - o.since) / 60000;
	for (const o of [...orders.values()].sort((a, b) => place(a) - place(b))) for (const f of o.left) {
		if (pick.length >= MOST && !pick.includes(f)) continue;
		if (running.has(f)) continue; // a run that began before this order may hold older code
		if (!pick.includes(f)) pick.push(f);
	}
	if (!pick.length) return;
	for (const o of orders.values()) for (const f of o.left) if (pick.includes(f)) { o.running.add(f); limit = Math.max(limit, o.limit); }
	pick.forEach((f) => running.add(f));
	active++; lastStart = Date.now();
	try { fs.writeFileSync(path.join(os.tmpdir(), "coaster_memory"), "0 0\n"); } catch {}
	say(`start ${pick.length}: ${pick.map((f) => f.replace("res://tests/", "")).join(" ")}`);
	const child = cp.spawn("godot", ["--headless", "--path", ".", "--script", "res://tests/run_tests.gd", "--", "--tally", "--files=" + pick.join(",")], { cwd: repo, windowsHide: true });
	const left = pick.slice().sort(); // the runner sorts them too
	let text = "", part = "", head = "", done = 0, mark = Date.now(), ended = false, why = "";
	const line = (l) => {
		const m = /^END (res:\/\/\S+) (\d+) (\d+)$/.exec(l.trim());
		if (!m) { text += l + "\n"; return; }
		if (!done) head = (text.match(/^.*(SCRIPT ERROR|Parse Error).*$/gm) || []).slice(0, 6).join("\n");
		const f = m[1], i = left.indexOf(f); if (i >= 0) left.splice(i, 1);
		const secs = ((Date.now() - mark) / 1000).toFixed(1); mark = Date.now();
		say(`  ${Number(m[3]) ? "FAIL" : "ok"} ${f.replace("res://tests/", "")} ${m[2]} tests ${secs} s`);
		try { fs.writeFileSync(path.join(lastDir, f.replace("res://tests/", "").replace(/\//g, "_").replace(".gd", ".txt")), new Date().toTimeString().slice(0, 8) + "\n" + text); } catch {}
		running.delete(f);
		deliver(f, { text: (done && head ? head + "\n" : "") + text, ran: +m[2], failed: +m[3], code: +m[3] ? 1 : 0 });
		text = ""; done++;
	};
	const feed = (d) => { part += d; const ls = part.split(/\r?\n/); part = ls.pop(); ls.forEach(line); };
	child.stdout.setEncoding("utf8"); child.stderr.setEncoding("utf8");
	child.stdout.on("data", feed); child.stderr.on("data", feed);
	const watch = setInterval(() => {
		if (Date.now() - mark > (limit + (done ? 0 : 150)) * 1000) { why = "time"; child.kill(); }
	}, 2000);
	const end = (code) => {
		if (ended) return; ended = true; clearInterval(watch); if (part) line(part);
		active--;
		const cur = left.shift(); // the file it was in when it stopped
		if (cur) {
			running.delete(cur);
			const note = why ? `batch: ${cur} ran into the time limit\n` : `batch: the engine ended in ${cur} with exit code ${code}\n`;
			say("  " + note.trim());
			deliver(cur, { text: text + note, ran: 0, failed: 0, code: why ? 124 : 70 });
		}
		for (const f of left) { running.delete(f); again(f); }
	};
	child.on("error", (e) => { text += String(e) + "\n"; end(-1); });
	child.on("close", end);
}

setInterval(() => {
	try { fs.writeFileSync(path.join(base, "alive.tmp"), Math.floor(Date.now() / 1000) + "\n"); fs.renameSync(path.join(base, "alive.tmp"), path.join(base, "alive")); } catch {} // whole or not at all
	readOrders();
	if (active >= engines || !orders.size) return;
	if (fs.existsSync(path.join(base, "pause"))) return;
	if (Date.now() - lastStart < 9000) return; // the last start has to show in the memory first
	if (os.freemem() < ROOM && active > 0) return;
	start();
}, 1500);
say(`clerk ready, ${engines} engines at once`);
