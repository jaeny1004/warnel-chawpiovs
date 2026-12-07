# warning-ignore-all:UNUSED_ARGUMENT
# warning-ignore-all:UNUSED_VARIABLE
# warning-ignore-all:RETURN_VALUE_DISCARDED

class_name Announcer
extends Node

# warning-ignore:unused_signal
signal announce_text_loaded(announce_object, text)

var ignore_stack_events := {}

var default_announcer_minimum_time: float= 2
var announcer_minimum_time: float= 2

#
#{
#	"announce",
#	"object"
#	"is_blocking",
#	"storage",
#	"current_delta"
#}
var ongoing_announces = []
var _skip_announcer := false
var right_screen_announces = 0

const _SIMPLE_ANNOUNCE_SCENE_FILE = CFConst.PATH_CUSTOM + "Announce.tscn"
const _SIMPLE_ANNOUNCE_SCENE = preload(_SIMPLE_ANNOUNCE_SCENE_FILE)

const _STACK_GENERIC_SCENE_FILE = CFConst.PATH_CUSTOM + "board/StackEventDisplay.tscn"
const _STACK_GENERIC_SCENE = preload(_STACK_GENERIC_SCENE_FILE)

#non-blocking notifications and local event log (see NotificationLayer.gd)
const _NOTIFICATION_LAYER_SCRIPT = preload("res://src/wc/board/NotificationLayer.gd")
const _PHASE_BANNER_SCRIPT = preload("res://src/wc/board/PhaseBanner.gd")
#local setting: how information about stack events is shown
#"detailed" (default, the existing popup with its OK button) or "auto"
#(non-blocking toast). Only this client's screen is concerned
const ANNOUNCE_STYLE_SETTING := "announce_style"
const ANNOUNCE_STYLE_DETAILED := "detailed"
const ANNOUNCE_STYLE_AUTO := "auto"
#local setting: the "Don't show this tip again" choices, kept between games
#(list of ignore list paths, see get_ignore_list_path())
const SAVED_IGNORE_LIST_SETTING := "announce_ignore_list"


const DEFAULT_TOP_COLOR:= Color8(50, 50, 50, 255)
const DEFAULT_BOTTOM_COLOR:= Color8(18, 18, 18, 255)
const DEFAULT_BG_COLOR = Color8(255,255,255,75)

const GENERIC_STACK_POSITION = Vector2(1500, 150)

const _script_name_to_function:={
	"receive_damage": "receive_damage",
	"phase_starts" : "simple_announce",
	"simple_announce" : "simple_announce",
	"generic_stack": "generic_stack",
	"choices_menu": "choices_menu",
	"black_cover" : "black_cover",
	"reveal_spotlight": "reveal_spotlight",
	"villain_banner": "villain_banner",
}

func add_child_to_board(child, details = {}):
	var container = cfc.NMAP.board
	if !is_instance_valid(container):
		return
		
	if details.get("set_as_toplevel", false):
		container.add_child_to_top_layer(child)
	else:
		container.add_child(child)
		if "z_index" in child:
			child.z_index = CFConst.Z_INDEX_ANNOUNCER



func remove_child_from_board(child,details = {}):
	var container = cfc.NMAP.board
	container.remove_child_from_top_layer(child)

var _last_notifications_level = ""
func init_notifications_level():
	var notifications_level = cfc.game_settings.get("notifications_level", "normal").to_lower()	
	if notifications_level == _last_notifications_level:
		return
	_last_notifications_level = notifications_level
	match notifications_level:
		"noob":
			ignore_stack_events = CFConst.NOOB_SKIP_ANNOUNCE_STACK_EVENTS.duplicate(true)
		"debug":
			ignore_stack_events = {}
		_:
			ignore_stack_events = CFConst.SKIP_ANNOUNCE_STACK_EVENTS.duplicate(true)
	#failsafe
	for key in ["trigger", "boost", "cards", "script_name", "reveal"]:
		if !ignore_stack_events.has(key):
			ignore_stack_events[key] = {}
	#the player's saved "Don't show this tip again" choices (not in debug,
	#which shows everything)
	if notifications_level != "debug":
		for path in cfc.game_settings.get(SAVED_IGNORE_LIST_SETTING, []):
			if typeof(path) == TYPE_ARRAY and path:
				_add_path_to_ignore_list(path)

func _ready():
	init_notifications_level()

	gameData.theStack.connect("stack_interrupt", self, "_stack_interrupt")			
	scripting_bus.connect("step_started", self, "_step_started")
	scripting_bus.connect("stack_event_deleted", self, "_stack_event_deleted")
	if CFConst.DISABLE_ANNOUNCER:
		skip_announcer()


func skip_announcer(value:bool=true):
	_skip_announcer = value

func _stack_event_deleted(event):
	_notify_deleted_event(event)
	for announce in ongoing_announces:
		var ongoing_announce_object = announce.get("object", null)
		if ongoing_announce_object == event:
			announce["object_deleted"] = true


