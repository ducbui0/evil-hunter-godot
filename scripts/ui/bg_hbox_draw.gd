extends HBoxContainer

@export var bg_style: StyleBox

func _draw() -> void:
	if bg_style != null:
		bg_style.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
