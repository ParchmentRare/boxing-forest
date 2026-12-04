extends CharacterBody2D

@export var stats: Stats
@export var melee_scene: PackedScene = preload("res://scenes/weapons/stick.tscn")
@export var ranged_scene: PackedScene = preload("res://scenes/weapons/bow.tscn")
@export var fireball_scene: PackedScene = preload("res://scenes/weapons/fireball.tscn")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var health_component: HealthComponent = $Combat/HealthComponent

var facing := Vector2.DOWN
var speed := 0

var _weapons: Array[Weapon] = []
var _weapon_index := 0
var _has_fire_pill := false
var _was_moving := false


func _ready() -> void:
	add_to_group("player")
	speed = stats.cur_speed
	_equip_weapons()
	health_component.health_depleted.connect(_on_health_depleted)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("switch_weapon"):
		_switch_weapon()

	var attack_direction := _get_attack_direction()
	# Space fires in the movement facing direction. Right-stick deflection and
	# Xbox face buttons fire repeatedly in their mapped directions.
	if Input.is_action_pressed("attack") or attack_direction != Vector2.ZERO:
		var weapon := current_weapon()
		if weapon and weapon.can_attack():
			weapon.attack(attack_direction if attack_direction != Vector2.ZERO else facing, stats.cur_attack)

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction:
		facing = direction
		velocity = direction * speed
	else:
		velocity = Vector2.ZERO

	animate(direction)
	move_and_slide()


func _get_attack_direction() -> Vector2:
	var stick_aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick_aim != Vector2.ZERO:
		return stick_aim
	return Input.get_vector("attack_left", "attack_right", "attack_up", "attack_down")


func _on_health_depleted() -> void:
	velocity = Vector2.ZERO
	set_physics_process(false)
	set_process(false)
	get_tree().call_group("game_over", "show_game_over")


func _equip_weapons() -> void:
	for scene in [melee_scene, ranged_scene]:
		if scene == null:
			continue
		var weapon: Weapon = scene.instantiate()
		weapon_pivot.add_child(weapon)
		_weapons.append(weapon)
	_set_active_weapon(0)


func _set_active_weapon(index: int) -> void:
	if _weapons.is_empty():
		return
	_weapon_index = wrapi(index, 0, _weapons.size())
	for i in _weapons.size():
		_weapons[i].visible = (i == _weapon_index)


func _switch_weapon() -> void:
	var weapon := current_weapon()
	if weapon and weapon.is_attacking:
		return
	_set_active_weapon(_weapon_index + 1)


func current_weapon() -> Weapon:
	if _weapons.is_empty():
		return null
	return _weapons[_weapon_index]


func collect_fire_pill() -> void:
	if _has_fire_pill:
		return
	_has_fire_pill = true

	# The pill replaces the stick with a fireball weapon and selects it now.
	for i in range(_weapons.size() - 1, -1, -1):
		if _weapons[i] is MeleeWeapon:
			var stick := _weapons[i]
			_weapons.remove_at(i)
			stick.queue_free()

	if fireball_scene:
		var fireball: Weapon = fireball_scene.instantiate()
		weapon_pivot.add_child(fireball)
		_weapons.append(fireball)
		_set_active_weapon(_weapons.size() - 1)

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.has_method("become_fire_spirit"):
			enemy.become_fire_spirit()


func animate(direction: Vector2) -> void:
	if direction.length() < 0.1:
		if _was_moving:
			# Stop on the first frame so the player has a stable idle pose.
			sprite.stop()
		_was_moving = false
		return

	var next_animation: StringName
	if absf(direction.x) > absf(direction.y):
		next_animation = &"side_walk"
		sprite.flip_h = direction.x > 0.0
	elif direction.y > 0.0:
		next_animation = &"down_walk"
	else:
		next_animation = &"up_walk"

	if sprite.animation != next_animation:
		sprite.play(next_animation)
	elif not sprite.is_playing():
		# Resume the current walk cycle after stopping at idle.
		sprite.play()
	_was_moving = true
