extends Control

@onready var h_num = $VBoxContainer3/Hnumb
@onready var f_num = $VBoxContainer3/Fnumb
@onready var m_num = $VBoxContainer3/Mnumb
@onready var b_num = $VBoxContainer3/Bnumb

var player = null

func _ready():
	# Игрок — это родитель HUD
	player = get_parent().get_parent()
	update_hud()

func _process(_delta):
	update_hud()

func update_hud():
	if not player:
		return
	
	var stats = $"../../Stats"
	
	h_num.text = ": " + str(stats.health)
	f_num.text = ": " + str(stats.hunger)
	m_num.text = ": " + str(stats.moneys)
	
	if player.current_datagun:
		b_num.text = ": " + str(player.current_datagun.ammo_in_mag + stats.ammo_in_pocket)
	else:
		b_num.text = ": " + str(stats.ammo_in_pocket)
