extends Node

signal gold_changed(new_gold: int)
signal resources_changed()
signal kills_changed(new_kills: int, boss_progress: int, boss_threshold: int)
signal building_upgraded(building_id: String, new_level: int)
signal hunters_changed()
signal queue_changed()
signal log_message(msg: String)
signal boss_spawned(boss_node: Node2D)
signal boss_defeated(reward: int)
signal difficulty_changed(new_diff: int)

const SAVE_PATH := "user://evil_hunter_ported_save.json"

var gold: int = 600
var gems: int = 120          # Dùng để quay Gacha Banner (CurrencyManager)
var total_kills: int = 0
var boss_progress: int = 0
var boss_threshold: int = 12
var boss_level: int = 1
var game_speed: float = 1.0
var is_muted: bool = false

# Gacha Banner & Recruitment Queue (GachaManager + HunterQueueManager)
var gacha_pity: int = 0
const GACHA_PITY_LIMIT := 10
var hunter_queue: Array[Dictionary] = []

# DPS Tracker (DPSTracker.cs)
var total_damage_dealt: float = 0.0
var combat_elapsed: float = 0.0

# Difficulty progression: Normal -> Hard -> Expert -> Nightmare -> Torment
const DIFFICULTIES := [
	{"name": "Normal",    "vn": "Thường",    "hp_mult": 1.0,  "atk_mult": 1.0, "reward_mult": 1.0, "color": Color(0.85, 0.92, 0.85)},
	{"name": "Hard",      "vn": "Khó",       "hp_mult": 2.2,  "atk_mult": 1.7, "reward_mult": 1.9, "color": Color(0.45, 0.85, 1.0)},
	{"name": "Expert",    "vn": "Chuyên Gia","hp_mult": 4.5,  "atk_mult": 2.8, "reward_mult": 3.4, "color": Color(0.85, 0.5, 1.0)},
	{"name": "Nightmare", "vn": "Ác Mộng",   "hp_mult": 9.0,  "atk_mult": 4.4, "reward_mult": 6.0, "color": Color(1.0, 0.55, 0.25)},
	{"name": "Torment",   "vn": "Khổ Hình",  "hp_mult": 18.0, "atk_mult": 7.0, "reward_mult": 11.0,"color": Color(1.0, 0.25, 0.28)}
]
var difficulty_idx: int = 0
var max_unlocked_difficulty: int = 0

# TownStorage: Materials & Crafted Stock
var materials: Dictionary = {
	"hide": 8,
	"bone": 3,
	"core": 1
}

var craft_stock: Dictionary = {
	"potion": 6,
	"wep_1": 1,
	"wep_2": 0,
	"wep_3": 0,
	"arm_1": 1,
	"arm_2": 0,
	"arm_3": 0
}

const RECIPES := {
	"potion": {"vn": "Bình Máu (x3)", "qty": 3, "gold": 25,  "hide": 2, "bone": 0, "core": 0, "sell_price": 22,  "desc": "Hunter mua tại Shop & tự uống khi HP < 45%"},
	"wep_1":  {"vn": "Vũ Khí Sắt",    "qty": 1, "gold": 60,  "hide": 4, "bone": 0, "core": 0, "sell_price": 90,  "atk": 14.0, "crit": 0.03, "tier": 1, "desc": "+14 ATK, +3% Crit"},
	"wep_2":  {"vn": "Vũ Khí Thép",   "qty": 1, "gold": 150, "hide": 4, "bone": 5, "core": 0, "sell_price": 220, "atk": 34.0, "crit": 0.07, "tier": 2, "desc": "+34 ATK, +7% Crit"},
	"wep_3":  {"vn": "Vũ Khí Quỷ",    "qty": 1, "gold": 340, "hide": 0, "bone": 5, "core": 4, "sell_price": 480, "atk": 75.0, "crit": 0.13, "tier": 3, "desc": "+75 ATK, +13% Crit"},
	"arm_1":  {"vn": "Giáp Da",       "qty": 1, "gold": 55,  "hide": 4, "bone": 0, "core": 0, "sell_price": 85,  "hp": 60.0,  "def": 6.0,  "tier": 1, "desc": "+60 HP, +6 DEF"},
	"arm_2":  {"vn": "Giáp Thép",     "qty": 1, "gold": 140, "hide": 4, "bone": 5, "core": 0, "sell_price": 210, "hp": 155.0, "def": 15.0, "tier": 2, "desc": "+155 HP, +15 DEF"},
	"arm_3":  {"vn": "Giáp Quỷ",      "qty": 1, "gold": 320, "hide": 0, "bone": 5, "core": 4, "sell_price": 460, "hp": 350.0, "def": 32.0, "tier": 3, "desc": "+350 HP, +32 DEF"}
}

