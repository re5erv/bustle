extends Node
## PlayerMovement: ввод, поворот за мышью, ходьба, зум, анимации, интерполяция чужих игроков.

const LERP_SPEED := 15.0
const SNAP_DISTANCE := 100.0
const BUSY_ANIMS: Array[StringName] = [&"ShootUzi", &"ReloadUzi", &"ShootAxe", &"EmptyUzi",
	&"HolstUzi", &"UnHolstUzi", &"HolstAxe", &"UnHolstAxe", &"Dead"]

var zoom_level := 5.0
var _p: CharacterBody2D


func setup(player: CharacterBody2D) -> void:
	_p = player


func tick(_delta: float) -> void:
	var input := Vector2.ZERO
	if not _p.is_dialog_open:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_p.rotation = _p.global_position.direction_to(_p.get_global_mouse_position()).angle() + PI / 2.0

	var forward := Vector2.UP.rotated(_p.rotation)
	var dir := forward * -input.y + forward.rotated(PI / 2.0) * input.x
	var speed: float = _p.move_speed * _p.inventory.speed_multiplier
	if absf(input.x) > 0.1 and absf(input.y) < 0.1:
		speed = minf(speed, _p.strafe_speed)
	_p.velocity = dir * speed
	_p.move_and_slide()

	_p.net_position = _p.position
	_p.net_rotation = _p.rotation

	var step: AudioStreamPlayer = _p.get_node("Step")
	if input.length() > 0.1:
		if not step.playing:
			step.play()
	else:
		step.stop()
	_animate(input)

	var zoom := Input.get_axis("cam_minus", "cam_plus")
	if zoom != 0.0:
		zoom_level = clampf(zoom_level + zoom * 0.1, 1.0, 5.0)
		_p.camera.zoom = Vector2.ONE * zoom_level


func interpolate(delta: float) -> void:
	# Чужой игрок: плавно догоняем последнее полученное состояние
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

	if _p.Torso_sprite.animation != torso and not _p.Torso_sprite.animation in BUSY_ANIMS:
		_p.Torso_sprite.play(torso)
	if _p.Legs_sprite.animation != legs:
		_p.Legs_sprite.play(legs)
