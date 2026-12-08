# The villain's attack / scheme, as a big comic banner (UI 3-10,
# DESIGN_SYSTEM.md): a tilted panel crossing the screen, "VILLAIN ATTACK"
# over "Klaw attacks Spider-Man!" (red), "VILLAIN SCHEME" over "Klaw
# schemes!" (purple).
#
# Shown once per activation of a villain (not a minion), as it is about to
# happen: the Announcer starts it on the stack event "enemy_would_attack" /
# "enemy_would_scheme" of a villain (the activation that wasn't stopped
# before: stunned / confused end it earlier) as a blocking announce, the
# same waiting the revealed cards use: the stack goes on once the banner is
# gone (BANNER_TIME), with AUTO ON or OFF, without a click. Then come the
# interrupts (Spider-Sense...), the boosts, the attack. Local display only.
#
# The panel: the reference drawing (1000 x 240) scaled to the screen: hard
# shadow, ink outline, halftone dots, two light accent lines; behind it,
# speed lines toward the middle (attack) or soft rings (scheme). The texts:
# the title in the comic display font (Bangers), the sentence in the
# Korean font (NanumGothic), both from the translations; the names from the
# cards. Takes no input.
#
# Created by the NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const _COMIC = preload("res://src/wc/ComicTheme.gd")

#its size (fractions of the view), its center
const WIDTH_RATIO := 0.56
const HEIGHT_RATIO := 0.17
const CENTER := Vector2(0.5, 0.42)
#its timeline (seconds): in from the left, settle, hold, out to the right
const IN_TIME := 0.20
const SETTLE_TIME := 0.15
const HOLD_TIME := 1.35
const OUT_TIME := 0.30
const BANNER_TIME := IN_TIME + SETTLE_TIME + HOLD_TIME + OUT_TIME
#past its place when it arrives (fraction of the view's width), its size then
const OVERSHOOT := 0.02
const PEAK_SCALE := 1.035
#the view behind it, a little darker (alpha)
const DIM := 0.18
#the reference drawing's size
const REF := Vector2(1000, 240)
const TITLE_SIZE := 40
const BODY_SIZE := 46
const HALFTONE_STEP := 18.0
const HALFTONE_DOT := 3.0
#the reference drawing's panel, its shadow, its two accent lines
const PANEL := [Vector2(43, 24), Vector2(969, 0), Vector2(925, 198), Vector2(0, 222)]
const SHADOW := [Vector2(58, 40), Vector2(984, 16), Vector2(940, 214), Vector2(15, 238)]
const LINES := [[Vector2(55, 39), Vector2(950, 16)], [Vector2(20, 205), Vector2(912, 182)]]
const TIMING := {"in": IN_TIME, "settle": SETTLE_TIME, "hold": HOLD_TIME, "out": OUT_TIME, "overshoot": OVERSHOOT, "peak_scale": PEAK_SCALE}

var _current = null
var _next_id := 1
var _title: Label
var _body: Label

func _init():
	name = "VillainBanner"
	#(windows pause the game: it still ends)
	pause_mode = Node.PAUSE_MODE_PROCESS
	visible = false

func _ready():
	_title = Label.new()
	_title.align = Label.ALIGN_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_font = DynamicFont.new()
	title_font.font_data = load("res://fonts/Bangers-Regular.ttf")
	title_font.size = TITLE_SIZE
	title_font.extra_spacing_char = 3
	title_font.use_filter = true
	_title.add_font_override("font", title_font)
	add_child(_title)
	_body = Label.new()
	_body.align = Label.ALIGN_CENTER
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body_font = DynamicFont.new()
	body_font.font_data = load("res://fonts/korean/NanumGothic-Regular.ttf")
	body_font.size = BODY_SIZE
	#(the regular weight drawn heavier: an outline of its own color)
	body_font.outline_size = 1
	body_font.outline_color = _COMIC.PAL_IVORY_TEXT
	body_font.use_filter = true
	_body.add_font_override("font", body_font)
	_body.add_color_override("font_color", _COMIC.PAL_IVORY_TEXT)
	_body.add_color_override("font_color_shadow", _COMIC.PAL_SHADOW)
	_body.add_constant_override("shadow_offset_x", 3)
	_body.add_constant_override("shadow_offset_y", 3)
	add_child(_body)
	#(the halftone texture made now, not when the first banner shows)
	_dot_texture(get_viewport().get_visible_rect().size)

#
# requests (Announcer)
#
#a villain about to attack (target: the card attacked) or scheme. Returns
#the banner's id
func play(villain, action: String, target = null) -> int:
	var id = _next_id
	_next_id += 1
	var attack = action == "attack"
	_title.text = tr("VILLAIN ATTACK") if attack else tr("VILLAIN SCHEME")
	_title.add_color_override("font_color", _COMIC.PAL_ATTACK_TITLE if attack else _COMIC.PAL_SCHEME_TITLE)
	_body.text = sentence(villain, action, target)
	_current = {"id": id, "attack": attack, "start": OS.get_ticks_msec()}
	visible = true
	_place(0.0)
	return id

func is_playing(id: int) -> bool:
	return _current != null and _current["id"] == id

#the announce ends (cleaned up): the banner goes at once
func stop(id: int) -> void:
	if is_playing(id):
		_current = null
		visible = false

#"Klaw attacks Spider-Man!" / "Klaw schemes!", in the current language,
#with the Korean particles that fit each name
func sentence(villain, action: String, target = null) -> String:
	var who = _name(villain)
	if action == "attack":
		var text = tr("{attacker} attacks {target}!")
		var whom = _name(target) if is_instance_valid(target) else ""
		return text.replace("{attacker}", who).replace("{i_ga}", josa(who, "이", "가")).replace("{target}", whom).replace("{eul_reul}", josa(whom, "을", "를"))
	return tr("{villain} schemes!").replace("{villain}", who).replace("{i_ga}", josa(who, "이", "가"))

