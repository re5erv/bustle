extends PanelContainer

@onready var name_label: Label = $MarginContainer/VBoxContainer/NameLabel
@onready var elo_num: Label = $MarginContainer/VBoxContainer/EloNumb
@onready var fighter_nb: Label = $MarginContainer/VBoxContainer/FighterNb

func setup(player_name: String, is_host: bool = false) -> void:
	if name_label:
		name_label.text = player_name + (" (HOST)" if is_host else "")
	if elo_num:
		elo_num.text = " | elo: 1000"
	if fighter_nb:
		fighter_nb.text = " | fr: Fighter"