func _step_started(_trigger_object, details:Dictionary):
#	if (_skip_announcer):
#		return

	var current_step = details["step"]
	var settings = {}
	match current_step:
		CFConst.PHASE_STEP.PLAYER_TURN:
			settings["text"] = "Player Phase"
			settings["subtitle_text"] = "Round " + str(gameData.current_round)
			settings["_phase_banner"] = {"title": "PLAYER PHASE", "subtitle": "ROUND %d" % gameData.current_round}
			var my_heroes = gameData.get_my_heroes()
			var first_player_id = gameData.first_player_hero_id()
			var hero_to_display = 1
			if first_player_id in my_heroes:
				hero_to_display = first_player_id
			elif my_heroes:
				hero_to_display = my_heroes[0]
			var hero_card = gameData.get_identity_card(hero_to_display)
			if hero_card:
				var filename = hero_card.get_art_filename()
				settings["top_texture_filename"] = filename
			gameData.play_sfx("player_phase")
		CFConst.PHASE_STEP.VILLAIN_THREAT:
			settings["text"] = "Villain Phase"
			settings["subtitle_text"] = "Round " + str(gameData.current_round)
			settings["_phase_banner"] = {"title": "VILLAIN PHASE", "subtitle": "ROUND %d" % gameData.current_round}
			var villain_card = gameData.get_villain()
			if villain_card:
				var filename = villain_card.get_art_filename()
				settings["top_texture_filename"] = filename	
			gameData.play_sfx("villain_phase")
		CFConst.PHASE_STEP.VILLAIN_DEAL_ENCOUNTER:
			var villain = gameData.get_villain()
			var texture_filename = villain.get_art_filename() if villain else ""
			settings = {
					"top_text": "Reveal",
					"bottom_text" : "Encounters",
					"top_color": Color8(50,18,18,255),
					"bottom_color": Color8(50,18,18,255),
					"bg_color" : Color8(0,0,0,0),
					"scale": 0.6,
					"duration": 2,
					"animation_style": Announce.ANIMATION_STYLE.SPEED_OUT,
					"top_texture_filename": texture_filename,
					"_phase_banner": {"title": "REVEAL ENCOUNTERS", "subtitle": "VILLAIN PHASE"},
			}		
	if settings:
		var announce = {
			"announce" :"phase_starts",
			"object" : current_step,
			"is_blocking" : true, #false,
			"storage": {},
			"current_delta" : 0.0,
			"set_as_toplevel": true
		}
		ongoing_announces.append(announce)		
		var func_return = call("init_simple_announce", settings, announce)
		while func_return is GDScriptFunctionState && func_return.is_valid():
			func_return = func_return.resume()
	return

func _process(delta: float):
	var to_cleanup = []	
	if (_skip_announcer):
		for announce in ongoing_announces:
			var ongoing_announce_object = announce["object"]
			if typeof(ongoing_announce_object) == TYPE_DICTIONARY and ongoing_announce_object.get("_forced", false):
				break
			else:
				var storage = announce["storage"]
				var scene = storage.get("scene", null)
				if scene and scene as StackEventDisplay:
					if scene.text_loaded:
						to_cleanup.append(announce)
				else:	
					to_cleanup.append(announce)
		for announce in to_cleanup:		
			cleanup(announce)
		to_cleanup = []		
	
	for announce in ongoing_announces:
		announce["current_delta"] += delta
				
		var still_processing = call("process_" + _script_name_to_function[announce["announce"]], announce)
		if !still_processing:
			to_cleanup.append(announce)

	for announce in to_cleanup:		
		cleanup(announce)
			



func set_announcer_minimum_time(_time):
	announcer_minimum_time = _time

func get_blocking_announce():
	for announce in ongoing_announces:	
		var is_blocking = announce["is_blocking"]
		if is_blocking:
			return announce["announce"]
	return null

func is_announce_ongoing():
	if ongoing_announces:
		return true
	return false

func add_right_announce():
	right_screen_announces +=1
	
	#ask the focused card to move if it's in the way
	if is_instance_valid(cfc.NMAP.main):
		cfc.NMAP.main.reposition()

func remove_right_announce():
	right_screen_announces -=1

func hide_right_announces():
	for announce in ongoing_announces:
		var storage = announce["storage"]
		var scene = storage.get("scene", null)
		if scene and (scene.has_method("collapse")):
			scene.collapse()
	return false	

func show_right_announces():
	for announce in ongoing_announces:
		var storage = announce["storage"]
		var scene = storage.get("scene", null)
		if scene and (scene.has_method("reveal")):
			scene.reveal()
	return false	
	
func is_right_side_announce_ongoing(count_hidden = true):
	#generic case, count all
	if count_hidden: 
		return right_screen_announces
	
	#some cases only care if the annouce is fully visible	
	for announce in ongoing_announces:
		var storage = announce["storage"]
		var scene = storage.get("scene", null)
		if scene and ("is_collapsed" in scene):
			var is_collapsed = scene.is_collapsed
			if !is_collapsed:
				return true
	return false

func cleanup(announce = null):
	#not passing anything means cleanup everything
	if !announce:
		for a in ongoing_announces:
			cleanup(a)
		return
	var ongoing_announce = announce["announce"]		
	var func_return = call("cleanup_" + _script_name_to_function[ongoing_announce], announce)
	while func_return is GDScriptFunctionState && func_return.is_valid():
		func_return = func_return.resume()

	announcer_minimum_time = default_announcer_minimum_time
	ongoing_announces.erase(announce)

func choices_menu(owner_card, trigger, origin_event, choices_menu, interacting_hero = 0):
	var announce = {
		"announce" :"choices_menu",
		"object" : origin_event,
		"is_blocking" : false,
		"storage": {
			"owner_card": owner_card,
			"choices_menu": choices_menu,
			"interacting_hero": interacting_hero,
			"trigger": trigger			
		},
		"current_delta" : 0.0,
	}			
	var func_return = init_choices_menu(origin_event, announce)
	if (func_return):
		ongoing_announces.append(announce)					
		#set_announcer_minimum_time(3.0)
	return #exit after the first one	

func init_choices_menu(stack_object, announce):
	if !gameData._game_started:
		return null
		
#	if stack_object and !can_display_stack_event(stack_object):
#		return false
		
	var storage = announce["storage"]
	var trigger = storage.get("trigger", "")
	if trigger:
		var to_skip = CFConst.SKIP_ANNOUNCE_CHOICE_MENU.get("trigger", {})
		if to_skip.get(trigger, false):
			return false
	
	var announce_scene = _STACK_GENERIC_SCENE.instance()
	announce_scene.load_from_past_event(stack_object, storage)
	
	#var announce_scene = StackEventDisplay.new(script)
	storage["scene"] = announce_scene
	add_child_to_board(announce_scene)
	announce_scene.set_target_position(GENERIC_STACK_POSITION * cfc.hardcoded_positions_modifier)
	self.add_right_announce()	
	return true
	
