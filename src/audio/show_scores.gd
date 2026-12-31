# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ShowScores
extends RefCounted
## The five fireworks show tracks, written as note text. All tunes are new.
## A phrase has one melody bar and one chord bar per bar. "E5:1 G5:0.5" is a
## note and its length in beats, "-:1" is a rest. A chord bar names one chord, or
## two chords ("F G") that split the bar. A section is
## [phrase, parts, transpose in semitones, gain, first bar, bar count]. The last
## two are optional. The last bar of the last section is the big final chord.
##
## Parts: pad, bass, bass8, arp, arp16, lead, oct (the lead an octave down),
## bells (the lead an octave up), kick, kick4, snare, hat, hat16, fill (a roll on
## the last beat of the section), roll (a snare roll that builds over the whole
## section), crash (a cymbal on the first beat), sparkle (random high bells).

const SCORES: Dictionary = {
	"show_first_spark": {
		"length_s": 60, "bpm": 120, "beats": 4, "voice": "soft",
		"phrases": {
			"intro": {
				"m": ["-:1 C6:0.5 E6:0.5 G6:2", "E6:1 D6:1 C6:2"],
				"c": ["C", "G"],
			},
			"a": {
				"m": [
					"G4:0.5 C5:0.5 E5:1 G5:1 E5:1", "A5:1.5 G5:0.5 E5:2", "F5:1 A5:1 C6:1 A5:1", "G5:2 B4:1 D5:1",
					"G4:0.5 C5:0.5 E5:1 G5:1 E5:1", "A5:1.5 G5:0.5 C6:2", "A5:1 F5:1 D5:1 B4:1", "C5:3 -:1",
				],
				"c": ["C", "Am", "F", "G", "C", "Am", "F G", "C"],
			},
			"b": {
				"m": [
					"C6:1 A5:1 F5:1 A5:1", "B5:1 G5:1 D5:2", "E5:1 G5:1 B5:1 G5:1", "C6:2 A5:1.5 E5:0.5",
					"D6:1 C6:1 A5:1 F5:1", "G5:1 A5:1 B5:1 D6:1", "C6:1.5 G5:0.5 E5:1 G5:1", "C6:2 B5:1 D6:1",
				],
				"c": ["F", "G", "Em", "Am", "Dm", "G", "C", "C G"],
			},
			"quiet": {
				"m": ["E5:2 C5:2", "F5:1 A5:1 C6:2", "G5:2 E5:2", "D5:2 B4:1 D5:1"],
				"c": ["Am", "F", "C", "G"],
			},
			"build": {
				"m": ["F5:1 A5:1 C6:2", "G5:1 B5:1 D6:2", "A5:1 C6:1 E6:2", "G5:1 B5:1 D6:1 G6:1"],
				"c": ["F", "G", "Am", "G"],
			},
			"end": {
				"m": ["G5:0.5 C6:0.5 E6:1 G6:1 E6:1", "A5:1 C6:1 E6:1 A6:1", "F6:1 A5:1 D6:1 B5:1", "C6:4"],
				"c": ["C", "Am", "F G", "C"],
			},
		},
		"sections": [
			["intro", "pad bells", 0, 0.9],
			["a", "pad bass hat lead arp", 0, 1.0],
			["b", "pad bass kick hat snare lead arp bells fill", 0, 1.0],
			["quiet", "pad bells sparkle", 0, 0.9],
			["build", "pad bass8 lead bells roll crash", 0, 1.0],
			["end", "pad bass8 kick snare hat16 lead oct bells arp16 crash fill", 0, 1.1],
		],
	},
	"show_harbor_lights": {
		"length_s": 90, "bpm": 96, "beats": 4, "voice": "soft",
		"phrases": {
			"intro": {
				"m": ["C6:2 A5:2", "F5:2 A5:2", "Bb5:2 G5:2", "E5:3 -:1"],
				"c": ["F", "Dm", "Bb", "C"],
			},
			"a": {
				"m": [
					"A4:1.5 C5:0.5 F5:2", "D5:1 F5:1 A5:2", "G5:1.5 F5:0.5 D5:2", "E5:2 C5:2",
					"A4:1.5 C5:0.5 F5:1 A5:1", "C6:2 A5:1 E5:1", "D5:1 F5:1 Bb5:1 A5:1", "G5:3 E5:1",
				],
				"c": ["F", "Dm", "Bb", "C", "F", "Am", "Bb", "C"],
			},
			"b": {
				"m": [
					"D5:1 G5:1 Bb5:2", "A5:1 F5:1 D5:2", "D5:1 F5:1 Bb5:1 D6:1", "C6:2 A5:2",
					"Bb5:1 G5:1 D5:1 G5:1", "A5:1.5 C#6:0.5 E6:2", "D6:1.5 C6:0.5 Bb5:1 F5:1", "E5:1 G5:1 C6:2",
				],
				"c": ["Gm", "Dm", "Bb", "F", "Gm", "A7", "Bb", "C"],
			},
			"quiet": {
				"m": ["A5:4", "F5:2 D5:2", "C5:2 A4:2", "G4:2 E4:2"],
				"c": ["Dm", "Bb", "F", "C"],
			},
			"build": {
				"m": ["D5:1 F5:1 Bb5:2", "E5:1 G5:1 C6:2", "F5:1 A5:1 D6:2", "G5:1 C6:1 E6:1 G6:1"],
				"c": ["Bb", "C", "Dm", "C"],
			},
			"end": {
				"m": [
					"A4:1.5 C5:0.5 F5:1 A5:1", "D5:1 F5:1 A5:1 D6:1", "G5:1.5 F5:0.5 D6:2", "E5:1 G5:1 C6:2",
					"A5:1.5 C6:0.5 F6:2", "C6:2 A5:1 F5:1", "D6:1 F6:1 Bb5:1 D6:1", "F6:4",
				],
				"c": ["F", "Dm", "Bb", "C", "F", "Am", "Bb C", "F"],
			},
		},
		"sections": [
			["intro", "pad bells", 0, 0.9],
			["a", "pad bass arp lead", 0, 1.0],
			["b", "pad bass arp lead bells kick hat fill", 0, 1.0],
			["quiet", "pad bells sparkle", 0, 0.9],
			["build", "pad bass8 lead bells roll crash", 0, 1.0],
			["end", "pad bass8 arp kick snare hat lead oct bells crash fill", 0, 1.1],
		],
	},
	"show_bright_parade": {
		"length_s": 120, "bpm": 128, "beats": 4, "voice": "reed",
		"phrases": {
			"intro": {
				"m": ["-:1 D6:1 G6:2", "B5:1 D6:1 G6:2", "A5:1 D6:1 F#6:2", "A5:1 C6:1 D6:1 -:1"],
				"c": ["G", "G", "D", "D"],
			},
			"a": {
				"m": [
					"G5:1 B5:0.5 D6:0.5 B5:1 G5:1", "E5:1 G5:0.5 C6:0.5 G5:1 E5:1", "D5:1 G5:1 B5:1 D6:1", "C6:1.5 A5:0.5 F#5:2",
					"G5:1 B5:0.5 D6:0.5 B5:1 G5:1", "E6:1.5 D6:0.5 C6:1 G5:1", "A5:1 F#5:1 A5:1 C6:1", "B5:2 G5:1 -:1",
				],
				"c": ["G", "C", "G", "D", "G", "C", "D", "G"],
			},
			"b": {
				"m": [
					"G5:1 C6:1 E6:2", "F#6:1.5 E6:0.5 D6:2", "D6:1 B5:1 F#5:1 B5:1", "E6:2 G6:1 E6:1",
					"C6:1 E6:1 G6:1 E6:1", "D6:1 F#6:1 A6:2", "G6:1.5 F#6:0.5 D6:1 B5:1", "G5:1 B5:1 A5:1 C6:1",
				],
				"c": ["C", "D", "Bm", "Em", "C", "D", "G", "G D"],
			},
			"quiet": {
				"m": [
					"B4:2 E5:2", "G5:2 E5:2", "D5:1 G5:1 B5:2", "A5:2 F#5:2",
					"E5:1 G5:1 B5:2", "C6:2 G5:2", "A5:1 F#5:1 D5:1 F#5:1", "A5:4",
				],
				"c": ["Em", "C", "G", "D", "Em", "C", "D", "D"],
			},
			"build": {
				"m": ["E5:1 G5:1 C6:2", "F#5:1 A5:1 D6:2", "G5:1 B5:1 E6:2", "A5:1 D6:1 F#6:1 A6:1"],
				"c": ["C", "D", "Em", "D"],
			},
		},
		"sections": [
			["intro", "pad bells hat", 0, 0.9],
			["a", "pad bass kick hat lead", 0, 1.0],
			["a", "pad bass kick snare hat lead arp bells fill", 0, 1.0],
			["b", "pad bass8 kick snare hat lead bells arp crash fill", 0, 1.0],
			["a", "pad bass kick4 snare hat16 lead oct bells arp crash fill", 0, 1.05],
			["quiet", "pad bells sparkle", 0, 0.9],
			["build", "pad bass8 lead bells roll crash", 0, 1.0],
			["b", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 2, 1.1],
			["a", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 2, 1.15],
		],
	},
	"show_starfall_waltz": {
		"length_s": 150, "bpm": 84, "beats": 3, "voice": "soft",
		"phrases": {
			"intro": {
				"m": ["E6:1 B5:1 G5:1", "E6:3", "G6:1 E6:1 B5:1", "A5:3"],
				"c": ["Em", "Em", "C", "D"],
			},
			"a": {
				"m": [
					"B5:2 A5:1", "G5:2 F#5:1", "E5:1 G5:1 C6:1", "A5:2 F#5:1",
					"B5:2 A5:1", "C6:2 B5:1", "A5:1 F#5:1 D#5:1", "E5:3",
				],
				"c": ["Em", "Em", "C", "D", "Em", "Am", "B7", "Em"],
			},
			"a2": {
				"m": [
					"E5:1 G5:1 B5:1", "E6:2 D6:1", "C6:2 G5:1", "A5:1 D6:1 F#6:1",
					"E6:2 D6:1", "C6:1 E6:1 A6:1", "F#6:2 D#6:1", "E6:3",
				],
				"c": ["Em", "Em", "C", "D", "Em", "Am", "B7", "Em"],
			},
			"b": {
				"m": [
					"G5:1 C6:1 E6:1", "D6:2 B5:1", "C6:1 E6:1 A5:1", "G5:2 B5:1",
					"A5:1 C6:1 E6:1", "F#6:2 A5:1", "B5:1 D6:1 G6:1", "F#6:2 D#6:1",
				],
				"c": ["C", "G", "Am", "Em", "Am", "D", "G", "B7"],
			},
			"quiet": {
				"m": [
					"B5:3", "G5:3", "E5:3", "D#5:3", "E5:2 G5:1", "E5:3",
					"C5:2 E5:1", "A5:3", "B5:3", "C6:2 B5:1", "F#5:2 D#5:1", "E5:3",
				],
				"c": ["Em", "C", "Am", "B7", "Em", "C", "Am", "D", "G", "Am", "B7", "Em"],
			},
			"build": {
				"m": ["A5:1 C6:1 E6:1", "D6:1 F#6:1 A6:1", "G6:2 B5:1", "E6:1 G6:1 C7:1", "D#6:1 F#6:1 B6:1", "F#6:1 B6:1 D#7:1"],
				"c": ["Am", "D", "G", "C", "B7", "B7"],
			},
		},
		"sections": [
			["intro", "pad bells", 0, 0.9],
			["a", "pad bass lead arp", 0, 1.0],
			["a2", "pad bass lead arp bells hat", 0, 1.0],
			["b", "pad bass lead arp bells kick hat", 0, 1.0],
			["quiet", "pad bells sparkle", 0, 0.85],
			["a", "pad bass lead oct bells arp kick hat", 0, 1.05],
			["build", "pad bass lead bells roll crash", 0, 1.0],
			["b", "pad bass lead oct bells arp kick hat crash fill", 2, 1.1],
			["a2", "pad bass lead oct bells arp kick hat crash fill", 2, 1.15],
		],
	},
	"show_grand_finale": {
		"length_s": 180, "bpm": 140, "beats": 4, "voice": "reed",
		"phrases": {
			"intro": {
				"m": ["C6:1 E6:1 G6:2", "C7:3 -:1", "G6:1 E6:1 C6:2", "D6:1 G6:1 B6:2", "D6:1 B5:1 G5:1 -:1"],
				"c": ["C", "C", "C", "G", "G"],
			},
			"a": {
				"m": [
					"E5:0.5 G5:0.5 C6:1 G5:1 E5:1", "D5:0.5 G5:0.5 B5:1 G5:1 D5:1", "C5:0.5 E5:0.5 A5:1 C6:1 E6:1", "A5:1.5 G5:0.5 F5:2",
					"E5:0.5 G5:0.5 C6:1 E6:1 G6:1", "F6:1 D6:1 B5:1 G5:1", "A5:1 C6:1 F6:1 C6:1", "D6:2 B5:1 G5:1",
				],
				"c": ["C", "G", "Am", "F", "C", "G", "F", "G"],
			},
			"b": {
				"m": [
					"A5:1 C6:1 F6:2", "G6:1.5 F6:0.5 D6:2", "E6:1 G6:1 B5:1 E6:1", "C6:1.5 E6:0.5 A6:2",
					"A6:1 F6:1 C6:1 F6:1", "G6:1 D6:1 B5:1 D6:1", "E6:2 C6:2", "G5:1 C6:1 E6:1 G6:1",
				],
				"c": ["F", "G", "Em", "Am", "F", "G", "C", "C"],
			},
			"c": {
				"m": [
					"C6:1.5 C6:0.5 G5:1 C6:1", "E6:1.5 E6:0.5 C6:1 E6:1", "F6:1.5 F6:0.5 C6:1 F6:1", "E6:2 G6:2",
					"D6:1.5 D6:0.5 B5:1 D6:1", "C6:1 E6:1 A6:2", "F6:2 D6:2", "E6:1 G6:1 C7:2",
				],
				"c": ["C", "C", "F", "C", "G", "Am", "F G", "C"],
			},
			"quiet": {
				"m": [
					"E5:4", "C5:2 F5:2", "E5:2 G5:2", "D5:2 B4:2", "C5:2 E5:2", "A4:2 C5:2", "D5:2 F5:2", "E5:2 G#5:2",
					"A5:4", "A5:2 G5:2", "G5:2 E5:2", "D5:4", "F5:2 A5:2", "G5:2 E5:2", "F5:2 D5:2", "E5:4",
				],
				"c": ["Am", "F", "C", "G", "Am", "F", "Dm", "E", "Am", "F", "C", "G", "F", "Em", "Dm", "E"],
			},
			"build": {
				"m": [
					"E5:1 A5:1 C6:2", "F5:1 A5:1 C6:2", "G5:1 C6:1 E6:2", "G5:1 B5:1 D6:2",
					"A5:1 C6:1 E6:2", "C6:1 F6:1 A6:2", "D6:1 G6:1 B6:2", "B5:0.5 D6:0.5 G6:0.5 B6:0.5 D7:2",
				],
				"c": ["Am", "F", "C", "G", "Am", "F", "G", "G"],
			},
		},
		"sections": [
			["intro", "pad bells hat fill", 0, 0.9],
			["a", "pad bass kick hat lead", 0, 1.0],
			["a", "pad bass kick snare hat lead arp bells crash fill", 0, 1.0],
			["b", "pad bass8 kick snare hat lead bells arp crash fill", 0, 1.0],
			["c", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 0, 1.05],
			["a", "pad bass8 kick4 snare hat16 lead oct bells arp crash fill", 0, 1.05],
			["b", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 0, 1.1],
			["quiet", "pad bells sparkle", 0, 0.8],
			["build", "pad bass8 lead bells roll crash", 0, 1.0],
			["c", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 2, 1.15],
			["b", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 2, 1.15],
			["build", "pad bass8 lead bells roll crash", 2, 1.1, 4, 4],
			["c", "pad bass8 kick4 snare hat16 lead oct bells arp16 crash fill", 4, 1.25],
		],
	},
}
