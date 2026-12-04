class_name MeleeWeapon
extends Weapon

@export var active_time: float = 0.15
@export var swing_animation: StringName = &"swipe"

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var hitbox: Hitbox = $Sprite2D/Hitbox


func _ready() -> void:
	# Nothing should be hittable or visible until the first swing.
	hitbox.monitoring = false
	_set_visual_visible(false)


func attack(direction: Vector2, damage_bonus: int = 0) -> void:
	if is_attacking:
		return

	is_attacking = true

	# Facing left mirrors the swing horizontally so it arcs downward on the
	# left side, instead of rotating 180 degrees (which swings upward and
	# leaves the sprite upside down).
	if direction.x < 0.0:
		rotation = 0.0
		scale.x = -1.0
	else:
		rotation = direction.angle()
		scale.x = 1.0

	_set_visual_visible(true)
	hitbox.begin_swing(damage + damage_bonus)
	hitbox.monitoring = true

	if anim.has_animation(swing_animation):
		anim.play(swing_animation)

	await get_tree().create_timer(active_time).timeout
	hitbox.monitoring = false
	_set_visual_visible(false)

	await get_tree().create_timer(cooldown).timeout
	is_attacking = false
	attack_finished.emit()
