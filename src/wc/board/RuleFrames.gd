# Guard and Crisis, seen at a glance (UI 3-9, redone in UI 3-10), the same
# way for every card (DESIGN_SYSTEM.md).
#
# - Crisis: a scheme with the crisis icon wears a small comic siren (a red
#   dome on a navy base, a light sweeping inside it, short rays left and
#   right taking turns), on its top edge, away from its name and threat.
# - Guard: no mark of its own. When a player chooses an attack target and
#   moves onto the villain that a Guard minion engaged with that player
#   protects, the minion dashes in front of the villain ("HA HA!" in a
#   speech bubble) and goes back: the minion must be dealt with first.
#
# While a player chooses a target (a targeting arrow), the targets Guard /
# Crisis keep out are dimmed (no icon, no text), and only then: a card
# missing from the arrow's valid targets (the engine's own list,
# SP.check_validity) because of Guard (SP.attack_guarded_status: the
# villain, for an attack by a player engaged with that Guard minion) or
# Crisis (SP.threat_removal_crisis: the main scheme, for a player card
# removing threat). Crisis also makes the sirens of the schemes giving it
# pop once (choosing starts, the cursor reaches the main scheme). A target
# kept out for another reason, an effect these rules don't restrict (damage
# that isn't an attack...), gets nothing.
#
# When a crisis scheme goes (thwarted, its keyword lost), its siren goes
# with a short pop (RELEASE_TIME, display only: nothing waits for it).
#
# Read from the engine only (card properties "guard", "cannot_guard",
# "scheme_crisis", the arrow's valid targets): no rule computed again. The
# Guard minion's dash is a picture of the card (the card itself stays where
# it is, in the game and for the mouse; it is hidden while its picture
# moves). Draws over the board, takes no input. Created by the
# NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const _COMIC = preload("res://src/wc/ComicTheme.gd")

#a target kept out: the card's brightness left (a black veil over it)
const LOCK_BRIGHTNESS := 0.55
#the siren: its width (fraction of the card's width, kept between
#SIREN_MIN / SIREN_MAX pixels), its sweep (seconds), its pop (size, seconds)
const SIREN_RATIO := 0.26
const SIREN_MIN := 56.0
const SIREN_MAX := 72.0
const SIREN_PERIOD := 1.35
#where along the card's top edge (fraction of its width, its middle)
const SIREN_ALONG := 0.68
const SIREN_POP := 1.18
const SIREN_POP_TIME := 0.35
#a siren going away
const RELEASE_TIME := 0.3
#the guard's dash (seconds): to the villain, overshoot, hold, back
const GUARD_GO := 0.25
const GUARD_SETTLE := 0.15
const GUARD_HOLD := 0.75
const GUARD_BACK := 0.35
const GUARD_SCALE := 1.08
const GUARD_TILT := 5.5
#how far the dash may go (fraction of the view's width), how much of the
#villain it covers (it stops in front of it, toward where it came from)
const GUARD_MAX_TRAVEL := 0.4
const GUARD_COVER := 0.55
const GUARD_OVERSHOOT := 0.08
#the dash again: only after this (seconds), and after the cursor left
const GUARD_COOLDOWN := 1.0
#the speech bubble: its pop (from, peak), its tilt (degrees)
const BUBBLE_FROM := 0.75
const BUBBLE_PEAK := 1.1
const BUBBLE_POP_TIME := 0.18
const BUBBLE_TILT := -6.0
const BUBBLE_FONT_SIZE := 34
#the cards' keywords are read this often (seconds); the marks follow the
#cards every frame
const SCAN_PERIOD := 0.15

var _time := 0.0
var _scan_left := 0.0
#{card: rect} shown now
var _crises := {}
#[{rect, start}]
var _releases := []
#[card] dimmed now, and the cards keeping them out
var _locked := []
var _locking := []
#a siren popping: {card: start}
var _siren_pops := {}
#(how many pops so far: for the tests)
var _siren_pop_count := 0
#the guard's dash: {guard, villain, start, from, texture}
var _act := {}
var _hovered_locked = null
var _last_act_start := -100.0
var _targeting_was := false
var _font: Font = null

