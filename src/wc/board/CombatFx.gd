# Short combat effects, drawn from the game's own events (display only):
#
# - an enemy's activation: its card and its target (or the defender, once
#   one is chosen) outlined, a short line between them, and a short text
#   ("Rhino -> Spider-Man: attack", "Rhino: scheme", "Spider-Man defends")
# - damage (a damage token added to a character): the attacker (when it is
#   an attack) lunges towards the card hit, the card flashes red and
#   shakes, "-3" rises above it
# - while an enemy's attack goes on (from its activation until the attack
#   is resolved or cancelled: the enemy's activity script), red chevrons
#   flow from the attacker to the card it attacks: its defender once one is
#   declared (GameData.get_attack_defender), else the hero attacked
# - a defence (the engine's defender, hero or ally): a shield over the
#   defender, once per attack. An attack defended and fully stopped (no
#   damage, no toughness used): a shield impact, "Blocked"; damage taken
#   through a defence (DEF): the shield impact with the hit
# - a character defeated (ally, minion): its picture, taken when the
#   lethal damage is put, is hit ("-N") then flies to its discard pile (the
#   card itself goes there at once, as the game does: only hidden while its
#   picture stands in for it)
# - healing (damage tokens removed): a green flash, "+2"
# - threat added to a scheme by a scheming enemy: a purple spark from the
#   enemy to the scheme, "+2"; threat removed (thwart): a blue spark from
#   the thwarter, "-1"
# - statuses used up: stunned (the attack is cancelled), confused (the
#   scheme / thwart is cancelled), tough (the damage is prevented): the
#   status picture pops over the card with a short text
#
# Everything is started by what the game already does (token changes, the
# stack's scripts, GameData.display_enemy_action) and changes nothing in
# the game: no card moves (the lunge and the shake move the card's picture
# only, its place on the board is unchanged), nothing waits for it. A card
# not shown (another player's field) gets its effect once it is shown, if
# that happens soon, else none.
#
# Created with the board's NotificationLayer. Local to this client.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const LUNGE_TIME := 0.16
const LUNGE_BACK_TIME := 0.14
const LUNGE_DISTANCE := 40.0
const HIT_TIME := 0.3
const SHAKE := 5.0
const FLOAT_TIME := 0.8
const FLOAT_RISE := 46.0
const SPARK_TIME := 0.3
const PENDING_WAIT := 1.2
const INTENT_LINE_TIME := 0.45
#attack flow: one chevron every FLOW_SPACING px, each one goes from the
#attacker to its target in FLOW_PERIOD... per FLOW_SPACING (speed)
const FLOW_PERIOD := 0.65
const FLOW_SPACING := 64.0
const FLOW_SIZE := 13.0
const FLOW_WIDTH := 4.0
#defence shield
const SHIELD_TIME := 0.35
const SHIELD_SIZE := 46.0
const IMPACT_TIME := 0.3
#a defeated character's picture: hit, then to its discard pile
const DEFEAT_HOLD := 0.45
const DEFEAT_FLY_TIME := 0.35
const RED := Color("ff4040")
const GREEN := Color("5dde7a")
const PURPLE := Color("c77dff")
const BLUE := Color("6fb7ff")
const GOLD := Color("ffd23f")
const StatusIcon = preload("res://src/wc/StatusTokenIcon.gd")

#the actor of a coming change (from the stack): {card: {"by": card, "kind", "at"}}
var _actors := {}
#effects waiting for their card to be shown: [{card, func, args, until}]
var _pending := []
var _floats := []
var _sparks := []
var _flashes := {}
var _intent := {}
var _intent_line_until := 0
var _text: Label
var _text_until := 0
var _stack_hooked := false
#the attack going on: {enemy, defender, shield_shown, damaged, tough}
var _attack := {}
#shields shown: [{card, start, impact}]
var _shields := []
#pictures of defeated cards: [TextureRect]
var _ghosts := []

