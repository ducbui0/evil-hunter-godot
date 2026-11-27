extends Node
class_name PortedUIController

const MainHUDScene := preload("res://scenes/ui/main_hud.tscn")
const PopupCanvasScene := preload("res://scenes/ui/popup_canvas.tscn")
const BuildListItemScene := preload("res://scenes/ui/prefabs/build_list_item.tscn")
const InvateHunterItemScene := preload("res://scenes/ui/prefabs/invate_hunter_list_item.tscn")
const StorageMetRowScene := preload("res://scenes/ui/prefabs/storage_met_row.tscn")
const DetailInvItemScene := preload("res://scenes/ui/prefabs/detail_inventory_item.tscn")
const HunterScript := preload("res://scripts/hunter.gd")

var main_ref: Node2D
var hud: CanvasLayer
var popups: CanvasLayer

# TopBar refs
var lbl_gold: Label
var lbl_ruby: Label
var lbl_element: Label
var lbl_book: Label
var lbl_human: Label
var toast_node: Control
var toast_label: Label
var toast_timer: float = 0.0

# Bottom Drawers
var active_tab: String = ""
var build_view: Control
var char_view: Control
var storage_view: Control
var active_storage_tab: String = "Met"

# Popups
var building_pop: Control
var hunter_detail_pop: Control
var hunter_wait_pop: Control
var invate_pop: Control
var item_pop: Control

# Selection state
var selected_building_id: String = ""
var selected_hunter: Node2D = null
var selected_queue_idx: int = -1

func setup(main_node: Node2D) -> void:
	main_ref = main_node

	hud = MainHUDScene.instantiate()
	main_node.add_child(hud)

	popups = PopupCanvasScene.instantiate()
	main_node.add_child(popups)

	_wire_top_bar()
	_wire_bottom_bar()
	_wire_build_view()
	_wire_character_view()
	_wire_storage_view()
	_wire_building_pop()
	_wire_hunter_detail_pop()
	_wire_hunter_wait_pop()
	_wire_invate_pop()
	_wire_item_pop()

	# Connect live GameState signals
	GameState.gold_changed.connect(func(_g): refresh_top_bar(); _refresh_open_views())
	GameState.resources_changed.connect(func(): refresh_top_bar(); _refresh_open_views())
	GameState.kills_changed.connect(func(_k, _bp, _bt): refresh_top_bar())
	GameState.building_upgraded.connect(func(_id, _lv): refresh_top_bar(); _refresh_open_views())
	GameState.hunters_changed.connect(func(): refresh_top_bar(); _refresh_open_views())
	GameState.queue_changed.connect(func(): if hunter_wait_pop and hunter_wait_pop.visible: refresh_hunter_wait_pop())
	GameState.log_message.connect(show_toast)

	refresh_top_bar()

func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.01)
	if toast_timer > 0.0:
		toast_timer -= real_dt
		if toast_timer <= 0.0 and toast_node:
			toast_node.visible = false

	# Live update open HunterDetailPop bars/stats
	if hunter_detail_pop and hunter_detail_pop.visible and is_instance_valid(selected_hunter):
		_update_hunter_detail_live()

# ─────────────────────────────────────────────────────────────
# SAFE NODE HELPERS
# ─────────────────────────────────────────────────────────────
func _n(root: Node, path: String) -> Node:
	if root == null:
		return null
	return root.get_node_or_null(path)

func _lbl(root: Node, path: String) -> Label:
	return _n(root, path) as Label

func _btn(root: Node, path: String) -> Button:
	return _n(root, path) as Button

func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s[i] + out
		cnt += 1
	return ("-" + out) if n < 0 else out

func _make_clickable(ctrl: Control, cb: Callable) -> void:
	if ctrl == null:
		return
	var b := Button.new()
	b.layout_mode = 1
	b.anchors_preset = Control.PRESET_FULL_RECT
	b.anchor_right = 1.0
	b.anchor_bottom = 1.0
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", empty)
	b.add_theme_stylebox_override("pressed", empty)
	b.pressed.connect(cb)
	ctrl.add_child(b)

