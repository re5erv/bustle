extends Node
## PlayerMovement: ввод, стойки, ходьба, камера прицеливания, анимации, интерполяция чужих.

const Resolver := preload("res://scripts/combat/hit_resolver.gd")
const LERP_SPEED := 15.0
const SNAP_DISTANCE := 100.0
const BUSY_ANIMS: Array[String] = ["ShootUzi", "ReloadUzi", "ShootAxe", "EmptyUzi",
	"HolstUzi", "UnHolstUzi", "HolstAxe", "UnHolstAxe", "Dead"]

var zoom_level := 5.0
var _p: CharacterBody2D
var _spectate_target: Node2D = null


func setup(player: CharacterBody2D) -> void:
	_p = player


func tick(delta: float) -> void:
	if _p.vehicle:
		_drive()
		_camera(delta)
		return
	var active: bool = not _p.is_dialog_open and _p.health.fainted <= 0.0
	if active:
		if Input.is_action_just_pressed("crouch"):
			_p.net_stance = Resolver.Stance.STAND if _p.net_stance == Resolver.Stance.CROUCH else Resolver.Stance.CROUCH
		if Input.is_action_just_pressed("prone"):
			_p.net_stance = Resolver.Stance.STAND if _p.net_stance == Resolver.Stance.PRONE else Resolver.Stance.PRONE
	if _p.health.must_crawl():
		_p.net_stance = Resolver.Stance.PRONE

	var input := Vector2.ZERO
	if active:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_p.rotation = _p.global_position.direction_to(_p.get_global_mouse_position()).angle() + PI / 2.0

	var forward := Vector2.UP.rotated(_p.rotation)
	var dir := forward * -input.y + forward.rotated(PI / 2.0) * input.x
	var speed := Balance.value("base_move_speed", 120.0)
	speed *= Balance.value("stance_%s_speed" % Resolver.STANCES[_p.net_stance], 1.0)
	speed *= _p.inventory.speed_multiplier * _p.health.speed_multiplier() * _p.combat.weapon_speed()
	if absf(input.x) > 0.1 and absf(input.y) < 0.1:
		speed *= float(_p.strafe_speed) / float(_p.move_speed)
	_p.velocity = dir * speed
	_p.move_and_slide()
	_p.net_position = _p.position
	_p.net_rotation = _p.rotation

	# Грязь на оружии от ползания
	if _p.net_stance == Resolver.Stance.PRONE and input.length() > 0.1 and _p.combat.current_datagun:
		_p.combat.current_datagun.dirt_level = minf(_p.combat.current_datagun.dirt_level + delta * 0.02, 1.0)

	var step: AudioStreamPlayer = _p.get_node("Step")
	if input.length() > 0.1 and _p.net_stance != Resolver.Stance.PRONE:
		if not step.playing:
			step.play()
	else:
		step.stop()
	_animate(input)
	_camera(delta)


func _drive() -> void:
	_p.velocity = Vector2.ZERO
	_p.global_position = _p.vehicle.global_position
	_p.net_position = _p.position
	_p.rotation = _p.global_position.direction_to(_p.get_global_mouse_position()).angle() + PI / 2.0
	_p.net_rotation = _p.rotation
	_p.get_node("Step").stop()
	var input := Vector2.ZERO
	if not _p.is_dialog_open:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_p.vehicle.rpc_input.rpc_id(1, -input.y, input.x)


## Зум и смещение камеры к курсору при прицеливании (ПКМ)
func _camera(delta: float) -> void:
	var zoom := Input.get_axis("cam_minus", "cam_plus")
	if zoom != 0.0:
		zoom_level = clampf(zoom_level + zoom * 0.1, 1.0, 5.0)
		_p.camera.zoom = Vector2.ONE * zoom_level
	var target := Vector2.ZERO
	var lerp_speed := 8.0
	var gun: Node = _p.combat.current_datagun
	if Input.is_action_pressed("aim") and gun and not _p.is_dialog_open:
		var stats: Dictionary = Catalog.weapon_stats(gun.gun_name, gun.attachments)
		var to_mouse := _p.get_global_mouse_position() - _p.global_position
		target = to_mouse.limit_length(stats["cam_dist"])
		lerp_speed = stats["cam_lerp"]
	# top_level: смещение в мировых координатах, не крутится вместе с игроком
	_p.camera.top_level = true
	var offset: Vector2 = _p.camera.get_meta("aim", Vector2.ZERO)
	offset = offset.lerp(target, 1.0 - exp(-lerp_speed * delta))
	_p.camera.set_meta("aim", offset)
	_p.camera.global_position = _p.global_position + offset


## После смерти камера следит за живым союзником
func spectate() -> void:
	if not is_instance_valid(_spectate_target) or _spectate_target.dead:
		_spectate_target = null
		for other in get_tree().get_nodes_in_group("player"):
			if other != _p and not other.dead and other.faction == _p.faction:
				_spectate_target = other
	if _spectate_target:
		_p.camera.top_level = true
		_p.camera.global_position = _spectate_target.global_position


func interpolate(delta: float) -> void:
	if _p.position.distance_to(_p.net_position) > SNAP_DISTANCE:
		_p.position = _p.net_position
	var w := 1.0 - exp(-LERP_SPEED * delta)
	_p.position = _p.position.lerp(_p.net_position, w)
	_p.rotation = lerp_angle(_p.rotation, _p.net_rotation, w)
	if not _p.dead:
		_p.get_node("AnimSync").apply_from_index()
	if not _p.Legs_sprite.is_playing():
		_p.Legs_sprite.play()


func _animate(input: Vector2) -> void:
	var moving := input.length() > 0.1
	var side := absf(input.x) > 0.1
	var weapon: String = _p.stats.current_weapon
	var torso := "Larp"
	var legs := "Larp"
	if _p.is_carrying_item:
		torso = "TimberUn"
	elif weapon == "Axe":
		torso = "Axe" if moving else "LarpAxe"
	elif weapon != "":
		torso = "LarpUzi" if (not moving or side) else "Uzi"
	elif moving and not side:
		torso = "Walk"
	if moving:
		legs = "Walk"
		if absf(input.y) <= 0.1 and side:
			legs = "CrabLeft" if input.x < 0.0 else "CrabRight"

	var current := String(_p.Torso_sprite.animation).trim_prefix("Crouch_").trim_prefix("Prone_")
	if not current in BUSY_ANIMS:
		_play(_p.Torso_sprite, torso)
	_play(_p.Legs_sprite, legs)


## Художнику: добавьте в SpriteFrames "Crouch_Walk" или "Prone_Larp", и она подхватится сама
func _play(sprite: AnimatedSprite2D, anim: String) -> void:
	var variant: String = ["", "Crouch_", "Prone_"][_p.net_stance] + anim
	var final := variant if sprite.sprite_frames.has_animation(variant) else anim
	if sprite.animation != StringName(final):
		sprite.play(final)
