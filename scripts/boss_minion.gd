extends CharacterBody2D
class_name GravekeeperAcolyte

## A small summoned minion that chases the player and deals contact damage.

const SHEET = preload("res://assets/enemies/Tiny Enemies Vol1/Necromancer_16x16.png")

@export var speed := 44.0
@export var knockback_force := 190.0
@export var knockback_decay := 800.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var body_collision: CollisionShape2D = $CollisionShape2D

var _player: Node2D
var _knockback := Vector2.ZERO
var _dead := false
var _flash_tween: Tween
var _base_scale := Vector2.ONE


func _ready() -> void:
	add_to_group("minion")
	add_to_group("enemy")

	_base_scale = sprite.scale
	if sprite.material:
		sprite.material = sprite.material.duplicate()

	_build_frames()
	sprite.play("walk")

	hurtbox.hit_taken.connect(_on_hit)
	health.health_depleted.connect(die)
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var direction := Vector2.ZERO
	if _player:
		direction = global_position.direction_to(_player.global_position)

	velocity = direction * speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_decay * delta)

	if absf(direction.x) > 0.05:
		sprite.flip_h = direction.x < 0.0

	move_and_slide()


func _on_hit(_damage: int, direction: Vector2) -> void:
	if _dead:
		return

	_knockback = direction * knockback_force
	flash_white()
	Sfx.play("hit", global_position, -8.0, 1.15, true)

	var tween := create_tween()
	tween.tween_property(sprite, "scale", _base_scale * 1.15, 0.05)
	tween.tween_property(sprite, "scale", _base_scale, 0.08)


func die() -> void:
	if _dead:
		return

	_dead = true
	hitbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	body_collision.set_deferred("disabled", true)
	sprite.stop()
	Sfx.play("enemy_death", global_position, -7.0, 1.2, true)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.3)
	tween.tween_property(sprite, "scale", _base_scale * 0.2, 0.3)
	tween.chain().tween_callback(queue_free)


func flash_white() -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	material.set_shader_parameter("flash_color", Color.WHITE)
	material.set_shader_parameter("flash_amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, 0.12
	)


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation("walk")
	frames.set_animation_speed("walk", 9.0)
	frames.set_animation_loop("walk", true)

	# Brown-robed walk cycle from the Necromancer sheet.
	for i in 8:
		var texture := AtlasTexture.new()
		texture.atlas = SHEET
		texture.region = Rect2(i * 16, 256, 16, 16)
		frames.add_frame("walk", texture)

	sprite.sprite_frames = frames
