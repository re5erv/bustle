extends CharacterBody2D

@export var move_speed = 120
@export var strafe_speed = 100
@export var time_played = 0.0
@export var innocent: bool = true
@onready var stats = $Stats
@export var satisfied: bool = true
@export var military: bool = false


var hunger_timer = 0.0
var hunger_interval = 10.0

@onready var Legs_sprite = $Torso/Legs
@onready var Torso_sprite = $Torso
@onready var camera = $Camera2D
@onready var shoot_sound = $ShootSound
@onready var reload_sound = $ReloadSound
@onready var axe_sound = $ProAxe
@onready var empty_sound = $Empty
@onready var cash_sound = $Cash
@onready var footstep_sound = $Step

@onready var holster = $Holster

@onready var liner_scene = preload("res://scenes/objects/Liner.tscn")
var bullet_path = preload("res://scenes/objects/Bullet.tscn")

var zoom_level = 5
var min_zoom = 1
var max_zoom = 5
var zoom_step = 0.1

@export var dead = false
var shoot_timer = 0.0
var fire_rate = 0.08

var siren_played = false

var is_reloading = false
var can_axe_attack = true
var current_datagun = null
var is_empty_sound_playing = false
var is_holster_animating = false

var carried_item: String = ""
var is_carrying_item: bool = false
var item_speed_multiplier: float = 1.0

var footstep_timer = 0.0
var footstep_interval = 0.4

var _last_damage_from: int = 0


func _enter_tree():
	set_multiplayer_authority(name.to_int())


func _ready():
	add_to_group("player")
	print("[PLAYER] name=", name, " groups=", get_groups())
	camera.enabled = is_multiplayer_authority()
	
	var hud_layer = get_node_or_null("HudLayer")
	if hud_layer and not is_multiplayer_authority():
		hud_layer.visible = false
		hud_layer.process_mode = Node.PROCESS_MODE_DISABLED
	
	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")
	stats.current_weapon = ""
	stats.hunger = 100


func _process(_delta):
	if dead:
		return
	
	if is_multiplayer_authority():
		var mouse_angle = global_position.direction_to(get_global_mouse_position()).angle()
		rotation = mouse_angle + PI/2.0
		time_played += _delta
	else:
		$AnimSync.apply_from_index()


func _physics_process(_delta):
	if dead:
		return
	if not is_multiplayer_authority():
		return
	
	var move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	var forward = Vector2.UP.rotated(rotation)
	var final_dir = forward * -move_input.y + forward.rotated(PI/2.0) * move_input.x
	
	var is_strafing = abs(move_input.x) > 0.1 and abs(move_input.y) < 0.1
	
	var current_speed = move_speed
	if is_carrying_item:
		current_speed = move_speed * item_speed_multiplier
	
	var current_speed_final = strafe_speed if is_strafing else current_speed
	
	velocity = final_dir * current_speed_final
	move_and_slide()
	
	var is_moving = move_input.length() > 0.1
	if is_moving and not dead:
		if not footstep_sound.is_playing():
			footstep_sound.play()
	else:
		footstep_sound.stop()
	
	update_animations(move_input)
	
	if InputMap.has_action("holster") and Input.is_action_just_pressed("holster"):
		toggle_holster()
		
	if InputMap.has_action("exit") and Input.is_action_just_pressed("exit"):
		pause_menu()
	
	if Input.is_action_pressed("cam_plus"):
		zoom_level = clamp(zoom_level + zoom_step, min_zoom, max_zoom)
		camera.zoom = Vector2(zoom_level, zoom_level)
		
	if Input.is_action_pressed("cam_minus"):
		zoom_level = clamp(zoom_level - zoom_step, min_zoom, max_zoom)
		camera.zoom = Vector2(zoom_level, zoom_level)
	
	if InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		interact()
	
	if InputMap.has_action("talk") and Input.is_action_just_pressed("talk"):
		talk()
		
	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload") and stats.current_weapon != "" and not is_reloading and current_datagun and current_datagun.ammo_in_mag < current_datagun.in_mag_max and stats.ammo_in_pocket > 0:
		reload()
		
	if InputMap.has_action("shoot") and Input.is_action_pressed("shoot") and stats.current_weapon != "" and not is_reloading and not is_carrying_item:
		if stats.current_weapon == "Axe":
			axe_attack()
		else:
			if current_datagun and current_datagun.ammo_in_mag > 0:
				shoot_timer += _delta
				if shoot_timer >= fire_rate:
					shoot_timer = 0.0
					shoot_nigg()
			else:
				if not is_empty_sound_playing:
					is_empty_sound_playing = true
					Torso_sprite.play("EmptyUzi")
					empty_sound.play()
					await get_tree().create_timer(0.3).timeout
					is_empty_sound_playing = false
	
	if not dead and satisfied:
		hunger_timer += _delta
		if hunger_timer >= hunger_interval:
			hunger_timer = 0.0
			stats.hunger -= 1
			if stats.hunger <= 0:
				stats.hunger = 0
				die()


