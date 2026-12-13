extends CanvasLayer

## The heart sheet used for the HUD.
@export var hearts_texture: Texture2D

@onready var heart_icons: Array[TextureRect] = [
	$Hearts/Heart1,
	$Hearts/Heart2,
	$Hearts/Heart3,
]

## The player's health. Set by the player scene.
@export var health: HealthComponent

var _full_heart: AtlasTexture
var _half_heart: AtlasTexture
var _empty_heart: AtlasTexture


func _ready() -> void:
	_full_heart = _make_heart(Rect2(0, 0, 17, 16))
	_half_heart = _make_heart(Rect2(38, 0, 17, 16))
	_empty_heart = _make_heart(Rect2(76, 0, 17, 16))

	if health:
		health.health_changed.connect(_refresh)
	_refresh()


func _make_heart(region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = hearts_texture
	atlas.region = region
	return atlas


func _refresh(_amount := 0) -> void:
	if health == null:
		return

	for i in heart_icons.size():
		var half_hearts := health.health - i * 2
		if half_hearts >= 2:
			heart_icons[i].texture = _full_heart
		elif half_hearts == 1:
			heart_icons[i].texture = _half_heart
		else:
			heart_icons[i].texture = _empty_heart
