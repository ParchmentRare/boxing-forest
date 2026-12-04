class_name RangedWeapon
extends Weapon

@export var projectile_scene: PackedScene = preload("res://scenes/weapons/projectile.tscn")
@export var shoot_animation: StringName = &"shoot"
@export var show_time: float = 0.12
@export var projectile_color := Color(1.0, 0.82, 0.35)
@export var projectile_speed: float = 260.0
@export var projectile_damage: int = 10
@export var burns_targets: bool = false

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var muzzle: Node2D = $Muzzle


func _ready() -> void:
	_set_visual_visible(false)


func attack(direction: Vector2, damage_bonus: int = 0) -> void:
	if is_attacking:
		return

	is_attacking = true
	rotation = direction.angle()
	_set_visual_visible(true)

	if anim.has_animation(shoot_animation):
		anim.play(shoot_animation)

	if projectile_scene:
		var proj: Projectile = projectile_scene.instantiate()
		proj.direction = direction
		proj.damage = projectile_damage + damage_bonus
		proj.speed = projectile_speed
		proj.orb_color = projectile_color
		proj.burns_targets = burns_targets
		proj.source = _find_actor(self)

		# Add to the loaded scene so the projectile lives in world space,
		# falling back to the tree root if there is no current scene.
		var world: Node = get_tree().current_scene
		if world == null:
			world = get_tree().root
		world.add_child(proj)
		proj.global_position = muzzle.global_position

	await get_tree().create_timer(show_time).timeout
	_set_visual_visible(false)

	await get_tree().create_timer(cooldown).timeout
	is_attacking = false
	attack_finished.emit()


static func _find_actor(node: Node) -> Node:
	var n := node
	while n != null:
		if n is CharacterBody2D:
			return n
		n = n.get_parent()
	return null
