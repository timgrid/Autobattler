extends Node

const HEAL_COST_PER_DAY = 3

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

# Use this to apply specific combat injuries from CombatResolver
func apply_injury(guard: GuardData, is_heavy: bool) -> void:
	if is_heavy:
		guard.status = GuardData.Status.INJURED_HEAVY
		guard.heal_days_remaining = 5
		guard.current_hp = int(guard.max_hp * 0.2)
	else:
		guard.status = GuardData.Status.INJURED_LIGHT
		guard.heal_days_remaining = 2
		guard.current_hp = int(guard.max_hp * 0.6)
		
	# Automatically remove from squad
	SquadManager.remove_guard_from_squad(guard.id)

func _on_day_started(_day: int) -> void:
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.status == GuardData.Status.INJURED_LIGHT or guard.status == GuardData.Status.INJURED_HEAVY:
			var heal_cost: int = int(HEAL_COST_PER_DAY * FactionManager.get_healing_cost_modifier())
			if heal_cost <= 0 or EconomyManager.can_afford(heal_cost):
				if heal_cost > 0:
					EconomyManager.spend_gold(heal_cost, "Лечение: %s" % guard.guard_name)
				guard.heal_days_remaining -= 1
				
				# Regain health gradually
				var heal_amount = max(1, guard.max_hp / max(1, guard.heal_days_remaining + 1))
				guard.current_hp = mini(guard.current_hp + heal_amount, guard.max_hp)
				
				if guard.heal_days_remaining <= 0:
					guard.status = GuardData.Status.HEALTHY
					guard.current_hp = guard.max_hp
					EventBus.notification_requested.emit("💊 %s выписан из лазарета!" % guard.guard_name, "success")
			else:
				EventBus.notification_requested.emit("⚠️ Не хватает золота на лечение %s" % guard.guard_name, "warning")
