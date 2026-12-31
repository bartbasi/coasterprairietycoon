# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name WordBoard
extends Node3D
## Short words on a board: a coaster's name over its entrance (FEATURES F6)
## and the player's own sign (F12). The board is a mesh from the kit in the
## given color with a dark frame; the words are white Outfit letters with a
## dark edge, on both faces, sized to fit the board. The letters are not
## lit by the sun, so they read at night as well (the sign looks lit).
##
## Origin at the middle of the board's bottom edge; the front faces +Z.
##
##   var b := WordBoard.make("Night Owl", 3.6, 0.9, color)
##   node.add_child(b)
##   b.set_words("Night Owl II")     # a rename: only the letters change

const MAX_CHARS: int = 40
## Glyphs are drawn at this size, then scaled to the board.
const FONT_PX: int = 96
const OUTLINE_PX: int = 18
const DEPTH: float = 0.16
const FRAME: float = 0.08
## How much of the board's inside the words may fill.
const FILL_W: float = 0.9
const FILL_H: float = 0.62

static var _font: FontVariation = null

var width: float = 3.0
var height: float = 1.0
var words: String = ""
var board_color: Color = Color.WHITE
var _board: MeshInstance3D
var _letters: Array[Label3D] = []


## A board of this size and color with these words. Empty words give a
## blank board.
static func make(text: String, w: float, h: float, color: Color) -> WordBoard:
	var b: WordBoard = WordBoard.new()
	b.name = "WordBoard"
	b.width = maxf(w, 0.4)
	b.height = maxf(h, 0.2)
	b._board = MeshInstance3D.new()
	b._board.material_override = ModelStyle.shared("solid")
	b.add_child(b._board)
	b.set_color(color)
	b.set_words(text)
	return b


## The words as drawn: control characters dropped, runs of spaces joined,
## at most MAX_CHARS.
static func clean(text: String) -> String:
	var out: String = ""
	var space: bool = false
	for i: int in text.length():
		var c: int = text.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or c == 0xFEFF:
			c = 32
		if c == 32:
			if not space and not out.is_empty():
				out += " "
			space = true
			continue
		space = false
		out += String.chr(c)
	return out.strip_edges().left(MAX_CHARS).strip_edges()


static func font() -> FontVariation:
	if _font == null:
		_font = UiTheme.font(700)
	return _font


## Meters per glyph pixel so the words fit inside a board of this size.
static func fit_pixel_size(text: String, w: float, h: float) -> float:
	var f: Font = font()
	var px_w: float = maxf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x + OUTLINE_PX, 1.0)
	var px_h: float = maxf(f.get_height(FONT_PX), 1.0)
	var inner_w: float = maxf(w - 2.0 * FRAME, 0.1) * FILL_W
	var inner_h: float = maxf(h - 2.0 * FRAME, 0.1) * FILL_H
	return minf(inner_w / px_w, inner_h / px_h)


## The width in meters the words take on a board of this size.
static func words_width(text: String, w: float, h: float) -> float:
	var px_w: float = font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x + OUTLINE_PX
	return px_w * fit_pixel_size(text, w, h)


func set_color(color: Color) -> void:
	board_color = color
	var kit: MeshKit = MeshKit.new()
	var hw: float = width * 0.5
	var hd: float = DEPTH * 0.5
	var ink: Color = ModelStyle.gloss(ModelStyle.hex_lin("#22305C"))
	kit.block(Vector3(-hw, 0.0, -hd), Vector3(hw, height, hd), ink, 0.04)
	var face: Color = ModelStyle.gloss(Color(color.r, color.g, color.b))
	kit.block(Vector3(-hw + FRAME, FRAME, -hd - 0.02), Vector3(hw - FRAME, height - FRAME, hd + 0.02), face, 0.0)
	_board.mesh = kit.build(false)


func set_words(text: String) -> void:
	var t: String = clean(text)
	if t == words and (not _letters.is_empty() or t.is_empty()):
		return
	words = t
	for l: Label3D in _letters:
		l.queue_free()
	_letters.clear()
	if t.is_empty():
		return
	var px: float = fit_pixel_size(t, width, height)
	for side: int in 2:
		var l: Label3D = Label3D.new()
		l.text = t
		l.font = font()
		l.font_size = FONT_PX
		l.outline_size = OUTLINE_PX
		l.pixel_size = px
		l.modulate = Color.WHITE
		l.outline_modulate = Color("#22305C")
		l.shaded = false
		l.double_sided = false
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var z: float = DEPTH * 0.5 + 0.03
		l.transform = Transform3D(Basis(Vector3.UP, PI * float(side)), Vector3(0.0, height * 0.5, z if side == 0 else -z))
		add_child(l)
		_letters.append(l)


## The labels, for checks.
func letters() -> Array[Label3D]:
	return _letters