#the process_* functions in Announcer return false if they are finished,
#true if they still have stuff to display		
func process_choices_menu(announce):		
	var storage = announce["storage"]
	if !cfc.get_modal_menu() and !gameData.is_targeting_ongoing():
		return false
	return true

func cleanup_choices_menu(announce):
	var storage = announce["storage"]
	var announce_scene = storage["scene"]
	if !announce_scene or not is_instance_valid(announce_scene):
		return		
	announce_scene.force_close()	
	remove_child_from_board(announce_scene)	
	self.remove_right_announce()	
	announce_scene.queue_free()

#those are events that happen when a card is on board
#but we want them to be taken into account by
#the general "trigger" case
const _force_general_notification := [
	"card_dies",
	"character_died",
	"mulligan"
]
func get_ignore_list_path(owner_card, stack_event):
	var card_name = ""
	var is_boost = false
	var trigger = stack_event.get_trigger()
	if !trigger:
		trigger = stack_event.get_first_task_name()
	if is_instance_valid(owner_card) and ! (trigger in _force_general_notification):
		card_name = owner_card.properties.get("shortname", "")
		if owner_card.is_boost():
			if trigger == "boost":
				return ["cards", card_name, trigger]
			return ["boost", trigger]
		elif trigger == "reveal_encounter":
			return ["reveal", card_name, trigger]
		elif owner_card.get_state_exec() == "board":
			return ["cards", card_name, trigger]

	return ["trigger", trigger]
	
func add_event_to_ignore_list(owner_card, stack_event):
	var path = get_ignore_list_path (owner_card, stack_event)
	_add_path_to_ignore_list(path)
	#kept for the next games (local setting, never sent to other players)
	var saved: Array = cfc.game_settings.get(SAVED_IGNORE_LIST_SETTING, []).duplicate()
	if !path in saved:
		saved.append(path)
		cfc.set_setting(SAVED_IGNORE_LIST_SETTING, saved)

func _add_path_to_ignore_list(path: Array):
	var root = ignore_stack_events
	var last_index = path.size() -1
	for i in range (path.size()):
		var key = path[i]
		if i > 0 and i < last_index:
			if !root.has(key):
				root[key] = {}
		elif i == last_index:
			root[key] = true
		root = root[key]

#	var _tmp = ignore_stack_events
#	_tmp = 1


func can_display_stack_event(stack_object, mode = GlobalScriptStack.InterruptMode.NONE) -> bool:
#	if (_skip_announcer):
#		return false

	if !gameData._game_started:
		return false

	if is_right_side_announce_ongoing():
		#already showing something and for now I don't have a good
		#mechanism to show multiples
		return false
		
	var notifications_level = cfc.game_settings.get("notifications_level", "normal").to_lower()	
	if notifications_level == "expert":
		return false
			
	if !is_instance_valid(stack_object):
		return false
		
	#we intentionally ignore a bunch of events to not make it noisy for the user	
	var trigger = stack_object.get_trigger()
	var script_name =  stack_object.get_first_task_name()
	
	if ignore_stack_events["script_name"].get(script_name, false):
		return false
	
	if !trigger:
		trigger = script_name
	
#	if trigger == "card_defeated":
#		var _tmp = 1
			
	if ignore_stack_events["trigger"].get(trigger, false):
		return false



	var owner_card = stack_object.get_owner()
	if is_instance_valid(owner_card):
		var path = get_ignore_list_path(owner_card, stack_object)
		var root = ignore_stack_events	
		for node in path:
			root = root.get(node, {})
		if root:
			return false
			
#	if is_instance_valid(owner_card):
#		var card_name = owner_card.get_property("shortname", "")
#		if owner_card.is_boost():
#			if ignore_stack_events["boost"].get(trigger, false):
#				return false
#		elif trigger == "reveal_encounter":
#			if ignore_stack_events["reveal"].get(card_name, {}).get(trigger, false):
#				return false			
#		else:
#			if ignore_stack_events["cards"].get(card_name, {}).get(trigger, false):
#				return false
				
	return true

func show_stack_announce(stack_object, mode = GlobalScriptStack.InterruptMode.NONE) -> bool:
	#a card revealed (encounter card, boost card): shown big first, and the
	#stack waits for it (blocking announce, like the detailed popup, which
	#it replaces for this event). The event is still listed (log / toast)
	if _spotlight_revealed_card(stack_object):
		if can_display_stack_event(stack_object, mode) and !stack_object.is_silent():
			_queue_notification(stack_object, announce_style() == ANNOUNCE_STYLE_AUTO)
		return true

	#if we're interrupting, we'll be showing another message 
	if mode == GlobalScriptStack.InterruptMode.OPTIONAL_INTERRUPT_CHECK:
		return false
#	if mode == GlobalScriptStack.InterruptMode.FORCED_INTERRUPT_CHECK:
#		var _tmp = 1
	
	if !can_display_stack_event(stack_object, mode):
		return false

	var notifications_level = cfc.game_settings.get("notifications_level", "normal").to_lower()	
	if stack_object.is_silent() and notifications_level != "debug":
		var force_show_interrupt = (mode == GlobalScriptStack.InterruptMode.FORCED_INTERRUPT_CHECK) and (!stack_object.owner or !stack_object.owner.is_player_card())
		if !force_show_interrupt:
			return false	

	if announce_style() == ANNOUNCE_STYLE_AUTO:
		#information only: shown as a toast and not waited for. The stack
		#goes on exactly as after the OK button of the detailed popup
		#(this is called once per stack event, before its interrupt
		#checks; decisions are asked by their own windows afterwards).
		#The toast comes once the event is resolved, with what it did
		_queue_notification(stack_object, true)
		return false
	#the detailed popups are listed in the log as well
	_queue_notification(stack_object, false)
	init_generic_stack_display(stack_object, true )
	return true

