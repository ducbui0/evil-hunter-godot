class_name PathfindManager
extends RefCounted

# Direct Godot port of Assets/Assets/Scripts/GridMap/PathfindManager.cs (A* over level1 world)
const CELL_SIZE := 40.0
const GRID_W := 82   # 3280 px
const GRID_H := 42   # 1680 px

var astar: AStarGrid2D

func _init() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_W, GRID_H)
	astar.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	_build_walkability_map()

func _build_walkability_map() -> void:
	var town_center := GameState.TOWN_CENTER
	var bridge_w := GameState.BRIDGE_WEST
	var bridge_e := GameState.BRIDGE_EAST

	for gx in range(GRID_W):
		for gy in range(GRID_H):
			var wp := Vector2(gx * CELL_SIZE + CELL_SIZE * 0.5, gy * CELL_SIZE + CELL_SIZE * 0.5)
			# Outer map boundary
			if wp.x < 220.0 or wp.x > 3150.0 or wp.y < 360.0 or wp.y > 1580.0:
				astar.set_point_solid(Vector2i(gx, gy), true)
				continue
			# Moat/River ring around Town Island (between inner diamond and outer moat diamond)
			var dx_in: float = absf(wp.x - town_center.x) / 385.0
			var dy_in: float = absf(wp.y - town_center.y) / 210.0
			var in_town: bool = (dx_in + dy_in) <= 1.0

			var dx_moat: float = absf(wp.x - town_center.x) / 530.0
			var dy_moat: float = absf(wp.y - town_center.y) / 295.0
			var in_moat_ring: bool = (not in_town) and ((dx_moat + dy_moat) <= 1.0)

			# Allow crossing at Bridge West (Bridge_C) and Bridge East (Bridge_B)
			var on_bridge_w: bool = wp.distance_to(bridge_w) <= 82.0
			var on_bridge_e: bool = wp.distance_to(bridge_e) <= 82.0

			if in_moat_ring and not on_bridge_w and not on_bridge_e:
				astar.set_point_solid(Vector2i(gx, gy), true)

func find_path(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	var start := _world_to_cell(from_pos)
	var end := _world_to_cell(to_pos)
	start = _nearest_walkable(start)
	end = _nearest_walkable(end)
	var path := astar.get_point_path(start, end)
	if path.is_empty():
		return PackedVector2Array([to_pos])
	# Offset to cell centers
	var out := PackedVector2Array()
	for p in path:
		out.append(p + Vector2(CELL_SIZE * 0.5, CELL_SIZE * 0.5))
	out.append(to_pos)
	return out

func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(pos.x / CELL_SIZE), 0, GRID_W - 1),
		clampi(int(pos.y / CELL_SIZE), 0, GRID_H - 1)
	)

func _nearest_walkable(cell: Vector2i) -> Vector2i:
	if not astar.is_point_solid(cell):
		return cell
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := Vector2i(clampi(cell.x + dx, 0, GRID_W - 1), clampi(cell.y + dy, 0, GRID_H - 1))
				if not astar.is_point_solid(c):
					return c
	return cell
