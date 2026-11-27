extends Node2D

signal clicked(building_id: String)

var building_id: String = ""
var sprite: Sprite2D
var name_label: Label
var click_area: Area2D
var base_scale: Vector2 = Vector2(1.0, 1.0)
var bounce_time: float = 0.0
var is_moving: bool = false

func setup(id: String) -> void:
	building_id = id
	var info: Dictionary = GameState.buildings[id]
	position = info["pos"]
	z_index = int(position.y / 10.0)

	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
	name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	name_label.add_theme_constant_override("outline_size", 3)
	name_label.position = Vector2(-65, -72)
	name_label.custom_minimum_size = Vector2(130, 20)
	add_child(name_label)

	click_area = Area2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(90, 90)
	shape.shape = rect
	click_area.add_child(shape)
	click_area.input_event.connect(_on_input_event)
	add_child(click_area)

	GameState.building_upgraded.connect(_on_building_upgraded)
	refresh_visuals()

func refresh_visuals() -> void:
	var info: Dictionary = GameState.buildings[building_id]
	position = info["pos"]
	z_index = int(position.y / 10.0)
	var lv: int = info["level"]
	var tier := 0
	if lv >= 5:
		tier = 2
	elif lv >= 3:
		tier = 1
	var path := "res://assets/sprites/buildings/%s_%d.png" % [info["sprite_prefix"], tier]
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
	name_label.text = "%s (Lv.%d)" % [info["vn_name"], lv]

func set_moving(moving: bool) -> void:
	is_moving = moving
	sprite.modulate = Color(0.75, 1.0, 0.75, 0.85) if moving else Color.WHITE
	queue_redraw()

func set_preview_pos(pos: Vector2, valid: bool) -> void:
	position = pos
	z_index = int(position.y / 10.0) + 10
	sprite.modulate = Color(0.55, 1.0, 0.55, 0.85) if valid else Color(1.0, 0.45, 0.45, 0.85)

func commit_pos(pos: Vector2) -> void:
	GameState.buildings[building_id]["pos"] = pos
	position = pos
	z_index = int(position.y / 10.0)
	set_moving(false)
	bounce_time = 0.2

func _draw() -> void:
	if is_moving:
		draw_arc(Vector2(0, 24), 44.0, 0.0, TAU, 32, Color(0.3, 1.0, 0.45, 0.85), 2.5)

func _on_building_upgraded(id: String, _lv: int) -> void:
	if id == building_id:
		refresh_visuals()
		bounce_time = 0.25

func _process(delta: float) -> void:
	if bounce_time > 0.0:
		bounce_time = maxf(0.0, bounce_time - delta)
		var s := 1.0 + sin(bounce_time * PI * 4.0) * 0.14
		sprite.scale = base_scale * s
	else:
		sprite.scale = base_scale

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(building_id)