func die_with_enemy(_from_enemy = false):
	die()


func toggle_holster():
	if not is_multiplayer_authority():
		return
	if is_holster_animating:
		return
	if is_carrying_item:
		return
	
	is_holster_animating = true
	
	if stats.current_weapon != "" and holster.holsted_weapon == "":
		var weapon_name = stats.current_weapon
		
		if weapon_name == "Uzi":
			Torso_sprite.play("HolstUzi")
			await Torso_sprite.animation_finished
		elif weapon_name == "Axe":
			Torso_sprite.play("HolstAxe")
			await Torso_sprite.animation_finished
		
		if current_datagun:
			remove_child(current_datagun)
			holster.add_child(current_datagun)
		
		holster.set_holsted(weapon_name)
		stats.current_weapon = ""
		current_datagun = null
		Torso_sprite.play("Larp")
		is_holster_animating = false
		return
	
	if stats.current_weapon == "" and holster.holsted_weapon != "":
		var weapon_name = holster.holsted_weapon
		
		stats.current_weapon = weapon_name
		holster.set_holsted("")
		
		if weapon_name == "Uzi":
			Torso_sprite.play("UnHolstUzi")
			await Torso_sprite.animation_finished
		elif weapon_name == "Axe":
			Torso_sprite.play("UnHolstAxe")
			await Torso_sprite.animation_finished
		
		var holster_datagun = holster.get_node_or_null("DataGunNode")
		if holster_datagun:
			holster.remove_child(holster_datagun)
			add_child(holster_datagun)
			current_datagun = holster_datagun
		
		is_holster_animating = false
		return
	
	if stats.current_weapon != "" and holster.holsted_weapon != "":
		var weapon_in_holster = holster.holsted_weapon
		
		drop_weapon()
		
		stats.current_weapon = weapon_in_holster
		holster.set_holsted("")
		
		if weapon_in_holster == "Uzi":
			Torso_sprite.play("UnHolstUzi")
			await Torso_sprite.animation_finished
		elif weapon_in_holster == "Axe":
			Torso_sprite.play("UnHolstAxe")
			await Torso_sprite.animation_finished
		
		var holster_datagun = holster.get_node_or_null("DataGunNode")
		if holster_datagun:
			holster.remove_child(holster_datagun)
			add_child(holster_datagun)
			current_datagun = holster_datagun
		
		is_holster_animating = false
		return
	
	is_holster_animating = false


func shoot_nigg():
	if not is_multiplayer_authority():
		return
	
	if current_datagun:
		current_datagun.ammo_in_mag -= 1
	else:
		Torso_sprite.play("EmptyUzi")
		empty_sound.play()
		return
	
	Torso_sprite.play("ShootUzi")
	shoot_sound.play()
	
	var shooter_id = multiplayer.get_unique_id()
	request_spawn_bullet.rpc_id(1, rotation, $ShootPos.global_position, shooter_id)
	
	await get_tree().create_timer(0.1).timeout
	if not Input.is_action_pressed("shoot"):
		Torso_sprite.play("Uzi")


@rpc("any_peer", "call_local", "reliable")
func request_spawn_bullet(bullet_rotation: float, bullet_pos: Vector2, shooter_id: int):
	if not multiplayer.is_server():
		return
	
	if shooter_id != 1 and not multiplayer.get_peers().has(shooter_id):
		return
	
	var liner = liner_scene.instantiate()
	var spawn_offset = Vector2(randf_range(8, 16), randf_range(-10, -20)).rotated(bullet_rotation)
	liner.global_position = bullet_pos + spawn_offset
	liner.rotation = randf_range(-PI, PI)
	liner.name = "Liner_" + str(Time.get_ticks_usec())
	var debris = get_tree().current_scene.get_node_or_null("DebrisContainer")
	if debris:
		debris.add_child(liner)
	
	var bullet = bullet_path.instantiate()
	bullet.dir = bullet_rotation
	bullet.pos = bullet_pos
	bullet.shooter_id = shooter_id
	bullet.name = "Bullet_" + str(Time.get_ticks_usec())
	get_parent().add_child(bullet)


