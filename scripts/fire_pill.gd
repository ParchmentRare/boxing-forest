extends Area2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or not body.has_method("collect_fire_pill"):
		return
	body.collect_fire_pill()
	queue_free()
