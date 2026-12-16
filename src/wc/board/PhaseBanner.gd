# The phase change, as a medium comic banner in the middle of the screen
# (UI 3-11, DESIGN_SYSTEM.md): "ROUND 2" over "PLAYER PHASE" (blue) or
# "VILLAIN PHASE" (red-purple). One step below the villain's attack /
# scheme banner (VillainBanner.gd): smaller (45% x 12.5% of the view), no
# speed lines or rings, no darker view, shorter (1.3 s instead of 2 s).
#
# Shown when the engine starts the player phase / the villain phase (the
# Announcer, on "step_started"), as a blocking announce: the game goes on
# once the banner is gone, with AUTO ON or OFF, without a click. The round
# is the game's (gameData.current_round). Never a hero's name: the player
# phase is every hero's (all of them act in it, local or network). The HUD
# keeps showing ROUND | PHASE all along. Local display only, takes no input.
#
# The panel and the motion: ComicTheme (draw_banner_panel, banner_motion),
# the same as the villain's banner, with its own reference drawing (1000 x
# 240: a parallelogram, hard shadow, halftone, two accent lines).
#
# Created by the NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const _COMIC = preload("res://src/wc/ComicTheme.gd")

#its size (fractions of the view), its center
const WIDTH_RATIO := 0.45
const HEIGHT_RATIO := 0.125
const CENTER := Vector2(0.5, 0.5)
#its timeline (seconds): in from the left, settle, hold, out to the right
const IN_TIME := 0.20
const SETTLE_TIME := 0.10
const HOLD_TIME := 0.75
const OUT_TIME := 0.25
const BANNER_TIME := IN_TIME + SETTLE_TIME + HOLD_TIME + OUT_TIME
const TIMING := {"in": IN_TIME, "settle": SETTLE_TIME, "hold": HOLD_TIME, "out": OUT_TIME, "overshoot": 0.02, "peak_scale": 1.025}
#the reference drawing: its size, panel, shadow, accent lines
const REF := Vector2(1000, 240)
const PANEL := [Vector2(48, 16), Vector2(968, 16), Vector2(926, 214), Vector2(6, 214)]
const SHADOW := [Vector2(65, 32), Vector2(985, 32), Vector2(943, 230), Vector2(23, 230)]
const LINES := [[Vector2(62, 29), Vector2(950, 29)], [Vector2(24, 201), Vector2(912, 201)]]
const HALFTONE_STEP := 18.0
const HALFTONE_DOT := 3.0
const ROUND_SIZE := 28
const PHASE_SIZE := 58

var _current = null
var _next_id := 1
var _round: Label
var _phase: Label
var _dots := []
#the halftone dots as a texture, by panel size (ComicTheme.banner_dot_texture)
var _dot_textures := {}

func _init():
	name = "PhaseBanner"
	#(windows pause the game: it still ends)
	pause_mode = Node.PAUSE_MODE_PROCESS
	visible = false

func _ready():
	_round = _label(ROUND_SIZE, 3, _COMIC.PAL_ACCENT, 0)
	_phase = _label(PHASE_SIZE, 2, _COMIC.PAL_IVORY_TEXT, 2)
	#(made now, not when the first banner shows)
	_dot_texture(get_viewport().get_visible_rect().size)

func _label(size: int, spacing: int, color: Color, outline: int) -> Label:
	var label = Label.new()
	label.align = Label.ALIGN_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font = DynamicFont.new()
	font.font_data = load("res://fonts/Bangers-Regular.ttf")
	#UI 4-4: translated texts; Hangul from the menu title font
	font.add_fallback(load("res://fonts/korean/NanumSquareB.ttf"))
	font.size = size
	font.extra_spacing_char = spacing
	font.use_filter = true
	if outline:
		font.outline_size = outline
		font.outline_color = _COMIC.PAL_INK
	label.add_font_override("font", font)
	label.add_color_override("font_color", color)
	label.add_color_override("font_color_shadow", _COMIC.PAL_SHADOW)
	label.add_constant_override("shadow_offset_x", 3)
	label.add_constant_override("shadow_offset_y", 3)
	add_child(label)
	return label

