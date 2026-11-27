extends Node2D

const BuildingScript := preload("res://scripts/building.gd")
const HunterScript := preload("res://scripts/hunter.gd")
const MonsterScript := preload("res://scripts/monster.gd")
const UIControllerScript := preload("res://scripts/ui/ui_controller.gd")

const MAP_SIZE := Vector2(3250, 1670)
const MONSTERS_PER_ZONE := 6

var world_node: Node2D
var entities_node: Node2D
var camera: Camera2D
var ui_ctrl: Node
var building_nodes: Dictionary = {}

# Camera drag
var dragging: bool = false
var drag_start_mouse: Vector2 = Vector2.ZERO
var drag_start_cam: Vector2 = Vector2.ZERO

# Town layout Move Mode
var move_mode: bool = false
var moving_building_id: String = ""

# Timers
var spawn_timer: float = 0.0
var tax_timer: float = 0.0
var autosave_timer: float = 0.0

func _ready() -> void:
	randomize()
	_setup_world()
	_setup_camera()
	_setup_ported_ui()
	_load_or_init_game()
	_maintain_monsters()
	GameState.play_bgm("bgm_main")
	GameState.log_message.emit("Đã port thành công giao diện gốc Unity (Evil Hunter Tycoon) sang Godot!")

func _bg_z_index(item: Dictionary) -> int:
	var n: String = item.get("name", "")
	var spr: String = item.get("sprite", "")
	if n.begins_with("background_") or spr.begins_with("back_anim_"): return -100
	if n == "Village_Ground": return -80
	if "Wall_E" in n or "Wall_D" in n or "Bridge_A" in n: return -70
	if "Bridge" in n or "Gate" in n: return -60
	if "Wall" in n: return -55
	return -40

