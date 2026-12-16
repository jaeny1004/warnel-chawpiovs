# warning-ignore-all:UNUSED_ARGUMENT
# warning-ignore-all:RETURN_VALUE_DISCARDED
class_name HeroDeckSelect
extends MarginContainer

#onready var lobby = find_parent("Lobby")
#onready var playerName := $PlayerName
#onready var kick := $Kick

var my_owner = 0
var my_index = 0
var hero_id = ""
var deck_id = 0
var decks_data := []
var decks_index := {}

var players_mode = 1

var _needs_refresh = 0
var item_id_to_deck_id = {}
var deck_id_to_item_id = {}
var enable_deck_container = true
#UI 4-2-3: deck details button, deck status, hero without a deck
const Rules = preload("res://src/wc/content/DeckRules.gd")
const ContentUI = preload("res://src/wc/content/ContentUI.gd")
var deck_details_button: Button = null
var deck_status: Label = null
#
#shortcuts
# 
onready var playerName := get_node("%PlayerName")
onready var deckSelect := get_node("%DeckSelect")
onready var hero_picture := get_node("%HeroPicture")
onready var hero_picture_12 := get_node("%HeroPictureMode12")
onready var lobby = find_parent("TeamSelection")
onready var h_highlights =  get_node("%HorizontalHighlights")
onready var v_highlights =  get_node("%VerticalHighlights")
onready var deck_container:DeckContainer = get_node("%DeckContainer")
onready var deck_select: OptionButton = get_node("%DeckSelect")

func _ready():
	# Create a Panel and apply a StyleBoxFlat with rounded corners
	var style_box = WCUtils.theme_flatbox_1()
	$PanelContainer.add_stylebox_override("panel", style_box)
	
	var screen_size = get_viewport().size/cfc.screen_scale
	if screen_size.x <= 1800:
		enable_deck_container = false
		deck_container.visible = false
		_on_deck_container_resized(Vector2(0,0))
		
	playerName.connect("item_selected", self, "_on_owner_changed")
	deckSelect.connect("item_selected", self, "_on_deck_changed")
	deck_container.connect("resize_done", self, "_on_deck_container_resized")
	_add_deck_tools()
	_ui44_row()
	_load_players()
	set_players_mode()

func get_hero_id():
	return hero_id	

func set_players_mode(value = 0):
	var previous_value = players_mode
	if value == previous_value:
		return
		
	if value:
		players_mode = value


		
	if players_mode == 1:
		var source_container = $PanelContainer/Mode234
		var dest_container = $PanelContainer/Mode1	
			
		for c in source_container.get_node("HeroContainer").get_children():
			source_container.get_node("HeroContainer").remove_child(c)
			dest_container.get_node("HeroContainer").add_child(c)		

		if source_container.has_node("DeckContainer"):
			var c = source_container.get_node("DeckContainer") 
			source_container.remove_child(c)
			dest_container.get_node("DeckContainer").add_child(c)
			dest_container.get_node("DeckContainer").rect_min_size = c.rect_min_size			
		
		select_tab("Mode1")
	elif (players_mode > 1):
		var source_container = $PanelContainer/Mode1
		var dest_container = 	$PanelContainer/Mode234	
			
		for c in source_container.get_node("HeroContainer").get_children():
			source_container.get_node("HeroContainer").remove_child(c)
			dest_container.get_node("HeroContainer").add_child(c)		

		if source_container.has_node("DeckContainer"):
			var c = source_container.get_node("DeckContainer")
			if c.has_node("DeckContainer"):
				var gc = c.get_node("DeckContainer")
				c.remove_child(gc)
				dest_container.add_child(gc)			
		

		select_tab("Mode234")	


	
	if players_mode in [1, 2]:
		hero_picture_12.visible = true
		hero_picture.visible = false
	else:
		hero_picture_12.visible = false
		hero_picture.visible = true	
		resize_hero_picture()	
	if _ui44:
		#UI 4-4-1: the portrait in every mode (the row layout)
		hero_picture_12.visible = false
		hero_picture.visible = true
		resize_hero_picture()

	_update_deck_status()
	if deck_id:
		#Refresh everything
		#aggressive but ensures proper size
		load_deck_contents(decks_index.get(deck_id, {}))
	resize()

