extends Node
class_name Stats

enum StatType {
	MAX_HEALTH,
	ATTACK,
	ATTACK_RATE,
	SPEED,
	ATTACK_RANGE
}

@export var base_max_health: int = 10
@export var base_attack: int = 10
@export var base_speed: int = 10
@export var base_attack_rate: int = 10
@export var base_attack_range: int = 15


var cur_max_health: int = 10
var cur_attack: int = 10
var cur_speed: int = 10
var cur_attack_rate: int = 10
var cur_attack_range: int = 15


var health: int = 0
	
# Public Functions
func increase_stats(stat_type: StatType, value: int) -> void:
	match stat_type:
		StatType.MAX_HEALTH:
			cur_max_health += value
		StatType.ATTACK:
			cur_attack += value
		StatType.ATTACK_RATE:
			cur_attack_rate += value
		StatType.SPEED:
			cur_speed += value
		StatType.ATTACK_RANGE:
			cur_attack_range += value

func decrease_stats(stat_type: StatType, value: int) -> void:
	match stat_type:
		StatType.MAX_HEALTH:
			cur_max_health -= value
		StatType.ATTACK:
			cur_attack -= value
		StatType.ATTACK_RATE:
			cur_attack_rate -= value
		StatType.SPEED:
			cur_speed -= value
		StatType.ATTACK_RANGE:
			cur_attack_range -= value
	
func _ready() -> void:
	# calculate current stats first
	cur_attack = base_attack
	cur_speed = base_speed
	cur_max_health = base_max_health
	cur_attack_rate = base_attack_rate
	cur_attack_range = base_attack_range
	