func _init():
	name = "CombatFx"
	z_index = 50
	#windows pause the game: its effects still end (a hit flash faded out),
	#not frozen on the screen while a window is open (display only)
	pause_mode = Node.PAUSE_MODE_PROCESS
	_text = Label.new()
	_text.visible = false
	_text.align = Label.ALIGN_CENTER
	#(the comic look: ComicTheme)
	_text.add_stylebox_override("normal", preload("res://src/wc/ComicTheme.gd").caption_box(GOLD, Vector2(16, 4)))
	_text.add_color_override("font_color", GOLD)
	add_child(_text)

func _ready():
	_text.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 26))
	# warning-ignore:return_value_discarded
	scripting_bus.connect("card_token_modified", self, "_on_token_modified")

func _hook_stack() -> void:
	if _stack_hooked or !gameData.theStack:
		return
	_stack_hooked = true
	gameData.theStack.connect("script_added_to_stack", self, "_on_script_added")

#who is about to damage / thwart what (the stack's scripts)
func _on_script_added(script) -> void:
	if !script or !script.has_method("get_tasks"):
		return
	for task in script.get_tasks():
		var name = task.script_name
		if !(name in ["receive_damage", "thwart", "remove_threat"]):
			continue
		var owner = task.owner
		if !is_instance_valid(owner):
			continue
		var actor = owner
		#an event card's attack / thwart: the hero who plays it
		if !(owner.get_property("type_code", "") in CFConst.CHARACTER_CARD_TYPES):
			var hero = owner.get_controller_hero_card() if owner.has_method("get_controller_hero_card") else null
			if is_instance_valid(hero):
				actor = hero
		var is_attack = task.has_method("has_tag") and (task.has_tag("attack") or ("attack" in task.get_property(SP.KEY_TAGS, [])))
		for subject in task.subjects:
			if is_instance_valid(subject) and subject != actor:
				_actors[subject] = {"by": actor, "kind": "attack" if is_attack else name, "at": OS.get_ticks_msec()}

func _actor_for(card, kind: String):
	var entry = _actors.get(card)
	if entry and OS.get_ticks_msec() - entry["at"] < 8000 and is_instance_valid(entry["by"]):
		if kind == "damage" and entry["kind"] in ["attack", "receive_damage"]:
			return entry
		if kind == "thwart" and entry["kind"] in ["thwart", "remove_threat"]:
			return entry
	#the enemy activating now
	var info = gameData.get("display_enemy_action")
	if kind == "damage" and info and is_instance_valid(info.get("enemy")) and info["enemy"].get("activity_script") and info.get("action") == "attack":
		return {"by": info["enemy"], "kind": "attack"}
	return null

#
# token changes
#
func _on_token_modified(card, details: Dictionary) -> void:
	if !is_instance_valid(card) or card.get_parent() != cfc.NMAP.get("board"):
		return
	var token = str(details.get(SP.TRIGGER_TOKEN_NAME, ""))
	var before = int(details.get(SP.TRIGGER_PREV_COUNT, 0))
	var after = int(details.get(SP.TRIGGER_NEW_COUNT, 0))
	var delta = after - before
	if !delta:
		return
	match token:
		"damage":
			if !(card.get_property("type_code", "") in CFConst.CHARACTER_CARD_TYPES):
				return
			if delta > 0:
				var actor = _actor_for(card, "damage")
				_actors.erase(card)
				var attacker = actor["by"] if actor and actor.get("kind") == "attack" else null
				var through_defence = false
				if !_attack.empty() and card == _attack.get("defender"):
					_attack["damaged"] = true
					through_defence = card.get_property("defense", 0, true) > 0 and card.get_property("type_code", "") in ["hero"]
				#defeated (ally, minion): its picture now, the card leaves
				if _is_defeated(card, after) and _on_screen(card):
					_defeat_fx(card, delta, attacker)
				else:
					_when_shown(card, "_damage_fx", [card, delta, attacker, through_defence])
			else:
				_when_shown(card, "_heal_fx", [card, -delta])
		"threat":
			if delta > 0:
				var info = gameData.get("display_enemy_action")
				var by = null
				if info and info.get("action") == "scheme" and is_instance_valid(info.get("enemy")) and info["enemy"].get("activity_script"):
					by = info["enemy"]
				_when_shown(card, "_threat_fx", [card, delta, by, PURPLE])
			else:
				var actor = _actor_for(card, "thwart")
				_actors.erase(card)
				_when_shown(card, "_threat_fx", [card, delta, actor["by"] if actor else null, BLUE])
		"stunned", "confused", "tough":
			if token == "tough" and delta < 0 and !_attack.empty() and card == _attack.get("defender"):
				_attack["tough"] = true
			if delta < 0 and after == 0:
				_when_shown(card, "_status_fx", [card, token])

