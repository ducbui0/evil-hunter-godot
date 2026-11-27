extends Node2D

const FloatingTextScript := preload("res://scripts/floating_text.gd")

var gold_amount: int = 25
var mat_key: String = "hide"
var mat_qty: int = 1
var is_boss_chest: bool = false
var lifetime: float = 16.0
var anim_phase: float = 0.0
var collected: bool = false

var sprite: Sprite2D

func setup(pos: Vector2, g_amt: int, m_key: String, m_qty: int, boss_chest: bool = false) -> void:
	global_position = pos
	gold_amount = g_amt
	mat_key = m_key
	mat_qty = m_qty
	is_boss_chest = boss_chest
	z_index = int(pos.y / 10.0) + 2

	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_path := "res://assets/sprites/ui/tex_box.png" if boss_chest else "res://assets/sprites/ui/tex_coin_1.png"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.scale = Vector2(2.6, 2.6) if boss_chest else Vector2(1.9, 1.9)
	add_child(sprite)

	var area := Area2D.new()
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 28.0 if boss_chest else 22.0
	cs.shape = sh
	area.add_child(cs)
	area.input_event.connect(_on_input_event)
	add_child(area)

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(anim_phase * 5.0)
	var col := Color(1.0, 0.78, 0.15, 0.4 + pulse * 0.35) if is_boss_chest else Color(1.0, 0.92, 0.35, 0.25 + pulse * 0.25)
	draw_circle(Vector2(0, 4), (18.0 if is_boss_chest else 12.0) + pulse * 4.0, col)

func _process(delta: float) -> void:
	if collected:
		return
	anim_phase += delta
	lifetime -= delta
	sprite.position.y = -absf(sin(anim_phase * 4.0)) * 4.0
	queue_redraw()
	if lifetime <= 0.0:
		_collect(true)

func _on_input_event(_vp: Node, event: InputEvent, _idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_collect(false)

func _collect(auto: bool) -> void:
	if collected:
		return
	collected = true
	var bonus := gold_amount if auto else int(round(gold_amount * 1.25))
	GameState.add_gold(bonus)
	GameState.add_material(mat_key, mat_qty)
	GameState.play_sfx("drop" if is_boss_chest else "coin", 0.1)

	var mat_vn: String = str({"hide": "Da", "bone": "Xương", "core": "Tinh Thể"}.get(mat_key, mat_key))
	if get_parent():
		var ft := Node2D.new()
		ft.set_script(FloatingTextScript)
		ft.global_position = global_position + Vector2(0, -18)
		get_parent().add_child(ft)
		ft.setup("+%dG +%d %s" % [bonus, mat_qty, mat_vn], Color(1.0, 0.9, 0.25), 13 if is_boss_chest else 11)
	queue_free()
