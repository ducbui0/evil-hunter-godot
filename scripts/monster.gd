extends Node2D

const FloatingTextScript := preload("res://scripts/floating_text.gd")
const LootDropScript := preload("res://scripts/loot_drop.gd")

const ZONE_SPINES := [
	[{"spine": "mon_a_01_1", "skin": "lv1"}, {"spine": "mon_a_02_1", "skin": "lv1"}, {"spine": "mon_a_01_1", "skin": "lv2"}],
	[{"spine": "mon_a_03_1", "skin": "lv2"}, {"spine": "mon_b_01", "skin": "lv2"}, {"spine": "mon_a_03_1", "skin": "lv3"}],
	[{"spine": "mon_c_01", "skin": "lv3"}, {"spine": "mon_b_01", "skin": "lv4"}, {"spine": "mon_c_01", "skin": "lv5"}]
]

var zone_id: int = 0
var is_boss: bool = false
var monster_name: String = "Slime"
var max_hp: float = 65.0
var hp: float = 65.0
var atk: float = 7.0
var def_stat: float = 10.0
var gold_reward: int = 18
var xp_reward: int = 20
var move_speed: float = 42.0
var attack_range: float = 38.0
var attack_cooldown: float = 1.35
var attack_timer: float = 0.0
var is_dead: bool = false

var sprite: Node2D
var is_spine: bool = false
var current_anim: String = ""
var atk_anim_lock: float = 0.0
var spine_base_scale: float = 0.95
var hp_bar_bg: ColorRect
var hp_bar_fill: ColorRect
var name_label: Label

var wander_target: Vector2
var wander_timer: float = 0.0
var target_hunter: Node2D = null
var hit_flash_timer: float = 0.0
var anim_phase: float = 0.0

func setup(z_id: int, spawn_pos: Vector2, boss: bool = false, boss_lv: int = 1) -> void:
	zone_id = z_id
	is_boss = boss
	global_position = spawn_pos
	wander_target = spawn_pos
	anim_phase = randf() * TAU
	add_to_group("monsters")

	var z: Dictionary = GameState.zones[zone_id]
	var diff: Dictionary = GameState.get_diff()
	var hp_m: float = float(diff["hp_mult"])
	var atk_m: float = float(diff["atk_mult"])
	var rew_m: float = float(diff["reward_mult"])
	var spine_name := "mon_a_01_1"
	var skin_name := "lv1"

	if is_boss:
		monster_name = "DARK LORD Lv.%d [%s]" % [boss_lv, diff["vn"]]
		max_hp = 1400.0 * pow(1.45, boss_lv - 1) * hp_m
		atk = 36.0 * pow(1.28, boss_lv - 1) * atk_m
		def_stat = 35.0 * pow(1.2, boss_lv - 1) * atk_m
		gold_reward = int(round(420.0 * pow(1.4, boss_lv - 1) * rew_m))
		xp_reward = int(round(380.0 * pow(1.3, boss_lv - 1) * rew_m))
		move_speed = 48.0
		attack_range = 62.0
		attack_cooldown = 1.15
		spine_name = "mon_new_boss"
		skin_name = "lv%d" % clampi(boss_lv, 1, 6)
		spine_base_scale = 0.85
		GameState.active_boss = self
	else:
		var names_by_zone := [
			["Goblin", "Orc Grunt", "Forest Imp"],
			["Bone Warrior", "Swamp Fiend", "Dark Shaman"],
			["Demon Knight", "Shadow Brute", "Hell Lord"]
		]
		var pool: Array = names_by_zone[zone_id]
		monster_name = pool[randi() % pool.size()]
		var variance: float = randf_range(0.88, 1.15)
		max_hp = float(z["hp"]) * variance * hp_m
		atk = float(z["atk"]) * variance * atk_m
		def_stat = float(z.get("def", 10.0)) * atk_m
		gold_reward = int(round(float(z["gold"]) * variance * rew_m))
		xp_reward = int(round(float(z["xp"]) * variance * rew_m))
		var sp_list: Array = ZONE_SPINES[zone_id]
		var picked: Dictionary = sp_list[randi() % sp_list.size()]
		spine_name = str(picked["spine"])
		skin_name = str(picked["skin"])
		spine_base_scale = 0.95

	hp = max_hp

	var s_data = GameState.get_spine_data(spine_name)
	if s_data != null and ClassDB.class_exists("SpineSprite"):
		var sp = ClassDB.instantiate("SpineSprite")
		sp.skeleton_data_res = s_data
		sp.position = Vector2(0, 16)
		sp.scale = Vector2(spine_base_scale, spine_base_scale)
		add_child(sp)
		if sp.get_skeleton() != null:
			sp.get_skeleton().set_skin_by_name(skin_name)
			sp.get_skeleton().set_slots_to_setup_pose()
		sprite = sp
		is_spine = true
		_play_anim("stay", true)
	else:
		var sp2 := Sprite2D.new()
		sp2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var tex_name: String = "mon_06_lv3" if is_boss else str(z["sprites"][0])
		var path := "res://assets/sprites/monsters/%s.png" % tex_name
		if ResourceLoader.exists(path):
			sp2.texture = load(path)
		sp2.scale = Vector2(3.6, 3.6) if is_boss else Vector2(1.75, 1.75)
		add_child(sp2)
		sprite = sp2
		is_spine = false

	var bar_w: float = 78.0 if is_boss else 36.0
	var bar_y: float = -72.0 if is_boss else -36.0
	hp_bar_bg = ColorRect.new()
	hp_bar_bg.color = Color(0.1, 0.05, 0.05, 0.85)
	hp_bar_bg.size = Vector2(bar_w, 6.0 if is_boss else 4.0)
	hp_bar_bg.position = Vector2(-bar_w * 0.5, bar_y)
	add_child(hp_bar_bg)

	hp_bar_fill = ColorRect.new()
	hp_bar_fill.color = Color(0.95, 0.18, 0.25) if is_boss else Color(0.9, 0.28, 0.25)
	hp_bar_fill.size = hp_bar_bg.size
	hp_bar_fill.position = hp_bar_bg.position
	add_child(hp_bar_fill)

	if is_boss:
		name_label = Label.new()
		name_label.text = monster_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
		name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		name_label.add_theme_constant_override("outline_size", 3)
		name_label.position = Vector2(-95, bar_y - 18)
		name_label.custom_minimum_size = Vector2(190, 18)
		add_child(name_label)