#a card revealed, about to resolve (this is called once per stack event,
#before its interrupts): shown big in the middle of the screen
#(RevealSpotlight), and the stack waits for it (a blocking announce until
#the card is closed: AUTO ON after a few seconds, AUTO OFF on a click).
#- an encounter card revealed: the reveal step of the encounter the game is
#  revealing now (any type: treachery, minion, side scheme, attachment...;
#  also by surge or another card's effect, which reveal the same way)
#- a boost card turned face up during an enemy's activation
#Face up only: the same card every player sees revealed. True when shown
const _REVEAL_SPOTLIGHT_SCRIPT = preload("res://src/wc/board/RevealSpotlight.gd")
func _spotlight_revealed_card(stack_object) -> bool:
	if _skip_announcer or !stack_object or !stack_object.has_method("get_first_task_name"):
		return false
	var card = null
	match stack_object.get_first_task_name():
		"reveal_encounter":
			card = stack_object.get_owner()
			if card != gameData.get("_current_encounter"):
				return false
		"boost_card_revealed":
			return _spotlight_boost(stack_object)
		"enemy_would_attack", "enemy_would_scheme":
			return _villain_banner(stack_object)
		_:
			return _spotlight_effect_source(stack_object)
	if !is_instance_valid(card) or !card.is_faceup:
		return false
	var spotlight = get_reveal_spotlight()
	if !spotlight:
		return false
	var announce = {
		"announce": "reveal_spotlight",
		"object": stack_object,
		"is_blocking": true,
		"storage": {"request": spotlight.request(card)},
		"current_delta": 0.0,
	}
	ongoing_announces.append(announce)
	return true

#a boost card turned face up: with a boost ability that applies (the
#engine runs its "boost" scripts: enemy_boost_activity), shown big with
#"Boost effect" above it; with its boost icons only, shown small next to
#its enemy (RevealSpotlight "compact"). Both with "+N BOOST" (its icons)
func _spotlight_boost(stack_object) -> bool:
	var card = stack_object.get_owner()
	if !is_instance_valid(card) or !card.is_faceup:
		return false
	var spotlight = get_reveal_spotlight()
	if !spotlight:
		return false
	var enemy = card.get("current_host_card")
	var options = {"badge": boost_badge(card)}
	var caption = ""
	#(UI 3-10: no line above a boost card: the card and its "+N BOOST")
	if has_boost_ability(card, enemy):
		pass
	else:
		options["compact"] = true
		options["near"] = enemy
	var announce = {
		"announce": "reveal_spotlight",
		"object": stack_object,
		"is_blocking": true,
		"storage": {"request": spotlight.request(card, caption, options)},
		"current_delta": 0.0,
	}
	ongoing_announces.append(announce)
	return true

#the boost ability the engine will run for this card (its "boost"
#scripts), unless the enemy's activity skips it
static func has_boost_ability(card, enemy) -> bool:
	if !card.retrieve_scripts("boost"):
		return false
	if is_instance_valid(enemy) and enemy.get("activity_script") and enemy.activity_script.has_method("has_tag"):
		if enemy.activity_script.has_tag("skip_boost_ability"):
			return false
	return true

static func boost_badge(card) -> String:
	var icons = card.get_property("boost", 0, true)
	return "+%d BOOST" % (int(icons) if icons else 0)

#a villain / main scheme effect starting (its When Revealed, the scenario
#setup): its card is shown big first, with what the effect is, and the
#stack waits for it as for a revealed card. Then (card_moved_to_board) the
#encounter cards this effect puts into play are shown too, each with its
#cause (not waited for: the card is already in play, as the rules say).
#Once per effect; face up cards only (what every player sees)
const EFFECT_SOURCE_TYPES := ["main_scheme", "villain"]
const EFFECT_TRIGGERS := ["reveal", "setup"]
var _effect_sources_shown := {}
var _effect_source := {}
var _effect_signal_hooked := false
func _spotlight_effect_source(stack_object) -> bool:
	if !stack_object.has_method("get_sceng"):
		return false
	var sceng = stack_object.get_sceng()
	if !sceng or !(str(sceng.get("trigger")) in EFFECT_TRIGGERS):
		return false
	var card = sceng.owner
	if !is_instance_valid(card) or !card.is_faceup or !(card.get_property("type_code", "") in EFFECT_SOURCE_TYPES):
		return false
	var key = str(stack_object.get_instance_id())
	if _effect_sources_shown.has(key):
		return false
	_effect_sources_shown[key] = true
	var spotlight = get_reveal_spotlight()
	if !spotlight:
		return false
	#(UI 3-10: no line above the card saying why it is shown: the card
	#itself, then what it does; the log keeps the source)
	var caption = ""
	_effect_source = {"card": card, "object": stack_object, "caption": caption, "until": 0}
	if !_effect_signal_hooked:
		_effect_signal_hooked = true
		scripting_bus.connect("card_moved_to_board", self, "_on_effect_result")
	var announce = {
		"announce": "reveal_spotlight",
		"object": stack_object,
		"is_blocking": true,
		"storage": {"request": spotlight.request(card, caption)},
		"current_delta": 0.0,
	}
	ongoing_announces.append(announce)
	return true

#what is shown above an effect's card: whose effect, which one
func effect_caption(card, trigger: String) -> String:
	var kind = "Main scheme" if card.get_property("type_code", "") == "main_scheme" else "Villain"
	if trigger == "setup":
		return tr("Scenario setup") + "  ·  " + _short_name(card)
	return tr(kind + ": When Revealed") + "  ·  " + _short_name(card)

