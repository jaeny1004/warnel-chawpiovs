class_name GameOver
extends Control


# Declare member variables here. Examples:
# var a = 2
# var b = "text"

func defeat(_outcome: Dictionary = {}):
	get_node("%Title").text = "Game Over (Defeat)"

#outcome: what the battle gave (cfc.progression.finish_battle). The unlock
#rules (the legacy Adventure Mode ones too) are in ProgressionManager: this
#screen only shows the result
func victory(outcome: Dictionary = {}):
	get_node("%Title").text = "Game Over (Victory)"
	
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
	get_node("%OKButton").grab_focus()
	pass



func resize():
	var target_size = get_viewport().size/cfc.screen_scale
	$CenterContainer.rect_size = target_size
	$CenterContainer/ColorRect.rect_min_size = $CenterContainer/MarginContainer.rect_size + Vector2(20, 20)	

func _on_Button_pressed():
	cfc.NMAP.board._close_game()


func _on_Link_pressed():
	OS.shell_open(get_node("%Link").text)


func _on_RetryButton_pressed():
	gameData.restart_game(self)


func _on_NewGameButton_pressed():
	cfc.NMAP.board._close_game(CFConst.PATH_CUSTOM + 'lobby/TeamSelection.tscn')