func _init():
	name = "RuleFrames"
	#(windows pause the game: the marks still follow the board)
	pause_mode = Node.PAUSE_MODE_PROCESS

func _ready():
	var font = DynamicFont.new()
	font.font_data = load("res://fonts/korean/NanumGothic-Regular.ttf")
	font.size = BUBBLE_FONT_SIZE
	#(the regular weight drawn heavier: an outline of its own color)
	font.outline_size = 1
	font.outline_color = _COMIC.PAL_INK
	font.use_filter = true
	_font = font

func _process(delta: float) -> void:
	_time += delta
	if !gameData.is_game_started() or !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		_crises = {}
		_locked = []
		_locking = []
		_end_act()
		update()
		return
	_scan_left -= delta
	var crises = {}
	if _scan_left <= 0:
		_scan_left = SCAN_PERIOD
		for card in cfc.NMAP.board.get_all_cards():
			if !is_instance_valid(card) or !card.is_faceup or !card.is_visible_in_tree():
				continue
			if card.get_property("scheme_crisis", 0, true):
				crises[card] = Rect2()
	else:
		for card in _crises:
			if is_instance_valid(card) and card.is_visible_in_tree():
				crises[card] = Rect2()
	#(where they are now: the field scrolls, cards move)
	for card in crises.keys():
		crises[card] = _card_rect(card)
		if crises[card].size == Vector2():
			crises.erase(card)
	#a siren gone: released (where it was). Not one only hidden by another
	#field shown, nor scrolled away
	for card in _crises:
		if !crises.has(card) and _gone(card, "scheme_crisis"):
			_releases.append({"rect": _crises[card], "start": _time})
	_crises = crises
	for r in _releases.duplicate():
		if _time - r["start"] > RELEASE_TIME:
			_releases.erase(r)
	for card in _siren_pops.keys():
		if _time - _siren_pops[card] > SIREN_POP_TIME:
			_siren_pops.erase(card)
	_update_locks()
	_update_act()
	update()

static func _gone(card, keyword: String) -> bool:
	if !is_instance_valid(card) or !card.is_inside_tree() or !card.is_onboard():
		return true
	return !card.get_property(keyword, 0, true)

#
# the targets Guard / Crisis keep out of the targeting going on
#
func _targeting_arrow():
	for card in get_tree().get_nodes_in_group("cards"):
		if is_instance_valid(card):
			var arrow = card.get("targeting_arrow")
			if is_instance_valid(arrow) and arrow.get("is_targeting"):
				return arrow
	return null

func _update_locks() -> void:
	var old_locked = _locked
	_locked = []
	_locking = []
	var arrow = _targeting_arrow() if gameData.is_targeting_ongoing() else null
	if !arrow:
		_targeting_was = false
		return
	var owner_card = arrow.get("owner_object")
	var definition = arrow.get("targeting_script_definition")
	if !is_instance_valid(owner_card) or !(definition is Dictionary):
		return
	var script_name = str(definition.get("name", ""))
	var tags = definition.get("tags", [])
	var actor = owner_card.get_action_character() if owner_card.has_method("get_action_character") else null
	var valid = arrow.get("valid_targets")
	if !(valid is Array):
		return
	if script_name == "attack" or "attack" in tags:
		for villain in gameData.get_villains():
			if !is_instance_valid(villain) or villain in valid:
				continue
			var guard = SP.attack_guarded_status(villain, actor, owner_card).get("is_guarded", false)
			if guard:
				_locked.append(villain)
				if is_instance_valid(guard) and !(guard in _locking):
					_locking.append(guard)
	if script_name in ["thwart", "remove_threat"] or "thwart" in tags or "remove_threat" in tags:
		if owner_card.has_method("is_player_card") and owner_card.is_player_card():
			for scheme in gameData.get_main_schemes():
				if !is_instance_valid(scheme) or scheme in valid:
					continue
				var crisis_cards = SP.threat_removal_crisis(scheme, actor, tags)
				if crisis_cards:
					_locked.append(scheme)
					for c in crisis_cards:
						if !(c in _locking):
							_locking.append(c)
	#choosing starts with a main scheme kept out: its sirens pop
	if !_targeting_was:
		_targeting_was = true
		for c in _locking:
			if c.get_property("scheme_crisis", 0, true):
				_siren_pops[c] = _time
				_siren_pop_count += 1
	#(old_locked: the dim goes away at once when choosing ends)
	old_locked = null