static func _short_name(card) -> String:
	var name = card.get_property("shortname", "") if card.get_property("shortname", "") else card.canonical_name
	return str(name).split(" - ")[0]

#an encounter card put into play by the effect shown (while it resolves)
func _on_effect_result(card, details) -> void:
	if _effect_source.empty() or !is_instance_valid(card) or !card.is_faceup:
		return
	var source = _effect_source.get("card")
	var object = _effect_source.get("object")
	var resolving = is_instance_valid(gameData.theStack) and object in gameData.theStack.stack
	if !resolving or card == source:
		return
	if card.get_property("type_code", "") in EFFECT_SOURCE_TYPES or card.is_player_card():
		return
	var spotlight = get_reveal_spotlight()
	if spotlight:
		#(UI 3-9: no "put into play by ..." line: the card is shown alone; its
		#source stays in the log)
		spotlight.request(card)

#a villain about to attack / scheme (UI 3-10): its big comic banner
#(VillainBanner), waited for as a revealed card is. A minion: nothing (its
#arrow, its scheme effects). Once per stack event
func _villain_banner(stack_object) -> bool:
	var villain = stack_object.get_owner()
	if !is_instance_valid(villain) or villain.get_property("type_code", "") != "villain":
		return false
	var layer = get_notification_layer()
	var banner = layer.get_node_or_null("VillainBanner") if layer else null
	if !banner:
		return false
	var action = "attack" if stack_object.get_first_task_name() == "enemy_would_attack" else "scheme"
	#(the target: the engine's activation going on, set just before)
	var target = null
	var info = gameData.get("display_enemy_action")
	if info is Dictionary and info.get("enemy") == villain:
		target = info.get("target")
	var announce = {
		"announce": "villain_banner",
		"object": stack_object,
		"is_blocking": true,
		"storage": {"banner": banner.play(villain, action, target)},
		"current_delta": 0.0,
	}
	ongoing_announces.append(announce)
	return true

func process_villain_banner(announce) -> bool:
	var layer = get_notification_layer()
	var banner = layer.get_node_or_null("VillainBanner") if layer else null
	return banner != null and banner.is_playing(announce["storage"]["banner"])

func cleanup_villain_banner(announce):
	var layer = get_notification_layer()
	var banner = layer.get_node_or_null("VillainBanner") if layer else null
	if banner:
		banner.stop(announce["storage"]["banner"])

func get_reveal_spotlight():
	var layer = get_notification_layer()
	if !layer:
		return null
	var spotlight = layer.get_node_or_null("RevealSpotlight")
	if !spotlight:
		spotlight = _REVEAL_SPOTLIGHT_SCRIPT.new()
		layer.add_child(spotlight)
	return spotlight

func process_reveal_spotlight(announce) -> bool:
	var spotlight = get_reveal_spotlight()
	return spotlight != null and spotlight.is_pending(announce["storage"]["request"])

func cleanup_reveal_spotlight(announce):
	var spotlight = get_reveal_spotlight()
	if spotlight:
		spotlight.cancel(announce["storage"]["request"])

#this client's notification style setting
static func announce_style() -> String:
	var value = str(cfc.game_settings.get(ANNOUNCE_STYLE_SETTING, ANNOUNCE_STYLE_DETAILED))
	if value == ANNOUNCE_STYLE_AUTO:
		return ANNOUNCE_STYLE_AUTO
	return ANNOUNCE_STYLE_DETAILED

#the board's notification layer, created when first needed
func get_notification_layer():
	if !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return null
	var board = cfc.NMAP.board
	var layer = board.get_node_or_null("NotificationLayer")
	if !layer:
		layer = _NOTIFICATION_LAYER_SCRIPT.new()
		board.add_child(layer)
	return layer

#title and fallback text of a stack event (the text the detailed popup
#shows, made readable). {} when the popup would show nothing (no owner
#card, paid for by another player's client)
static func _stack_event_texts(stack_object) -> Dictionary:
	var owner_card = stack_object.get_owner()
	if !is_instance_valid(owner_card):
		return {}
	var sceng = stack_object.get_sceng()
	if sceng and sceng.trigger_details.get("network_prepaid", {}):
		return {}
	var title = ""
	if owner_card.has_method("get_translated_property"):
		title = str(owner_card.get_translated_property("shortname"))
	if !title:
		title = str(owner_card.get_property("shortname", ""))
	var text = str(stack_object.get_display_text())
	#"<card name>-<action>": the name is already the title
	var english_name = str(owner_card.get_property("shortname", ""))
	for name in [title, english_name]:
		if name and text.begins_with(name + "-"):
			text = text.substr(name.length() + 1)
			break
	return {"title": title, "text": _readable_action(stack_object, text), "card": owner_card}

#internal action names (script names) shown by the stack event text when
#the card has no printed text for it, as words for the player
const _ACTION_LABELS := {
	"move_card_to_container": "Moved cards",
	"attach_to_card": "Attached",
	"reveal_encounter": "Encounter card revealed",
	"enemy_boost": "Boost",
	"receive_damage": "Damage received",
}
static func _readable_action(stack_object, text: String) -> String:
	var task = stack_object.get_first_task()
	if is_instance_valid(task) and "script_name" in task:
		var raw = str(task.script_name).replace("_", " ")
		if _ACTION_LABELS.has(task.script_name) and text.begins_with(raw):
			text = TranslationServer.translate(_ACTION_LABELS[task.script_name]) + text.substr(raw.length())
	return text.replace("facedown card", TranslationServer.translate("Hidden card"))