func _setup_world() -> void:
	world_node = Node2D.new()
	world_node.name = "World"
	add_child(world_node)

	var layout_path := "res://assets/sprites/scene_bg/main_world_layout.json"
	if FileAccess.file_exists(layout_path):
		var f := FileAccess.open(layout_path, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_ARRAY:
			for it in parsed:
				var spr_name: String = it.get("sprite", "")
				var tex_path := "res://assets/sprites/scene_bg/%s.png" % spr_name
				if not ResourceLoader.exists(tex_path): continue
				var sp := Sprite2D.new()
				sp.name = it.get("name", spr_name)
				sp.texture = load(tex_path)
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sp.position = Vector2(float(it["x"]) * 100.0, (18.0 - float(it["y"])) * 100.0)
				sp.z_index = _bg_z_index(it)
				world_node.add_child(sp)

	for z in GameState.zones:
		var marker := Node2D.new()
		marker.position = z["center"]
		marker.z_index = 2
		world_node.add_child(marker)

		var lbl := Label.new()
		lbl.text = z["vn_name"]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", z["color"])
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.position = Vector2(-110, -float(z["radius"]) - 14)
		lbl.custom_minimum_size = Vector2(220, 22)
		marker.add_child(lbl)

	entities_node = Node2D.new()
	entities_node.name = "Entities"
	world_node.add_child(entities_node)

	for b_id in GameState.buildings.keys():
		var b := Node2D.new()
		b.set_script(BuildingScript)
		entities_node.add_child(b)
		b.setup(b_id)
		b.clicked.connect(_on_building_clicked)
		building_nodes[b_id] = b

func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.position = GameState.TOWN_CENTER + Vector2(0, 30)
	camera.zoom = Vector2(0.88, 0.88)
	camera.limit_left = 175
	camera.limit_top = 130
	camera.limit_right = int(MAP_SIZE.x)
	camera.limit_bottom = int(MAP_SIZE.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.0
	add_child(camera)

func _setup_ported_ui() -> void:
	ui_ctrl = UIControllerScript.new()
	ui_ctrl.name = "UIController"
	add_child(ui_ctrl)
	ui_ctrl.setup(self)

func _load_or_init_game() -> void:
	var save := GameState.load_save_data()
	if not save.is_empty():
		GameState.gold = int(save.get("gold", 600))
		GameState.gems = int(save.get("gems", 120))
		GameState.gacha_pity = int(save.get("gacha_pity", 0))
		GameState.total_kills = int(save.get("total_kills", 0))
		GameState.boss_progress = int(save.get("boss_progress", 0))
		GameState.boss_level = int(save.get("boss_level", 1))
		GameState.difficulty_idx = int(save.get("difficulty_idx", 0))
		GameState.max_unlocked_difficulty = int(save.get("max_unlocked_difficulty", 0))
		var sm = save.get("materials", {})
		if typeof(sm) == TYPE_DICTIONARY:
			for mk in sm.keys():
				if GameState.materials.has(mk): GameState.materials[mk] = int(sm[mk])
		var ss = save.get("craft_stock", {})
		if typeof(ss) == TYPE_DICTIONARY:
			for sk in ss.keys():
				if GameState.craft_stock.has(sk): GameState.craft_stock[sk] = int(ss[sk])
		var bs = save.get("buildings", {})
		if typeof(bs) == TYPE_DICTIONARY:
			for k in bs.keys():
				if GameState.buildings.has(k) and typeof(bs[k]) == TYPE_DICTIONARY:
					GameState.buildings[k]["level"] = int(bs[k].get("level", 1))
					var p := Vector2(float(bs[k].get("x", GameState.buildings[k]["pos"].x)), float(bs[k].get("y", GameState.buildings[k]["pos"].y)))
					if GameState.is_inside_town_diamond(p): GameState.buildings[k]["pos"] = p
		for bn in building_nodes.values(): bn.refresh_visuals()
		for hd in save.get("hunters", []): _spawn_hunter_from_dict(hd)
		if GameState.active_hunters.size() > 0:
			ui_ctrl.refresh_top_bar()
			return

	spawn_hunter_candidate({"name": "Kael", "class": "Berserker", "rarity": "Rare", "personality": "ManhMe"}, 0)
	spawn_hunter_candidate({"name": "Elena", "class": "Paladin", "rarity": "Rare", "personality": "AnhHungThep"}, 0)
	spawn_hunter_candidate({"name": "Lyra", "class": "Ranger", "rarity": "Epic", "personality": "NhayBen"}, 0)
	spawn_hunter_candidate({"name": "Darius", "class": "DarkKnight", "rarity": "Heroic", "personality": "AnhDung"}, 1)

func spawn_hunter_candidate(cand: Dictionary, zone_id: int = 0) -> Node2D:
	var h := Node2D.new()
	h.set_script(HunterScript)
	entities_node.add_child(h)
	var base_pos: Vector2 = GameState.buildings["town_hall"]["pos"]
	var spawn_pos: Vector2 = base_pos + Vector2(randf_range(-40, 40), 65)
	h.setup_candidate(cand, spawn_pos, zone_id)
	h.clicked.connect(_on_hunter_clicked)
	GameState.active_hunters.append(h)
	GameState.hunters_changed.emit()
	return h

func _spawn_hunter_from_dict(d: Dictionary) -> void:
	var h := Node2D.new()
	h.set_script(HunterScript)
	entities_node.add_child(h)
	var base_pos: Vector2 = GameState.buildings["town_hall"]["pos"]
	var spawn_pos: Vector2 = base_pos + Vector2(randf_range(-50, 50), 65)
	h.setup_from_dict(d, spawn_pos)
	h.clicked.connect(_on_hunter_clicked)
	GameState.active_hunters.append(h)
	GameState.hunters_changed.emit()

func _maintain_monsters() -> void:
	var counts := [0, 0, 0]
	for m in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m) and not m.is_dead and not m.is_boss: counts[m.zone_id] += 1
	for z_id in range(GameState.zones.size()):
		while counts[z_id] < MONSTERS_PER_ZONE:
			var z: Dictionary = GameState.zones[z_id]
			var angle := randf() * TAU
			var rad: float = randf() * (float(z["radius"]) * 0.85)
			var pos: Vector2 = z["center"] + Vector2(cos(angle), sin(angle)) * rad
			var m := Node2D.new()
			m.set_script(MonsterScript)
			entities_node.add_child(m)
			m.setup(z_id, pos, false)
			counts[z_id] += 1

func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, 0.01)
	var cam_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): cam_dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): cam_dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): cam_dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): cam_dir.x += 1
	if cam_dir != Vector2.ZERO:
		camera.position += cam_dir.normalized() * 440.0 * real_delta / camera.zoom.x
		_clamp_camera()

	if move_mode and moving_building_id != "":
		var snapped := GameState.snap_to_iso_grid(get_global_mouse_position())
		building_nodes[moving_building_id].set_preview_pos(snapped, GameState.is_inside_town_diamond(snapped))

	spawn_timer += delta
	if spawn_timer >= 2.2:
		spawn_timer = 0.0
		_maintain_monsters()

	tax_timer += delta
	if tax_timer >= 4.0:
		tax_timer = 0.0
		GameState.add_gold(6 * int(GameState.buildings["town_hall"]["level"]))

	autosave_timer += real_delta
	if autosave_timer >= 30.0:
		autosave_timer = 0.0
		GameState.save_game()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if move_mode and moving_building_id != "" and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var snapped := GameState.snap_to_iso_grid(get_global_mouse_position())
				if GameState.is_inside_town_diamond(snapped):
					building_nodes[moving_building_id].commit_pos(snapped)
					GameState.play_sfx("upgrade", 0.05)
					moving_building_id = ""
					move_mode = false
					GameState.log_message.emit("Đã đặt lại vị trí công trình!")
				else:
					GameState.log_message.emit("Hãy đặt công trình trong đảo làng!")
				return
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				building_nodes[moving_building_id].refresh_visuals()
				building_nodes[moving_building_id].set_moving(false)
				moving_building_id = ""
				move_mode = false
				return

		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			var z: float = clampf(camera.zoom.x + 0.12, 0.55, 2.0)
			camera.zoom = Vector2(z, z)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			var z: float = clampf(camera.zoom.x - 0.12, 0.55, 2.0)
			camera.zoom = Vector2(z, z)
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
			if dragging:
				drag_start_mouse = event.position
				drag_start_cam = camera.position
	elif event is InputEventMouseMotion and dragging:
		var diff: Vector2 = (drag_start_mouse - event.position) / camera.zoom.x
		camera.position = drag_start_cam + diff
		_clamp_camera()

