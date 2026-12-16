class_name GameOver
extends Control

const UI44 = preload("res://src/wc/ui/UI44.gd")
const ComicBurst44 = preload("res://src/wc/ui/ComicBurst44.gd")


# Declare member variables here. Examples:
# var a = 2
# var b = "text"

func defeat(_outcome: Dictionary = {}):
	get_node("%Title").text = "Game Over (Defeat)"
	_result = "defeat"
	_apply_ui44()

#outcome: what the battle gave (cfc.progression.finish_battle). The unlock
#rules (the legacy Adventure Mode ones too) are in ProgressionManager: this
#screen only shows the result
func victory(outcome: Dictionary = {}):
	get_node("%Title").text = "Game Over (Victory)"
	_result = "victory"
	
	var new_content = outcome.get("new_content", {})
	var unlocked_hero_ids = new_content.get("heroes", [])
	var unlocked_scenario_ids = new_content.get("scenarios", [])
	
	var texture1 = null
	var texture2 = null
	var unlockedmsg = ""
	if unlocked_hero_ids:
		texture1 = cfc.get_hero_portrait(unlocked_hero_ids[0])
		unlockedmsg = "New Hero Unlocked!"
		if unlocked_hero_ids.size()> 1:
			texture2 = cfc.get_hero_portrait(unlocked_hero_ids[1])
			unlockedmsg = "New Heroes Unlocked!"			
	elif unlocked_scenario_ids:
		var villain = ScenarioDeckData.get_first_villain_from_scheme(unlocked_scenario_ids[0])
		if (villain):
			var display_name = villain["shortname"]
			texture1 = cfc.get_villain_portrait(villain["_code"])			
			unlockedmsg = "New Villain Unlocked: " + display_name

	if texture1:
		var texture_rect = get_node("%TextureRect")
		var msg = get_node("%UnlockMsg")
		texture_rect.texture = texture1
		texture_rect.visible = true
		msg.text = unlockedmsg
		msg.visible = true
	if texture2:
		var texture_rect = get_node("%TextureRect2")
		texture_rect.texture = texture2
		texture_rect.visible = true
	_unlock_key = unlockedmsg
	_unlock_name = ""
	if unlocked_scenario_ids and !unlocked_hero_ids and texture1:
		_unlock_key = "New Villain Unlocked: "
		_unlock_name = unlockedmsg.replace("New Villain Unlocked: ", "")
	_apply_ui44()

# Called when the node enters the scene tree for the first time.
func _ready():
	if OS.get_name() == "HTML5":
		get_node("%PromoLabel").visible = true
	else:
		get_node("%PromoLabel").visible = false
	resize()
	set_as_toplevel(true)
	if cfc.NMAP.has("board"):
		cfc.NMAP.board.disable_focus_mode()
	
	#Todo add support for multiplayer as well
	if gameData.is_multiplayer_game:
		get_node("%RetryButton").visible = false
		get_node("%NewGameButton").visible = false
	
	cfc.buttons_grab_focus_on_mouse_entered(self)		
	_apply_ui44()
	get_node("%OKButton").grab_focus()
	pass



func resize():
	var target_size = get_viewport().size/cfc.screen_scale
	$CenterContainer.rect_size = target_size
	$CenterContainer/ColorRect.rect_min_size = $CenterContainer/MarginContainer.rect_size + Vector2(20, 20)	
	if has_node("UI44Dim"):
		get_node("UI44Dim").rect_size = target_size

func _on_Button_pressed():
	cfc.NMAP.board._close_game()


func _on_Link_pressed():
	OS.shell_open(get_node("%Link").text)


func _on_RetryButton_pressed():
	gameData.restart_game(self)


func _on_NewGameButton_pressed():
	cfc.NMAP.board._close_game(CFConst.PATH_CUSTOM + 'lobby/TeamSelection.tscn')


# ---------------------------------------------------------------- UI 4-4
# (ui44_design_pack/mockups/11_victory.png, 12_defeat.png): a panel over
# the dimmed board, a gold (victory) or red (defeat) line at its top, the
# big result, a subtitle, the unlock in a box, then Retry / New game / Main
# menu (victory: New game in gold; defeat: Retry in red). Same buttons,
# names and signals as before.
var _result := ""
var _unlock_key := ""
var _unlock_name := ""
var _subtitle: Label = null
var _question: Label = null