func _play_anim(anim_name: String, loop: bool = true, force: bool = false) -> void:
	if not is_spine or not is_instance_valid(sprite):
		return
	if not force and current_anim == anim_name:
		return
	current_anim = anim_name
	var st = sprite.get_animation_state()
	if st != null:
		st.set_animation(anim_name, loop, 0)

func _set_facing(left: bool) -> void:
	if not is_instance_valid(sprite):
		return
	if is_spine:
		sprite.scale.x = -spine_base_scale if left else spine_base_scale
	else:
		sprite.flip_h = left

func _draw() -> void:
	if is_boss:
		var pulse := 0.5 + 0.5 * sin(anim_phase * 3.0)
		draw_circle(Vector2(0, 14), 40.0 + pulse * 6.0, Color(0.95, 0.15, 0.2, 0.22))
		draw_arc(Vector2(0, 14), 42.0 + pulse * 5.0, 0.0, TAU, 32, Color(1.0, 0.78, 0.2, 0.55), 2.0)

func _process(delta: float) -> void:
	if is_dead:
		return
	anim_phase += delta * 5.0
	z_index = int(global_position.y / 10.0)
	if is_boss:
		queue_redraw()

	if hit_flash_timer > 0.0:
		hit_flash_timer -= delta
		sprite.modulate = Color(2.4, 2.4, 2.4)
	else:
		sprite.modulate = Color(1.0, 0.9, 0.9) if is_boss else Color.WHITE

	if attack_timer > 0.0:
		attack_timer -= delta
	if atk_anim_lock > 0.0:
		atk_anim_lock -= delta

	if not is_instance_valid(target_hunter) or (target_hunter.state != 1 and target_hunter.state != 2):
		target_hunter = _find_nearby_hunter()

	if is_instance_valid(target_hunter):
		var to_h := target_hunter.global_position - global_position
		var dist := to_h.length()
		_set_facing(to_h.x < 0)
		if dist <= attack_range:
			if attack_timer <= 0.0:
				attack_timer = attack_cooldown
				target_hunter.take_damage(atk)
				if is_spine:
					atk_anim_lock = 0.5
					var anim := "skill_1" if (is_boss and randf() < 0.35) else "atk"
					_play_anim(anim, false, true)
				else:
					sprite.position.y = -5.0
			elif is_spine and atk_anim_lock <= 0.0:
				_play_anim("stay", true)
		else:
			global_position += to_h.normalized() * move_speed * delta
			if is_spine:
				if atk_anim_lock <= 0.0:
					_play_anim("walk", true)
			else:
				sprite.position.y = -absf(sin(anim_phase)) * 4.0
	else:
		wander_timer -= delta
		if wander_timer <= 0.0:
			wander_timer = randf_range(1.6, 3.4)
			var z: Dictionary = GameState.zones[zone_id]
			var angle := randf() * TAU
			var rad: float = randf() * (float(z["radius"]) * 0.75)
			var center: Vector2 = GameState.BOSS_ARENA if is_boss else z["center"]
			wander_target = center + Vector2(cos(angle), sin(angle)) * (45.0 if is_boss else rad)
		var diff := wander_target - global_position
		if diff.length() > 6.0:
			_set_facing(diff.x < 0)
			global_position += diff.normalized() * (move_speed * 0.55) * delta
			if is_spine:
				if atk_anim_lock <= 0.0:
					_play_anim("walk", true)
			else:
				sprite.position.y = -absf(sin(anim_phase * 0.7)) * 2.5
		else:
			if is_spine:
				if atk_anim_lock <= 0.0:
					_play_anim("stay", true)
			else:
				sprite.position.y = lerp(sprite.position.y, 0.0, delta * 8.0)