func select_tab(tab_name):
	for tab in $PanelContainer.get_children():
		tab.visible = false

	get_node("%" + tab_name).visible = true
	#cfc.default_button_focus(get_node("%" + tab_name))


func _on_deck_container_resized(new_size):
	if _ui44:
		#UI 4-4-1: no card strip: the slot is the row's own size
		$PanelContainer.rect_min_size = Vector2(0, 0)
		$PanelContainer/Mode1/DeckContainer.rect_min_size = Vector2(0, 0)
		rect_min_size = Vector2(0, 0)
		return
	if !enable_deck_container:
		new_size = Vector2(0, 0)
	rect_min_size = Vector2(0,0)
	rect_size = Vector2(0,0)
	var target_size_x = 0
	var target_size_y = 0
	match players_mode:
		1:
			target_size_x = new_size.x
			target_size_y = hero_picture_12.rect_size.y  + new_size.y
			var _tmp =1
		2:
			target_size_x = hero_picture_12.rect_size.x + 20 + new_size.x
			target_size_y = hero_picture_12.rect_size.y 		
		_:
			target_size_x = hero_picture.rect_size.x + 20 + new_size.x
			target_size_y = hero_picture.rect_size.y
	
	if target_size_x:
		$PanelContainer.rect_min_size.x = target_size_x 
		$PanelContainer.rect_size.x = $PanelContainer.rect_min_size.x
		$PanelContainer/Mode1/DeckContainer.rect_min_size.x =new_size.x 
		$PanelContainer/Mode1/DeckContainer.rect_size.x = new_size.x
	if target_size_y:
		$PanelContainer.rect_min_size.y = target_size_y 
		$PanelContainer.rect_size.y = $PanelContainer.rect_min_size.y
		$PanelContainer/Mode1/DeckContainer.rect_min_size.y = new_size.y
		$PanelContainer/Mode1/DeckContainer.rect_size.y = new_size.y 
	var _tmp = $PanelContainer.rect_size
	var _tmp1 = 1		

func resize_hero_picture():
	var screen_size = get_viewport().size/cfc.screen_scale
	if _ui44:
		var side = UI44_PORTRAIT.get(players_mode, 110)
		hero_picture.rect_min_size = Vector2(side, side)
		hero_picture.rect_size = hero_picture.rect_min_size
		return
	#(UI 4-2-3: 34 pixels less in height for the "Deck details" button)
	if screen_size.x > 1800:
		hero_picture.rect_min_size = Vector2(140, 166)
		if players_mode == 4:
			#(UI 4-4: 4 heroes fit above the footer bar)
			hero_picture.rect_min_size = Vector2(100, 84)
	else:		
		hero_picture.rect_min_size = Vector2(100, 66)
		if players_mode == 4:
			hero_picture.rect_min_size = Vector2(70, 40)				
	hero_picture.rect_size = hero_picture.rect_min_size	
	
func resize():
	var screen_size = get_viewport().size/cfc.screen_scale
	if screen_size.x > 1800:
		hero_picture_12.rect_min_size = Vector2(300, 300)
	else:		
		hero_picture_12.rect_min_size = Vector2(200, 200)
		playerName.clip_text = true
	
	resize_hero_picture()
	hero_picture_12.rect_size = hero_picture_12.rect_min_size	
	h_highlights.rect_min_size = hero_picture.rect_min_size
	v_highlights.rect_min_size = hero_picture.rect_min_size
	h_highlights.rect_size = hero_picture.rect_size
	v_highlights.rect_size = hero_picture.rect_size	
	
func set_idx(idx):
	my_index = idx
	
func _load_players():
	var players:Dictionary = gameData.network_players
	for player in players:
		playerName.add_item(players[player].name, players[player].id)
	set_owner(1)
	if (not cfc.is_game_master()):
		playerName.set_disabled(true)
	if (players.size() < 2):
		playerName.hide()

