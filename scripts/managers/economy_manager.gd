extends Node
## Manages gold, income, and expenses.

var gold: int = Constants.STARTING_GOLD
var daily_budget: int = Constants.BASE_CITY_BUDGET
var last_day_income: int = 0
var last_day_expenses: int = 0

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	EventBus.crime_resolved.connect(_on_crime_resolved)

func add_gold(amount: int, reason: String = "") -> void:
	gold += amount
	EventBus.gold_changed.emit(gold, amount)
	if reason != "":
		print("[Economy] +%d gold (%s). Total: %d" % [amount, reason, gold])

func spend_gold(amount: int, reason: String = "") -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(gold, -amount)
	if reason != "":
		print("[Economy] -%d gold (%s). Total: %d" % [amount, reason, gold])
	return true

func can_afford(amount: int) -> bool:
	return gold >= amount

func _on_day_started(_day: int) -> void:
	_process_payday()

func _process_payday() -> void:
	# Income: city budget
	var mult = EventManager.get_economy_multiplier()
	var faction_mult = FactionManager.get_budget_modifier()
	last_day_income = int(daily_budget * mult * faction_mult)
	add_gold(last_day_income, "city budget")

	# Expenses: guard wages
	var total_wages: int = 0
	for guard: GuardData in GuardManager.get_alive_guards():
		total_wages += guard.daily_wage
	last_day_expenses = total_wages

	if total_wages > 0:
		if not spend_gold(total_wages, "wages"):
			# Can't pay wages — morale hit
			print("[Economy] WARNING: Can't afford wages (%d)! Morale will drop." % total_wages)
			_apply_wage_penalty()

	EventBus.payday_processed.emit(total_wages)

func _apply_wage_penalty() -> void:
	for guard: GuardData in GuardManager.get_alive_guards():
		guard.morale = maxf(guard.morale - 10.0, 0.0)

func _on_crime_resolved(crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		var reward := roundi(float(crime.reward_gold) * result.get_reward_multiplier())
		add_gold(reward, "crime reward")
		if result.gold_looted > 0:
			add_gold(roundi(float(result.gold_looted) * result.get_reward_multiplier()), "loot")

func get_daily_balance() -> int:
	return last_day_income - last_day_expenses

func serialize_all() -> Dictionary:
	return {
		"gold": gold, "daily_budget": daily_budget,
		"last_day_income": last_day_income, "last_day_expenses": last_day_expenses,
	}

func deserialize_all(data: Dictionary) -> void:
	gold = data.get("gold", Constants.STARTING_GOLD)
	daily_budget = data.get("daily_budget", Constants.BASE_CITY_BUDGET)
	last_day_income = data.get("last_day_income", 0)
	last_day_expenses = data.get("last_day_expenses", 0)
