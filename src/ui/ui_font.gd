# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiFont
extends RefCounted
## The two fonts every screen uses: Outfit, regular and bold (src/theme/).

static var _regular: Font = null
static var _bold: Font = null


static func regular() -> Font:
	if _regular == null:
		_regular = UiTheme.font(420)
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = UiTheme.font(680)
	return _bold
