extends CharacterBody2D

@export var stats: Stats
@export var melee_scene: PackedScene = preload("res://scenes/weapons/stick.tscn")
@export var ranged_scene: PackedScene = preload("res://scenes/weapons/bow.tscn")
@export var fireball_scene: PackedScene = preload("res://scenes/weapons/fireball.tscn")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_pivot: Node2D = $WeaponPivot

var facing := Vector2.DOWN
var speed := 0

var _weapons: Array[Weapon] = []
var _weapon_index := 0
var _has_fire_pill := false


func _ready() -> void:
	add_to_group("player")
	speed = stats.cur_speed
	_equip_weapons()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("switch_weapon"):
		_switch_weapon()

	# Arrow keys set the attack direction. Holding attack repeats at the weapon's cooldown.
	if Input.is_action_pressed("attack"):
		var weapon := current_weapon()
		if weapon and weapon.can_attack():
			weapon.attack(facing, stats.cur_attack)

	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction:
		facing = direction
		velocity = direction * speed
	else:
		velocity = Vector2.ZERO

	animate(direction)
	move_and_slide()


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
	if direction.x != 0:
		sprite.flip_h = false
		if direction.x > 0:
			sprite.flip_h = true
		sprite.play("side_walk")
	if direction.y > 0:
		sprite.play("down_walk")
	if direction.y < 0:
		sprite.play("up_walk")
	if direction == Vector2.ZERO:
		sprite.pause()