func _toggle_gui():
	var my_owner_network_id = gameData.get_player_by_index(my_owner).network_id
	if (cfc.get_network_unique_id() == my_owner_network_id) :
		deckSelect.set_disabled(false)
	else:
		deckSelect.set_disabled(true)	
	
func set_owner (id):
	var playerSelector:OptionButton = get_node("%PlayerName")
	playerSelector.select(playerSelector.get_item_index(id))
	my_owner = id
	_toggle_gui()
		
#single player: the deck editor comes back to this team selection, with the
#heroes and decks chosen (see DeckEdit.back_to_decks)
func _remember_team_for_deck_editor():
	gameData.deck_editor_return = {}
	if gameData.is_multiplayer_game:
		return
	gameData.deck_editor_return = {"hero_id": self.hero_id,
			"callback": lobby.get_menu_command_callback_data()}

func _on_deck_changed(index):
	var my_owner_network_id = gameData.get_player_by_index(my_owner).network_id
	var new_deck_id = item_id_to_deck_id.get(deckSelect.get_item_id(index))	
	if typeof(new_deck_id) == TYPE_STRING:
		match new_deck_id:
			"__dl__":
				lobby.display_download_menu()
				deck_select.select(0)
				return
			"__edit__":
				_remember_team_for_deck_editor()
				get_tree().current_scene.queue_free()	
				gameData.disconnect_from_network()
				gameData.editor_deck_data = deck_container.original_deck_data
				get_tree().change_scene(CFConst.PATH_CUSTOM + 'deckbuilder/DeckEdit.tscn')
				return	
			"__create__":
				_remember_team_for_deck_editor()
				get_tree().current_scene.queue_free()	
				gameData.disconnect_from_network()
				gameData.menu_command = {
					"page": "create_deck",
					"hero_id": self.hero_id
				}
				get_tree().change_scene(CFConst.PATH_CUSTOM + 'deckbuilder/DeckManagement.tscn')
				return
			"__none__":
				_update_deck_status()
				return
			"__draft__":
				#TODO will need to return to this page somehow
				get_tree().current_scene.queue_free()	
				gameData.disconnect_from_network()
				gameData.menu_command = {
					"hero_id": self.hero_id,
					"callback":lobby.get_menu_command_callback_data()
				}
				get_tree().change_scene(CFConst.PATH_CUSTOM + 'deckbuilder/Drafter.tscn')
				return				
		return

	var deck_data = decks_index[new_deck_id]		
	if (cfc.get_network_unique_id() == my_owner_network_id) :
		lobby.deck_changed(deck_data, my_index )
		
	load_deck_contents(deck_data)
	_update_deck_status()

func reset_deck_contents():
	decks_data = []
	deck_container.reset()

func load_deck_contents(deck_info):
	reset_deck_contents()
	var settings = 	{
			"show_hero": false,
			"show_headers": false,
			"show_deck_info": false,
			"scrollable" :false,
			"can_add_cards": false,
			"columns": 6,
			"max_size_x": 1200 * cfc.hardcoded_positions_modifier.x,
			"max_size_y": 600	* cfc.hardcoded_positions_modifier.y		
	}
	match players_mode:
		1:
			#(UI 4-4: the team panel is narrower, next to the larger hero grid)
			settings["max_size_x"] = 700 * cfc.hardcoded_positions_modifier.x
		2:
			settings["columns"] = 7
			settings["margin_top"] = 10
			settings["margin_left"] = -25
			settings["max_size_x"] = 850 * cfc.hardcoded_positions_modifier.x
			settings["max_size_y"] = (hero_picture_12.rect_min_size.y + 300) * cfc.hardcoded_positions_modifier.y			
		_:
			settings["columns"] = 9
			#(UI 4-4: inside the team panel, next to the hero grid)
			settings["max_size_x"] = 480 * cfc.hardcoded_positions_modifier.x
			settings["max_size_y"] = (hero_picture.rect_min_size.y + 50) * cfc.hardcoded_positions_modifier.y

			
	deck_container.setup(settings)
	if enable_deck_container:
		deck_container.load_cards(deck_info)