func _find_nearby_hunter() -> Node2D:
	var best: Node2D = null
	var best_dist := 185.0 if is_boss else 110.0
	for h in GameState.active_hunters:
		if is_instance_valid(h) and (h.state == 1 or h.state == 2):
			var d := global_position.distance_to(h.global_position)
			if d < best_dist:
				best_dist = d
				best = h
	return best

func take_damage(amount: float, is_crit: bool, attacker: Node2D) -> void:
	if is_dead:
		return
	hp -= amount
	hit_flash_timer = 0.09
	if is_instance_valid(attacker) and target_hunter == null:
		target_hunter = attacker

	hp_bar_fill.size.x = hp_bar_bg.size.x * clampf(hp / max_hp, 0.0, 1.0)
	_spawn_floater(
		("%d!" % int(round(amount))) if is_crit else str(int(round(amount))),
		Color(1.0, 0.9, 0.2) if is_crit else Color(1.0, 1.0, 1.0),
		16 if is_crit else 12
	)

	if hp <= 0.0:
		_die(attacker)

func _die(killer: Node2D) -> void:
	is_dead = true
	var z: Dictionary = GameState.zones[zone_id]
	var mat_key: String = z["mat_drop"]
	var greed_mult: float = 1.0
	if is_instance_valid(killer) and killer.has_method("get_greed_mult"):
		greed_mult = killer.get_greed_mult()
	var final_gold: int = int(round(float(gold_reward) * GameState.get_gold_multiplier() * greed_mult))
	GameState.register_kill(is_boss)

	if is_boss:
		GameState.active_boss = null
		GameState.boss_level += 1
		GameState.boss_progress = 0
		GameState.add_gold(final_gold)
		GameState.add_material("core", 4)
		GameState.unlock_next_difficulty()
		GameState.play_sfx("drop")
		GameState.play_bgm("bgm_main")
		GameState.boss_defeated.emit(final_gold)
		GameState.log_message.emit("Tiêu diệt %s! Nhận +%d Vàng & +4 Tinh Thể Quỷ!" % [monster_name, final_gold])
		_spawn_loot_drop(int(final_gold * 0.4), "core", 3, true)
		for h in GameState.active_hunters:
			if is_instance_valid(h):
				h.gain_xp(xp_reward)
	else:
		var mat_qty: int = 1 if randf() < (0.65 * greed_mult) else 0
		if is_instance_valid(killer):
			killer.on_monster_killed(final_gold, xp_reward, mat_key, mat_qty)
		else:
			GameState.add_gold(final_gold)
			if mat_qty > 0:
				GameState.add_material(mat_key, mat_qty)
		GameState.play_sfx("coin", 0.12)
		if randf() < 0.22:
			_spawn_loot_drop(int(final_gold * 0.8), mat_key, 1, false)

	_spawn_floater("+%dG" % final_gold, Color(1.0, 0.85, 0.15), 14 if is_boss else 11)
	queue_free()

func _spawn_loot_drop(g_amt: int, m_key: String, m_qty: int, boss_chest: bool) -> void:
	if not get_parent():
		return
	var ld := Node2D.new()
	ld.set_script(LootDropScript)
	get_parent().add_child(ld)
	ld.setup(global_position + Vector2(randf_range(-16, 16), randf_range(-10, 10)), g_amt, m_key, m_qty, boss_chest)

func _spawn_floater(txt: String, col: Color, fsize: int) -> void:
	if not get_parent():
		return
	var ft := Node2D.new()
	ft.set_script(FloatingTextScript)
	ft.global_position = global_position + Vector2(randf_range(-10, 10), -20)
	get_parent().add_child(ft)
	ft.setup(txt, col, fsize)