#
# notifications of stack events, sent once the event is resolved, from what
# it actually did (cards actually moved...). Local to this client.
#
#stack event -> {title, text (fallback), card, toast (false: log only)}
var _pending_notifications := {}

func _queue_notification(stack_object, toast: bool):
	var texts = _stack_event_texts(stack_object)
	if !texts:
		return
	texts["toast"] = toast
	_pending_notifications[stack_object] = texts
	var the_stack = gameData.theStack
	if the_stack and !the_stack.is_connected("script_executed_from_stack", self, "_notify_executed_event"):
		the_stack.connect("script_executed_from_stack", self, "_notify_executed_event")

func _notify_executed_event(stack_object):
	if !_pending_notifications.has(stack_object):
		return
	var entry = _pending_notifications[stack_object]
	_pending_notifications.erase(stack_object)
	var result = describe_executed_event(stack_object)
	_send_notification(entry, result if result else entry["text"])

#an event removed from the stack before it ran (prevented, cancelled...):
#what was shown for it is still listed
func _notify_deleted_event(stack_object):
	if !_pending_notifications.has(stack_object):
		return
	var entry = _pending_notifications[stack_object]
	_pending_notifications.erase(stack_object)
	_send_notification(entry, entry["text"])

func _send_notification(entry: Dictionary, text: String):
	var layer = get_notification_layer()
	if !layer:
		return
	if entry["toast"]:
		layer.push(entry["title"], text, entry["card"])
	else:
		layer.log_only(entry["title"], text)

#what a resolved stack event did, from its tasks (their actual subjects
#and destinations). "" when one of its tasks isn't described here: the
#caller then uses the stack event's own text
static func describe_executed_event(stack_object) -> String:
	var lines = []
	for task in stack_object.get_tasks():
		if !is_instance_valid(task) or !("script_name" in task):
			continue
		if task.get("is_cost"):
			continue
		match task.script_name:
			"move_card_to_container":
				var line = _describe_move(task)
				if !line:
					return ""
				lines.append(line)
			"mod_tokens":
				var line = _describe_status(task)
				if !line:
					return ""
				lines.append(line)
			"nop", "context_closed":
				continue
			_:
				return ""
	return PoolStringArray(lines).join("\n")

static func _describe_move(task) -> String:
	var definition: Dictionary = task.script_definition
	var cards = []
	for card in task.subjects:
		if is_instance_valid(card):
			cards.append(card)
	var dest_name = definition.get("dest_container", "")
	if typeof(dest_name) != TYPE_STRING or !dest_name:
		if !cards:
			return ""
		dest_name = cards[0].get_parent().name
	var dest = _container_label(dest_name)
	if !dest:
		return ""
	var src = ""
	var src_name = definition.get("src_container", "")
	if typeof(src_name) == TYPE_STRING and src_name:
		src = _container_label(src_name)
		if !src:
			return ""
		if str(definition.get("subject_index", "")) == "top":
			src = TranslationServer.translate("Top of {container}").format({"container": src})
	var count = TranslationServer.translate("no cards")
	if cards:
		count = TranslationServer.translate("{count} card(s)").format({"count": cards.size()})
	#(">": the game fonts draw the arrow sign as a thin dash)
	var line = (src + " > " if src else "> ") + dest + ": " + count
	#card names only where everybody can see them (face up, not in a hand
	#or a deck)
	var base = _container_base(dest_name)
	if cards and !(base in ["hand", "deck", "deck_villain"]):
		var names = []
		for card in cards:
			if !card.is_faceup:
				return line
			var name = card.get_translated_property("shortname") if card.has_method("get_translated_property") else ""
			names.append(str(name) if name else str(card.get_property("shortname", "")))
		line += " (" + PoolStringArray(names).join(", ") + ")"
	return line

#status tokens given or removed (stunned, confused, tough), with the cards
#that actually got them (cards in play: everybody sees them).
#Translation keys already used by the game's menus
const _STATUS_LABELS := {
	"stunned": ["Stunned", "Remove Stunned"],
	"confused": ["Confused", "Remove Confused"],
	"tough": ["Tough", ""],
}
static func _describe_status(task) -> String:
	var token_name = str(task.get_property("token_name", ""))
	if !_STATUS_LABELS.has(token_name):
		return ""
	var modification = task.retrieve_integer_property("modification", 0)
	if !modification:
		return ""
	var label = _STATUS_LABELS[token_name][0 if modification > 0 else 1]
	if !label:
		return ""
	var names = []
	for card in task.subjects:
		if !is_instance_valid(card):
			continue
		var name = card.get_translated_property("shortname") if card.has_method("get_translated_property") else ""
		names.append(str(name) if name else str(card.get_property("shortname", "")))
	if !names:
		return ""
	return TranslationServer.translate(label) + ": " + PoolStringArray(names).join(", ")

const _CONTAINER_LABELS := {
	"deck": "your deck",
	"hand": "your hand",
	"discard": "your discard pile",
	"deck_villain": "the encounter deck",
	"discard_villain": "the encounter discard pile",
}
static func _container_base(container_name: String) -> String:
	var base = container_name
	while base and base[base.length() - 1] in "0123456789":
		base = base.substr(0, base.length() - 1)
	return base

#"" for containers not listed (the stack event's own text is used then)
static func _container_label(container_name: String) -> String:
	var base = _container_base(container_name)
	if !_CONTAINER_LABELS.has(base):
		return ""
	var label = TranslationServer.translate(_CONTAINER_LABELS[base])
	#a player's own pile: the hero's name when there are several players
	var index = container_name.substr(base.length())
	if index and gameData.get_team_size() > 1:
		var hero = gameData.get_identity_card(int(index))
		if is_instance_valid(hero):
			var hero_name = hero.get_translated_property("shortname") if hero.has_method("get_translated_property") else ""
			label += " (" + str(hero_name if hero_name else hero.get_property("shortname", "")) + ")"
	return label