#deck change notification from a remote caller
func set_deck (deck_data, caller_id):
	var _deck_id = deck_data.id
	var index = deck_id_to_item_id.get(_deck_id, -1)
	if index <0: #deck doesn't exist on my side, I need to download it
		_needs_refresh = _deck_id
		print_debug("requesting deck download for " + str(_deck_id))		
		lobby.request_deck_data(caller_id, _deck_id)

	else:
		deckSelect.select(index)
		deck_id = _deck_id

func refresh_decks(new_decks_data = {}):
	#keep the currently selected index in tmp variable,
	#unless it was previsouly set during a download request
	if !_needs_refresh:
		var item_id = deckSelect.get_item_id(deckSelect.get_selected())
		_needs_refresh = item_id_to_deck_id.get(item_id, 0)

	#reload our hero to refresh the deck list
	load_hero(hero_id, new_decks_data)

	#set the correct selected item again
	if deck_id_to_item_id.has(_needs_refresh):
		var index = deckSelect.get_item_index(deck_id_to_item_id.get(_needs_refresh))
		deckSelect.select(index)
	print_debug("received download for " + str(_needs_refresh))	
	_needs_refresh = 0
	#_on_deck_changed(deckSelect.selected)	
	
func _on_owner_changed(id):
	if cfc.is_game_master():
		#item_selected passes the id which is 0 indexed, but players are 1 indexed
		my_owner = id+1 
		_toggle_gui()
		lobby.owner_changed(id, my_index)

func card_image_download_complete(card_id):
	if card_id != hero_id:
		return
	reload_texture()

func reload_texture(callback_owner = null):
	if !hero_id:
		return
	var imgtex = cfc.get_hero_portrait(hero_id, callback_owner)
	if (imgtex):	
		hero_picture.texture = imgtex

		var filename = cfc.get_display_img_filename(hero_id)	
		var new_img = WCUtils.load_img(filename)
		if new_img:
			var imgtex2 = ImageTexture.new()
			imgtex2.create_from_image(new_img)	
			hero_picture_12.texture = imgtex2
			#hero_picture_12.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			# In case the generic art has been modulated, we switch it back to normal colour
			hero_picture_12.self_modulate = Color(1,1,1)
		else:
			var fallback_texture = cfc.fallback_hero_card_texture(hero_id)
			hero_picture_12.texture = fallback_texture
		
		resize()
	else:
		hero_picture.texture = null	
		hero_picture_12.texture = null	
		
func load_hero(_hero_id, _decks_data = []):
	hero_id = _hero_id
	
	reset_deck_contents()
	deck_select.clear()
	decks_index = {}
	
	var last_deck_id = 0 	
	if _decks_data:
		decks_data = _decks_data.duplicate(true)
	if (hero_id):
		if !decks_data:
			decks_data = cfc.get_deck_data_for_hero(hero_id)
		reload_texture(self)
		last_deck_id = load_last_used_deck(hero_id)
	if (decks_data):	
		var current_idx = 0
		item_id_to_deck_id = {}
		deck_id_to_item_id = {}
		var hero_name = cfc.get_card_name_by_id(hero_id)		
		for deck_data in decks_data:
			var deck_name: String = deck_data.get("name", "NO NAME")
			deck_name = deck_name.replacen(hero_name, "").trim_prefix(" ")
			deck_name = deck_name.trim_prefix("- ")
			decks_index[deck_data.id] = deck_data
			item_id_to_deck_id[current_idx] = deck_data.id
			deck_id_to_item_id[deck_data.id] = current_idx
			deck_select.add_item(deck_name, current_idx)
			if str(deck_data.id) == str(last_deck_id):
				deck_select.select(deck_select.get_item_count() -1)
			current_idx += 1
		
		var additional_entries = {
			"__dl__" : "...MarvelCDB Download",
			"__edit__": "...Edit this Deck",
			"__create__": "...Create a new deck for " + hero_name,
			"__draft__": "...Draft a deck for " + hero_name
			}
		for key in additional_entries:
			deck_select.add_item(additional_entries[key], current_idx)
			item_id_to_deck_id[current_idx] = key 
			deck_id_to_item_id[key] = current_idx
			current_idx += 1				
		#UI 4-4-2: decks that can't be used: warning icon, not selectable
		_ui44_mark_decks()
		#force refresh of selected data	
		_on_deck_changed(deckSelect.selected)		
	elif hero_id:
		#no deck for this hero: nothing is created automatically, the player
		#can create / download one (the battle can't start without a deck)
		var hero_name = cfc.get_card_name_by_id(hero_id)
		item_id_to_deck_id = {}
		deck_id_to_item_id = {}
		var entries = [["__none__", tr("(no deck)")],
				["__create__", "...Create a new deck for " + hero_name],
				["__dl__", "...MarvelCDB Download"],
				["__draft__", "...Draft a deck for " + hero_name]]
		for i in entries.size():
			deck_select.add_item(entries[i][1], i)
			item_id_to_deck_id[i] = entries[i][0]
			deck_id_to_item_id[entries[i][0]] = i
		deck_select.select(0)
	else:
		hero_picture.texture = null	
		hero_picture_12.texture = null
	_update_deck_status()