#an effect on a card once the card is shown in place (another player's
#field: when the field is shown, soon), else dropped
func _when_shown(card, method: String, args: Array) -> void:
	_pending.append({"card": card, "method": method, "args": args, "until": OS.get_ticks_msec() + int(PENDING_WAIT * 1000)})

static func _on_screen(card) -> bool:
	if !is_instance_valid(card) or !card.is_inside_tree() or !card.is_visible_in_tree():
		return false
	if card.state != card.CardState.ON_PLAY_BOARD and card.state != card.CardState.FOCUSED_ON_BOARD:
		return false
	return Rect2(0, 0, 1920, 1080).has_point(_center(card))

static func card_rect(card) -> Rect2:
	var control = card.get_node("Control")
	var t = control.get_global_transform_with_canvas()
	return Rect2(t.origin, t.basis_xform(control.rect_size)).abs()

static func _center(card) -> Vector2:
	var r = card_rect(card)
	return r.position + r.size / 2

#
# the effects
#
func _damage_fx(card, amount: int, attacker, through_defence := false) -> void:
	if is_instance_valid(attacker) and _on_screen(attacker) and attacker != card:
		_lunge(attacker, _center(card))
		yield(get_tree().create_timer(LUNGE_TIME), "timeout")
	if !is_instance_valid(card):
		return
	if through_defence:
		_shield(card, true)
	_hit(card, RED, true)
	_float_text(card, "-" + str(amount), RED)

static func _is_defeated(card, damage: int) -> bool:
	if !(card.get_property("type_code", "") in ["ally", "minion"]):
		return false
	var health = card.get_property("health", 0, true)
	return health != null and health > 0 and damage >= health

#a character defeated: its picture (taken now, as shown) is hit, then goes
#to its discard pile. The card itself goes there as the game does: hidden
#(display only) while its picture stands in for it
func _defeat_fx(card, amount: int, attacker) -> void:
	var r = card_rect(card)
	var ghost = _picture_of(r)
	if !ghost:
		_when_shown(card, "_damage_fx", [card, amount, attacker, false])
		return
	add_child(ghost)
	_ghosts.append(ghost)
	var was_alpha = card.modulate.a
	card.modulate.a = 0.0
	if is_instance_valid(attacker) and _on_screen(attacker) and attacker != card:
		_lunge(attacker, r.position + r.size / 2)
		yield(get_tree().create_timer(LUNGE_TIME), "timeout")
	#hit: a red flash and shakes, "-N"
	var flash = ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(RED.r, RED.g, RED.b, 0.45)
	flash.rect_size = r.size
	ghost.add_child(flash)
	_float_text_at(r, "-" + str(amount), RED)
	for step in [Vector2(SHAKE, 0), Vector2(-SHAKE, 0), Vector2(SHAKE * 0.5, 0), Vector2()]:
		ghost.rect_position = r.position + step
		yield(get_tree().create_timer(HIT_TIME / 4), "timeout")
	flash.queue_free()
	yield(get_tree().create_timer(max(DEFEAT_HOLD - HIT_TIME, 0.05)), "timeout")
	#to the pile the card went to
	var to = Rect2(r.position + r.size / 2, Vector2(1, 1))
	if is_instance_valid(card) and card.get_parent() is Pile and card.get_parent().has_node("Control"):
		to = _node_rect(card.get_parent().get_node("Control"))
	var tween = Tween.new()
	add_child(tween)
	var end_scale = Vector2(to.size.x / max(r.size.x, 1), to.size.y / max(r.size.y, 1))
	tween.interpolate_property(ghost, "rect_position", r.position, to.position, DEFEAT_FLY_TIME, Tween.TRANS_QUAD, Tween.EASE_IN)
	tween.interpolate_property(ghost, "rect_scale", Vector2(1, 1), end_scale, DEFEAT_FLY_TIME, Tween.TRANS_QUAD, Tween.EASE_IN)
	tween.interpolate_property(ghost, "modulate", Color(1, 1, 1, 1), Color(1, 1, 1, 0.3), DEFEAT_FLY_TIME, Tween.TRANS_LINEAR, Tween.EASE_IN)
	tween.start()
	yield(get_tree().create_timer(DEFEAT_FLY_TIME + 0.02), "timeout")
	if is_instance_valid(card):
		card.modulate.a = was_alpha if was_alpha > 0 else 1.0
	_ghosts.erase(ghost)
	ghost.queue_free()
	tween.queue_free()