# Chief Skills
var chief_buff_timer: float = 0.0
var chief_cd_cry: float = 0.0
var chief_cd_heal: float = 0.0
var chief_cd_meteor: float = 0.0

# 8 Authentic Town Buildings ported from h:\1\evil-clone (TownHall + 7 Facilities from HunterAI.cs)
var buildings: Dictionary = {
	"town_hall": {
		"name": "TownHall",
		"vn_name": "Tòa Thị Chính",
		"level": 1, "base_cost": 120, "sprite_prefix": "bd_a_001",
		"pos": Vector2(1800, 605),
		"desc": "+2 Giới hạn Hunter & thuế vàng tự động"
	},
	"clinic": {
		"name": "Infirmary",
		"vn_name": "Bệnh Viện",
		"level": 1, "base_cost": 100, "sprite_prefix": "bd_a_002",
		"pos": Vector2(1610, 775),
		"desc": "Chữa trị HP nhanh & +15% Max HP"
	},
	"inn": {
		"name": "Inn",
		"vn_name": "Nhà Trọ",
		"level": 1, "base_cost": 100, "sprite_prefix": "bd_a_003",
		"pos": Vector2(1740, 845),
		"desc": "Ngủ hồi Thể Lực (Stamina) & +10% Tốc chạy"
	},
	"restaurant": {
		"name": "Restaurant",
		"vn_name": "Nhà Hàng",
		"level": 1, "base_cost": 105, "sprite_prefix": "bd_a_006",
		"pos": Vector2(1890, 845),
		"desc": "Ăn hồi Độ No (Hunger) & thu phí 15G/lượt"
	},
	"tavern": {
		"name": "Tavern",
		"vn_name": "Quán Rượu",
		"level": 1, "base_cost": 105, "sprite_prefix": "bd_a_007",
		"pos": Vector2(2015, 765),
		"desc": "Giải trí hồi Tâm Trạng (Mood) & +3% Crit"
	},
	"smithy": {
		"name": "Blacksmith",
		"vn_name": "Lò Rèn",
		"level": 1, "base_cost": 140, "sprite_prefix": "bd_a_004",
		"pos": Vector2(1625, 675),
		"desc": "+20% ATK/DEF, chế tạo & cường hóa trang bị"
	},
	"market": {
		"name": "TradingPost",
		"vn_name": "Trạm Giao Dịch",
		"level": 1, "base_cost": 130, "sprite_prefix": "bd_a_005",
		"pos": Vector2(1975, 675),
		"desc": "+25% Vàng săn quái & thu mua nguyên liệu"
	},
	"shop": {
		"name": "Shop",
		"vn_name": "Cửa Hàng",
		"level": 1, "base_cost": 115, "sprite_prefix": "bd_a_008",
		"pos": Vector2(1800, 735),
		"desc": "Bán Bình Máu & vật phẩm cho Hunter"
	}
}

const BRIDGE_WEST := Vector2(1530, 933)
const BRIDGE_EAST := Vector2(2217, 857)
const TOWN_CENTER := Vector2(1801, 747)
const BOSS_ARENA := Vector2(2510, 635)