func load_last_used_deck(my_hero_id):
	var last_deck_used = cfc.game_settings.get("last_deck", {})	
	return last_deck_used.get(my_hero_id, 0)

func gain_focus():
	if gamepadHandler.is_mouse_input():
		return
		
	var v = $Panel/VerticalHighlights
	v.visible = true
	var h = $Panel/HorizontalHighlights
	h.visible = true
	match players_mode:
		1, 2:
			h.rect_size = hero_picture_12.rect_size
			#$HorizontalHighlights.rect_position = rect_position
			v.rect_size = hero_picture_12.rect_size				
		_:
			h.rect_size = hero_picture.rect_size
			#$HorizontalHighlights.rect_position = rect_position
			v.rect_size = hero_picture.rect_size	
	
func lose_focus():
	var v = v_highlights
	var h = h_highlights	
	v.visible = false
	h.visible = false
	


func _on_HeroPicture_focus_entered():
	gain_focus()


func _on_HeroPicture_focus_exited():
	lose_focus()


func _on_HeroPicture_gui_input(event):
	if event is InputEventMouseButton: 
		if event.button_index == BUTTON_LEFT and event.pressed:
			#Tell the server I don't want this hero
			lobby.request_release_hero_slot(hero_id)
	elif event is InputEvent:
		if event.is_action_pressed("ui_accept"):	
			#Tell the server I don't want this hero
			lobby.request_release_hero_slot(hero_id)


func _on_HeroPictureMode12_focus_entered():
	gain_focus()


func _on_HeroPictureMode12_focus_exited():
	lose_focus()


func _on_HeroPictureMode12_gui_input(event):
	_on_HeroPicture_gui_input(event)


#
# UI 4-2-3: deck details / choice, deck status line
#

func _add_deck_tools():
	var parent = deck_select.get_parent()
	deck_details_button = ContentUI.button(tr("Deck details"), 18)
	deck_details_button.name = "DeckDetailsButton"
	deck_details_button.rect_min_size.x = 200
	deck_details_button.connect("pressed", self, "_on_deck_details_pressed")
	parent.add_child(deck_details_button)
	parent.move_child(deck_details_button, deck_select.get_index() + 1)
	deck_status = ContentUI.label("", 16, null, true)
	deck_status.name = "DeckStatus"
	deck_status.rect_min_size.x = 200
	parent.add_child(deck_status)
	parent.move_child(deck_status, deck_details_button.get_index() + 1)
	_update_deck_status()

func _on_deck_details_pressed():
	if !hero_id:
		return
	if !decks_index:
		_on_deck_changed(deck_id_to_item_id.get("__create__", 0))
		return
	lobby.show_deck_picker(my_index)

func get_selected_deck_id():
	var item = deckSelect.get_item_id(deckSelect.get_selected()) if deckSelect.get_selected() >= 0 else -1
	var id = item_id_to_deck_id.get(item, 0)
	return 0 if typeof(id) == TYPE_STRING else id

