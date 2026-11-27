extends Node2D

signal clicked(hunter: Node2D)

const FloatingTextScript := preload("res://scripts/floating_text.gd")
const ProjectileScript := preload("res://scripts/projectile.gd")

# Direct port of HunterAI.HunterState (11 states)
enum State {
	IDLE,
	MOVING_TO_HUNT,
	FIGHTING,
	RETURNING_TO_TOWN,
	RESTING,
	EATING,
	HEALING,
	FUN,
	SHOPPING,
	SELLING,
	ENHANCING
}

# 5 Classes ported from HunterStats.cs (h1..h5)
const CLASSES := {
	"Berserker": {
		"vn": "Cuồng Chiến", "spine_skin": "All_h1", "atk_anim": "h1_hit", "skill_anim": "h1_hit_whirlwind", "skill_vn": "Cuồng Phong Trảm",
		"hp": 120.0, "atk": 22.0, "def": 8.0, "range": 40.0, "aspd": 0.85, "speed": 122.0,
		"ranged": false, "aoe": false, "dmg_type": CombatFormula.DamageType.PHYSICAL, "sfx": "slash", "proj_color": Color(1, 0.4, 0.3)
	},
	"Paladin": {
		"vn": "Thánh Hiệp Sĩ", "spine_skin": "All_h2", "atk_anim": "h2_hit", "skill_anim": "h2_hit_executor", "skill_vn": "Thánh Phán",
		"hp": 175.0, "atk": 15.0, "def": 16.0, "range": 40.0, "aspd": 1.0, "speed": 112.0,
		"ranged": false, "aoe": false, "dmg_type": CombatFormula.DamageType.PHYSICAL, "sfx": "spear", "proj_color": Color(0.95, 0.9, 0.4)
	},
	"Ranger": {
		"vn": "Xạ Thủ", "spine_skin": "All_h3", "atk_anim": "h3_hit", "skill_anim": "h3_hit_arcane", "skill_vn": "Mưa Tên Ma Pháp",
		"hp": 98.0, "atk": 19.0, "def": 6.0, "range": 140.0, "aspd": 0.72, "speed": 130.0,
		"ranged": true, "aoe": false, "dmg_type": CombatFormula.DamageType.PHYSICAL, "sfx": "arrow", "proj_color": Color(0.55, 1.0, 0.45)
	},
	"Sorcerer": {
		"vn": "Pháp Sư", "spine_skin": "All_h4", "atk_anim": "h4_hit", "skill_anim": "h4_hit_darkload", "skill_vn": "Bùng Nổ Hắc Ám",
		"hp": 92.0, "atk": 24.0, "def": 5.0, "range": 148.0, "aspd": 1.08, "speed": 116.0,
		"ranged": true, "aoe": true, "dmg_type": CombatFormula.DamageType.MAGIC, "sfx": "magic", "proj_color": Color(0.55, 0.65, 1.0)
	},
	"DarkKnight": {
		"vn": "Hiệp Sĩ Bóng Đêm", "spine_skin": "All_h5", "atk_anim": "h5_hit", "skill_anim": "h5_hit_roundslash", "skill_vn": "Vòng Trảm Bóng Đêm",
		"hp": 148.0, "atk": 21.0, "def": 13.0, "range": 44.0, "aspd": 0.90, "speed": 120.0,
		"ranged": false, "aoe": true, "dmg_type": CombatFormula.DamageType.PHYSICAL, "sfx": "slash", "proj_color": Color(0.75, 0.35, 1.0)
	}
}

# 5 Rarities ported from HunterStats.cs
const RARITIES := {
	"Common":    {"vn": "Thường",     "mult": 1.00, "color": Color(0.85, 0.85, 0.88)},
	"Rare":      {"vn": "Hiếm",       "mult": 1.22, "color": Color(0.35, 0.78, 1.00)},
	"Epic":      {"vn": "Sử Thi",     "mult": 1.48, "color": Color(0.78, 0.42, 1.00)},
	"Heroic":    {"vn": "Anh Hùng",   "mult": 1.78, "color": Color(1.00, 0.35, 0.38)},
	"Legendary": {"vn": "Huyền Thoại","mult": 2.20, "color": Color(1.00, 0.80, 0.20)}
}