# 3 Heritage Zones ported directly from HeritageZoneType.cs
var zones: Array[Dictionary] = [
	{
		"id": 0,
		"enum_name": "ThuocDia_Red",
		"vn_name": "Thuộc Địa (Đỏ - Tây)",
		"center": Vector2(920, 900),
		"radius": 210.0,
		"bridge": BRIDGE_WEST,
		"monster_tier": 1,
		"mat_drop": "hide",
		"hp": 70.0, "atk": 8.0, "def": 10.0, "gold": 20, "xp": 22,
		"color": Color(1.0, 0.42, 0.42),
		"sprites": ["mon_01_lv1", "mon_01_lv2", "mon_02_lv1"]
	},
	{
		"id": 1,
		"enum_name": "TuDia_Blue",
		"vn_name": "Tử Địa (Xanh - Nam)",
		"center": Vector2(1460, 1290),
		"radius": 195.0,
		"bridge": BRIDGE_WEST,
		"monster_tier": 2,
		"mat_drop": "bone",
		"hp": 165.0, "atk": 17.0, "def": 24.0, "gold": 46, "xp": 52,
		"color": Color(0.42, 0.78, 1.0),
		"sprites": ["mon_02_lv2", "mon_03_lv1", "mon_03_lv2", "mon_04_lv1"]
	},
	{
		"id": 2,
		"enum_name": "MaGioi_Purple",
		"vn_name": "Ma Giới (Tím - Đông)",
		"center": Vector2(2620, 1020),
		"radius": 220.0,
		"bridge": BRIDGE_EAST,
		"monster_tier": 3,
		"mat_drop": "core",
		"hp": 350.0, "atk": 30.0, "def": 45.0, "gold": 105, "xp": 120,
		"color": Color(0.82, 0.48, 1.0),
		"sprites": ["mon_04_lv2", "mon_05_lv1", "mon_05_lv2", "mon_05_lv3"]
	}
]

const PathfindManagerScript := preload("res://scripts/pathfind_manager.gd")

var active_hunters: Array = []
var active_boss: Node2D = null
var pathfinder: RefCounted

# Audio & Spine cache
var sfx_cache: Dictionary = {}
var spine_cache: Dictionary = {}
var bgm_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_index: int = 0

func _ready() -> void:
	pathfinder = PathfindManagerScript.new()
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = -12.0
	add_child(bgm_player)
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		sfx_pool.append(p)
	_preload_audio()

func _process(delta: float) -> void:
	combat_elapsed += delta
	if chief_buff_timer > 0.0:
		chief_buff_timer = maxf(0.0, chief_buff_timer - delta)
	if chief_cd_cry > 0.0:
		chief_cd_cry = maxf(0.0, chief_cd_cry - delta)
	if chief_cd_heal > 0.0:
		chief_cd_heal = maxf(0.0, chief_cd_heal - delta)
	if chief_cd_meteor > 0.0:
		chief_cd_meteor = maxf(0.0, chief_cd_meteor - delta)

func record_damage(dmg: float) -> void:
	total_damage_dealt += dmg

func get_team_dps() -> float:
	if combat_elapsed < 1.0:
		return 0.0
	return total_damage_dealt / combat_elapsed

func get_spine_data(spine_name: String):
	if spine_cache.has(spine_name):
		return spine_cache[spine_name]
	if not ClassDB.class_exists("SpineSkeletonDataResource"):
		return null
	var base := "res://assets/spine/%s/%s" % [spine_name, spine_name]
	var atlas = ClassDB.instantiate("SpineAtlasResource")
	if atlas.load_from_atlas_file(base + ".atlas") != OK:
		return null
	var skel_file = ClassDB.instantiate("SpineSkeletonFileResource")
	if skel_file.load_from_file(base + ".spine-json") != OK:
		return null
	var data = ClassDB.instantiate("SpineSkeletonDataResource")
	data.atlas_res = atlas
	data.skeleton_file_res = skel_file
	spine_cache[spine_name] = data
	return data

func _preload_audio() -> void:
	var files := {
		"bgm_main": "res://assets/audio/bgm_main.wav",
		"bgm_boss": "res://assets/audio/bgm_boss.wav",
		"coin": "res://assets/audio/Coin-sound-effect.wav",
		"slash": "res://assets/audio/roundSlash.wav",
		"spear": "res://assets/audio/spearAttack.wav",
		"arrow": "res://assets/audio/Arrow.wav",
		"magic": "res://assets/audio/ArcaneNova.wav",
		"upgrade": "res://assets/audio/Handwork.wav",
		"boss_start": "res://assets/audio/BossStart.wav",
		"drop": "res://assets/audio/uniquedrop.wav"
	}
	for k in files.keys():
		if ResourceLoader.exists(files[k]):
			sfx_cache[k] = load(files[k])

