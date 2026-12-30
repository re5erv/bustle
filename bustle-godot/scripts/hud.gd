extends Control

@onready var h_num = $VBoxContainer3/Hnumb
@onready var f_num = $VBoxContainer3/Fnumb
@onready var m_num = $VBoxContainer3/Mnumb
@onready var b_num = $VBoxContainer3/Bnumb
@onready var time_label = $Time/TimeL
@onready var wname = $ItemName/Name
@onready var wbullets = $ItemName/Bullets
@onready var wtitle = $ItemName/Title
@onready var wicon = $WeaponContainer/WeaponIcon

# Счёт раундов: [N] || [M]
@onready var math_con = $Time/MathCon
@onready var left_label = $Time/MathCon/Left
@onready var math_l = $Time/MathCon/MathL
@onready var right_label = $Time/MathCon/Right

var player = null

func _ready():
	player = get_parent().get_parent()
	update_hud()
	update_score({})

func _process(_delta):
	update_hud()

func update_hud():
	if not player:
		return
	
	var stats = $"../../Stats"
	
	h_num.text = ": " + str(stats.health)
	f_num.text = ": " + str(stats.hunger)
	m_num.text = ": " + str(stats.moneys)
	
	var time_seconds = int(player.time_played)
	var minutes = int(time_seconds / 60.0)
	var seconds = int(time_seconds % 60)
	time_label.text = "%02d:%02d" % [minutes, seconds]
	
	var weapon_name = ""
	var ammo_text = ": 0"
	var title_text = ""
	var bullets_text = ""
	var icon_path = ""
	
	if stats.current_weapon != "":
		weapon_name = stats.current_weapon
		
		if weapon_name == "Uzi":
			weapon_name = "KH-9 Cinder"
			title_text = "Fast and lightweight"
			icon_path = "res://textures/basetexs/KHCinderIC.png"
			if player.current_datagun:
				bullets_text = str(player.current_datagun.ammo_in_mag) + "/" + str(player.current_datagun.in_mag_max)
				ammo_text = ": " + str(player.current_datagun.ammo_in_mag + stats.ammo_in_pocket)
			else:
				bullets_text = "0/32"
				ammo_text = ": " + str(stats.ammo_in_pocket)
		
		elif weapon_name == "Axe":
			title_text = "Cut down trees"
			ammo_text = ": " + str(stats.ammo_in_pocket)
			icon_path = "res://textures/basetexs/AxeIC.png"
		
		elif weapon_name == "Axe":
			title_text = "Cut down trees"
			ammo_text = ": " + str(stats.ammo_in_pocket)
			icon_path = "res://textures/basetexs/AxeIC.png"
		
	elif player.is_carrying_item:
		weapon_name = player.carried_item
		title_text = "Very heavy log"
		ammo_text = ": " + str(stats.ammo_in_pocket)
		icon_path = "res://textures/basetexs/TimberIC.png"
	
	else:
		weapon_name = ""
		ammo_text = ": " + str(stats.ammo_in_pocket)
		icon_path = ""
	
	wname.text = weapon_name
	b_num.text = ammo_text
	wtitle.text = title_text
	wbullets.text = bullets_text
	
	if icon_path != "":
		wicon.texture = load(icon_path)
		wicon.visible = true
	else:
		wicon.visible = false


# =========================================================
#  СЧЁТ РАУНДОВ: [N] || [M]
# =========================================================

func update_score(score: Dictionary):
	if not left_label or not right_label:
		print("[HUD] labels not ready yet")
		return
	
	# Слева свой счёт, справа лучший из соперников
	var me = multiplayer.get_unique_id()
	var host_score = score.get(me, 0)
	var client_score = 0
	for peer_id in score.keys():
		if peer_id != me:
			client_score = max(client_score, score[peer_id])
	
	left_label.text  = "[" + str(host_score) + "]"
	right_label.text = "[" + str(client_score) + "]"
	# math_l оставляем как есть в сцене — там уже "||"
	print("[HUD] score updated: [", host_score, "] || [", client_score, "]")


func show_match_end(winner_id: int, local_id: int):
	var you_won = (winner_id == local_id)
	var text = "ПОБЕДА!" if you_won else "ПОРАЖЕНИЕ"
	
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 64)
	label.add_theme_color_override("font_color", Color.GOLD if you_won else Color.RED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.anchor_left = 0.0
	label.anchor_top = 0.0
	label.anchor_right = 1.0
	label.anchor_bottom = 1.0
	add_child(label)