#
# requests (Announcer)
#
#the player phase (villain: false) or the villain phase of a round starts.
#Returns the banner's id
func play(round_number: int, villain: bool) -> int:
	var id = _next_id
	_next_id += 1
	_round.text = _t("UI44_HUD_ROUND", "ROUND %d") % round_number
	_phase.text = _t("UI44_PHASE_VILLAIN", "VILLAIN PHASE") if villain else _t("UI44_PHASE_PLAYER", "PLAYER PHASE")
	_current = {"id": id, "villain": villain, "start": OS.get_ticks_msec()}
	visible = true
	_place(0.0)
	update()
	return id

func is_playing(id: int) -> bool:
	return _current != null and _current["id"] == id

#the announce ends (cleaned up): the banner goes at once
func stop(id: int) -> void:
	if is_playing(id):
		_current = null
		visible = false

#what it shows: for tests
func get_texts() -> Array:
	return [_round.text, _phase.text] if _current else []

#
# the banner moving
#
func _process(_delta):
	if !_current:
		return
	var t = (OS.get_ticks_msec() - _current["start"]) / 1000.0
	if t >= BANNER_TIME:
		_current = null
		visible = false
		return
	_place(t)
	update()

var _offset := Vector2()
var _scale := 1.0
var _alpha := 1.0

func _place(t: float) -> void:
	var view = get_viewport().get_visible_rect().size
	var motion = _COMIC.banner_motion(t, TIMING, view.x, view.x * WIDTH_RATIO, CENTER.x)
	_offset = motion["offset"]
	_scale = motion["scale"]
	_alpha = motion["alpha"]
	_place_texts(view)

func _panel_rect(view: Vector2) -> Rect2:
	var size = Vector2(view.x * WIDTH_RATIO, view.y * HEIGHT_RATIO) * _scale
	var center = Vector2(view.x * CENTER.x, view.y * CENTER.y) + _offset
	return Rect2(center - size / 2, size)

#ROUND N over the phase, together in the middle of the panel
func _place_texts(view: Vector2) -> void:
	var r = _panel_rect(view)
	for label in [_round, _phase]:
		label.rect_size = Vector2()
		label.modulate.a = _alpha
		label.rect_scale = Vector2(_scale, _scale)
	var round_size = _round.get_combined_minimum_size() * _scale
	var phase_size = _phase.get_combined_minimum_size() * _scale
	#(Bangers' line boxes have room above and below the letters)
	var overlap = 10.0 * _scale
	var total = round_size.y + phase_size.y - overlap
	var middle = r.position + r.size / 2
	var top = middle.y - total / 2
	_round.rect_position = Vector2(middle.x - round_size.x / 2, top)
	_phase.rect_position = Vector2(middle.x - phase_size.x / 2, top + round_size.y - overlap)

func _draw() -> void:
	if !_current:
		return
	var view = get_viewport().get_visible_rect().size
	var villain = _current["villain"]
	_COMIC.draw_banner_panel(self, _panel_rect(view), {
		"ref": REF, "panel": PANEL, "shadow": SHADOW, "lines": LINES,
		"base": _COMIC.PAL_PHASE_VILLAIN if villain else _COMIC.PAL_PHASE_PLAYER,
		"light": _COMIC.PAL_PHASE_VILLAIN_LIGHT if villain else _COMIC.PAL_PHASE_PLAYER_LIGHT,
		"dot": _COMIC.PAL_SHADOW, "dot_alpha": 0.25,
		"line_width": 4.0, "outline_width": 8.0,
	}, _dot_texture(view), _alpha)

#the halftone dots of the reference drawing (found once), drawn once into a
#texture for the panel's size (at rest: the 1.025 peak stretches it)
func _dot_texture(view: Vector2) -> Texture:
	if !_dots:
		_dots = _COMIC.banner_halftone(PoolVector2Array(PANEL), REF, HALFTONE_STEP, 5.0)
	var size = Vector2(view.x * WIDTH_RATIO, view.y * HEIGHT_RATIO)
	return _COMIC.cached_dot_texture(_dot_textures, _dots, REF, size, HALFTONE_DOT)

#the translated text of a key, English while a translation file lacks it
static func _t(key: String, english: String) -> String:
	var text = TranslationServer.translate(key)
	return english if text == key else text