#
# the guard's dash: the cursor reaches a villain kept out by Guard
#
func _locked_under_mouse():
	var mouse = get_global_mouse_position()
	for card in _locked:
		if is_instance_valid(card) and _card_rect(card).has_point(mouse):
			return card
	return null

func _update_act() -> void:
	var hovered = _locked_under_mouse()
	if hovered != _hovered_locked:
		_hovered_locked = hovered
		if hovered:
			if hovered.get_property("type_code", "") == "villain":
				_start_act(hovered)
			else:
				#(a main scheme kept out by crisis: its sirens pop)
				for c in _locking:
					if c.get_property("scheme_crisis", 0, true):
						_siren_pops[c] = _time
						_siren_pop_count += 1
	if _act.empty():
		return
	#choosing ended, the guard or the villain gone: the dash ends at once
	var guard = _act["guard"]
	if !gameData.is_targeting_ongoing() or !is_instance_valid(guard) or !guard.is_visible_in_tree() or !is_instance_valid(_act["villain"]):
		_end_act()
		return
	if _time - _act["start"] > GUARD_GO + GUARD_SETTLE + GUARD_HOLD + GUARD_BACK:
		_end_act()

func _start_act(villain) -> void:
	if !_act.empty() or _time - _last_act_start < GUARD_COOLDOWN:
		return
	#the Guard minion keeping this player's attack off this villain
	var arrow = _targeting_arrow()
	var owner_card = arrow.get("owner_object") if arrow else null
	if !is_instance_valid(owner_card):
		return
	var actor = owner_card.get_action_character() if owner_card.has_method("get_action_character") else null
	var guard = SP.attack_guarded_status(villain, actor, owner_card).get("is_guarded", false)
	if !is_instance_valid(guard) or !(guard is Node) or !guard.is_visible_in_tree():
		return
	var from = _card_rect(guard)
	if from.size == Vector2():
		return
	var texture = cfc.get_card_texture(guard, true)
	if !texture:
		return
	_last_act_start = _time
	_act = {"guard": guard, "villain": villain, "start": _time, "from": from, "texture": texture, "modulate": guard.modulate}
	#(the card itself hidden while its picture moves: not two of it)
	guard.modulate.a = 0.0

func _end_act() -> void:
	if _act.empty():
		return
	var guard = _act["guard"]
	if is_instance_valid(guard):
		guard.modulate.a = _act["modulate"].a
	_act = {}

#
# drawing
#
#the card as seen on the screen (its Control's transform: a landscape card
#is turned by its Control)
static func _card_rect(card) -> Rect2:
	var control = card.get_node_or_null("Control")
	if !control or !card.is_inside_tree():
		return Rect2()
	var xform = control.get_global_transform_with_canvas()
	var points = [Vector2(), Vector2(control.rect_size.x, 0), control.rect_size, Vector2(0, control.rect_size.y)]
	var min_p = xform.xform(points[0])
	var max_p = min_p
	for p in points:
		var q = xform.xform(p)
		min_p = Vector2(min(min_p.x, q.x), min(min_p.y, q.y))
		max_p = Vector2(max(max_p.x, q.x), max(max_p.y, q.y))
	var rect = Rect2(min_p, max_p - min_p)
	if rect.size.x < 4 or !card.get_viewport().get_visible_rect().intersects(rect):
		return Rect2()
	return rect