func _apply_ui44() -> void:
	var center = get_node_or_null("CenterContainer")
	if !center or !is_inside_tree():
		return
	theme = UI44.menu_theme()
	var dim = get_node_or_null("UI44Dim")
	if !dim:
		dim = ColorRect.new()
		dim.name = "UI44Dim"
		dim.color = Color(0.02, 0.03, 0.07, 0.62)
		dim.anchor_right = 1
		dim.anchor_bottom = 1
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(dim)
		move_child(dim, 0)
	center.get_node("ColorRect").visible = false
	var margin = center.get_node("MarginContainer")
	#UI 4-4-1: a larger panel, more room around the text
	for side in ["left", "right"]:
		margin.add_constant_override("margin_" + side, 56)
	margin.add_constant_override("margin_top", 44)
	margin.add_constant_override("margin_bottom", 52)
	var victory = _result != "defeat"
	var accent = UI44.GOLD if victory else Color("ff5a5f")
	var box = UI44.panel_box(0)
	box.set_border_width_all(2)
	box.border_width_top = 6
	box.border_color = accent
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = 26
	if margin.has_node("UI44PanelDrawer"):
		margin.get_node("UI44PanelDrawer").style = box
		margin.update()
	else:
		UI44.draw_panel_behind(margin, box)
	var vbox = margin.get_node("VBoxContainer")
	vbox.add_constant_override("separation", 18)
	vbox.rect_min_size.x = 640
	var title = get_node("%Title")
	title.align = Label.ALIGN_CENTER
	#(a big, heavy title with a comic shadow and a quiet burst behind it)
	title.add_font_override("font", UI44.heavy_font(108, accent))
	title.add_color_override("font_color", accent)
	title.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
	title.add_constant_override("shadow_offset_x", 5)
	title.add_constant_override("shadow_offset_y", 6)
	title.rect_min_size.y = 150
	title.valign = Label.VALIGN_CENTER
	var burst = title.get_node_or_null("UI44Burst")
	if !burst:
		burst = ComicBurst44.new()
		burst.name = "UI44Burst"
		for a in ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom"]:
			burst.set(a, 0.5)
		burst.margin_left = -380
		burst.margin_right = 380
		burst.margin_top = -112
		burst.margin_bottom = 112
		title.add_child(burst)
	burst.color = accent
	burst.update()
	if _result:
		title.text = UI44.t("GAMEOVER_VICTORY_TITLE", "Victory!") if victory else UI44.t("GAMEOVER_DEFEAT_TITLE", "Defeat")
	if !_subtitle:
		_subtitle = Label.new()
		_subtitle.name = "Subtitle"
		_subtitle.align = Label.ALIGN_CENTER
		_subtitle.add_font_override("font", UI44.heavy_font(32, UI44.IVORY))
		_subtitle.add_color_override("font_color", UI44.IVORY)
		vbox.add_child(_subtitle)
		vbox.move_child(_subtitle, title.get_index() + 1)
	_subtitle.text = UI44.t("GAMEOVER_VICTORY_SUB", "Scenario cleared") if victory else UI44.t("GAMEOVER_DEFEAT_SUB", "Scenario failed")
	_subtitle.visible = _result != ""
	var msg = get_node("%UnlockMsg")
	msg.align = Label.ALIGN_CENTER
	msg.valign = Label.VALIGN_CENTER
	msg.autowrap = true
	msg.rect_min_size = Vector2(640, 70)
	msg.add_font_override("font", UI44.heavy_font(27, UI44.GOLD))
	msg.add_color_override("font_color", UI44.GOLD)
	msg.add_stylebox_override("normal", UI44.flat(UI44.SURFACE, UI44.LINE, 1, Vector2(16, 10)))
	if _unlock_key:
		match _unlock_key:
			"New Hero Unlocked!":
				msg.text = UI44.t("GAMEOVER_NEW_HERO", "New Hero Unlocked!")
			"New Heroes Unlocked!":
				msg.text = UI44.t("GAMEOVER_NEW_HEROES", "New Heroes Unlocked!")
			"New Villain Unlocked: ":
				msg.text = UI44.t("GAMEOVER_NEW_VILLAIN", "New Villain Unlocked: %s") % _unlock_name
	#the unlocked pictures: smaller, in the middle
	var pictures = get_node("%TextureRect").get_parent()
	pictures.alignment = BoxContainer.ALIGN_CENTER
	for tr_name in ["%TextureRect", "%TextureRect2"]:
		var t = get_node(tr_name)
		t.rect_min_size = Vector2(160, 160)
	if !_question:
		_question = Label.new()
		_question.name = "RetryQuestion"
		_question.align = Label.ALIGN_CENTER
		_question.add_font_override("font", UI44.body_font(24))
		_question.add_color_override("font_color", UI44.MUTED)
		vbox.add_child(_question)
		vbox.move_child(_question, msg.get_index() + 1)
	_question.text = UI44.t("GAMEOVER_RETRY_QUESTION", "Try again?")
	_question.visible = _result == "defeat" and get_node("%RetryButton").visible
	var buttons = get_node("%RetryButton").get_parent()
	buttons.add_constant_override("separation", 16)
	var texts = {"RetryButton": ["GAMEOVER_RETRY", "Try again"], "NewGameButton": ["GAMEOVER_NEW_GAME", "New game"],
			"OKButton": ["MENU_MAIN_MENU", "Main menu"]}
	for bname in texts:
		var b = get_node("%" + bname)
		b.text = UI44.t(texts[bname][0], texts[bname][1])
		b.rect_min_size = Vector2(640, 70)
		var kind = "normal"
		if bname == "NewGameButton" and victory:
			kind = "primary"
		elif bname == "RetryButton" and !victory:
			kind = "danger"
		UI44.style_button(b, kind, 30, 70)
	resize()