#what the screen shows in a rect (the last frame drawn), as a picture that
#takes no input. Null if it can't be read
func _picture_of(r: Rect2):
	var texture = get_viewport().get_texture()
	if !texture:
		return null
	var image = texture.get_data()
	if !image or image.is_empty():
		return null
	image.flip_y()
	var xf = get_viewport().get_final_transform()
	var scale = xf.get_scale()
	var wr = Rect2(xf.xform(r.position), r.size * scale).clip(Rect2(Vector2(), image.get_size()))
	if wr.size.x < 4 or wr.size.y < 4:
		return null
	var picture = ImageTexture.new()
	picture.create_from_image(image.get_rect(wr), 0)
	var rect = TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = picture
	rect.expand = true
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.rect_position = r.position
	rect.rect_size = r.size
	return rect

static func _node_rect(control: Control) -> Rect2:
	var t = control.get_global_transform_with_canvas()
	return Rect2(t.origin, t.basis_xform(control.rect_size)).abs()

#a shield over a card: when it defends, and (impact) when it stops a hit
func _shield(card, impact := false) -> void:
	_shields.append({"card": card, "start": OS.get_ticks_msec(), "impact": impact})
	update()

func _heal_fx(card, amount: int) -> void:
	_hit(card, GREEN, false)
	_float_text(card, "+" + str(amount), GREEN)

func _threat_fx(card, delta: int, by, color: Color) -> void:
	if is_instance_valid(by) and _on_screen(by):
		_sparks.append({"from": _center(by), "to": _center(card), "start": OS.get_ticks_msec(), "color": color})
		update()
		yield(get_tree().create_timer(SPARK_TIME), "timeout")
	if !is_instance_valid(card):
		return
	_hit(card, color, false)
	_float_text(card, ("+" if delta > 0 else "") + str(delta), color)

func _status_fx(card, status: String) -> void:
	var icon = StatusIcon.new(status)
	icon.rect_pivot_offset = Vector2(StatusIcon.SIZE, StatusIcon.SIZE) / 2
	add_child(icon)
	icon.rect_position = _center(card) - icon.rect_pivot_offset
	var tween = Tween.new()
	add_child(tween)
	tween.interpolate_property(icon, "rect_scale", Vector2(0.6, 0.6), Vector2(2.0, 2.0), 0.35, Tween.TRANS_BACK, Tween.EASE_OUT)
	tween.interpolate_property(icon, "modulate", Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.35, Tween.TRANS_LINEAR, Tween.EASE_IN, 0.45)
	tween.start()
	var text = ""
	match status:
		"stunned":
			text = tr("Attack cancelled (stunned)")
		"confused":
			text = tr("Scheme cancelled (confused)") if card.get_property("type_code", "") in ["villain", "minion"] else tr("Thwart cancelled (confused)")
		"tough":
			text = tr("Damage prevented (tough)")
	_float_text(card, text, GOLD, true)
	yield(get_tree().create_timer(0.9), "timeout")
	icon.queue_free()
	tween.queue_free()