#selects a deck of this hero (same as choosing it in the list); false if
#the deck isn't in the list
func select_deck(new_deck_id) -> bool:
	for key in deck_id_to_item_id:
		if typeof(key) != TYPE_STRING and str(key) == str(new_deck_id):
			var index = deckSelect.get_item_index(deck_id_to_item_id[key])
			deckSelect.select(index)
			_on_deck_changed(index)
			return true
	return false

#the deck editor on a deck of this hero, back here afterwards
func edit_deck(edit_deck_id):
	var data = decks_index.get(edit_deck_id, {})
	if !data:
		return
	_remember_team_for_deck_editor()
	get_tree().current_scene.queue_free()	
	gameData.disconnect_from_network()
	gameData.editor_deck_data = data
	get_tree().change_scene(CFConst.PATH_CUSTOM + 'deckbuilder/DeckEdit.tscn')

func _update_deck_status():
	if !deck_status:
		return
	if deck_details_button:
		deck_details_button.text = tr("Deck details") if decks_index or !hero_id else tr("Create a deck")
		deck_details_button.visible = hero_id != ""
	if _ui44_name:
		_ui44_name.text = cfc.get_card_name_by_id(hero_id) if hero_id else ""
		#(an empty slot: no row, no box)
		_ui44_name.get_parent().get_parent().visible = hero_id != ""
		$PanelContainer.self_modulate.a = 1.0 if hero_id else 0.0
	if _ui44:
		_ui44_status()
		return
	#3 or 4 heroes: no room for a status line, the button tells it
	var compact = players_mode > 2 and !_ui44
	deck_status.visible = !compact
	if deck_details_button:
		deck_details_button.add_color_override("font_color", Color(1, 1, 1))
	if !hero_id:
		deck_status.text = ""
		return
	if !decks_index:
		deck_status.text = tr("No deck for this hero: create or download one to play.")
		deck_status.add_color_override("font_color", ContentUI.COLOR_ERROR)
		if compact:
			deck_details_button.add_color_override("font_color", ContentUI.COLOR_ERROR)
			deck_details_button.hint_tooltip = deck_status.text
		return
	var selected = decks_index.get(get_selected_deck_id(), {})
	if !selected:
		deck_status.text = tr("No deck chosen.")
		deck_status.add_color_override("font_color", ContentUI.COLOR_ERROR)
		return
	var result = Rules.validate(selected)
	var stats = result["stats"]
	var text = tr("Cards: %d") % stats["total"]
	var color = ContentUI.COLOR_OK
	if !result["rules_valid"]:
		text += "  " + tr("Deck rules: %d problem(s)") % (result["data_errors"].size() + result["errors"].size())
		color = ContentUI.COLOR_ERROR
	elif result["warnings"]:
		#(UI 4-4-3: no "rules OK" wording)
		text += "  " + UI44.t("UI44_DECK_RULES_WARNINGS", "Deck rules: %d warning(s)") % result["warnings"].size()
		color = ContentUI.COLOR_WARN
	deck_status.text = text
	deck_status.add_color_override("font_color", color)
	deck_details_button.hint_tooltip = text
	if compact:
		deck_details_button.add_color_override("font_color", color)
		if !result["rules_valid"]:
			deck_details_button.text = tr("Deck details") + " (" + tr("rule problem") + ")"


#
# UI 4-4-1: a team slot as one row: the portrait, then the hero's name, the
# deck list, "Deck details" (the deck's cards, DeckPicker) and the deck's
# status. The deck's cards are no longer laid out in the slot.
#
const UI44 = preload("res://src/wc/ui/UI44.gd")
#portrait side by number of heroes
const UI44_PORTRAIT := {1: 150, 2: 140, 3: 124, 4: 104}
var _ui44 := false
var _ui44_name: Label = null

