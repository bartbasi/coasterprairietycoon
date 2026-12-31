# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GuestNames
extends RefCounted
## First names for guests and staff, and the last initial (DESIGN 7.3 step 10).

const FIRST: PackedStringArray = [
	"Ada", "Alex", "Amir", "Anna", "Ben", "Bea", "Cal", "Cara", "Dan", "Dina",
	"Eli", "Ella", "Emil", "Eva", "Finn", "Fay", "Gus", "Gina", "Hal", "Hana",
	"Ian", "Iris", "Jay", "Jo", "Kai", "Kim", "Leo", "Lena", "Max", "Mia",
	"Nate", "Nora", "Omar", "Olga", "Pat", "Pia", "Quinn", "Rosa", "Raj", "Ruth",
	"Sam", "Sara", "Ted", "Tara", "Uma", "Vic", "Vera", "Will", "Wren", "Yara",
	"Zack", "Zoe", "Ali", "Bo", "Cleo", "Dev", "Esme", "Felix", "Hugo", "Ines",
	"Jude", "Lars", "Mina", "Noel", "Otto", "Priya", "Remy", "Sven", "Tess", "Yusuf",
	# Added 2026-12-24 (VOICE 4). A guest's name is saved, so old parks keep theirs.
	"Abel", "Ayla", "Basil", "Bianca", "Cyrus", "Dalia", "Dario", "Edie", "Enzo", "Farah",
	"Gideon", "Greta", "Hector", "Ida", "Ivo", "Juno", "Kofi", "Lila", "Linus", "Maeve",
	"Marco", "Nadia", "Nico", "Odette", "Orla", "Pablo", "Petra", "Ravi", "Rhea", "Rufus",
	"Saskia", "Selim", "Taj", "Thea", "Tobin", "Una", "Vito", "Willa", "Xavi", "Yuki",
	"Zara", "Ansel", "Bryn", "Dita", "Femi", "Hattie", "Ivan", "Lupe", "Malik", "Suki",
]
const INITIALS: String = "ABCDEFGHJKLMNPRSTVW"


static func make(rng: RandomNumberGenerator) -> String:
	var first: String = FIRST[rng.randi_range(0, FIRST.size() - 1)]
	var initial: String = INITIALS[rng.randi_range(0, INITIALS.length() - 1)]
	return "%s %s." % [first, initial]
