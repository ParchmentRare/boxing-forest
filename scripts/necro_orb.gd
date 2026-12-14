extends Area2D
class_name NecroOrb

## A slow, spinning orb fired by the Gravekeeper.
const SHEET = preload("res://assets/enemies/Tiny Enemies Vol1/Necromancer_16x16.png")

@export var damage := 1
@export var speed := 80.0
@export var lifetime := 5.0
@export var spin_speed := 5.0
@export var scale_amount := 1.4

## Travel direction, set by the boss before the orb is added to the scene.
var direction := Vector2.RIGHT

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("necro_orb")
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	sprite.scale = Vector2(scale_amount, scale_amount)
	_build_frames()
	sprite.play("fly")
	Sfx.play("orb_launch", global_position, -9.0, 1.0, true)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	sprite.rotation += spin_speed * delta


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Sfx.play("orb_hit", global_position, -7.0, 1.0, true)
		var hurtbox := body.get_node_or_null("Combat/Hurtbox")
		if hurtbox:
			hurtbox.take_hit(damage, global_position)
		queue_free()
	elif body.is_in_group("boss") or body.is_in_group("minion") or body.is_in_group("enemy"):
		# The Gravekeeper's own magic passes through its allies.
		return
	else:
		# Hit a wall or prop.
		Sfx.play("orb_hit", global_position, -9.0, 1.0, true)
		queue_free()


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation("fly")
	frames.set_animation_speed("fly", 12.0)
	frames.set_animation_loop("fly", true)

	# Green spell orb from the Necromancer sheet.
	for i in 4:
		var texture := AtlasTexture.new()
		texture.atlas = SHEET
		texture.region = Rect2(128 + i * 16, 16, 16, 16)
		frames.add_frame("fly", texture)

	sprite.sprite_frames = frames