func axe_attack():
	if not is_multiplayer_authority():
		return
	if not can_axe_attack or is_carrying_item:
		return
	
	can_axe_attack = false
	Torso_sprite.play("ShootAxe")
	
	var hit_something = false
	var trees = get_tree().get_nodes_in_group("trees")
	for tree in trees:
		var dist = global_position.distance_to(tree.global_position)
		if dist < 25:
			tree.take_damage(1)
			hit_something = true
	
	if not hit_something:
		axe_sound.play()
	
	await get_tree().create_timer(0.5).timeout
	Torso_sprite.play("LarpAxe")
	await get_tree().create_timer(0.5).timeout
	can_axe_attack = true


func reload():
	if not is_multiplayer_authority():
		return
	if is_reloading or is_carrying_item:
		return
	if stats.ammo_in_pocket <= 0:
		return
	if not current_datagun:
		return
	if current_datagun.ammo_in_mag >= current_datagun.in_mag_max:
		return
	
	is_reloading = true
	Torso_sprite.play("ReloadUzi")
	reload_sound.play()
	
	await Torso_sprite.animation_finished
	
	var needed = current_datagun.in_mag_max - current_datagun.ammo_in_mag
	var taken = min(needed, stats.ammo_in_pocket)
	current_datagun.ammo_in_mag += taken
	stats.ammo_in_pocket -= taken
	
	is_reloading = false
	Torso_sprite.play("LarpUzi" if stats.current_weapon != "" else "Larp")


func take_damage(dmg, from_id: int = 0):
	if dead:
		return
	if not multiplayer.is_server():
		return
	apply_damage.rpc(dmg, from_id)


@rpc("any_peer", "call_local", "reliable")
func apply_damage(dmg, from_id: int = 0):
	if from_id != 0:
		_last_damage_from = from_id
	stats.health -= dmg
	stats.health = max(stats.health, 0)
	update_hp_color()
	if stats.health <= 0:
		die()


func die():
	if dead:
		return
	dead = true
	Torso_sprite.play("Dead")
	Legs_sprite.play("Larp")
	Torso_sprite.modulate = Color(1, 1, 1)
	Legs_sprite.modulate = Color(1, 1, 1)
	
	z_index = 0
	print("Игрок умер")
	
	if multiplayer.is_server():
		var world = get_tree().current_scene
		if world and world.has_method("register_kill"):
			var killer_id = _last_damage_from
			if killer_id != 0 and killer_id != name.to_int():
				world.register_kill(killer_id, name.to_int())


func update_hp_color():
	var health_percent = float(stats.health) / float(stats.max_health)
	var red_intensity = 0.1 + (1.0 - health_percent) * 0.5
	Torso_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)
	Legs_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)


func update_animations(move_input):
	if dead:
		return
	
	var is_moving = move_input.length() > 0.1
	var is_left = move_input.x < -0.1
	var is_right = move_input.x > 0.1
	var is_forward = move_input.y < -0.1
	var is_backward = move_input.y > 0.1
	
	var torso_anim = "Larp"
	var legs_anim = "Larp"
	
	if is_moving:
		if is_carrying_item:
			torso_anim = "TimberUn"
		elif stats.current_weapon != "":
			if stats.current_weapon == "Axe":
				torso_anim = "Axe"
			else:
				if is_left or is_right:
					torso_anim = "LarpUzi"
				else:
					torso_anim = "Uzi"
		else:
			if is_left or is_right:
				torso_anim = "Larp"
			else:
				torso_anim = "Walk"
		
		if is_forward or is_backward:
			legs_anim = "Walk"
		elif is_left:
			legs_anim = "CrabLeft"
		elif is_right:
			legs_anim = "CrabRight"
		else:
			legs_anim = "Walk"
	else:
		if is_carrying_item:
			torso_anim = "TimberUn"
		elif stats.current_weapon == "Axe":
			torso_anim = "LarpAxe"
		else:
			torso_anim = "LarpUzi" if stats.current_weapon != "" else "Larp"
		legs_anim = "Larp"
	
	if Torso_sprite.animation != torso_anim and Torso_sprite.animation != "ShootUzi" and Torso_sprite.animation != "ReloadUzi" and Torso_sprite.animation != "ShootAxe" and Torso_sprite.animation != "EmptyUzi" and Torso_sprite.animation != "HolstUzi" and Torso_sprite.animation != "UnHolstUzi" and Torso_sprite.animation != "HolstAxe" and Torso_sprite.animation != "UnHolstAxe" and Torso_sprite.animation != "Dead":
		Torso_sprite.play(torso_anim)
	if Legs_sprite.animation != legs_anim and Torso_sprite.animation != "Dead":
		Legs_sprite.play(legs_anim)