func _stack_interrupt(stack_object, mode = GlobalScriptStack.InterruptMode.NONE):
	#we're skipping forced interrupts...
	if mode != GlobalScriptStack.InterruptMode.OPTIONAL_INTERRUPT_CHECK:
		return
	init_generic_stack_display(stack_object, false )
	#a chance to interrupt / respond: a short line instead of the card copy
	#and its arrows (the cards that can be played are highlighted, PASS and
	#right click / Esc as before)
	if CFConst.COMBAT_FX:
		for announce in ongoing_announces:
			if announce.get("object") == stack_object and announce.get("announce") == "generic_stack":
				var scene = announce.get("storage", {}).get("scene")
				if is_instance_valid(scene) and scene.has_method("set_compact"):
					scene.set_compact(true)
	#(no "right click or Esc" line: the controls aren't spelled out, a right
	#click / Esc still gives up the interrupt, see UICancelRouter)

func init_generic_stack_display(stack_object, show_ok):


	var announce = {
		"announce" :"generic_stack",
		"object" : stack_object,
		"is_blocking" : show_ok, #when not showing the ok button, it means it's an interrupt
		"storage": {},
		"current_delta" : 0.0,
		"show_ok": show_ok,
	}			
	var func_return = init_generic_stack(stack_object, announce)
	if (func_return):
		ongoing_announces.append(announce)					
		#set_announcer_minimum_time(3.0)
	return #exit after the first one			

func announce_from_stack(script):
#	if (_skip_announcer):
#		return
			
	var tasks = script.get_tasks()
	for task in tasks:		
		if _script_name_to_function.has(task.script_name):
			var announce = {
				"announce" :task.script_name,
				"object" : script,
				"is_blocking" : false,
				"storage": {},
				"current_delta" : 0.0,
			}			
			var func_return = call("init_" + _script_name_to_function[task.script_name], task, announce)
			while func_return is GDScriptFunctionState && func_return.is_valid():
				func_return = func_return.resume()
			if (func_return):
				ongoing_announces.append(announce)					
				set_announcer_minimum_time(3.0)
			return #found one so we exit early	
			


func init_generic_stack(script, announce):
	var storage = announce["storage"]
	var announce_scene = _STACK_GENERIC_SCENE.instance()
	announce_scene.load_from_event(script)
	
	#var announce_scene = StackEventDisplay.new(script)
	storage["scene"] = announce_scene
	
	add_child_to_board(announce_scene)

	if announce.get("show_ok", false):
		announce_scene.show_ok_button()	
				
	announce_scene.set_target_position(GENERIC_STACK_POSITION * cfc.hardcoded_positions_modifier)
	self.add_right_announce()		
	return true
	
#the process_* functions in Announcer return false if they are finished,
#true if they still have stuff to display		
func process_generic_stack(announce):		
	var storage = announce["storage"]
	var announce_scene:StackEventDisplay = storage["scene"]
	if announce_scene.is_finished():
		return false
	
	return true

func cleanup_generic_stack(announce):
	var storage = announce["storage"]
	var announce_scene = storage["scene"]
	if !announce_scene or not is_instance_valid(announce_scene):
		return		
	remove_child_from_board(announce_scene)	
	self.remove_right_announce()
	announce_scene.queue_free()
	
func init_receive_damage(script:ScriptTask, announce:Dictionary) -> bool:
	var storage = announce["storage"]
	storage["arrows"] = []
		

	var owner = script.owner
	var is_player_card = owner.is_player_card()

	#the attack and its damage are shown by the board's combat effects
	#(CombatFx: the attacker lunges, the card hit flashes, "-N")
	if CFConst.COMBAT_FX:
		return false

	#if the owner of the damage is a player,
	#we want to skip this thing to avoid
	#making a long announce of an event the players initiated themselves
	if is_player_card:
		return false	
	
	var amount = WCScriptingEngine.calculate_damage(script) #script.retrieve_integer_property("amount")

	#consolidate subjects. If the same subject is chosen multiple times, we'll multipy the damage
	# e.g. Spider man gets 3*1 damage = 3 damage
	var consolidated_subjects:= {}
	for card in script.subjects:
		if !consolidated_subjects.has(card):
			consolidated_subjects[card] = 0
		consolidated_subjects[card] += 1
	
	for card in consolidated_subjects.keys():
		var damage = amount * consolidated_subjects[card]
		
		var targeting_arrow = owner.targeting_arrow
		if !targeting_arrow:
			continue
		targeting_arrow = targeting_arrow.duplicate(DUPLICATE_USE_INSTANCING)
		owner.add_child(targeting_arrow)
		targeting_arrow.set_color_from_script(script.script_definition)		
		storage["arrows"].append(targeting_arrow)
		targeting_arrow.set_text(str(damage) + " DAMAGE")
		targeting_arrow.show_me()
		targeting_arrow.set_destination(card)
		targeting_arrow._draw_targeting_arrow()

	announce["is_blocking"] = true
	return true
	
func process_receive_damage(announce) -> bool:
	var storage = announce["storage"]
	var arrows = storage["arrows"]
	for arrow in arrows:
		arrow._draw_targeting_arrow()
	
	var object_deleted = announce.get("object_deleted", false)
	if object_deleted:
		announce["is_blocking"] = false
		return false
	
#	is_blocking = true
#	if current_delta > 	announcer_minimum_time:
#		return false
#	return true
	var interrupt_mode = gameData.theStack.interrupt_mode
	match interrupt_mode:
		GlobalScriptStack.InterruptMode.NOBODY_IS_INTERRUPTING :		
			announce["is_blocking"] = true
			if announce["current_delta"] > 	announcer_minimum_time:
				return false
			return true