func _draw() -> void:
	#targets kept out: dimmed
	for card in _locked:
		if is_instance_valid(card):
			var r = _card_rect(card)
			if r.size != Vector2():
				draw_rect(r, Color(0, 0, 0, 1.0 - LOCK_BRIGHTNESS), true)
	for card in _crises:
		var pop = 0.0
		if _siren_pops.has(card):
			pop = sin(PI * clamp((_time - _siren_pops[card]) / SIREN_POP_TIME, 0.0, 1.0))
		_draw_siren(_crises[card], 1.0 + (SIREN_POP - 1.0) * pop, 1.0, pop)
	for r in _releases:
		var k = clamp((_time - r["start"]) / RELEASE_TIME, 0.0, 1.0)
		_draw_siren(r["rect"], 1.0 + 0.4 * k, 1.0 - k, 0.0)
	if !_act.empty():
		_draw_act()

#
# the siren (DESIGN_SYSTEM.md: an 80 x 64 drawing, its dome, base, light
# and rays), on the card's top edge, right of its middle (its name at the
#left, its threat at the right corner)
#
func _siren_place(card_rect: Rect2) -> Array:
	var w = clamp(card_rect.size.x * SIREN_RATIO, SIREN_MIN, SIREN_MAX)
	var s = w / 80.0
	#its base sits on the card's top edge
	var origin = Vector2(card_rect.position.x + card_rect.size.x * SIREN_ALONG - 40 * s, card_rect.position.y - 50 * s)
	origin.y = max(origin.y, 2)
	return [origin, s]

func _draw_siren(card_rect: Rect2, scale_k: float, alpha: float, boost: float) -> void:
	var place = _siren_place(card_rect)
	var s = place[1] * scale_k
	#(scaled around its base's middle)
	var anchor = place[0] + Vector2(40, 54) * place[1]
	var o = anchor - Vector2(40, 54) * s
	var ink = Color(_COMIC.PAL_INK.r, _COMIC.PAL_INK.g, _COMIC.PAL_INK.b, alpha)
	#the light sweeping: -1 (left) .. 1 (right)
	var sweep = sin(TAU * _time / SIREN_PERIOD)
	#rays, left and right taking turns (stronger when it pops)
	var left = clamp(0.35 + 0.65 * max(-sweep, 0.0) + boost, 0.0, 1.0)
	var right = clamp(0.35 + 0.65 * max(sweep, 0.0) + boost, 0.0, 1.0)
	var ray = _COMIC.PAL_SIREN
	var ray_w = 4.0 * s
	for seg in [[Vector2(9, 17), Vector2(2, 11), left], [Vector2(10, 30), Vector2(2, 30), left],
			[Vector2(70, 17), Vector2(78, 11), right], [Vector2(70, 30), Vector2(78, 30), right]]:
		var a = seg[2] * alpha
		var stretch = 1.0 + 0.5 * boost
		var p0 = o + seg[0] * s
		var p1 = p0 + (seg[1] - seg[0]) * s * stretch
		draw_line(p0, p1, Color(ray.r, ray.g, ray.b, a), ray_w, true)
	#hard shadow, the dome (a horizontal gradient: dark, red, light, red)
	var dome = PoolVector2Array()
	dome.append(o + Vector2(21, 44) * s)
	dome.append(o + Vector2(21, 26) * s)
	for i in range(1, 16):
		var t = float(i) / 16.0
		var angle = PI + PI * t
		dome.append(o + (Vector2(40, 26) + Vector2(cos(angle) * 19, sin(angle) * 21)) * s)
	dome.append(o + Vector2(59, 26) * s)
	dome.append(o + Vector2(59, 44) * s)
	var shadow = PoolVector2Array()
	for p in dome:
		shadow.append(p + Vector2(3, 3) * s)
	draw_colored_polygon(shadow, Color(_COMIC.PAL_SHADOW.r, _COMIC.PAL_SHADOW.g, _COMIC.PAL_SHADOW.b, 0.8 * alpha))
	var colors = PoolColorArray()
	for p in dome:
		var x = (p.x - o.x) / s
		colors.append(_dome_color((x - 21.0) / 38.0, alpha))
	draw_polygon(dome, colors)
	#the light inside, moving with the sweep
	var light = _COMIC.PAL_SIREN_GLOW
	var lc = o + Vector2(40 + 9 * sweep, 27) * s
	var light_pts = PoolVector2Array()
	for i in 20:
		var angle = TAU * i / 20.0
		light_pts.append(lc + Vector2(cos(angle) * 5 * s, sin(angle) * 12 * s))
	draw_colored_polygon(light_pts, Color(light.r, light.g, light.b, alpha))
	var outline = dome
	outline.append(dome[0])
	draw_polyline(outline, ink, 3.0 * s, true)
	#the base
	var base = Rect2(o + Vector2(17, 43) * s, Vector2(46, 11) * s)
	draw_rect(Rect2(base.position + Vector2(3, 3) * s, base.size), Color(_COMIC.PAL_SHADOW.r, _COMIC.PAL_SHADOW.g, _COMIC.PAL_SHADOW.b, 0.8 * alpha), true)
	draw_rect(base, Color(_COMIC.PAL_SIREN_BASE.r, _COMIC.PAL_SIREN_BASE.g, _COMIC.PAL_SIREN_BASE.b, alpha), true)
	draw_rect(base, ink, false, 3.0 * s)

