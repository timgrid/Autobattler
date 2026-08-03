extends Button
## Drop target for guard tokens. Validation remains authoritative in CombatManager.

signal guard_dropped(guard_id: int, cell: Vector2i)

var combat_cell: Vector2i = Vector2i(-1, -1)
var deployment_enabled: bool = false

func configure(cell: Vector2i) -> void:
	combat_cell = cell

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return (
		deployment_enabled
		and not disabled
		and data is Dictionary
		and data.get("type") == &"combat_guard"
		and int(data.get("guard_id", -1)) >= 0
	)

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(Vector2.ZERO, data):
		return
	guard_dropped.emit(int(data.get("guard_id", -1)), combat_cell)