func play_bgm(track: String = "bgm_main") -> void:
	if not sfx_cache.has(track):
		return
	var stream: AudioStream = sfx_cache[track]
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	if bgm_player.stream != stream or not bgm_player.playing:
		bgm_player.stream = stream
		if not is_muted:
			bgm_player.play()

func play_sfx(key: String, pitch_jitter: float = 0.08) -> void:
	if is_muted or not sfx_cache.has(key):
		return
	var p := sfx_pool[sfx_index]
	sfx_index = (sfx_index + 1) % sfx_pool.size()
	p.stream = sfx_cache[key]
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()

func set_muted(muted: bool) -> void:
	is_muted = muted
	if is_muted:
		bgm_player.stop()
	else:
		if not bgm_player.playing and bgm_player.stream != null:
			bgm_player.play()

func set_speed(spd: float) -> void:
	game_speed = spd
	Engine.time_scale = spd

func get_diff() -> Dictionary:
	return DIFFICULTIES[clampi(difficulty_idx, 0, DIFFICULTIES.size() - 1)]

func set_difficulty(idx: int) -> void:
	if idx < 0 or idx > max_unlocked_difficulty or idx >= DIFFICULTIES.size():
		return
	difficulty_idx = idx
	difficulty_changed.emit(difficulty_idx)
	log_message.emit("Chuyển độ khó sang: %s!" % get_diff()["vn"])

func unlock_next_difficulty() -> void:
	if max_unlocked_difficulty < DIFFICULTIES.size() - 1:
		max_unlocked_difficulty += 1
		log_message.emit("MỞ KHÓA ĐỘ KHÓ MỚI: %s!" % DIFFICULTIES[max_unlocked_difficulty]["vn"])

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true

func add_gems(amount: int) -> void:
	gems += amount
	resources_changed.emit()

func add_material(mat_key: String, qty: int = 1) -> void:
	if materials.has(mat_key):
		materials[mat_key] += qty
		resources_changed.emit()

func can_craft(recipe_id: String) -> bool:
	var r: Dictionary = RECIPES[recipe_id]
	return gold >= int(r["gold"]) and materials["hide"] >= int(r["hide"]) and materials["bone"] >= int(r["bone"]) and materials["core"] >= int(r["core"])

func craft_item(recipe_id: String) -> bool:
	if not can_craft(recipe_id):
		return false
	var r: Dictionary = RECIPES[recipe_id]
	gold -= int(r["gold"])
	materials["hide"] -= int(r["hide"])
	materials["bone"] -= int(r["bone"])
	materials["core"] -= int(r["core"])
	craft_stock[recipe_id] += int(r["qty"])
	play_sfx("upgrade", 0.06)
	gold_changed.emit(gold)
	resources_changed.emit()
	log_message.emit("Chế tạo thành công: %s (Kho: %d)" % [r["vn"], craft_stock[recipe_id]])
	return true

# Gacha Summon (ported from GachaManager.cs with Pity & HunterQueueManager)
func roll_gacha(times: int = 1, use_gems: bool = false) -> Array[Dictionary]:
	var cost_per := 25 if use_gems else 120
	var total_cost := cost_per * times
	if use_gems:
		if gems < total_cost:
			return []
		gems -= total_cost
		resources_changed.emit()
	else:
		if not spend_gold(total_cost):
			return []

	var results: Array[Dictionary] = []
	var classes := ["Berserker", "Paladin", "Ranger", "Sorcerer", "DarkKnight"]
	var names := ["Kael", "Mira", "Thorne", "Lyra", "Darius", "Sera", "Vex", "Elena", "Rowan", "Freya", "Gideon", "Nyx", "Alaric", "Iris", "Zara", "Lucian"]
	var pers_keys := ["ManhMe", "ChayNhanh", "NhanhNhen", "ThongThai", "NhayBen", "KeoKiet", "NhaLanhDao", "NangDong", "GayCom", "LacQuan", "AnhDung", "GiauCo", "AnhHungThep", "YeuOt", "ChamChap", "NhutNhat", "GanDa", "BinhThuong"]

	for _i in range(times):
		gacha_pity += 1
		var rarity := "Common"
		if gacha_pity >= GACHA_PITY_LIMIT:
			gacha_pity = 0
			rarity = "Legendary" if randf() < 0.38 else "Heroic"
		else:
			var r := randi() % 100
			if r < 6: rarity = "Legendary"
			elif r < 18: rarity = "Heroic"
			elif r < 38: rarity = "Epic"
			elif r < 68: rarity = "Rare"
			else: rarity = "Common"
			if rarity == "Legendary":
				gacha_pity = 0

		var candidate := {
			"name": names[randi() % names.size()],
			"class": classes[randi() % classes.size()],
			"rarity": rarity,
			"personality": pers_keys[randi() % pers_keys.size()]
		}
		hunter_queue.append(candidate)
		results.append(candidate)

	play_sfx("drop")
	queue_changed.emit()
	return results