#		GlobalScriptStack.InterruptMode.HERO_IS_INTERRUPTING,\
#		GlobalScriptStack.InterruptMode.FORCED_INTERRUPT_CHECK,\
#		GlobalScriptStack.InterruptMode.OPTIONAL_INTERRUPT_CHECK:
		_:
			announce["is_blocking"] = false
			if !gameData.theStack.has_script(announce["object"]) and\
				 (announce["current_delta"]  > 	announcer_minimum_time):
				return false
			return true
#		_:
#			is_blocking = true
#			if current_delta > 	announcer_minimum_time:
#				return false
#
#			return true		
	
func cleanup_receive_damage(announce):
	var storage = announce["storage"]	
	var arrows = storage["arrows"]
	for arrow in arrows:
		if arrow and is_instance_valid(arrow):	
			arrow.get_parent().remove_child(arrow)
			arrow.queue_free()


func init_simple_announce(settings:Dictionary, announce):
	#phase announces: compact banner at the top of the board (same duration
	#and same blocking as the former full screen announce)
	if settings.has("_phase_banner"):
		var banner_data = settings["_phase_banner"]
		var banner = _PHASE_BANNER_SCRIPT.new()
		banner.setup(banner_data.get("title", ""), banner_data.get("subtitle", ""), settings.get("duration", 3.0))
		announce["is_blocking"] = true
		announce["storage"]["announce"] = banner
		add_child_to_board(banner, announce)
		return
	var top_color:Color = settings.get("top_color", DEFAULT_TOP_COLOR)
	var bottom_color:Color = settings.get("bottom_color", DEFAULT_BOTTOM_COLOR)
	var bg_color:Color = settings.get("bg_color", DEFAULT_BG_COLOR)
	
	
	announce["is_blocking"] = true
	var storage = announce["storage"]
	var announce_scene = _SIMPLE_ANNOUNCE_SCENE.instance()
	if (settings.has("text")):
		 announce_scene .set_text(settings["text"])

	if (settings.has("bottom_text")):
		 announce_scene .set_text_bottom(settings["bottom_text"])	

	if (settings.has("top_text")):
		 announce_scene .set_text_top(settings["top_text"])	

	if (settings.has("subtitle_text")):
		 announce_scene .set_text_subtitle(settings["subtitle_text"])	
	
	if (settings.has("animation_style")):
		announce_scene .set_animation_style(settings["animation_style"])
		
	announce_scene.set_bg_colors(top_color, bottom_color)
	announce_scene.set_bg_color(bg_color)	
	
	if settings.has("top_texture_filename"):
		announce_scene.set_top_texture(settings["top_texture_filename"])
	if settings.has("bottom_texture_filename"):
		announce_scene.set_bottom_texture(settings["bottom_texture_filename"])		

	if settings.has("duration"):
		 announce_scene.set_duration(settings["duration"])

	if settings.has("scale"):
		announce_scene.set_scale(settings["scale"])

	add_child_to_board(announce_scene, announce)
	storage["announce"] = announce_scene
	
func process_simple_announce(announce) -> bool:
	var storage=announce["storage"]
#	var tmp = 1
	if !storage["announce"].ongoing:
		return false
	return true
	
func cleanup_simple_announce(announce):
	var storage=announce["storage"]	
	var announce_scene = storage["announce"]
	if !announce_scene or not is_instance_valid(announce_scene):
		return	
	remove_child_from_board(announce_scene)
	announce_scene.queue_free()
	pass

func simple_announce (settings:Dictionary, force:bool = false):
	if is_announce_ongoing():
		if (force):
			cleanup()
		else:
			return false
	var announce = {
		"announce" :"simple_announce",
		"object" : settings,
		"is_blocking" : false,
		"storage": {},
		"current_delta" : 0.0,
		"set_as_toplevel": true
	}	
	var func_return = call("init_simple_announce", settings, announce)
	while func_return is GDScriptFunctionState && func_return.is_valid():
		func_return = func_return.resume()
	ongoing_announces.append(announce)	
	return true


func init_black_cover(top_object, announce):
	var storage = announce["storage"]
	
	var announce_scene = ColorRect.new()
	announce_scene.self_modulate = Color(0,0,0,0.4)
	var screen_size = get_viewport().size/cfc.screen_scale
	announce_scene.rect_size = screen_size
	announce_scene.rect_position = Vector2(0, 0)

	add_child_to_board(announce_scene, announce)
	storage["z_index"] = top_object.z_index
	top_object.z_index = cfc.NMAP.board.get_options_menu_z_index() + 10
	storage["announce"] = announce_scene
	storage["is_ongoing"] = true
	
func process_black_cover(announce) -> bool:
	var storage=announce["storage"]
	if storage["is_ongoing"]:
		return true
	return false
	
func cleanup_black_cover(announce):
	var storage=announce["storage"]	
	var announce_scene = storage["announce"]
	if !announce_scene or not is_instance_valid(announce_scene):
		return
	remove_child_from_board(announce_scene)
	announce_scene.queue_free()
	var top_object = announce["object"]
	top_object.z_index = storage["z_index"]

func black_cover (top_object, force:bool = false):
	var announce = {
		"announce" :"black_cover",
		"object" : top_object,
		"is_blocking" : false,
		"storage": {},
		"current_delta" : 0.0,
		"set_as_toplevel": true
	}	
	var func_return = call("init_black_cover", top_object, announce)
	while func_return is GDScriptFunctionState && func_return.is_valid():
		func_return = func_return.resume()
	ongoing_announces.append(announce)	
	return true

func stop_black_cover():
	for announce in ongoing_announces:
		if announce["announce"] == "black_cover":
			announce["storage"]["is_ongoing"] = false
		
func reset():
	for announce in ongoing_announces:
		cleanup(announce)
	ongoing_announces = []
	right_screen_announces = 0	
	