#the dome's gradient (the reference drawing's 4 stops)
static func _dome_color(t: float, alpha: float) -> Color:
	t = clamp(t, 0.0, 1.0)
	var stops = [[0.0, _COMIC.PAL_SIREN_DARK], [0.45, _COMIC.PAL_SIREN], [0.65, _COMIC.PAL_SIREN_LIGHT], [1.0, Color("A71E32")]]
	for i in stops.size() - 1:
		if t <= stops[i + 1][0]:
			var k = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
			var c = stops[i][1].linear_interpolate(stops[i + 1][1], k)
			return Color(c.r, c.g, c.b, alpha)
	var last = stops[stops.size() - 1][1]
	return Color(last.r, last.g, last.b, alpha)

#
# the guard's dash and its speech bubble
#
func _draw_act() -> void:
	var t = _time - _act["start"]
	var from: Rect2 = _act["from"]
	var villain = _card_rect(_act["villain"])
	if villain.size == Vector2():
		return
	var from_c = from.position + from.size / 2
	var villain_c = villain.position + villain.size / 2
	var dir = (from_c - villain_c).normalized()
	#in front of the villain, toward where it came from
	var to_c = villain_c + dir * villain.size.y * (1.0 - GUARD_COVER)
	var view = get_viewport().get_visible_rect().size
	var travel = to_c - from_c
	if travel.length() > view.x * GUARD_MAX_TRAVEL:
		to_c = from_c + travel.normalized() * view.x * GUARD_MAX_TRAVEL
	var over_c = to_c + (to_c - from_c) * GUARD_OVERSHOOT
	var center: Vector2
	var k_scale := 1.0
	var tilt_k := 0.0
	if t < GUARD_GO:
		var k = 1.0 - pow(1.0 - t / GUARD_GO, 3)
		center = from_c.linear_interpolate(over_c, k)
		k_scale = k
		tilt_k = k
	elif t < GUARD_GO + GUARD_SETTLE:
		var k = (t - GUARD_GO) / GUARD_SETTLE
		k = k * k * (3 - 2 * k)
		center = over_c.linear_interpolate(to_c, k)
		k_scale = 1.0
		tilt_k = 1.0 - 0.5 * k
	elif t < GUARD_GO + GUARD_SETTLE + GUARD_HOLD:
		center = to_c
		k_scale = 1.0
		tilt_k = 0.5
	else:
		var k = clamp((t - GUARD_GO - GUARD_SETTLE - GUARD_HOLD) / GUARD_BACK, 0.0, 1.0)
		k = k * k * (3 - 2 * k)
		center = to_c.linear_interpolate(from_c, k)
		k_scale = 1.0 - k
		tilt_k = 0.5 * (1.0 - k)
	var size = from.size * (1.0 + (GUARD_SCALE - 1.0) * k_scale)
	#leaning into its move
	var tilt = deg2rad(GUARD_TILT) * tilt_k * (1.0 if (to_c.x - from_c.x) >= 0 else -1.0)
	draw_set_transform(center, tilt, Vector2(1, 1))
	var rect = Rect2(-size / 2, size)
	draw_rect(Rect2(rect.position + Vector2(4, 4), rect.size), Color(_COMIC.PAL_SHADOW.r, _COMIC.PAL_SHADOW.g, _COMIC.PAL_SHADOW.b, 0.75), true)
	draw_texture_rect(_act["texture"], rect, false)
	draw_set_transform(Vector2(), 0, Vector2(1, 1))
	#the bubble, while it stands in front of the villain
	var bubble_start = GUARD_GO + GUARD_SETTLE * 0.5
	var bubble_end = GUARD_GO + GUARD_SETTLE + GUARD_HOLD + GUARD_BACK * 0.4
	if t >= bubble_start and t <= bubble_end:
		var bt = t - bubble_start
		var pop = 1.0
		if bt < BUBBLE_POP_TIME:
			pop = lerp(BUBBLE_FROM, BUBBLE_PEAK, bt / BUBBLE_POP_TIME)
		elif bt < BUBBLE_POP_TIME * 2:
			pop = lerp(BUBBLE_PEAK, 1.0, (bt - BUBBLE_POP_TIME) / BUBBLE_POP_TIME)
		var fade = clamp((bubble_end - t) / 0.12, 0.0, 1.0)
		_draw_bubble(center + Vector2(size.x * 0.18, -size.y * 0.5), pop, fade)