static func _name(card) -> String:
	if !is_instance_valid(card):
		return ""
	var name = card.get_property("shortname", "") if card.get_property("shortname", "") else card.canonical_name
	return str(name).split(" - ")[0]

#the Korean particle after a name: with a final consonant (a Hangul
#syllable's, or how an English name ends when read: -l, -m, -n, -ng) the
#first form, otherwise the second
static func josa(word: String, with_final: String, without_final: String) -> String:
	var w = word.strip_edges()
	if w == "":
		return without_final
	var code = w.ord_at(w.length() - 1)
	if code >= 0xAC00 and code <= 0xD7A3:
		return with_final if (code - 0xAC00) % 28 != 0 else without_final
	var lower = w.to_lower()
	#(trailing punctuation, digits: the last letter)
	var i = lower.length() - 1
	while i > 0 and !(lower[i] >= "a" and lower[i] <= "z"):
		i -= 1
	var last = lower[i]
	if last in ["l", "m", "n"]:
		return with_final
	return without_final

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
var _t := 0.0

#where it is at time t: from the left (fast, slowing down) past its place,
#back to it, held, out to the right (speeding up) (ComicTheme.banner_motion)
func _place(t: float) -> void:
	_t = t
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


func _place_texts(view: Vector2) -> void:
	var r = _panel_rect(view)
	var sx = r.size.x / REF.x
	for label in [_title, _body]:
		label.rect_size = Vector2()
		label.modulate.a = _alpha
		label.rect_scale = Vector2(_scale, _scale)
	#(fit: a long name makes the sentence smaller, never cut)
	var room = r.size.x * 0.84
	var body_w = _body.get_combined_minimum_size().x
	var fit = min(1.0, room / max(body_w, 1.0))
	_body.rect_scale = Vector2(fit, fit) * _scale
	var title_size = _title.get_combined_minimum_size()
	var body_size = _body.get_combined_minimum_size() * _body.rect_scale.x
	var middle = r.position + r.size / 2
	#(the panel leans: its middle line goes up toward the right)
	_title.rect_position = Vector2(middle.x - title_size.x * _scale / 2, middle.y - r.size.y * 0.33)
	_body.rect_position = Vector2(middle.x - body_size.x / 2, middle.y - r.size.y * 0.02)

func _draw() -> void:
	if !_current:
		return
	var view = get_viewport().get_visible_rect().size
	var r = _panel_rect(view)
	var attack = _current["attack"]
	var base = _COMIC.PAL_ATTACK if attack else _COMIC.PAL_SCHEME
	var light = _COMIC.PAL_ATTACK_LIGHT if attack else _COMIC.PAL_SCHEME_LIGHT
	var dot = Color("321526") if attack else Color("221437")
	var a = _alpha
	#the view a little darker behind it
	draw_rect(Rect2(Vector2(), view), Color(0, 0, 0, DIM * a), true)
	var middle = Vector2(view.x * CENTER.x, view.y * CENTER.y)
	if attack:
		_draw_speed_lines(middle, view, a)
	else:
		_draw_rings(middle, view, a)
	#the panel: shadow, halftone dots, accent lines, outline (ComicTheme)
	_COMIC.draw_banner_panel(self, r, {
		"ref": REF, "panel": PANEL, "shadow": SHADOW, "lines": LINES,
		"base": base, "light": light, "dot": dot, "dot_alpha": 0.32,
		"line_width": 4.0, "outline_width": 8.0,
	}, _dot_texture(view), a)

#the dots of the reference drawing's halftone pattern inside its panel
#(found once in the drawing's space)
var _dots := []
func _halftone() -> Array:
	if !_dots:
		_dots = _COMIC.banner_halftone(PoolVector2Array(PANEL), REF, HALFTONE_STEP, 5.0)
	return _dots

#those dots drawn once into a texture for the panel's size at rest
#(ComicTheme.banner_dot_texture: one draw call instead of one per dot)
var _dot_textures := {}
func _dot_texture(view: Vector2) -> Texture:
	var size = Vector2(view.x * WIDTH_RATIO, view.y * HEIGHT_RATIO)
	return _COMIC.cached_dot_texture(_dot_textures, _halftone(), REF, size, HALFTONE_DOT)

#attack: short lines toward the middle, strong as it arrives, fading
func _draw_speed_lines(middle: Vector2, view: Vector2, a: float) -> void:
	var k = clamp(1.0 - (_t - IN_TIME) / (SETTLE_TIME + HOLD_TIME), 0.25, 1.0)
	var c = _COMIC.PAL_ATTACK_LIGHT
	for i in 28:
		var angle = TAU * i / 28.0 + 0.11 * (i % 3)
		var dir = Vector2(cos(angle), sin(angle))
		var inner = middle + dir * view.y * (0.34 + 0.06 * (i % 4))
		var outer = inner + dir * view.y * (0.16 + 0.05 * (i % 3))
		draw_line(outer, inner, Color(c.r, c.g, c.b, 0.35 * k * a), 3.0 + 2.0 * (i % 2), true)

#scheme: soft rings spreading behind it
func _draw_rings(middle: Vector2, view: Vector2, a: float) -> void:
	var c = _COMIC.PAL_SCHEME_LIGHT
	for i in 4:
		var phase = fmod(_t * 0.6 + i * 0.25, 1.0)
		var radius = view.y * (0.15 + 0.45 * phase)
		draw_arc(middle, radius, 0, TAU, 64, Color(c.r, c.g, c.b, 0.28 * (1.0 - phase) * a), 4.0, true)