func _clamp_camera() -> void:
	camera.position.x = clampf(camera.position.x, 180.0, MAP_SIZE.x - 180.0)
	camera.position.y = clampf(camera.position.y, 140.0, MAP_SIZE.y - 140.0)

func start_move_building(b_id: String) -> void:
	if not building_nodes.has(b_id):
		return
	move_mode = true
	moving_building_id = b_id
	building_nodes[b_id].set_moving(true)
	GameState.log_message.emit("Click trái để đặt vị trí mới, chuột phải để hủy!")

func trigger_raid_or_boss() -> void:
	if is_instance_valid(GameState.active_boss):
		camera.position = GameState.BOSS_ARENA + Vector2(0, 60)
		GameState.log_message.emit("Field Boss đang chiến đấu tại Đấu Trường!")
		return
	var boss := Node2D.new()
	boss.set_script(MonsterScript)
	entities_node.add_child(boss)
	boss.setup(2, GameState.BOSS_ARENA, true, GameState.boss_level)
	GameState.play_sfx("boss_start", 0.0)
	GameState.play_bgm("bgm_boss")
	GameState.log_message.emit("CẢNH BÁO! %s xuất hiện tại Đấu Trường Boss!" % boss.monster_name)
	camera.position = GameState.BOSS_ARENA + Vector2(0, 60)

func _on_hunter_clicked(h: Node2D) -> void:
	if move_mode:
		return
	if ui_ctrl:
		ui_ctrl.open_hunter_detail_pop(h)

func _on_building_clicked(b_id: String) -> void:
	if move_mode:
		return
	if ui_ctrl:
		ui_ctrl.open_building_pop(b_id)