func _draw_bubble(tail_tip: Vector2, scale_k: float, alpha: float) -> void:
	var text = tr("HA HA!")
	var text_size = _font.get_string_size(text) if _font else Vector2(60, 30)
	var half = Vector2(text_size.x * 0.5 + 22, text_size.y * 0.5 + 14) * scale_k
	var c = tail_tip + Vector2(half.x * 0.35, -half.y - 16 * scale_k)
	draw_set_transform(c, deg2rad(BUBBLE_TILT), Vector2(1, 1))
	var tip = tail_tip - c
	var pts = PoolVector2Array()
	#a slightly lumpy oval
	for i in 28:
		var angle = TAU * i / 28.0
		var wobble = 1.0 + 0.04 * sin(angle * 5.0)
		pts.append(Vector2(cos(angle) * half.x, sin(angle) * half.y) * wobble)
	#its tail, toward the card
	var tail = PoolVector2Array([Vector2(-half.x * 0.12, half.y * 0.8), tip.rotated(-deg2rad(BUBBLE_TILT)), Vector2(half.x * 0.22, half.y * 0.75)])
	var bubble = Color(_COMIC.PAL_BUBBLE.r, _COMIC.PAL_BUBBLE.g, _COMIC.PAL_BUBBLE.b, alpha)
	var ink = Color(_COMIC.PAL_INK.r, _COMIC.PAL_INK.g, _COMIC.PAL_INK.b, alpha)
	var shade = Color(_COMIC.PAL_SHADOW.r, _COMIC.PAL_SHADOW.g, _COMIC.PAL_SHADOW.b, 0.85 * alpha)
	var shadow_pts = PoolVector2Array()
	for p in pts:
		shadow_pts.append(p + Vector2(3.5, 3.5))
	draw_colored_polygon(shadow_pts, shade)
	var tail_shadow = PoolVector2Array()
	for p in tail:
		tail_shadow.append(p + Vector2(3.5, 3.5))
	draw_colored_polygon(tail_shadow, shade)
	draw_colored_polygon(tail, bubble)
	draw_polyline(PoolVector2Array([tail[0], tail[1], tail[2]]), ink, 4.0, true)
	draw_colored_polygon(pts, bubble)
	var outline = pts
	outline.append(pts[0])
	#(the tail's base hidden under the oval's outline gap)
	draw_polyline(outline, ink, 4.0, true)
	if _font:
		var font_scale = scale_k
		draw_set_transform(c, deg2rad(BUBBLE_TILT), Vector2(font_scale, font_scale))
		draw_string(_font, Vector2(-text_size.x / 2, text_size.y * 0.32), text, ink)
	draw_set_transform(Vector2(), 0, Vector2(1, 1))