func _load_building_tex(b_id: String) -> Texture2D:
	if not GameState.buildings.has(b_id):
		return null
	var prefix: String = str(GameState.buildings[b_id].get("sprite_prefix", "bd_a_001"))
	var candidates := [
		"res://assets/sprites/buildings/%s_0.png" % prefix,
		"res://assets/sprites/ui_ported/%s_0.png" % prefix,
		"res://assets/sprites/buildings/%s.png" % prefix,
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			return load(p)
	return null

# ─────────────────────────────────────────────────────────────
# 1. TOP BAR + TOAST
# ─────────────────────────────────────────────────────────────
func _wire_top_bar() -> void:
	lbl_gold    = _lbl(hud, "Root/TopUIBorder/TopView/Resoure/Money/Value")
	lbl_ruby    = _lbl(hud, "Root/TopUIBorder/TopView/Resoure/KC/Value")
	lbl_element = _lbl(hud, "Root/TopUIBorder/TopView/Resoure/Element/Value")
	lbl_book    = _lbl(hud, "Root/TopUIBorder/TopView/Resoure/Book/Value")
	lbl_human   = _lbl(hud, "Root/TopUIBorder/TopView/Human/Value")

	# Fix Unity ContentSizeFitter '+' icon overlap on Money/KC labels
	for res_path in ["Root/TopUIBorder/TopView/Resoure/Money/Value", "Root/TopUIBorder/TopView/Resoure/KC/Value"]:
		var val_lbl := _lbl(hud, res_path)
		if val_lbl:
			val_lbl.offset_right = maxf(val_lbl.offset_right, val_lbl.offset_left + 135.0)
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			var plus_btn := _n(val_lbl, "Button") as Control
			if plus_btn:
				plus_btn.anchor_left = 1.0
				plus_btn.anchor_right = 1.0
				plus_btn.offset_left = 4.0
				plus_btn.offset_right = 28.0

	# Fix Toast label width/alignment
	toast_node = _n(hud, "Root/TopUIBorder/item MS") as Control
	toast_label = _lbl(hud, "Root/TopUIBorder/item MS/Text (TMP)")
	if toast_node:
		toast_node.visible = false
	if toast_label:
		toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Clicking Human counter opens HunterWaitSelectPop (OpenHunterWaitPopButton.cs)
	var human_node := _n(hud, "Root/TopUIBorder/TopView/Human") as Control
	_make_clickable(human_node, func(): open_hunter_wait_pop())

	# Setting button cycles speed 1x -> 2x -> 3x + saves game
	var set_btn := _btn(hud, "Root/TopUIBorder/TopView/Setting")
	if set_btn:
		set_btn.pressed.connect(func():
			var next_spd := 2.0 if GameState.game_speed < 1.5 else (3.0 if GameState.game_speed < 2.5 else 1.0)
			GameState.set_speed(next_spd)
			GameState.save_game()
			show_toast("Tốc độ game: %dx (Đã lưu)" % int(next_spd))
		)

func refresh_top_bar() -> void:
	if lbl_gold: lbl_gold.text = _fmt(GameState.gold)
	if lbl_ruby: lbl_ruby.text = _fmt(GameState.gems)
	if lbl_element: lbl_element.text = "%d" % int(GameState.materials.get("core", 0))
	if lbl_book: lbl_book.text = "%d" % GameState.total_kills
	if lbl_human: lbl_human.text = "%d/%d" % [GameState.active_hunters.size(), GameState.get_max_hunters()]

func show_toast(msg: String) -> void:
	if toast_node and toast_label:
		toast_label.text = msg
		toast_node.visible = true
		toast_timer = 3.2

# ─────────────────────────────────────────────────────────────
# 2. BOTTOM TAB BAR (UIBottomTabManager)
# ─────────────────────────────────────────────────────────────
func _wire_bottom_bar() -> void:
	build_view   = _n(hud, "Root/BottomUIBorder/BuildView") as Control
	char_view    = _n(hud, "Root/BottomUIBorder/CharacterView") as Control
	storage_view = _n(hud, "Root/BottomUIBorder/StorageView") as Control

	var b_build := _btn(hud, "Root/BottomUIBorder/BottomView/BuildButton")
	var b_raid  := _btn(hud, "Root/BottomUIBorder/BottomView/RaidButton")
	var b_char  := _btn(hud, "Root/BottomUIBorder/BottomView/CharacterButton")
	var b_arch  := _btn(hud, "Root/BottomUIBorder/BottomView/ArchiveButton")
	var b_store := _btn(hud, "Root/BottomUIBorder/BottomView/StoreButton")

	if b_build: b_build.pressed.connect(func(): toggle_tab("BuildView"))
	if b_char:  b_char.pressed.connect(func(): toggle_tab("CharacterView"))
	if b_arch:  b_arch.pressed.connect(func(): toggle_tab("StorageView"))
	if b_store: b_store.pressed.connect(func():
		close_all_tabs()
		open_hunter_wait_pop()
	)
	if b_raid: b_raid.pressed.connect(func():
		close_all_tabs()
		if main_ref and main_ref.has_method("trigger_raid_or_boss"):
			main_ref.call("trigger_raid_or_boss")
	)

func close_all_tabs() -> void:
	active_tab = ""
	if build_view: build_view.visible = false
	if char_view: char_view.visible = false
	if storage_view: storage_view.visible = false

func toggle_tab(tab_name: String) -> void:
	var was_open := (active_tab == tab_name)
	close_all_tabs()
	if was_open:
		return
	active_tab = tab_name
	match tab_name:
		"BuildView":
			if build_view:
				build_view.visible = true
				refresh_build_view()
		"CharacterView":
			if char_view:
				char_view.visible = true
				refresh_character_view()
		"StorageView":
			if storage_view:
				storage_view.visible = true
				refresh_storage_view()

func _refresh_open_views() -> void:
	if build_view and build_view.visible: refresh_build_view()
	if char_view and char_view.visible: refresh_character_view()
	if storage_view and storage_view.visible: refresh_storage_view()
	if building_pop and building_pop.visible and selected_building_id != "":
		open_building_pop(selected_building_id)
	if hunter_wait_pop and hunter_wait_pop.visible:
		refresh_hunter_wait_pop()

# ─────────────────────────────────────────────────────────────
# 3. BUILD VIEW (UIBuildView + BuildList prefab)
# ─────────────────────────────────────────────────────────────
func _wire_build_view() -> void:
	var close_b := _btn(hud, "Root/BottomUIBorder/BuildView/CloseButton/Icon")
	if close_b:
		close_b.pressed.connect(close_all_tabs)

func refresh_build_view() -> void:
	var grid := _n(hud, "Root/BottomUIBorder/BuildView/BuildContent/BuildBorder/Grid")
	if grid == null:
		return
	for c in grid.get_children():
		c.queue_free()

	for b_id in GameState.buildings.keys():
		var info: Dictionary = GameState.buildings[b_id]
		var cost: int = GameState.get_building_cost(b_id)
		var card := BuildListItemScene.instantiate() as Control
		grid.add_child(card)

		var title := _lbl(card, "TextBorder/TxtTitle")
		if title:
			title.text = "Lv.%d %s" % [int(info["level"]), str(info["vn_name"])]

		var img_b := _n(card, "DetailGroup/ImgBuilding") as TextureRect
		var tex := _load_building_tex(b_id)
		if img_b and tex:
			img_b.texture = tex
			img_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

		var gold_cnt := _lbl(card, "DetailGroup/BuildGroup/GoldGroup/Count")
		if gold_cnt:
			gold_cnt.text = _fmt(cost)

		var met_grp := _n(card, "DetailGroup/BuildGroup/MetGroup") as Control
		if met_grp:
			met_grp.visible = false

		var btn := _btn(card, "DetailGroup/BtnBuild")
		var btn_txt := _lbl(card, "DetailGroup/BtnBuild/Text")
		var can_afford := GameState.gold >= cost
		if btn_txt:
			btn_txt.text = "Nâng cấp" if can_afford else "Thiếu vàng"
		if btn:
			btn.disabled = not can_afford
			var captured_id: String = b_id
			btn.pressed.connect(func():
				if GameState.upgrade_building(captured_id):
					refresh_build_view()
			)

		# Info icon opens BuildingPop!
		var info_ic := _n(card, "DetailGroup/BtnInfo") as Control
		var cap_id2: String = b_id
		_make_clickable(info_ic, func():
			close_all_tabs()
			open_building_pop(cap_id2)
		)

# ─────────────────────────────────────────────────────────────
# 4. CHARACTER VIEW (UICharacterView + InvateHunterList prefab)
# ─────────────────────────────────────────────────────────────
func _wire_character_view() -> void:
	var close_b := _btn(hud, "Root/BottomUIBorder/CharacterView/CloseButton/Icon")
	if close_b:
		close_b.pressed.connect(close_all_tabs)

	# Batch buttons in TopMenuBorder
	var batch1 := _n(hud, "Root/BottomUIBorder/CharacterView/TopMenuBorder/Batch") as Control
	_make_clickable(batch1, func():
		for h in GameState.active_hunters:
			if is_instance_valid(h):
				h.assigned_zone = (h.assigned_zone + 1) % 3
				h.current_target = null
		show_toast("Đã chuyển vùng săn cho toàn bộ thợ săn!")
	)
	var batch2 := _n(hud, "Root/BottomUIBorder/CharacterView/TopMenuBorder/Batch (1)") as Control
	_make_clickable(batch2, func():
		GameState.active_hunters.sort_custom(func(a, b): return a.level > b.level)
		refresh_character_view()
		show_toast("Đã sắp xếp thợ săn theo cấp độ!")
	)

func refresh_character_view() -> void:
	var grid := _n(hud, "Root/BottomUIBorder/CharacterView/CharacterContent/GridBorder/Grid") as GridContainer
	if grid == null:
		return
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for c in grid.get_children():
		c.queue_free()

	for h in GameState.active_hunters:
		if not is_instance_valid(h):
			continue
		var card := InvateHunterItemScene.instantiate() as Control
		card.custom_minimum_size = Vector2(226, 260)
		grid.add_child(card)

		var lbl_job := _lbl(card, "Job")
		var lbl_name := _lbl(card, "Name")
		var lbl_rank := _lbl(card, "Rank")
		var cls_vn: String = str(HunterScript.CLASSES[h.hunter_class]["vn"])
		if lbl_job: lbl_job.text = "Lv.%d %s" % [h.level, cls_vn]
		if lbl_name: lbl_name.text = h.hunter_name
		if lbl_rank:
			lbl_rank.text = h.rarity_name.to_upper()
			lbl_rank.add_theme_color_override("font_color", h.rarity_color)

		var captured_h: Node2D = h
		_make_clickable(card, func():
			close_all_tabs()
			open_hunter_detail_pop(captured_h)
		)

# ─────────────────────────────────────────────────────────────
# 5. STORAGE VIEW (UIStorageView)
# ─────────────────────────────────────────────────────────────
func _wire_storage_view() -> void:
	var close_b := _btn(hud, "Root/BottomUIBorder/StorageView/CloseButton/Icon")
	if close_b:
		close_b.pressed.connect(close_all_tabs)

	for tname in ["Gear", "Etc", "Met", "Runes", "Special"]:
		var tb := _btn(hud, "Root/BottomUIBorder/StorageView/TopBackground/Tab/" + tname)
		if tb:
			var cap_t: String = tname
			tb.pressed.connect(func():
				active_storage_tab = cap_t
				refresh_storage_view()
			)

func refresh_storage_view() -> void:
	var border_map := {
		"Gear":    "Root/BottomUIBorder/StorageView/Content/GearBorder",
		"Met":     "Root/BottomUIBorder/StorageView/Content/MetBorder",
		"Etc":     "Root/BottomUIBorder/StorageView/Content/EtcBorder",
		"Special": "Root/BottomUIBorder/StorageView/Content/SpecialBorder",
		"Runes":   "Root/BottomUIBorder/StorageView/Content/RunesBorder",
	}
	for tname in border_map.keys():
		var panel := _n(hud, border_map[tname]) as Control
		if panel: panel.visible = (tname == active_storage_tab)
		var txt := _lbl(hud, "Root/BottomUIBorder/StorageView/TopBackground/Tab/%s/Text" % tname)
		if txt: txt.visible = (tname == active_storage_tab)

	var not_item := _lbl(hud, "Root/BottomUIBorder/StorageView/Background/NotItem")
	if not_item: not_item.visible = false

	# Populate MetBorder with live materials & craft stock
	if active_storage_tab == "Met":
		var grid := _n(hud, "Root/BottomUIBorder/StorageView/Content/MetBorder/Grid")
		if grid:
			for c in grid.get_children(): c.queue_free()
			var entries := [
				{"name": "Da Quái", "qty": int(GameState.materials.get("hide", 0)), "tex": "res://assets/sprites/ui_ported/src_00001.png"},
				{"name": "Xương Khô", "qty": int(GameState.materials.get("bone", 0)), "tex": "res://assets/sprites/ui_ported/src_00013.png"},
				{"name": "Lõi Ma Pháp", "qty": int(GameState.materials.get("core", 0)), "tex": "res://assets/sprites/ui_ported/src_00026.png"},
				{"name": "Bình Máu", "qty": int(GameState.craft_stock.get("potion", 0)), "tex": "res://assets/sprites/ui_ported/potion_a_01.png"},
			]
			var row := StorageMetRowScene.instantiate() as Control
			grid.add_child(row)
			var slots := row.get_children()
			for i in range(slots.size()):
				var sl := slots[i] as Control
				if i < entries.size():
					sl.visible = true
					var e: Dictionary = entries[i]
					var cnt := _lbl(sl, "Count")
					if cnt: cnt.text = str(e["qty"])
					var ic := _n(sl, "Item") as TextureRect
					if ic and ResourceLoader.exists(e["tex"]):
						ic.texture = load(e["tex"])
					var nw := _n(sl, "New") as Control
					if nw: nw.visible = false
					var cap_e: Dictionary = e
					_make_clickable(sl, func():
						open_item_pop(str(cap_e["name"]), "Số lượng trong kho thị trấn: %d" % int(cap_e["qty"]))
					)
				else:
					sl.visible = false
	elif active_storage_tab == "Gear":
		var grid := _n(hud, "Root/BottomUIBorder/StorageView/Content/GearBorder/ScrollView/Grid")
		if grid:
			for c in grid.get_children(): c.queue_free()
			var gears := [
				{"id": "wep_1", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_0.png"},
				{"id": "wep_2", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_1.png"},
				{"id": "wep_3", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_2.png"},
				{"id": "arm_1", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_3.png"},
				{"id": "arm_2", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_4.png"},
				{"id": "arm_3", "tex": "res://assets/sprites/ui_ported/ic_hunter_gear_5.png"},
			]
			var row := StorageMetRowScene.instantiate() as Control
			grid.add_child(row)
			var slots := row.get_children()
			for i in range(slots.size()):
				var sl := slots[i] as Control
				if i < gears.size():
					sl.visible = true
					var g_id: String = gears[i]["id"]
					var qty: int = int(GameState.craft_stock.get(g_id, 0))
					var rec: Dictionary = GameState.RECIPES[g_id]
					var cnt := _lbl(sl, "Count")
					if cnt: cnt.text = str(qty)
					var ic := _n(sl, "Item") as TextureRect
					if ic and ResourceLoader.exists(gears[i]["tex"]):
						ic.texture = load(gears[i]["tex"])
					var nw := _n(sl, "New") as Control
					if nw: nw.visible = false
					var cap_id: String = g_id
					_make_clickable(sl, func():
						if GameState.craft_item(cap_id):
							refresh_storage_view()
						else:
							open_item_pop(str(rec["vn"]), "%s\nCần: %dG, Da:%d, Xương:%d, Lõi:%d\nKho hiện có: %d" % [
								rec["desc"], int(rec["gold"]), int(rec["hide"]), int(rec["bone"]), int(rec["core"]), qty
							])
					)
				else:
					sl.visible = false
	elif active_storage_tab == "Etc":
		var grid := _n(hud, "Root/BottomUIBorder/StorageView/Content/EtcBorder/Grid")
		if grid:
			for c in grid.get_children(): c.queue_free()
			var row := StorageMetRowScene.instantiate() as Control
			grid.add_child(row)
			var slots := row.get_children()
			for i in range(slots.size()):
				var sl := slots[i] as Control
				if i == 0:
					sl.visible = true
					var cnt := _lbl(sl, "Count")
					if cnt: cnt.text = str(int(GameState.craft_stock.get("potion", 0)))
					var ic := _n(sl, "Item") as TextureRect
					if ic and ResourceLoader.exists("res://assets/sprites/ui_ported/potion_a_01.png"):
						ic.texture = load("res://assets/sprites/ui_ported/potion_a_01.png")
					var nw := _n(sl, "New") as Control
					if nw: nw.visible = false
					_make_clickable(sl, func():
						if GameState.craft_item("potion"):
							refresh_storage_view()
						else:
							open_item_pop("Bình Máu (x3)", "Cần 25G + 2 Da Quái để chế tạo thêm 3 bình.")
					)
				else:
					sl.visible = false
	else:
		if not_item: not_item.visible = true

# ─────────────────────────────────────────────────────────────
# 6. BUILDING POP (UIBuildingPop)
# ─────────────────────────────────────────────────────────────
func _wire_building_pop() -> void:
	building_pop = _n(popups, "Root/BuildingPop") as Control
	if building_pop == null:
		return

	var up1 := _btn(building_pop, "Background/TwoButtonGroup/UpgradeButton")
	var up2 := _btn(building_pop, "Background/TownHallButtonGroup/UpgradeButton")
	if up1: up1.pressed.connect(_on_building_upgrade_clicked)
	if up2: up2.pressed.connect(_on_building_upgrade_clicked)

	var cl1 := _btn(building_pop, "Background/TwoButtonGroup/CloseButton")
	var cl2 := _btn(building_pop, "Background/TownHallButtonGroup/CloseButton")
	var cl3 := _btn(building_pop, "Background/OneButtonGroup/CloseButton")
	for cl in [cl1, cl2, cl3]:
		if cl: cl.pressed.connect(func(): building_pop.visible = false; selected_building_id = "")

	var gear_btn := _btn(building_pop, "Background/TownHallButtonGroup/GearStorageButton")
	if gear_btn:
		gear_btn.pressed.connect(func():
			building_pop.visible = false
			active_storage_tab = "Gear"
			toggle_tab("StorageView")
		)
	# Fit button labels neatly inside TownHall / TwoButtonGroup buttons
	for bp in [
		"Background/TownHallButtonGroup/UpgradeButton/Text",
		"Background/TownHallButtonGroup/GearStorageButton/Text",
		"Background/TownHallButtonGroup/CloseButton/Text",
		"Background/TwoButtonGroup/UpgradeButton/Text",
		"Background/TwoButtonGroup/CloseButton/Text",
	]:
		var bl := _lbl(building_pop, bp)
		if bl:
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.add_theme_font_size_override("font_size", 18)

	var repos_btn := _btn(building_pop, "Background/NormalGroup/OneButton/RePosition")
	if repos_btn:
		repos_btn.pressed.connect(func():
			var bid := selected_building_id
			building_pop.visible = false
			if main_ref and main_ref.has_method("start_move_building") and bid != "":
				main_ref.call("start_move_building", bid)
		)

func _on_building_upgrade_clicked() -> void:
	if selected_building_id == "":
		return
	if GameState.upgrade_building(selected_building_id):
		open_building_pop(selected_building_id)
	else:
		show_toast("Không đủ vàng để nâng cấp!")

func open_building_pop(b_id: String) -> void:
	if building_pop == null or not GameState.buildings.has(b_id):
		return
	close_all_popups()
	selected_building_id = b_id
	var info: Dictionary = GameState.buildings[b_id]
	var lv: int = int(info["level"])
	var cost: int = GameState.get_building_cost(b_id)

	var title := _lbl(building_pop, "Background/Title")
	if title: title.text = "Lv.%d %s" % [lv, str(info["vn_name"])]

	var b_img := _n(building_pop, "Background/BuildImageMask/BuildImage") as TextureRect
	var tex := _load_building_tex(b_id)
	if b_img and tex:
		b_img.texture = tex
		b_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var prop := _lbl(building_pop, "Background/UpgradeExplan/Border/TextBorder/Property")
	if prop: prop.text = "Khi nâng cấp lên Lv.%d" % (lv + 1)

	var m1 := _lbl(building_pop, "Background/UpgradeExplan/Border/MetBorder01/Met01/Text_2")
	if m1: m1.text = "x%s" % _fmt(cost)
	var m2_node := _n(building_pop, "Background/UpgradeExplan/Border/MetBorder01/Met02") as Control
	var m3_node := _n(building_pop, "Background/UpgradeExplan/Border/MetBorder02/Met03") as Control
	if m2_node: m2_node.visible = false
	if m3_node: m3_node.visible = false

	var desc := _lbl(building_pop, "Background/NormalGroup/TopBackground/Desc")
	if desc: desc.text = str(info["desc"])

	var is_th := (b_id == "town_hall")
	var grp_two := _n(building_pop, "Background/TwoButtonGroup") as Control
	var grp_th  := _n(building_pop, "Background/TownHallButtonGroup") as Control
	var grp_one := _n(building_pop, "Background/OneButtonGroup") as Control
	var grp_rem := _n(building_pop, "Background/RemoveButtonGroup") as Control
	var grp_content := _n(building_pop, "Background/Group") as Control
	var grp_norm := _n(building_pop, "Background/NormalGroup") as Control
	if grp_two: grp_two.visible = not is_th
	if grp_th:  grp_th.visible = is_th
	if grp_one: grp_one.visible = false
	if grp_rem: grp_rem.visible = false
	if grp_content: grp_content.visible = false
	if grp_norm: grp_norm.visible = true

	building_pop.visible = true

# ─────────────────────────────────────────────────────────────
# 7. HUNTER DETAIL POP (HunterDetailPop)
# ─────────────────────────────────────────────────────────────
func _wire_hunter_detail_pop() -> void:
	hunter_detail_pop = _n(popups, "Root/HunterDetailPop") as Control
	if hunter_detail_pop == null:
		return

	var cl := _btn(hunter_detail_pop, "Background/OneButtonGroup/CloseButton")
	if cl:
		cl.pressed.connect(func():
			if is_instance_valid(selected_hunter):
				selected_hunter.is_selected = false
			selected_hunter = null
			hunter_detail_pop.visible = false
		)

	var tab_map := {
		"StatButton":      "StatGroup",
		"PropertyButton":  "SkillGroup",
		"GrowUpButton":    "StatGroup",
		"RidingPetButton": "StatGroup",
		"InventoryButton": "InventoryGroup",
	}
	for bname in tab_map.keys():
		var tb := _btn(hunter_detail_pop, "Background/BottomGroup/TabGroup/" + bname)
		if tb:
			var target_grp: String = tab_map[bname]
			tb.pressed.connect(func(): _switch_hunter_detail_tab(target_grp))

	# Align the 4 Need progress bars vertically with their left icons
	var gg := _n(hunter_detail_pop, "Background/BottomGroup/StatGroup/GraphGroup") as VBoxContainer
	if gg:
		gg.add_theme_constant_override("separation", 12)

func _switch_hunter_detail_tab(active_grp: String) -> void:
	for gname in ["StatGroup", "SkillGroup", "InventoryGroup", "PropertyGroup", "GrowUpGroup", "RidingPetGroup"]:
		var gn := _n(hunter_detail_pop, "Background/BottomGroup/" + gname) as Control
		if gn:
			gn.visible = (gname == active_grp)

func open_hunter_detail_pop(h: Node2D) -> void:
	if hunter_detail_pop == null or not is_instance_valid(h):
		return
	close_all_popups()
	selected_hunter = h
	h.is_selected = true
	_switch_hunter_detail_tab("StatGroup")
	_update_hunter_detail_live()
	hunter_detail_pop.visible = true

func _update_hunter_detail_live() -> void:
	var h := selected_hunter
	if not is_instance_valid(h):
		return
	var bg := _n(hunter_detail_pop, "Background")
	if bg == null:
		return

	var pers_vn: String = str(HunterScript.PERSONALITIES[h.personality_key]["vn"]).split(" (")[0]
	var t := _lbl(bg, "Title")
	if t: t.text = "%s · %s" % [pers_vn, h.hunter_name]

	var rv := _lbl(bg, "ReviveGroup/Title")
	if rv: rv.text = "Tái sinh ★%d" % h.reincarnation

	var gld := _lbl(bg, "GoldGroup/Text")
	if gld: gld.text = _fmt(h.hunter_gold)

	var exp_bar := _n(bg, "ExpGroup/Bar") as TextureProgressBar
	var exp_val := _lbl(bg, "ExpGroup/Value")
	if exp_bar: exp_bar.value = clampf(float(h.xp) / maxf(1.0, float(h.xp_to_next)), 0.0, 1.0)
	if exp_val: exp_val.text = "EXP : %d/%d" % [h.xp, h.xp_to_next]

	var sg := _n(bg, "BottomGroup/StatGroup")
	if sg:
		var r_info: Dictionary = HunterScript.RARITIES[h.rarity_name]
		var rat := _lbl(sg, "Rating")
		if rat:
			rat.text = str(r_info["vn"])
			rat.add_theme_color_override("font_color", h.rarity_color)
		var lj := _lbl(sg, "LevelJob")
		if lj: lj.text = "Lv.%d %s" % [h.level, str(HunterScript.CLASSES[h.hunter_class]["vn"])]
		var cd: float = maxf(0.25, float(h.attack_cooldown) / maxf(0.1, GameState.get_aspd_multiplier()))
		var dps_v := _lbl(sg, "DpsValue")
		if dps_v: dps_v.text = _fmt(int(round(h.get_atk() / cd)))

		# 4 Need Bars
		var max_hp: float = maxf(1.0, h.get_max_hp())
		_set_graph(sg, "GraphGroup/HpGraph", h.hp / max_hp, "%d/%d" % [int(h.hp), int(max_hp)])
		_set_graph(sg, "GraphGroup/HungryGraph", h.hunger / 100.0, "%d/100" % int(h.hunger))
		_set_graph(sg, "GraphGroup/FeelGraph", h.mood / 100.0, "%d/100" % int(h.mood))
		_set_graph(sg, "GraphGroup/TireGraph", h.stamina / 100.0, "%d/100" % int(h.stamina))

		# Core Stats
		var atk_v := _lbl(sg, "StatGroup/DamageBorder/DemageValue")
		var def_v := _lbl(sg, "StatGroup/ArmorBorder/ArmorValue")
		var crt_v := _lbl(sg, "StatGroup/CriticalBorder/CriticalValue")
		var spd_v := _lbl(sg, "StatGroup/AttackSpeedBorder/AttackSpeedValue")
		var ddg_v := _lbl(sg, "StatGroup/DodgeBorder/DodgeValue")
		if atk_v: atk_v.text = _fmt(int(round(h.get_atk())))
		if def_v: def_v.text = _fmt(int(round(h.get_def())))
		if crt_v: crt_v.text = "%d%%" % int(round(h.get_crit_chance() * 100.0))
		if spd_v: spd_v.text = "%.2f" % cd
		if ddg_v: ddg_v.text = "%d%%" % int(round(float(HunterScript.PERSONALITIES[h.personality_key]["dodge"]) * 100.0))

func _set_graph(sg: Node, rel_path: String, ratio: float, val_txt: String) -> void:
	var bar := _n(sg, rel_path + "/Graph/Bar") as TextureProgressBar
	var lbl := _lbl(sg, rel_path + "/Graph/Border/Value")
	if bar: bar.value = clampf(ratio, 0.0, 1.0)
	if lbl: lbl.text = val_txt

# ─────────────────────────────────────────────────────────────
# 8. HUNTER WAIT SELECT POP & INVATE HUNTER POP (Gacha/Recruit)
# ─────────────────────────────────────────────────────────────
func _wire_hunter_wait_pop() -> void:
	hunter_wait_pop = _n(popups, "Root/HunterWaitSelectPop") as Control
	if hunter_wait_pop == null:
		return

	var cl := _btn(hunter_wait_pop, "Border/Bottom/CloseButton")
	if cl: cl.pressed.connect(func(): hunter_wait_pop.visible = false)

	# Wrap long helper description text & prevent summon header overlap
	var contents_lbl := _lbl(hunter_wait_pop, "Border/Bottom/Contents")
	if contents_lbl:
		contents_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contents_lbl.offset_left = -220.0
		contents_lbl.offset_right = 220.0
	var summon_lbl := _lbl(hunter_wait_pop, "Border/Bottom/BtnBack/Text")
	if summon_lbl:
		summon_lbl.text = "Thỉnh cầu"
		summon_lbl.add_theme_font_size_override("font_size", 18)

	var b1 := _btn(hunter_wait_pop, "Border/Bottom/BtnBack/InvateOne")
	var b10 := _btn(hunter_wait_pop, "Border/Bottom/BtnBack/InvateTen")
	if b1: b1.pressed.connect(func(): _do_summon(1))
	if b10: b10.pressed.connect(func(): _do_summon(10))

	var out_b := _btn(hunter_wait_pop, "Border/Bottom/OutButton")
	if out_b:
		out_b.pressed.connect(func():
			var kept: Array[Dictionary] = []
			var kicked := 0
			for cand in GameState.hunter_queue:
				var r: String = str(cand.get("rarity", "Common"))
				if r in ["Epic", "Heroic", "Legendary"]:
					kept.append(cand)
				else:
					kicked += 1
			GameState.hunter_queue = kept
			if kicked > 0:
				GameState.add_gold(kicked * 25)
				show_toast("Đã trục xuất %d thợ săn cấp thấp (+%dG)" % [kicked, kicked * 25])
			refresh_hunter_wait_pop()
		)

	var ih_yes := _btn(hunter_wait_pop, "IHPop/Border/Bottom/YesButton")
	var ih_no  := _btn(hunter_wait_pop, "IHPop/Border/Bottom/NoButton")
	if ih_yes:
		ih_yes.pressed.connect(func():
			var ih := _n(hunter_wait_pop, "IHPop") as Control
			if ih: ih.visible = false
			if selected_queue_idx >= 0 and selected_queue_idx < GameState.hunter_queue.size():
				if GameState.active_hunters.size() >= GameState.get_max_hunters():
					show_toast("Làng đã đủ thợ săn! Nâng cấp Tòa Thị Chính!")
				else:
					var picked: Dictionary = GameState.hunter_queue.pop_at(selected_queue_idx)
					if main_ref and main_ref.has_method("spawn_hunter_candidate"):
						main_ref.call("spawn_hunter_candidate", picked, 0)
					show_toast("Đã chiêu mộ %s gia nhập thị trấn!" % str(picked["name"]))
			selected_queue_idx = -1
			refresh_hunter_wait_pop()
		)
	if ih_no:
		ih_no.pressed.connect(func():
			var ih := _n(hunter_wait_pop, "IHPop") as Control
			if ih: ih.visible = false
			selected_queue_idx = -1
		)

func _do_summon(count: int) -> void:
	# Try Gems first (25 each), fallback to Gold (120 each)
	var use_gems := GameState.gems >= (25 * count)
	var results := GameState.roll_gacha(count, use_gems)
	if results.is_empty():
		show_toast("Không đủ Ruby (%d) hoặc Vàng (%d)!" % [25 * count, 120 * count])
		return
	open_invate_pop(results)

func open_hunter_wait_pop() -> void:
	if hunter_wait_pop == null:
		return
	close_all_popups()
	refresh_hunter_wait_pop()
	hunter_wait_pop.visible = true

func refresh_hunter_wait_pop() -> void:
	if hunter_wait_pop == null:
		return
	var title := _lbl(hunter_wait_pop, "Border/Top/Title")
	if title:
		title.text = "Thợ săn đang chờ (%d/100)" % GameState.hunter_queue.size()

	var grid := _n(hunter_wait_pop, "Border/Bottom/Group/GridBorder/Grid")
	if grid == null:
		return
	for c in grid.get_children():
		c.queue_free()

	for i in range(GameState.hunter_queue.size()):
		var cand: Dictionary = GameState.hunter_queue[i]
		var card := InvateHunterItemScene.instantiate() as Control
		grid.add_child(card)
		var r_info: Dictionary = HunterScript.RARITIES.get(str(cand["rarity"]), HunterScript.RARITIES["Common"])
		var cls_vn: String = str(HunterScript.CLASSES[str(cand["class"])]["vn"])
		var lbl_job := _lbl(card, "Job")
		var lbl_name := _lbl(card, "Name")
		var lbl_rank := _lbl(card, "Rank")
		if lbl_job: lbl_job.text = cls_vn
		if lbl_name: lbl_name.text = str(cand["name"])
		if lbl_rank:
			lbl_rank.text = str(cand["rarity"]).to_upper()
			lbl_rank.add_theme_color_override("font_color", r_info["color"])

		var cap_i: int = i
		_make_clickable(card, func():
			selected_queue_idx = cap_i
			var ih := _n(hunter_wait_pop, "IHPop") as Control
			if ih:
				ih.visible = true
			else:
				if GameState.active_hunters.size() < GameState.get_max_hunters():
					var picked: Dictionary = GameState.hunter_queue.pop_at(cap_i)
					if main_ref and main_ref.has_method("spawn_hunter_candidate"):
						main_ref.call("spawn_hunter_candidate", picked, 0)
					refresh_hunter_wait_pop()
		)

func _wire_invate_pop() -> void:
	invate_pop = _n(popups, "Root/InvateHunterPop") as Control
	if invate_pop == null:
		return
	var cl := _btn(invate_pop, "ResultBorder/TwoButtonGroup/CloseButton")
	if cl: cl.pressed.connect(func(): invate_pop.visible = false)
	var go_w := _btn(invate_pop, "ResultBorder/TwoButtonGroup/GoHunterWaitButton")
	if go_w: go_w.pressed.connect(func(): open_hunter_wait_pop())

func open_invate_pop(results: Array[Dictionary]) -> void:
	if invate_pop == null:
		return
	close_all_popups()
	var open_b := _n(invate_pop, "OpenBorder") as Control
	var res_b  := _n(invate_pop, "ResultBorder") as Control
	if open_b: open_b.visible = false
	if res_b:  res_b.visible = true

	var content := _n(invate_pop, "ResultBorder/CarouselPanel/Viewport/Content")
	if content:
		for c in content.get_children(): c.queue_free()
		for cand in results:
			var card := InvateHunterItemScene.instantiate() as Control
			content.add_child(card)
			var r_info: Dictionary = HunterScript.RARITIES.get(str(cand["rarity"]), HunterScript.RARITIES["Common"])
			var cls_vn: String = str(HunterScript.CLASSES[str(cand["class"])]["vn"])
			var lbl_job := _lbl(card, "Job")
			var lbl_name := _lbl(card, "Name")
			var lbl_rank := _lbl(card, "Rank")
			if lbl_job: lbl_job.text = cls_vn
			if lbl_name: lbl_name.text = str(cand["name"])
			if lbl_rank:
				lbl_rank.text = str(cand["rarity"]).to_upper()
				lbl_rank.add_theme_color_override("font_color", r_info["color"])

	invate_pop.visible = true

# ─────────────────────────────────────────────────────────────
# 9. ITEM POP (ItempopUI)
# ─────────────────────────────────────────────────────────────
func _wire_item_pop() -> void:
	item_pop = _n(popups, "Root/Itempop") as Control
	if item_pop == null:
		return
	var cl := _btn(item_pop, "Background/Bottom/ThreeButtonGroup/CloseButton (1)")
	if cl: cl.pressed.connect(func(): item_pop.visible = false)
	var u1 := _btn(item_pop, "Background/Bottom/ThreeButtonGroup/Use1")
	if u1: u1.pressed.connect(func(): item_pop.visible = false)
	var u10 := _btn(item_pop, "Background/Bottom/ThreeButtonGroup/Use")
	if u10: u10.pressed.connect(func(): item_pop.visible = false)

func open_item_pop(title_txt: String, desc_txt: String) -> void:
	if item_pop == null:
		return
	var t := _lbl(item_pop, "Background/Top/Title")
	var d := _lbl(item_pop, "Background/Bottom/DescGroup/Text (TMP)")
	if t: t.text = title_txt
	if d: d.text = desc_txt
	item_pop.visible = true

func close_all_popups() -> void:
	if building_pop: building_pop.visible = false
	if hunter_detail_pop: hunter_detail_pop.visible = false
	if hunter_wait_pop: hunter_wait_pop.visible = false
	if invate_pop: invate_pop.visible = false
	if item_pop: item_pop.visible = false