#the attacker's picture goes towards the target and back (its place on the
#board is unchanged: only its Control is moved, then put back)
func _lunge(card, towards: Vector2) -> void:
	var control = card.get_node("Control")
	if control.has_meta("fx_origin"):
		return
	var origin = control.rect_position
	control.set_meta("fx_origin", origin)
	var direction = (towards - _center(card)).normalized()
	#(the Control is in the card's space: the card may be scaled / turned)
	var local_dir = card.get_global_transform_with_canvas().basis_xform_inv(direction).normalized()
	var tween = Tween.new()
	add_child(tween)
	tween.interpolate_property(control, "rect_position", origin, origin + local_dir * LUNGE_DISTANCE / max(card.scale.x, 0.1), LUNGE_TIME, Tween.TRANS_QUAD, Tween.EASE_IN)
	tween.interpolate_property(control, "rect_position", origin + local_dir * LUNGE_DISTANCE / max(card.scale.x, 0.1), origin, LUNGE_BACK_TIME, Tween.TRANS_QUAD, Tween.EASE_OUT, LUNGE_TIME)
	tween.start()
	yield(get_tree().create_timer(LUNGE_TIME + LUNGE_BACK_TIME + 0.02), "timeout")
	if is_instance_valid(control):
		control.rect_position = origin
		control.remove_meta("fx_origin")
	tween.queue_free()

#a flash of a colour over the card (and a few shakes when it is hit)
func _hit(card, color: Color, shake: bool) -> void:
	_flashes[card] = {"start": OS.get_ticks_msec(), "color": color}
	update()
	if !shake:
		return
	var control = card.get_node("Control")
	if control.has_meta("fx_origin"):
		return
	var origin = control.rect_position
	control.set_meta("fx_origin", origin)
	var steps = [Vector2(SHAKE, 0), Vector2(-SHAKE, 0), Vector2(SHAKE * 0.5, 0), Vector2()]
	for step in steps:
		if !is_instance_valid(control):
			return
		control.rect_position = origin + step / max(card.scale.x, 0.1)
		yield(get_tree().create_timer(HIT_TIME / steps.size()), "timeout")
	if is_instance_valid(control):
		control.rect_position = origin
		control.remove_meta("fx_origin")

