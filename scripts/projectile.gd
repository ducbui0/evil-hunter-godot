extends Node2D

var target: Node2D
var speed: float = 340.0
var damage: float = 10.0
var is_crit: bool = false
var attacker: Node2D
var color: Color = Color(1.0, 0.9, 0.3)
var radius: float = 4.0
var is_aoe: bool = false

func setup(from_pos: Vector2, tgt: Node2D, dmg: float, crit: bool, src: Node2D, col: Color, aoe: bool = false) -> void:
	global_position = from_pos
	target = tgt
	damage = dmg
	is_crit = crit
	attacker = src
	color = col
	is_aoe = aoe
	radius = 5.5 if aoe else 3.5
	z_index = 60

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 2.0, Color(color.r, color.g, color.b, 0.35))
	draw_circle(Vector2.ZERO, radius, color)

func _process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_dead:
		queue_free()
		return
	var dir := target.global_position - global_position
	var dist := dir.length()
	if dist <= speed * delta + 8.0:
		target.take_damage(damage, is_crit, attacker)
		if is_aoe and get_parent():
			for m in get_tree().get_nodes_in_group("monsters"):
				if is_instance_valid(m) and m != target and not m.is_dead:
					if m.global_position.distance_to(target.global_position) <= 68.0:
						m.take_damage(damage * 0.55, false, attacker)
		queue_free()
	else:
		global_position += dir.normalized() * speed * delta
		queue_redraw()
