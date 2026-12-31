# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Writes the markdown report of one soak run to docs/soak/.


## info is made by soak_run.gd. Returns the path written, or "".
static func write(info: Dictionary, repro: String) -> String:
	var bot: RefCounted = info["bot"]
	var problems: Array = info["problems"]
	var rows: Array = info["rows"]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# Soak report: %s, seed %d, ticks %d to %d" % [info["scenario"], info["seed"], info["start_tick"], info["end_tick"]])
	lines.append("")
	lines.append("- Date: %s. Godot %s. %s." % [Time.get_date_string_from_system(), Engine.get_version_info().get("string", "?"), OS.get_name()])
	var ticks: int = int(info["end_tick"]) - int(info["start_tick"])
	lines.append("- Ticks played: %d (%.1f game months), wall time %.0f s. Slowest single tick %.1f ms at tick %d. Ticks over 60 ms: %d." % [
		ticks, float(ticks) / float(SimClock.TICKS_PER_MONTH), info["seconds"], info["max_tick_ms"], info["max_tick_at"], info["spikes"]])
	lines.append("- Result: **%s**. Scenario outcome at the end: %s." % ["no problems" if problems.is_empty() else "%d problems" % problems.size(), info["outcome"]])
	lines.append("- The park at the end: %s." % info["final"])
	lines.append("- Random save, load and play-on checks: %d (%s)." % [info["resumes"].size(), "; ".join(info["resumes"])])
	lines.append("- Repeat this run's end: `%s`" % repro)
	lines.append("")
	if not problems.is_empty():
		lines.append("## Problems")
		lines.append("")
		var repeats: Dictionary = info["repeats"]
		for p: Dictionary in problems:
			var key: String = "%s|%s" % [p["kind"], p["ids"]]
			var more: String = "" if not repeats.has(key) else " (seen again on %d later days)" % int(repeats[key])
			lines.append("- **%s**, tick %d, %s: %s%s" % [p["kind"], int(p["tick"]), p["ids"], p["text"], more])
		lines.append("")
	lines.append("## By month")
	lines.append("")
	lines.append("| Date | Guests | Cash | Loan | Rides (open) | Tracked | Stalls | Staff | Paths | Rating | Memory MB | Objects | Save KB | Save s | ms a tick | Bot ms a day |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for row: Dictionary in rows:
		lines.append("| %s | %d | %s | %s | %d (%d) | %d | %d | %d | %d | %d | %.1f | %d | %d | %.2f | %.2f | %.0f |" % [
			row["date"], row["guests"], _money(int(row["cash"])), _money(int(row["loan"])), row["rides"], row["open"], row["tracked"], row["stalls"],
			row["staff"], row["paths"], row["rating"], row["mem"], row["objects"], row["save_kb"], row["save_s"], row["ms"], row["bot_ms"]])
	lines.append("")
	lines.append("## What the bot did")
	lines.append("")
	for line: String in bot.summary_lines():
		lines.append("- " + line)
	var gave: Array = bot.gave_up.keys()
	gave.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k: String in gave:
		var why: String = str(bot.gave_up_why.get(k, ""))
		parts.append("%s x%d%s" % [k, bot.gave_up[k], (" (" + why + ")") if why != "" else ""])
	lines.append("- Tried and found no way: " + ", ".join(parts))
	if not bot.closed_reasons.is_empty():
		lines.append("- Rides that stayed closed: " + "; ".join(bot.closed_reasons))
	lines.append("")
	lines.append("## Bot notes")
	lines.append("")
	for i: int in mini(60, bot.notes.size()):
		lines.append("- " + bot.notes[i])
	lines.append("")
	lines.append("## Events seen, by kind")
	lines.append("")
	var events: Dictionary = info["events"]
	var kinds: Array = events.keys()
	kinds.sort()
	for kind: String in kinds:
		lines.append("- %s: %d" % [kind, events[kind]])
	var name: String = "soak-%s-%s-s%d-t%d-%d.md" % [Time.get_date_string_from_system(), info["scenario"], info["seed"], info["start_tick"] / SimClock.TICKS_PER_MONTH, info["end_tick"] / SimClock.TICKS_PER_MONTH]
	var path: String = "res://docs/soak/" + name
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string("\n".join(lines) + "\n")
	file.close()
	return path


static func _money(cents: int) -> String:
	var sign_text: String = "-" if cents < 0 else ""
	return "%s$%d" % [sign_text, absi(cents) / 100]
