extends CharacterBody2D
## Координатор игрока. Логика лежит в компонентах, здесь общее состояние и фасад для старого кода.

const BodyHealth := preload("res://scripts/combat/body_health.gd")
const GearVisuals := preload("res://scripts/player/gear.gd")
const CombatHud := preload("res://scripts/ui/combat_hud.gd")

@export var move_speed := 120
@export var strafe_speed := 100
@export var time_played := 0.0
@export var innocent := true
@export var satisfied := true
@export var military := false

# Реплицируются MultiplayerSynchronizer
var net_position := Vector2.ZERO
var net_rotation := 0.0
var net_stance := 0

var stance: int:
	get: return net_stance
var gear: Dictionary = {}   # слот -> {"id", "cond"}
var faction := 0            # 0 Basters, 1 Barbars
var vehicle: Node2D = null
var is_dialog_open := false
var dead: bool:
	get: return health != null and health.dead
var _siren_played := false

@onready var stats = $Stats
@onready var holster = $Holster
@onready var Torso_sprite: AnimatedSprite2D = $Torso
@onready var Legs_sprite: AnimatedSprite2D = $Torso/Legs
@onready var camera: Camera2D = $Camera2D
@onready var movement = $Movement
@onready var combat = $Combat
@onready var inventory = $Inventory
@onready var interaction = $Interaction
var health: Node
var hud_extra: CanvasLayer

var current_datagun:
	get: return combat.current_datagun if combat else null
var is_carrying_item: bool:
	get: return carried_item != ""
var carried_item: String:
	get: return inventory.carried_item if inventory else ""


func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	add_to_group("player")
	var local := is_multiplayer_authority()
	if local:
		add_to_group("local_player")
	camera.enabled = local
	var hud := get_node_or_null("HudLayer")
	if hud and not local:
		hud.visible = false
		hud.process_mode = Node.PROCESS_MODE_DISABLED
	net_position = position
	net_rotation = rotation
	stats.current_weapon = ""
	stats.hunger = 100

	# Имена фиксированы: по ним строятся пути RPC
	health = BodyHealth.new()
	health.name = "Health"
	add_child(health)
	var visuals := GearVisuals.new()
	visuals.name = "Gear"
	add_child(visuals)

	movement.setup(self)
	combat.setup(self, inventory)
	inventory.setup(self, combat)
	interaction.setup(self, combat, inventory)
	health.changed.connect(_on_health_changed)

	if local:
		hud_extra = CombatHud.new()
		add_child(hud_extra)
		hud_extra.setup(self)

	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")


func _process(delta: float) -> void:
	if not dead and is_multiplayer_authority():
		time_played += delta


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		movement.interpolate(delta)
		return
	if dead:
		movement.spectate()
		return
	movement.tick(delta)
	combat.tick(delta)
	interaction.tick()


func _on_health_changed() -> void:
	stats.health = ceili(health.hp)
	combat.update_hp_color()


func teleport(pos: Vector2, rot: float) -> void:
	position = pos
	rotation = rot
	net_position = pos
	net_rotation = rot


## Вызывает только хост (или сессия)
@rpc("any_peer", "call_local", "reliable")
func rpc_set_faction(value: int) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		faction = value


# ---------- Фасад для старого кода ----------
func take_damage(dmg: int, from_id: int = 0) -> void:
	health.server_damage_raw(dmg, from_id)

func die() -> void:
	health.server_kill()

func die_with_enemy(_from_enemy := false) -> void:
	die()

func buy(item_id: String) -> void:
	inventory.buy(item_id)

func update_hp_color() -> void:
	combat.update_hp_color()

func set_dialog_open(value: bool) -> void:
	is_dialog_open = value

func set_innocent(value: bool) -> void:
	if multiplayer.is_server():
		_rpc_set_innocent.rpc(value)

@rpc("any_peer", "call_local", "reliable")
func _rpc_set_innocent(value: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	innocent = value
	if is_multiplayer_authority() and not value and not _siren_played:
		_siren_played = true
		$Siren.play()

func play_hit_sound() -> void: $HitShot.play()
func play_dead_sound() -> void: $Dead.play()
func play_collision_sound() -> void: $Collision.play()
func play_cash_sound() -> void: $Cash.play()
func play_talk_sound() -> void: $TalkSound.play()
func play_psycho_sound() -> void: $PsychoTalk.play()
func play_ship_sound() -> void: $EndShip.play()
func play_apply_sound() -> void: $Apply.play()
func play_error_sound() -> void: $Error.play()
func military_music_sound() -> void: pass
