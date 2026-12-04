extends HBoxContainer

const HEART_ATLAS: Texture2D = preload("res://assets/hearts.png")
const FULL_HEART_REGION := Rect2(0, 0, 18, 18)
const HALF_HEART_REGION := Rect2(38, 0, 18, 18)
const EMPTY_HEART_REGION := Rect2(76, 0, 18, 18)

@onready var health: HealthComponent = get_node("../../Combat/HealthComponent")

var _heart_icons: Array[TextureRect] = []


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	for _index in range(4):
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(18, 18)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		_heart_icons.append(icon)

	health.health_changed.connect(_refresh)
	_refresh()


func _refresh(_amount: int = 0) -> void:
	for index in range(_heart_icons.size()):
		var remaining_half_hearts := health.health - index * 2
		var region := EMPTY_HEART_REGION
		if remaining_half_hearts >= 2:
			region = FULL_HEART_REGION
		elif remaining_half_hearts == 1:
			region = HALF_HEART_REGION

		var heart_texture := AtlasTexture.new()
		heart_texture.atlas = HEART_ATLAS
		heart_texture.region = region
		_heart_icons[index].texture = heart_texture