func is_inside_town_diamond(pos: Vector2) -> bool:
	var dx: float = absf(pos.x - TOWN_CENTER.x) / 375.0
	var dy: float = absf(pos.y - TOWN_CENTER.y) / 200.0
	return (dx + dy) <= 1.0

func snap_to_iso_grid(pos: Vector2) -> Vector2:
	var rel := pos - TOWN_CENTER
	var gx: float = round((rel.x / 30.0 + rel.y / 15.0) * 0.5)
	var gy: float = round((rel.y / 15.0 - rel.x / 30.0) * 0.5)
	return TOWN_CENTER + Vector2((gx - gy) * 30.0, (gx + gy) * 15.0)

func get_building_cost(id: String) -> int:
	var b: Dictionary = buildings[id]
	return int(round(float(b["base_cost"]) * pow(1.65, int(b["level"]) - 1)))

func upgrade_building(id: String) -> bool:
	var cost := get_building_cost(id)
	if not spend_gold(cost):
		return false
	buildings[id]["level"] += 1
	play_sfx("upgrade", 0.04)
	building_upgraded.emit(id, buildings[id]["level"])
	log_message.emit("Nâng cấp %s lên Lv.%d!" % [buildings[id]["vn_name"], buildings[id]["level"]])
	return true

func get_max_hunters() -> int:
	return 4 + int(buildings["town_hall"]["level"]) * 2

func get_atk_multiplier() -> float:
	var buff := 1.5 if chief_buff_timer > 0.0 else 1.0
	return (1.0 + (int(buildings["smithy"]["level"]) - 1) * 0.20) * buff

func get_aspd_multiplier() -> float:
	return 1.45 if chief_buff_timer > 0.0 else 1.0

func get_def_multiplier() -> float:
	return 1.0 + (int(buildings["smithy"]["level"]) - 1) * 0.15

func get_hp_multiplier() -> float:
	return 1.0 + (int(buildings["clinic"]["level"]) - 1) * 0.15

func get_tavern_crit_bonus() -> float:
	return (int(buildings["tavern"]["level"]) - 1) * 0.03

func get_heal_rate() -> float:
	return 28.0 + (int(buildings["clinic"]["level"]) - 1) * 14.0

func get_speed_multiplier() -> float:
	return 1.0 + (int(buildings["inn"]["level"]) - 1) * 0.10

func get_gold_multiplier() -> float:
	return 1.0 + (int(buildings["market"]["level"]) - 1) * 0.25

func register_kill(is_boss: bool = false) -> void:
	total_kills += 1
	if is_boss:
		add_gems(35)
	elif total_kills % 10 == 0:
		add_gems(5)
	if not is_boss and active_boss == null:
		boss_progress = mini(boss_threshold, boss_progress + 1)
	kills_changed.emit(total_kills, boss_progress, boss_threshold)

func save_game() -> void:
	var h_data := []
	for h in active_hunters:
		if is_instance_valid(h):
			h_data.append(h.to_dict())
	var b_save := {}
	for k in buildings.keys():
		var p: Vector2 = buildings[k]["pos"]
		b_save[k] = {"level": buildings[k]["level"], "x": p.x, "y": p.y}
	var payload := {
		"gold": gold,
		"gems": gems,
		"gacha_pity": gacha_pity,
		"total_kills": total_kills,
		"boss_progress": boss_progress,
		"boss_level": boss_level,
		"difficulty_idx": difficulty_idx,
		"max_unlocked_difficulty": max_unlocked_difficulty,
		"materials": materials,
		"craft_stock": craft_stock,
		"buildings": b_save,
		"hunters": h_data
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
		log_message.emit("Đã lưu tiến trình game!")

func load_save_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}
