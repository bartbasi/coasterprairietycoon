# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name AppInfo
extends RefCounted
## The game's name, version and legal lines, each written once. Screens, the
## feedback draft and the tests read them from here, so the approved name can
## replace the working title in one place.

const COPYRIGHT: String = "Copyright 2026 Play, Inc."
const MADE_BY: String = "Made by Bart Basi"
const CREDIT: String = "Designed and written by Bart Basi, with assistance from Claude."


## The game's name from the project settings.
static func name() -> String:
	return str(ProjectSettings.get_setting("application/config/name", ""))


## The app version from the project settings, or "" when none is set.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))