func _ui44_row():
	_ui44 = true
	enable_deck_container = false
	deck_container.visible = false
	var hero_box = deck_select.get_parent()
	var panel = hero_picture.get_parent()
	var row = HBoxContainer.new()
	row.name = "UI44Row"
	row.add_constant_override("separation", 16)
	hero_box.add_child(row)
	hero_box.move_child(row, panel.get_index())
	UI44.reparent(panel, row)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var info = VBoxContainer.new()
	info.name = "UI44Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGN_CENTER
	info.add_constant_override("separation", 6)
	row.add_child(info)
	_ui44_name = Label.new()
	_ui44_name.name = "UI44HeroName"
	_ui44_name.clip_text = true
	_ui44_name.add_font_override("font", UI44.heavy_font(28, UI44.IVORY))
	_ui44_name.add_color_override("font_color", UI44.IVORY)
	info.add_child(_ui44_name)
	var tools = HBoxContainer.new()
	tools.name = "UI44Tools"
	tools.add_constant_override("separation", 10)
	info.add_child(tools)
	UI44.reparent(deck_select, tools)
	deck_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_select.rect_min_size = Vector2(200, 50)
	deck_select.clip_text = true
	deck_select.add_font_override("font", UI44.body_font(20))
	UI44.reparent(deck_details_button, tools)
	deck_details_button.rect_min_size = Vector2(150, 50)
	deck_details_button.size_flags_horizontal = 0
	UI44.style_button(deck_details_button, "normal", 20, 50)
	UI44.reparent(deck_status, info)
	deck_status.rect_min_size.x = 0
	deck_status.add_font_override("font", UI44.body_font(19))
	$PanelContainer.add_stylebox_override("panel", UI44.flat(Color(UI44.SURFACE.r, UI44.SURFACE.g, UI44.SURFACE.b, 0.55), UI44.GOLD, 2, Vector2(14, 10)))


#
# UI 4-4-2: no "Cards: 40  Deck rules: OK" line in the slot. A deck that
# can't be used gets a small warning icon (its reasons in the tooltip), in
# the list and next to it when it is the chosen one. The rules and the
# check before the next step are unchanged.
#
const _UI44_WARN_ICON = preload("res://assets/icons/cant_play.png")
var _ui44_warn: TextureRect = null

func _ui44_deck_problem(deck) -> String:
	if !deck:
		return tr("No deck chosen.")
	var result = Rules.validate(deck)
	if result["rules_valid"]:
		return ""
	var text = tr("Deck rules: %d problem(s)") % (result["data_errors"].size() + result["errors"].size())
	var details = Rules.describe(result)
	return text + ("\n" + details if details else "")

func _ui44_mark_decks():
	if !_ui44:
		return
	var selected_item = deck_select.get_selected_id()
	for i in deck_select.get_item_count():
		var item = deck_select.get_item_id(i)
		var id = item_id_to_deck_id.get(item, null)
		if id == null or typeof(id) == TYPE_STRING:
			continue
		var problem = _ui44_deck_problem(decks_index.get(id, {}))
		if problem:
			deck_select.set_item_icon(i, _UI44_WARN_ICON)
			#(the deck already chosen stays chosen: the next step checks it)
			deck_select.set_item_disabled(i, item != selected_item)

func _ui44_status():
	deck_status.visible = false
	deck_status.text = ""
	if !_ui44_warn:
		_ui44_warn = TextureRect.new()
		_ui44_warn.name = "UI44DeckWarning"
		_ui44_warn.texture = _UI44_WARN_ICON
		_ui44_warn.expand = true
		_ui44_warn.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_ui44_warn.rect_min_size = Vector2(30, 30)
		_ui44_warn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_ui44_warn.mouse_filter = Control.MOUSE_FILTER_STOP
		var tools = deck_select.get_parent()
		tools.add_child(_ui44_warn)
		tools.move_child(_ui44_warn, deck_select.get_index() + 1)
	var problem = ""
	if hero_id:
		if !decks_index:
			problem = tr("No deck for this hero: create or download one to play.")
		else:
			problem = _ui44_deck_problem(decks_index.get(get_selected_deck_id(), {}))
	_ui44_warn.visible = problem != ""
	_ui44_warn.hint_tooltip = problem
	deck_select.hint_tooltip = problem