#a number (or a short text) rising above the card, then fading: above the
#card's middle, clear of its health number (bottom left)
func _float_text(card, text: String, color: Color, small := false) -> void:
	var label = Label.new()
	label.text = text
	label.add_font_override("font", _outlined_font(30 if small else 44))
	label.add_color_override("font_color", color)
	add_child(label)
	var r = card_rect(card)
	label.rect_size = Vector2()
	var size = label.get_combined_minimum_size()
	var start = Vector2(r.position.x + r.size.x / 2 - size.x / 2, r.position.y + r.size.y * 0.3)
	label.rect_position = start
	var tween = Tween.new()
	add_child(tween)
	tween.interpolate_property(label, "rect_position", start, start - Vector2(0, FLOAT_RISE), FLOAT_TIME, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tween.interpolate_property(label, "modulate", Color(1, 1, 1, 1), Color(1, 1, 1, 0), FLOAT_TIME * 0.4, Tween.TRANS_LINEAR, Tween.EASE_IN, FLOAT_TIME * 0.6)
	tween.start()
	_floats.append(label)
	yield(get_tree().create_timer(FLOAT_TIME + 0.05), "timeout")
	_floats.erase(label)
	label.queue_free()
	tween.queue_free()

func _float_text_at(r: Rect2, text: String, color: Color) -> void:
	var label = Label.new()
	label.text = text
	label.add_font_override("font", _outlined_font(44))
	label.add_color_override("font_color", color)
	add_child(label)
	label.rect_size = Vector2()
	var size = label.get_combined_minimum_size()
	var start = Vector2(r.position.x + r.size.x / 2 - size.x / 2, r.position.y + r.size.y * 0.3)
	label.rect_position = start
	var tween = Tween.new()
	add_child(tween)
	tween.interpolate_property(label, "rect_position", start, start - Vector2(0, FLOAT_RISE), FLOAT_TIME, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tween.interpolate_property(label, "modulate", Color(1, 1, 1, 1), Color(1, 1, 1, 0), FLOAT_TIME * 0.4, Tween.TRANS_LINEAR, Tween.EASE_IN, FLOAT_TIME * 0.6)
	tween.start()
	_floats.append(label)
	yield(get_tree().create_timer(FLOAT_TIME + 0.05), "timeout")
	_floats.erase(label)
	label.queue_free()
	tween.queue_free()

var _fonts := {}
func _outlined_font(size: int) -> DynamicFont:
	if !_fonts.has(size):
		var font = cfc.get_font("res://fonts/Bangers-Regular.ttf", size).duplicate()
		font.outline_size = 3
		font.outline_color = Color(0, 0, 0, 1)
		_fonts[size] = font
	return _fonts[size]

func _show_text(text: String, seconds: float) -> void:
	_text.text = text
	_text.rect_size = Vector2()
	var size = _text.get_combined_minimum_size()
	_text.rect_position = Vector2(960 - size.x / 2, 64)
	_text.visible = true
	_text_until = OS.get_ticks_msec() + int(seconds * 1000)

#
# an enemy's activation: who acts, how, against whom (and who defends)
#
func _intent_state() -> Dictionary:
	var info = gameData.get("display_enemy_action")
	if !info or !is_instance_valid(info.get("enemy")) or !info["enemy"].get("activity_script"):
		return {}
	#(the engine's activation still going on: none once it has ended,
	#resolved or prevented)
	if gameData.has_method("attack_is_ongoing") and !gameData.attack_is_ongoing():
		return {}
	var enemy = info["enemy"]
	var target = info.get("target")
	var script = enemy.activity_script
	var defender = null
	#(the engine's own answer: none for an undefended attack)
	if script and info.get("action", "") == "attack" and gameData.has_method("get_attack_defender"):
		defender = gameData.get_attack_defender(script)
		if !is_instance_valid(defender):
			defender = null
	return {"enemy": enemy, "action": info.get("action", ""), "target": target, "defender": defender}

func _update_intent() -> void:
	var state = _intent_state()
	var key = str(state.get("enemy")) + str(state.get("action")) + str(state.get("target")) + str(state.get("defender"))
	var old_key = str(_intent.get("enemy")) + str(_intent.get("action")) + str(_intent.get("target")) + str(_intent.get("defender"))
	if key == old_key:
		return
	_attack_changed(_intent, state)
	_intent = state
	update()
	if state.empty():
		return
	_intent_line_until = OS.get_ticks_msec() + int(INTENT_LINE_TIME * 1000)
	#(UI 3-10: no line saying who attacks / defends / schemes: the arrow,
	#the shield, the villain's banner (VillainBanner) show it)

#the attack going on (display only): its defender's shield once, and how it
#ended (fully stopped by the defence: an impact, "Blocked")
func _attack_changed(old: Dictionary, new: Dictionary) -> void:
	var same_attack = !old.empty() and !new.empty() and old.get("enemy") == new.get("enemy") and old.get("action") == new.get("action") and new.get("action") == "attack"
	if !same_attack:
		_end_attack()
		if !new.empty() and new.get("action") == "attack":
			_attack = {"enemy": new["enemy"], "defender": null, "shield_shown": false, "damaged": false, "tough": false}
	if _attack.empty():
		return
	var defender = new.get("defender")
	if is_instance_valid(defender) and !_attack["shield_shown"]:
		_attack["defender"] = defender
		_attack["shield_shown"] = true
		_when_shown(defender, "_shield", [defender, false])

func _end_attack() -> void:
	if _attack.empty():
		return
	var defender = _attack.get("defender")
	if is_instance_valid(defender) and !_attack["damaged"] and !_attack["tough"] and defender.get_parent() == cfc.NMAP.get("board"):
		var enemy = _attack.get("enemy")
		if is_instance_valid(enemy) and _on_screen(enemy) and _on_screen(defender):
			_lunge(enemy, _center(defender))
		_when_shown(defender, "_blocked_fx", [defender])
	_attack = {}

func _blocked_fx(card) -> void:
	yield(get_tree().create_timer(LUNGE_TIME), "timeout")
	if !is_instance_valid(card):
		return
	_shield(card, true)
	_float_text(card, tr("Blocked"), BLUE, true)

static func _card_name(card) -> String:
	if !is_instance_valid(card):
		return ""
	var name = card.get_property("shortname", "") if card.get_property("shortname", "") else card.canonical_name
	return str(name).split(" - ")[0]

func _process(_delta):
	_hook_stack()
	_update_intent()
	if _text.visible and OS.get_ticks_msec() > _text_until:
		_text.visible = false
	#effects waiting for their card
	for p in _pending.duplicate():
		if !is_instance_valid(p["card"]) or OS.get_ticks_msec() > p["until"]:
			_pending.erase(p)
		elif _on_screen(p["card"]):
			_pending.erase(p)
			callv(p["method"], p["args"])
	var busy = false
	for card in _flashes.keys():
		if !is_instance_valid(card) or OS.get_ticks_msec() - _flashes[card]["start"] > HIT_TIME * 1000:
			_flashes.erase(card)
	for s in _sparks.duplicate():
		if OS.get_ticks_msec() - s["start"] > SPARK_TIME * 1000:
			_sparks.erase(s)
	for s in _shields.duplicate():
		if !is_instance_valid(s["card"]) or OS.get_ticks_msec() - s["start"] > (IMPACT_TIME if s["impact"] else SHIELD_TIME) * 1000 + 150:
			_shields.erase(s)
	busy = !_flashes.empty() or !_sparks.empty() or !_intent.empty() or !_shields.empty()
	if busy or _was_busy:
		update()
	_was_busy = busy

var _was_busy := false

func _draw():
	var now = OS.get_ticks_msec()
	#the activation: the arrow from the enemy to its target (or defender).
	#(UI 3-10: no outline on the enemy / its target / the defender: the
	#arrow alone says it)
	if !_intent.empty() and is_instance_valid(_intent.get("enemy")):
		var other = _intent.get("defender") if _intent.get("defender") else _intent.get("target")
		if _intent.get("action") == "attack" and is_instance_valid(other) and _on_screen(other):
			if _on_screen(_intent["enemy"]) and other != _intent["enemy"] and !_flow_hidden():
				_draw_flow(_center(_intent["enemy"]), _center(other), now)
	#hit / heal / threat flashes
	for card in _flashes:
		if !is_instance_valid(card) or !_on_screen(card):
			continue
		var f = _flashes[card]
		var k = 1.0 - float(now - f["start"]) / (HIT_TIME * 1000)
		var c = f["color"]
		draw_rect(card_rect(card), Color(c.r, c.g, c.b, 0.45 * clamp(k, 0, 1)), true)
	#shields: a defence (grows, fades), an impact (a flash ring)
	for s in _shields:
		if !is_instance_valid(s["card"]) or !_on_screen(s["card"]):
			continue
		var length = (IMPACT_TIME if s["impact"] else SHIELD_TIME) * 1000
		var k = clamp(float(now - s["start"]) / length, 0, 1)
		var c = _center(s["card"])
		if s["impact"]:
			draw_arc(c, SHIELD_SIZE * (0.9 + 0.9 * k), 0, TAU, 40, Color(BLUE.r, BLUE.g, BLUE.b, 1.0 - k), 6.0 * (1.0 - k) + 1.0, true)
			_draw_shield(c, SHIELD_SIZE, Color(1, 1, 1, 0.9 * (1.0 - k)))
		else:
			var grow = 0.6 + 0.5 * min(k * 2.5, 1.0)
			_draw_shield(c, SHIELD_SIZE * grow, Color(1, 1, 1, 1.0 - max(k - 0.6, 0) / 0.4))
	#sparks from an enemy (scheme) / a thwarter to a scheme
	for s in _sparks:
		var k = clamp(float(now - s["start"]) / (SPARK_TIME * 1000), 0, 1)
		var p = s["from"].linear_interpolate(s["to"], k)
		draw_circle(p, 12.0, Color(s["color"].r, s["color"].g, s["color"].b, 0.35))
		draw_circle(p, 7.0, s["color"])


#red chevrons flowing from a to b (a period: each one moves one spacing),
#cut where the cards are (they start out of the attacker, end at the target)
func _draw_flow(a: Vector2, b: Vector2, now: int) -> void:
	var length = a.distance_to(b)
	if length < 40:
		return
	var dir = (b - a) / length
	var normal = Vector2(-dir.y, dir.x)
	var phase = fmod(now / 1000.0, FLOW_PERIOD) / FLOW_PERIOD
	var margin = 30.0
	var d = margin + phase * FLOW_SPACING
	var covers = _flow_covers()
	while d < length - margin:
		#faded in at the start, out at the end
		var t = d / length
		var alpha = clamp(min((d - margin) / FLOW_SPACING, (length - margin - d) / FLOW_SPACING), 0, 1)
		var p = a + dir * d
		var covered = false
		for r in covers:
			if r.has_point(p):
				covered = true
		if covered:
			d += FLOW_SPACING
			continue
		var tip = p + dir * FLOW_SIZE * 0.6
		var back = p - dir * FLOW_SIZE * 0.6
		var shade = Color(0, 0, 0, 0.55 * alpha)
		var color = Color(RED.r, RED.g, RED.b, 0.95 * alpha)
		draw_polyline(PoolVector2Array([back + normal * FLOW_SIZE, tip, back - normal * FLOW_SIZE]), shade, FLOW_WIDTH + 3, true)
		draw_polyline(PoolVector2Array([back + normal * FLOW_SIZE, tip, back - normal * FLOW_SIZE]), color, FLOW_WIDTH, true)
		d += FLOW_SPACING

#the flow isn't drawn over a revealed card shown big (the whole flow
#waits), nor over a window or the card closeup (no chevron there)
func _flow_hidden() -> bool:
	var layer = get_parent()
	var spotlight = layer.get_node_or_null("RevealSpotlight") if layer else null
	#(a boost card shown small: the attack's direction stays shown)
	if spotlight and spotlight.has_method("is_compact") and spotlight.is_compact():
		return false
	#(a card kept in view while it can be answered: the attack stays shown)
	if spotlight and spotlight.has_method("is_holding") and spotlight.is_holding():
		return false
	return spotlight and spotlight.has_method("is_showing") and spotlight.is_showing()

func _flow_covers() -> Array:
	var covers = []
	var layer = get_parent()
	var spotlight = layer.get_node_or_null("RevealSpotlight") if layer else null
	if spotlight and spotlight.has_method("is_compact") and spotlight.is_compact():
		covers.append(spotlight.get_display_rect().grow(8))
	var window = cfc.get_modal_menu()
	if window and window.visible and window is Control:
		covers.append(window.get_global_rect().grow(8))
	if cfc.NMAP.has("main") and is_instance_valid(cfc.NMAP.main) and cfc.NMAP.main.has_node("VBC"):
		var vbc = cfc.NMAP.main.get_node("VBC")
		if vbc.visible:
			covers.append(_node_rect(vbc).grow(8))
	return covers

func _draw_shield(c: Vector2, size: float, color: Color) -> void:
	var w = size * 0.8
	var points = PoolVector2Array([
		c + Vector2(-w, -size * 0.85), c + Vector2(w, -size * 0.85),
		c + Vector2(w, -size * 0.1), c + Vector2(0, size), c + Vector2(-w, -size * 0.1)])
	var fill = Color(BLUE.r * 0.6, BLUE.g * 0.6, BLUE.b, 0.55 * color.a)
	draw_colored_polygon(points, fill)
	var outline = points
	outline.append(points[0])
	draw_polyline(outline, Color(color.r, color.g, color.b, color.a), 4.0, true)
	draw_polyline(PoolVector2Array([c + Vector2(0, -size * 0.6), c + Vector2(0, size * 0.6)]), Color(1, 1, 1, 0.6 * color.a), 2.0, true)