# Personalities ported from HunterStats.HunterPersonality
const PERSONALITIES := {
	"ManhMe":      {"vn": "Mạnh Mẽ (+10% ATK)",         "atk": 1.10, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"ChayNhanh":   {"vn": "Chạy Nhanh (+10% SPD)",      "atk": 1.00, "spd": 1.10, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"NhanhNhen":   {"vn": "Nhanh Nhẹn (+10% ASPD)",     "atk": 1.00, "spd": 1.00, "aspd": 1.10, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"ThongThai":   {"vn": "Thông Thái (+5% Né)",        "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.05, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"NhayBen":     {"vn": "Nhạy Bén (+6% Crit)",        "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.06, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"KeoKiet":     {"vn": "Keo Kiệt (+20% Bán đồ)",     "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.20, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"NhaLanhDao":  {"vn": "Nhà Lãnh Đạo (+8% All)",     "atk": 1.08, "spd": 1.05, "aspd": 1.05, "dodge": 0.02, "crit": 0.02, "greed": 1.05, "dmg_red": 0.05, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"NangDong":    {"vn": "Năng Động (-25% Mệt)",       "atk": 1.00, "spd": 1.05, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 0.75,"hung_r": 1.0, "mood_r": 1.0},
	"GayCom":      {"vn": "Gầy Còm (-25% Đói)",         "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.02, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 0.75,"mood_r": 1.0},
	"LacQuan":     {"vn": "Lạc Quan (-25% Chán)",       "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.02, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 0.75},
	"AnhDung":     {"vn": "Anh Dũng (+7% ATK/SPD/ASPD)","atk": 1.07, "spd": 1.07, "aspd": 1.07, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"GiauCo":      {"vn": "Giàu Có (+25% Vàng)",        "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.25, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"AnhHungThep": {"vn": "Anh Hùng Thép (-12% ST nhận)","atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.12, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"YeuOt":       {"vn": "Yếu Ớt (-10% ATK)",          "atk": 0.90, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"ChamChap":    {"vn": "Chậm Chạp (-10% SPD)",       "atk": 1.00, "spd": 0.90, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"NhutNhat":    {"vn": "Nhút Nhát (Rút sớm)",        "atk": 0.95, "spd": 1.12, "aspd": 1.00, "dodge": 0.04, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"GanDa":       {"vn": "Gan Dạ (YOLO +12% ATK)",     "atk": 1.12, "spd": 1.00, "aspd": 1.05, "dodge": 0.00, "crit": 0.04, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0},
	"BinhThuong":  {"vn": "Bình Thường",                "atk": 1.00, "spd": 1.00, "aspd": 1.00, "dodge": 0.00, "crit": 0.00, "greed": 1.00, "dmg_red": 0.00, "stam_r": 1.0, "hung_r": 1.0, "mood_r": 1.0}
}

var hunter_name: String = "Kael"
var hunter_class: String = "Berserker"
var rarity_name: String = "Common"
var rarity_mult: float = 1.0
var rarity_color: Color = Color.WHITE
var personality_key: String = "BinhThuong"

var level: int = 1
var reincarnation: int = 0
var xp: int = 0
var xp_to_next: int = 100
var kills: int = 0
var hunter_gold: int = 60
var carried_mats: Dictionary = {"hide": 0, "bone": 0, "core": 0}
var assigned_zone: int = 0

# Gear + Enhance Level (+0..+10) + Potions
var weapon_tier: int = 0
var armor_tier: int = 0
var enhance_level: int = 0
var potions: int = 2

var base_hp: float = 120.0
var base_atk: float = 22.0
var base_def: float = 8.0
var attack_range: float = 40.0
var attack_cooldown: float = 0.85
var move_speed: float = 122.0
var is_ranged: bool = false
var is_aoe: bool = false
var dmg_type: int = CombatFormula.DamageType.PHYSICAL
var attack_sfx: String = "slash"
var proj_color: Color = Color.WHITE

# 4 Personal Needs (ported from HunterStats.cs)
var hp: float = 120.0
var hunger: float = 100.0
var stamina: float = 100.0
var mood: float = 100.0
var state: int = State.MOVING_TO_HUNT
var next_town_state: int = State.HEALING
var is_selected: bool = false

# Visuals & Spine
var sprite: Node2D
var is_spine: bool = false
var current_anim: String = ""
var atk_anim_lock: float = 0.0
var spine_base_scale: float = 1.0
var hp_bar_bg: ColorRect
var hp_bar_fill: ColorRect
var stam_bar_fill: ColorRect
var name_label: Label
var state_label: Label
var click_area: Area2D

# A* Pathfinding state
var current_path: PackedVector2Array = PackedVector2Array()
var path_idx: int = 0
var path_recalc_timer: float = 0.0

# Combat & timers
var attack_timer: float = 0.0
var skill_cooldown: float = 6.0
var service_timer: float = 0.0
var hit_flash_timer: float = 0.0
var anim_phase: float = 0.0
var current_target: Node2D = null

func setup_candidate(cand: Dictionary, spawn_pos: Vector2, zone_id: int = 0) -> void:
	hunter_name = str(cand.get("name", "Kael"))
	hunter_class = str(cand.get("class", "Berserker"))
	if not CLASSES.has(hunter_class):
		hunter_class = "Berserker"
	rarity_name = str(cand.get("rarity", "Common"))
	if not RARITIES.has(rarity_name):
		rarity_name = "Common"
	personality_key = str(cand.get("personality", "BinhThuong"))
	if not PERSONALITIES.has(personality_key):
		personality_key = "BinhThuong"
	assigned_zone = zone_id
	_apply_class_stats()
	global_position = spawn_pos
	_build_nodes()

func setup_from_dict(d: Dictionary, spawn_pos: Vector2) -> void:
	hunter_name = str(d.get("name", "Kael"))
	hunter_class = str(d.get("class", "Berserker"))
	if not CLASSES.has(hunter_class): hunter_class = "Berserker"
	rarity_name = str(d.get("rarity", "Common"))
	if not RARITIES.has(rarity_name): rarity_name = "Common"
	personality_key = str(d.get("personality", "BinhThuong"))
	if not PERSONALITIES.has(personality_key): personality_key = "BinhThuong"
	level = int(d.get("level", 1))
	reincarnation = int(d.get("reincarnation", 0))
	xp = int(d.get("xp", 0))
	xp_to_next = int(d.get("xp_to_next", 100))
	kills = int(d.get("kills", 0))
	hunter_gold = int(d.get("hunter_gold", 60))
	assigned_zone = int(d.get("zone", 0))
	weapon_tier = int(d.get("weapon_tier", 0))
	armor_tier = int(d.get("armor_tier", 0))
	enhance_level = int(d.get("enhance_level", 0))
	potions = int(d.get("potions", 2))
	_apply_class_stats()
	global_position = spawn_pos
	_build_nodes()

func to_dict() -> Dictionary:
	return {
		"name": hunter_name, "class": hunter_class, "rarity": rarity_name,
		"personality": personality_key, "level": level, "reincarnation": reincarnation,
		"xp": xp, "xp_to_next": xp_to_next, "kills": kills, "hunter_gold": hunter_gold,
		"zone": assigned_zone, "weapon_tier": weapon_tier, "armor_tier": armor_tier,
		"enhance_level": enhance_level, "potions": potions
	}

func _apply_class_stats() -> void:
	var r: Dictionary = RARITIES[rarity_name]
	rarity_mult = float(r["mult"])
	rarity_color = r["color"]
	var c: Dictionary = CLASSES[hunter_class]
	base_hp = float(c["hp"]) * rarity_mult
	base_atk = float(c["atk"]) * rarity_mult
	base_def = float(c["def"]) * rarity_mult
	attack_range = float(c["range"])
	attack_cooldown = float(c["aspd"])
	move_speed = float(c["speed"])
	is_ranged = bool(c["ranged"])
	is_aoe = bool(c["aoe"])
	dmg_type = int(c["dmg_type"])
	attack_sfx = str(c["sfx"])
	proj_color = c["proj_color"]
	hp = get_max_hp()
	hunger = 100.0
	stamina = 100.0
	mood = 100.0

func _reinc_mult() -> float:
	return 1.0 + reincarnation * 0.38

func _pers() -> Dictionary:
	return PERSONALITIES[personality_key]

func get_greed_mult() -> float:
	return float(_pers()["greed"])

func get_weapon_bonus_atk() -> float:
	var base := 0.0
	if weapon_tier > 0:
		base = float(GameState.RECIPES["wep_%d" % weapon_tier]["atk"])
	return base * (1.0 + enhance_level * 0.14) + enhance_level * 3.0

func get_weapon_bonus_crit() -> float:
	return 0.0 if weapon_tier <= 0 else float(GameState.RECIPES["wep_%d" % weapon_tier]["crit"])

func get_armor_bonus_hp() -> float:
	return 0.0 if armor_tier <= 0 else float(GameState.RECIPES["arm_%d" % armor_tier]["hp"])

func get_armor_bonus_def() -> float:
	return 0.0 if armor_tier <= 0 else float(GameState.RECIPES["arm_%d" % armor_tier]["def"])

func get_max_hp() -> float:
	return ((base_hp + (level - 1) * 24.0) * _reinc_mult() + get_armor_bonus_hp()) * GameState.get_hp_multiplier()

func get_atk() -> float:
	return ((base_atk + (level - 1) * 5.5) * _reinc_mult() * float(_pers()["atk"]) + get_weapon_bonus_atk()) * GameState.get_atk_multiplier()

func get_def() -> float:
	return ((base_def + (level - 1) * 2.0) * _reinc_mult() + get_armor_bonus_def()) * GameState.get_def_multiplier()

func get_crit_chance() -> float:
	return clampf(0.12 + float(_pers()["crit"]) + get_weapon_bonus_crit() + GameState.get_tavern_crit_bonus(), 0.02, 0.75)

func get_weapon_name() -> String:
	if weapon_tier <= 0: return "Chưa có"
	var enh := (" +%d" % enhance_level) if enhance_level > 0 else ""
	return "%s%s" % [GameState.RECIPES["wep_%d" % weapon_tier]["vn"], enh]

func get_armor_name() -> String:
	return "Chưa có" if armor_tier <= 0 else str(GameState.RECIPES["arm_%d" % armor_tier]["vn"])

func get_state_text() -> String:
	match state:
		State.IDLE: return "Đứng nghỉ"
		State.MOVING_TO_HUNT: return "Ra bãi săn"
		State.FIGHTING: return "Đang chiến đấu"
		State.RETURNING_TO_TOWN: return "Về thị trấn"
		State.RESTING: return "Ngủ tại Nhà Trọ"
		State.EATING: return "Ăn tại Nhà Hàng"
		State.HEALING: return "Chữa trị Bệnh Viện"
		State.FUN: return "Giải trí Quán Rượu"
		State.SHOPPING: return "Mua Bình Máu"
		State.SELLING: return "Bán NL Trạm GD"
		State.ENHANCING: return "Rèn/Cường hóa"
	return ""

func _build_nodes() -> void:
	anim_phase = randf() * TAU
	var s_data = GameState.get_spine_data("hunter")
	if s_data != null and ClassDB.class_exists("SpineSprite"):
		var sp = ClassDB.instantiate("SpineSprite")
		sp.skeleton_data_res = s_data
		sp.position = Vector2(0, 18)
		sp.scale = Vector2(spine_base_scale, spine_base_scale)
		add_child(sp)
		var skin_name: String = str(CLASSES[hunter_class]["spine_skin"])
		if sp.get_skeleton() != null:
			sp.get_skeleton().set_skin_by_name(skin_name)
			sp.get_skeleton().set_slots_to_setup_pose()
		sprite = sp
		is_spine = true
		_play_anim("hunter_stay", true)
	else:
		var sp2 := Sprite2D.new()
		sp2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var path := "res://assets/sprites/hunters/dressed_berserker_0.png"
		if ResourceLoader.exists(path):
			sp2.texture = load(path)
		sp2.scale = Vector2(1.4, 1.4)
		add_child(sp2)
		sprite = sp2
		is_spine = false

	hp_bar_bg = ColorRect.new()
	hp_bar_bg.color = Color(0.08, 0.08, 0.1, 0.85)
	hp_bar_bg.size = Vector2(34, 6)
	hp_bar_bg.position = Vector2(-17, -34)
	add_child(hp_bar_bg)

	hp_bar_fill = ColorRect.new()
	hp_bar_fill.color = Color(0.22, 0.9, 0.35)
	hp_bar_fill.size = Vector2(34, 3)
	hp_bar_fill.position = Vector2(-17, -34)
	add_child(hp_bar_fill)

	stam_bar_fill = ColorRect.new()
	stam_bar_fill.color = Color(0.25, 0.72, 1.0)
	stam_bar_fill.size = Vector2(34, 2)
	stam_bar_fill.position = Vector2(-17, -30)
	add_child(stam_bar_fill)

	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 10)
	name_label.add_theme_color_override("font_color", rarity_color)
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	name_label.add_theme_constant_override("outline_size", 2)
	name_label.position = Vector2(-56, -49)
	name_label.custom_minimum_size = Vector2(112, 14)
	add_child(name_label)

	state_label = Label.new()
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 9)
	state_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.65))
	state_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	state_label.add_theme_constant_override("outline_size", 2)
	state_label.position = Vector2(-50, 26)
	state_label.custom_minimum_size = Vector2(100, 12)
	add_child(state_label)

	click_area = Area2D.new()
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 22.0
	cs.shape = sh
	click_area.add_child(cs)
	click_area.input_event.connect(_on_input_event)
	add_child(click_area)
	_update_labels()

func _play_anim(anim_name: String, loop: bool = true, force: bool = false) -> void:
	if not is_spine or not is_instance_valid(sprite): return
	if not force and current_anim == anim_name: return
	current_anim = anim_name
	var st = sprite.get_animation_state()
	if st != null:
		st.set_animation(anim_name, loop, 0)

func _set_facing(left: bool) -> void:
	if not is_instance_valid(sprite): return
	if is_spine:
		sprite.scale.x = -spine_base_scale if left else spine_base_scale
	else:
		sprite.flip_h = left

func _draw() -> void:
	if is_selected:
		draw_arc(Vector2(0, 14), 20.0, 0.0, TAU, 24, Color(0.3, 1.0, 0.6, 0.9), 2.5)
	if GameState.chief_buff_timer > 0.0:
		draw_arc(Vector2(0, 14), 16.0, 0.0, TAU, 18, Color(1.0, 0.45, 0.2, 0.65), 2.0)

func _update_labels() -> void:
	var star := (" ★%d" % reincarnation) if reincarnation > 0 else ""
	name_label.text = "%s Lv.%d%s" % [hunter_name, level, star]

func _has_gear_in_stock() -> bool:
	for t in [3, 2, 1]:
		if t > weapon_tier and int(GameState.craft_stock.get("wep_%d" % t, 0)) > 0: return true
		if t > armor_tier and int(GameState.craft_stock.get("arm_%d" % t, 0)) > 0: return true
	return false

func _needs_potions_from_shop() -> bool:
	return potions < 2 and int(GameState.craft_stock.get("potion", 0)) > 0

func _move_along_astar(dest: Vector2, spd: float, delta: float) -> void:
	path_recalc_timer -= delta
	if current_path.is_empty() or path_idx >= current_path.size() or path_recalc_timer <= 0.0:
		path_recalc_timer = 0.65
		current_path = GameState.pathfinder.find_path(global_position, dest)
		path_idx = 0
	while path_idx < current_path.size() and global_position.distance_to(current_path[path_idx]) < 16.0:
		path_idx += 1
	var wp: Vector2 = current_path[path_idx] if path_idx < current_path.size() else dest
	var diff := wp - global_position
	if diff.length() > 2.0:
		_set_facing(diff.x < 0)
		global_position += diff.normalized() * spd * delta
		if is_spine:
			if atk_anim_lock <= 0.0: _play_anim("hunter_walk", true)
		else:
			sprite.position.y = -absf(sin(anim_phase)) * 4.0

func _process(delta: float) -> void:
	anim_phase += delta * 8.0
	z_index = int(global_position.y / 10.0)
	queue_redraw()

	if hit_flash_timer > 0.0:
		hit_flash_timer -= delta
		sprite.modulate = Color(2.2, 0.6, 0.6)
	else:
		sprite.modulate = Color.WHITE

	if attack_timer > 0.0: attack_timer -= delta
	if atk_anim_lock > 0.0: atk_anim_lock -= delta
	if skill_cooldown > 0.0: skill_cooldown -= delta

	# 4 Needs decay (ported from HunterStats.cs)
	var in_combat := (state == State.FIGHTING)
	hunger = maxf(0.0, hunger - delta * 0.65 * float(_pers()["hung_r"]))
	stamina = maxf(0.0, stamina - delta * (1.35 if in_combat else 0.7) * float(_pers()["stam_r"]))
	mood = maxf(0.0, mood - delta * 0.55 * float(_pers()["mood_r"]))

	var mhp := get_max_hp()
	hp = minf(hp, mhp)
	hp_bar_fill.size.x = 34.0 * clampf(hp / mhp, 0.0, 1.0)
	stam_bar_fill.size.x = 34.0 * clampf(stamina / 100.0, 0.0, 1.0)

	match state:
		State.IDLE, State.MOVING_TO_HUNT, State.FIGHTING:
			_process_hunt_loop(delta)
		State.RETURNING_TO_TOWN:
			state = next_town_state
		State.HEALING:
			_process_facility(delta, "clinic", "Hồi máu...", 12, "hp")
		State.RESTING:
			_process_facility(delta, "inn", "Ngủ Nhà Trọ...", 10, "stamina")
		State.EATING:
			_process_facility(delta, "restaurant", "Ăn Nhà Hàng...", 15, "hunger")
		State.FUN:
			_process_facility(delta, "tavern", "Uống Quán Rượu...", 8, "mood")
		State.SELLING:
			_process_selling(delta)
		State.SHOPPING:
			_process_shopping_potions(delta)
		State.ENHANCING:
			_process_blacksmith(delta)

func _pick_next_town_need() -> int:
	var retreat_pct := 0.42 if personality_key == "NhutNhat" else (0.12 if personality_key == "GanDa" else 0.30)
	if hp < get_max_hp() * retreat_pct: return State.HEALING
	if stamina < 20.0: return State.RESTING
	if hunger < 20.0: return State.EATING
	if mood < 20.0: return State.FUN
	var mat_total: int = int(carried_mats["hide"]) + int(carried_mats["bone"]) + int(carried_mats["core"])
	if mat_total >= 4: return State.SELLING
	if _has_gear_in_stock(): return State.ENHANCING
	if _needs_potions_from_shop(): return State.SHOPPING
	return -1

func _process_hunt_loop(delta: float) -> void:
	# Drink potion mid-combat
	if hp < get_max_hp() * 0.45 and potions > 0:
		potions -= 1
		hp = minf(get_max_hp(), hp + get_max_hp() * 0.55)
		_spawn_floater("Uống Bình Máu!", Color(0.35, 1.0, 0.55), 11)

	var need := _pick_next_town_need()
	if need != -1:
		next_town_state = need
		state = State.RETURNING_TO_TOWN
		current_target = null
		current_path = PackedVector2Array()
		return

	if is_instance_valid(GameState.active_boss) and not GameState.active_boss.is_dead and (assigned_zone == 2 or level >= 3 or reincarnation > 0):
		current_target = GameState.active_boss
	elif not is_instance_valid(current_target) or current_target.is_dead or (not current_target.is_boss and current_target.zone_id != assigned_zone):
		current_target = _find_target_monster()

	var spd: float = move_speed * GameState.get_speed_multiplier() * float(_pers()["spd"])
	if is_instance_valid(current_target):
		var diff := current_target.global_position - global_position
		var dist := diff.length()
		if dist <= attack_range and not GameState.is_inside_town_diamond(global_position):
			state = State.FIGHTING
			state_label.text = ""
			_set_facing(diff.x < 0)
			if is_spine and atk_anim_lock <= 0.0: _play_anim("hunter_stay", true)
			if attack_timer <= 0.0:
				_perform_attack(current_target)
		else:
			state = State.MOVING_TO_HUNT
			state_label.text = ""
			_move_along_astar(current_target.global_position, spd, delta)
	else:
		state = State.MOVING_TO_HUNT
		state_label.text = ""
		var z_center: Vector2 = GameState.zones[assigned_zone]["center"]
		if global_position.distance_to(z_center) > 55.0:
			_move_along_astar(z_center, spd, delta)
		else:
			state = State.IDLE
			if is_spine: _play_anim("hunter_stay", true)

func _perform_attack(tgt: Node2D) -> void:
	attack_timer = attack_cooldown / (float(_pers()["aspd"]) * GameState.get_aspd_multiplier())
	stamina = maxf(0.0, stamina - 2.6 * float(_pers()["stam_r"]))

	var use_skill := skill_cooldown <= 0.0
	var skill_mult := 1.0
	if use_skill:
		skill_cooldown = 6.5
		skill_mult = 2.1
		_spawn_floater(str(CLASSES[hunter_class]["skill_vn"]), Color(0.55, 0.9, 1.0), 12)

	var atk_stats := {
		"atk": get_atk(),
		"crit_rate": get_crit_chance(),
		"crit_multiplier": 1.85,
		"armor_pen": 0.15 if hunter_class == "Berserker" else 0.05
	}
	var def_stats := {
		"def": tgt.def_stat if "def_stat" in tgt else 10.0,
		"magic_resist": (tgt.def_stat * 0.7) if "def_stat" in tgt else 8.0,
		"dodge_rate": 0.04
	}
	var res := CombatFormula.calculate_damage(atk_stats, def_stats, {
		"damage_type": dmg_type,
		"skill_multiplier": skill_mult
	})
	GameState.play_sfx(attack_sfx, 0.12)
	if is_spine:
		atk_anim_lock = 0.45
		var anim_name: String = str(CLASSES[hunter_class]["skill_anim"]) if use_skill else str(CLASSES[hunter_class]["atk_anim"])
		_play_anim(anim_name, false, true)
	else:
		sprite.position.y = -6.0

	if bool(res["is_dodged"]):
		_spawn_floater("Né!", Color(0.75, 0.75, 0.8), 11)
		return

	var dmg: float = float(res["final_damage"])
	var is_crit: bool = bool(res["is_crit"])
	GameState.record_damage(dmg)

	if is_ranged and get_parent():
		var proj := Node2D.new()
		proj.set_script(ProjectileScript)
		get_parent().add_child(proj)
		proj.setup(global_position + Vector2(0, -8), tgt, dmg, is_crit, self, proj_color, is_aoe or use_skill)
	else:
		tgt.take_damage(dmg, is_crit, self)
		if (is_aoe or use_skill) and get_parent():
			for m in get_tree().get_nodes_in_group("monsters"):
				if is_instance_valid(m) and m != tgt and not m.is_dead and m.global_position.distance_to(tgt.global_position) <= 68.0:
					m.take_damage(dmg * 0.55, false, self)

func _process_facility(delta: float, b_key: String, txt: String, fee: int, need_type: String) -> void:
	state_label.text = txt
	var b_pos: Vector2 = GameState.buildings[b_key]["pos"]
	var dest: Vector2 = b_pos + Vector2(0, 38)
	var spd: float = move_speed * GameState.get_speed_multiplier() * float(_pers()["spd"]) * 1.2
	if global_position.distance_to(dest) > 28.0:
		_move_along_astar(dest, spd, delta)
	else:
		if is_spine: _play_anim("hunter_stay", true)
		service_timer += delta
		var done := false
		match need_type:
			"hp":
				hp = minf(get_max_hp(), hp + GameState.get_heal_rate() * delta)
				done = hp >= get_max_hp() * 0.99
			"stamina":
				stamina = minf(100.0, stamina + 38.0 * delta)
				done = stamina >= 99.0
			"hunger":
				hunger = minf(100.0, hunger + 45.0 * delta)
				done = hunger >= 99.0
			"mood":
				mood = minf(100.0, mood + 45.0 * delta)
				done = mood >= 99.0
		if done:
			service_timer = 0.0
			var paid := mini(hunter_gold, fee)
			hunter_gold -= paid
			GameState.add_gold(maxi(fee, paid))
			_spawn_floater("+%dG Phí" % fee, Color(1.0, 0.85, 0.25), 10)
			current_path = PackedVector2Array()
			state = State.MOVING_TO_HUNT

func _process_selling(delta: float) -> void:
	state_label.text = "Bán NL Trạm GD"
	var b_pos: Vector2 = GameState.buildings["market"]["pos"]
	var dest: Vector2 = b_pos + Vector2(0, 38)
	var spd: float = move_speed * GameState.get_speed_multiplier() * float(_pers()["spd"]) * 1.2
	if global_position.distance_to(dest) > 28.0:
		_move_along_astar(dest, spd, delta)
	else:
		# Atomic TradingSystem deposit
		var mat_sold := 0
		for mk in ["hide", "bone", "core"]:
			var q: int = int(carried_mats[mk])
			if q > 0:
				GameState.add_material(mk, q)
				carried_mats[mk] = 0
				mat_sold += q
		var payout := int(round(mat_sold * 16.0 * get_greed_mult()))
		hunter_gold += payout
		GameState.add_gold(int(payout * 0.6))
		GameState.play_sfx("coin", 0.08)
		_spawn_floater("Nộp %d NL (+%dG)" % [mat_sold, int(payout * 0.6)], Color(1.0, 0.86, 0.2), 11)
		current_path = PackedVector2Array()
		state = State.MOVING_TO_HUNT

func _process_shopping_potions(delta: float) -> void:
	state_label.text = "Mua Bình Máu"
	var b_pos: Vector2 = GameState.buildings["shop"]["pos"]
	var dest: Vector2 = b_pos + Vector2(0, 38)
	var spd: float = move_speed * GameState.get_speed_multiplier() * float(_pers()["spd"]) * 1.2
	if global_position.distance_to(dest) > 28.0:
		_move_along_astar(dest, spd, delta)
	else:
		var bought := 0
		while potions < 3 and int(GameState.craft_stock.get("potion", 0)) > 0:
			GameState.craft_stock["potion"] -= 1
			potions += 1
			bought += 1
			GameState.add_gold(int(GameState.RECIPES["potion"]["sell_price"]))
			GameState.resources_changed.emit()
		if bought > 0:
			GameState.play_sfx("coin", 0.05)
			_spawn_floater("Mua %d Bình Máu" % bought, Color(0.45, 1.0, 0.55), 11)
		current_path = PackedVector2Array()
		state = State.MOVING_TO_HUNT

func _process_blacksmith(delta: float) -> void:
	state_label.text = "Mua đồ Lò Rèn"
	var b_pos: Vector2 = GameState.buildings["smithy"]["pos"]
	var dest: Vector2 = b_pos + Vector2(0, 38)
	var spd: float = move_speed * GameState.get_speed_multiplier() * float(_pers()["spd"]) * 1.2
	if global_position.distance_to(dest) > 28.0:
		_move_along_astar(dest, spd, delta)
	else:
		var bought_any := false
		for t in [3, 2, 1]:
			var wk := "wep_%d" % t
			if t > weapon_tier and int(GameState.craft_stock.get(wk, 0)) > 0:
				GameState.craft_stock[wk] -= 1
				weapon_tier = t
				var price: int = int(GameState.RECIPES[wk]["sell_price"])
				GameState.add_gold(price)
				GameState.resources_changed.emit()
				_spawn_floater("Trang bị %s (+%dG)" % [GameState.RECIPES[wk]["vn"], price], Color(1.0, 0.85, 0.25), 12)
				bought_any = true
				break
		for t in [3, 2, 1]:
			var ak := "arm_%d" % t
			if t > armor_tier and int(GameState.craft_stock.get(ak, 0)) > 0:
				GameState.craft_stock[ak] -= 1
				armor_tier = t
				hp = get_max_hp()
				var price: int = int(GameState.RECIPES[ak]["sell_price"])
				GameState.add_gold(price)
				GameState.resources_changed.emit()
				_spawn_floater("Mặc %s (+%dG)" % [GameState.RECIPES[ak]["vn"], price], Color(0.55, 0.9, 1.0), 12)
				bought_any = true
				break
		if bought_any:
			GameState.play_sfx("coin", 0.05)
		current_path = PackedVector2Array()
		state = State.MOVING_TO_HUNT

func try_enhance_weapon() -> bool:
	if weapon_tier <= 0 or enhance_level >= 10:
		return false
	var cost := 60 + enhance_level * 45
	if not GameState.spend_gold(cost):
		return false
	var chance: float = clampf(0.88 - enhance_level * 0.06, 0.25, 0.95)
	if randf() < chance:
		enhance_level += 1
		GameState.play_sfx("drop", 0.1)
		_spawn_floater("Cường hóa +%d THÀNH CÔNG!" % enhance_level, Color(1.0, 0.88, 0.25), 13)
		return true
	else:
		GameState.play_sfx("upgrade", -0.25)
		_spawn_floater("Cường hóa thất bại!", Color(1.0, 0.4, 0.35), 12)
		return false

func _find_target_monster() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for m in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m) and not m.is_dead and m.zone_id == assigned_zone:
			var d := global_position.distance_to(m.global_position)
			if d < best_dist:
				best_dist = d
				best = m
	return best

func take_damage(raw_dmg: float) -> void:
	var res := CombatFormula.calculate_damage(
		{"atk": raw_dmg, "crit_rate": 0.05, "crit_multiplier": 1.5},
		{"def": get_def(), "dodge_rate": float(_pers()["dodge"]), "damage_reduction": float(_pers()["dmg_red"])},
		{"damage_type": CombatFormula.DamageType.PHYSICAL}
	)
	if bool(res["is_dodged"]):
		_spawn_floater("Né!", Color(0.65, 0.95, 1.0), 10)
		return
	hp -= float(res["final_damage"])
	hit_flash_timer = 0.1
	if hp <= 0.0:
		hp = 1.0
		next_town_state = State.HEALING
		state = State.RETURNING_TO_TOWN
		current_target = null
		_spawn_floater("Rút về Bệnh Viện!", Color(1.0, 0.45, 0.35), 11)

func on_monster_killed(gold_amt: int, xp_amt: int, mat_key: String, mat_qty: int) -> void:
	kills += 1
	var instant := int(gold_amt * 0.5)
	GameState.add_gold(instant)
	hunter_gold += (gold_amt - instant)
	if mat_qty > 0 and carried_mats.has(mat_key):
		carried_mats[mat_key] += mat_qty
	gain_xp(xp_amt)

func gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(xp_to_next * 1.45))
		hp = get_max_hp()
		stamina = 100.0
		_update_labels()
		_spawn_floater("LEVEL UP! Lv.%d" % level, Color(1.0, 0.95, 0.3), 13)
		GameState.play_sfx("upgrade", 0.15)

func can_reincarnate() -> bool:
	return level >= 5

func do_reincarnate() -> bool:
	if not can_reincarnate(): return false
	reincarnation += 1
	level = 1
	xp = 0
	xp_to_next = 100
	hp = get_max_hp()
	stamina = 100.0
	hunger = 100.0
	mood = 100.0
	_update_labels()
	_spawn_floater("TÁI SINH ★%d! (+38%% Chỉ số)" % reincarnation, Color(1.0, 0.85, 0.2), 15)
	GameState.play_sfx("drop", 0.0)
	GameState.log_message.emit("%s đã Tái Sinh lên ★%d!" % [hunter_name, reincarnation])
	return true

func force_heal(percent: float = 1.0) -> void:
	hp = minf(get_max_hp(), hp + get_max_hp() * percent)
	stamina = minf(100.0, stamina + 100.0 * percent)
	hunger = minf(100.0, hunger + 100.0 * percent)
	mood = minf(100.0, mood + 100.0 * percent)
	if percent >= 0.99:
		state = State.MOVING_TO_HUNT
	_spawn_floater("Hồi Phục!", Color(0.3, 1.0, 0.45), 12)

func _spawn_floater(txt: String, col: Color, fsize: int) -> void:
	if not get_parent(): return
	var ft := Node2D.new()
	ft.set_script(FloatingTextScript)
	ft.global_position = global_position + Vector2(0, -24)
	get_parent().add_child(ft)
	ft.setup(txt, col, fsize)

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
