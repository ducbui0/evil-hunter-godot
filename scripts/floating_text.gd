extends Node2D

var velocity: Vector2 = Vector2(0, -34)
var lifetime: float = 0.85
var elapsed: float = 0.0
var label: Label

func setup(text: String, color: Color, font_size: int = 14) -> void:
	label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	label.position = Vector2(-40, -10)
	label.custom_minimum_size = Vector2(80, 20)
	add_child(label)
	z_index = 100

func _process(delta: float) -> void:
	elapsed += delta
	position += velocity * delta
	velocity.y *= 0.94
	if elapsed >= lifetime:
		queue_free()
	elif label:
		modulate.a = clamp(1.0 - (elapsed / lifetime) * 0.9, 0.0, 1.0)
