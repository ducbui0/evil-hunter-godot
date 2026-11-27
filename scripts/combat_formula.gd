class_name CombatFormula
extends RefCounted

# Direct Godot port of Assets/Assets/Scripts/Damage/CombatFormula.cs
const DEFENSE_CONSTANT := 100.0
const DEFAULT_MAX_MITIGATION := 0.85
const MIN_DAMAGE := 1
const MIN_CRIT_RATE := 0.0
const MAX_CRIT_RATE := 0.75
const MAX_CRIT_DAMAGE := 4.0

enum DamageType { PHYSICAL, MAGIC, TRUE_DMG, POISON, BLEED }

static func calculate_damage(attacker: Dictionary, defender: Dictionary, context: Dictionary) -> Dictionary:
	var dmg_type: int = int(context.get("damage_type", DamageType.PHYSICAL))
	var dodge_rate: float = float(defender.get("dodge_rate", 0.0))
	if dodge_rate > 0.0 and randf() < dodge_rate:
		return {"final_damage": 0, "is_crit": false, "is_dodged": true, "damage_type": dmg_type}

	var atk_val: float = float(attacker.get("atk", 10.0))
	var skill_mult: float = float(context.get("skill_multiplier", 1.0))
	var base_damage: float = atk_val * skill_mult

	var is_true: bool = bool(context.get("is_true_damage", false)) or dmg_type == DamageType.TRUE_DMG
	var mitigation := 0.0
	if not is_true:
		mitigation = _calculate_mitigation(dmg_type, attacker, defender)
		base_damage *= (1.0 - mitigation)

	# Flat & percent bonuses
	base_damage += float(attacker.get("flat_bonus", 0.0))
	base_damage *= (1.0 + float(attacker.get("percent_bonus", 0.0)))

	# Damage reduction (True Damage bypasses)
	var dmg_red: float = float(defender.get("damage_reduction", 0.0))
	if dmg_red > 0.0 and not is_true:
		base_damage *= (1.0 - clampf(dmg_red, 0.0, 0.9))

	# Crit check (PRD)
	var is_crit := false
	var can_crit := dmg_type != DamageType.POISON and dmg_type != DamageType.BLEED
	if can_crit:
		var eff_crit: float = clampf(float(attacker.get("crit_rate", 0.0)) - float(defender.get("anti_crit", 0.0)), MIN_CRIT_RATE, MAX_CRIT_RATE)
		if bool(context.get("guaranteed_crit", false)):
			is_crit = true
		else:
			is_crit = randf() < eff_crit
		if is_crit:
			var crit_mul: float = clampf(float(attacker.get("crit_multiplier", 1.5)), 1.0, MAX_CRIT_DAMAGE)
			base_damage *= crit_mul

	# Variance +-10%
	var variance := base_damage * 0.1
	base_damage += randf_range(-variance, variance)

	var final_dmg: int = maxi(MIN_DAMAGE, int(floor(base_damage)))
	return {
		"final_damage": final_dmg,
		"is_crit": is_crit,
		"is_dodged": false,
		"effective_mitigation": mitigation,
		"damage_type": dmg_type
	}

static func _calculate_mitigation(dmg_type: int, attacker: Dictionary, defender: Dictionary) -> float:
	var cap: float = float(defender.get("max_mitigation_cap", DEFAULT_MAX_MITIGATION))
	var mit := 0.0
	if dmg_type == DamageType.PHYSICAL:
		var eff_def: float = maxf(0.0, float(defender.get("def", 0.0)) * (1.0 - clampf(float(attacker.get("armor_pen", 0.0)), 0.0, 1.0)))
		mit = eff_def / (eff_def + DEFENSE_CONSTANT)
	elif dmg_type == DamageType.MAGIC:
		var eff_mr: float = maxf(0.0, float(defender.get("magic_resist", 0.0)))
		mit = eff_mr / (eff_mr + DEFENSE_CONSTANT)
	return clampf(mit, 0.0, cap)