func interact():
	if not is_multiplayer_authority():
		return
	if dead:
		return
	var nearby_item = get_nearest_item()
	if nearby_item:
		pickup_item(nearby_item)
		return
	
	var nearby_weapon = get_nearest_weapon()
	if nearby_weapon:
		pickup_weapon(nearby_weapon)
	else:
		if stats.current_weapon != "":
			drop_weapon()
		elif is_carrying_item:
			drop_item()


func get_nearest_weapon():
	var weapons = get_tree().get_nodes_in_group("weapon_pickup")
	var nearest = null
	var nearest_dist = 30.0
	
	for w in weapons:
		var dist = global_position.distance_to(w.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = w
	
	return nearest


func get_nearest_item():
	var items = get_tree().get_nodes_in_group("item_pickup")
	var nearest = null
	var nearest_dist = 30.0
	
	for item in items:
		var dist = global_position.distance_to(item.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = item
	
	return nearest


func pickup_item(item):
	if not is_multiplayer_authority():
		return
	if dead:
		return
	if stats.current_weapon != "":
		return
	
	if is_carrying_item:
		drop_item()
	
	carried_item = item.item_name
	is_carrying_item = true
	item_speed_multiplier = item.speed_multiplier
	
	item.queue_free()


func drop_item():
	if not is_multiplayer_authority():
		return
	if not is_carrying_item:
		return
	
	var drop_pos = global_position + Vector2(20, 0).rotated(rotation)
	var pickup = load("res://scenes/objects/TimberPick.tscn").instantiate()
	pickup.global_position = drop_pos
	pickup.rotation = rotation
	get_parent().add_child(pickup)
	
	carried_item = ""
	is_carrying_item = false
	item_speed_multiplier = 1.0


func pickup_weapon(pickup):
	if not is_multiplayer_authority():
		return
	if dead:
		return
	if is_carrying_item:
		return
	
	if stats.current_weapon != "":
		drop_weapon()
	
	var pickup_datagun = pickup.get_node_or_null("DataGunNode")
	if pickup_datagun:
		pickup.remove_child(pickup_datagun)
		add_child(pickup_datagun)
		current_datagun = pickup_datagun
		stats.current_weapon = pickup_datagun.gun_name
		current_datagun.edited = true
	else:
		stats.current_weapon = pickup.weapon_name
		current_datagun = null
	
	is_reloading = false
	can_axe_attack = true
	
	pickup.queue_free()


func drop_weapon():
	if not is_multiplayer_authority():
		return
	if stats.current_weapon == "":
		return
	
	if is_reloading:
		is_reloading = false
	
	Torso_sprite.play("Larp")
	
	var drop_pos = global_position + Vector2(20, 0)
	
	var pickup_path = "res://scenes/objects/" + stats.current_weapon + "Pick.tscn"
	var pickup = load(pickup_path).instantiate()
	pickup.global_position = drop_pos
	
	var pickup_datagun = pickup.get_node_or_null("DataGunNode")
	
	if pickup_datagun and current_datagun:
		pickup_datagun.gun_name = current_datagun.gun_name
		pickup_datagun.ammo_in_mag = current_datagun.ammo_in_mag
		pickup_datagun.in_mag_max = current_datagun.in_mag_max
		pickup_datagun.edited = true
		
		current_datagun.queue_free()
		current_datagun = null
	
	get_parent().add_child(pickup)
	
	stats.current_weapon = ""
	can_axe_attack = true


func play_hit_sound():
	$HitShot.play()
	
func play_dead_sound():
	$Dead.play()

func play_collision_sound():
	$Collision.play()
	
func play_cash_sound():
	cash_sound.play()

var is_dialog_open = false

func set_dialog_open(value):
	is_dialog_open = value

func talk():
	if not is_multiplayer_authority():
		return
	if is_dialog_open:
		return
	
	var nearest_dist = 30
	var nearest_npc = null
	
	var npcs = get_tree().get_nodes_in_group("talkative")
	for npc in npcs:
		var dist = global_position.distance_to(npc.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest_npc = npc
	
	if not nearest_npc:
		return
	
	if nearest_npc.has_method("is_alive") and not nearest_npc.is_alive():
		print("Этот NPC мёртв!")
		return
	
	if (nearest_npc.is_in_group("AllyWar") or nearest_npc.is_in_group("Recruiter")) and not innocent:
		print("Вы виновны! Военные не будут с вами говорить.")
		return
	
	if nearest_npc.is_in_group("Recruiter") and military:
		print("Ты уже военный, вербовщик тебе не нужен.")
		return
	
	var face_number = 1
	var face_node = nearest_npc.get_node_or_null("Face")
	if face_node:
		face_number = face_node.face
		print("Лицо NPC: ", face_number)
	
	var talk_scene = null
	var is_psycho = false
	
	if nearest_npc.is_in_group("Civil"):
		talk_scene = preload("res://scenes/ui/BarCivTalk.tscn")
	elif nearest_npc.is_in_group("FoodTrader"):
		talk_scene = preload("res://scenes/ui/FoodTraderTalk.tscn")
	elif nearest_npc.is_in_group("Psycho"):
		talk_scene = preload("res://scenes/ui/PsychoTalk.tscn")
		is_psycho = true
	elif nearest_npc.is_in_group("AmmoTrader"):
		talk_scene = preload("res://scenes/ui/GunTrnotStrikerTalk.tscn")
	elif nearest_npc.is_in_group("GunTrader"):
		talk_scene = preload("res://scenes/ui/GunTraderTalk.tscn")
	elif nearest_npc.is_in_group("Mariner"):
		talk_scene = preload("res://scenes/ui/MarinerTalk.tscn")
	elif nearest_npc.is_in_group("ToolTrader"):
		talk_scene = preload("res://scenes/ui/ToolTraderTalk.tscn")
	elif nearest_npc.is_in_group("AllyWar"):
		talk_scene = preload("res://scenes/ui/AllyWarTalk.tscn")
	elif nearest_npc.is_in_group("Recruiter"):
		talk_scene = preload("res://scenes/ui/RecruiterTalk.tscn")
	elif nearest_npc.is_in_group("AidTrader"):
		talk_scene = preload("res://scenes/ui/AidTraderTalk.tscn")
	else:
		return
	
	var talk_ui = talk_scene.instantiate()
	add_child(talk_ui)

	var control = talk_ui.get_node("Control")
	if control:
		if control.has_method("set_face"):
			control.set_face(face_number)
		else:
			control.face_number = face_number
	
		if is_psycho:
			if control.has_method("set_psycho"):
				control.set_psycho(nearest_npc)
			else:
				control.psycho_npc = nearest_npc


func play_talk_sound():
	$TalkSound.play()
	
func play_psycho_sound():
	$PsychoTalk.play()

func play_ship_sound():
	$EndShip.play()
	
func play_apply_sound():
	$Apply.play()

func play_error_sound():
	$Error.play()

func set_innocent(value):
	innocent = value
	if not siren_played and not innocent:
		siren_played = true
		$Siren.play()
	print("innocent = ", innocent)

func respawn_reset():
	# Локальный сброс (вызывается на сервере)
	_reset_state()

@rpc("any_peer", "call_local", "reliable")
func _reset_state():
	dead = false
	_last_damage_from = 0
	can_axe_attack = true
	is_reloading = false
	is_empty_sound_playing = false
	is_holster_animating = false
	
	stats.health = stats.max_health
	stats.hunger = 100
	stats.ammo_in_pocket = 90
	if current_datagun:
		current_datagun.ammo_in_mag = current_datagun.in_mag_max
	
	Torso_sprite.modulate = Color(1, 1, 1)
	Legs_sprite.modulate = Color(1, 1, 1)
	
	if stats.current_weapon == "Axe":
		Torso_sprite.play("LarpAxe")
	else:
		Torso_sprite.play("LarpUzi" if stats.current_weapon != "" else "Larp")
	Legs_sprite.play("Larp")
	
	z_index = 1
	
func pause_menu():
	if not is_multiplayer_authority():
		return
	get_tree().paused = true
	var pause_ui = preload("res://scenes/ui/PauseMenu.tscn").instantiate()
	add_child(pause_ui)
