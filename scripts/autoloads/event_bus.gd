extends Node
## Event Bus — central signal hub for all game systems.
## All managers communicate through this singleton.

# --- Time ---
signal hour_passed(hour: int)
signal day_started(day: int)
signal phase_changed(phase_name: String)  # "morning", "day", "evening", "night"

# --- Crimes ---
signal crime_occurred(crime: CrimeEvent)
signal crime_detected(crime: CrimeEvent, squad_id: int)
signal crime_resolved(crime: CrimeEvent, result: CombatResult)
signal crime_went_cold(crime: CrimeEvent)

# --- Guards ---
signal guard_hired(guard: GuardData)
signal guard_fired(guard: GuardData)
signal guard_injured(guard: GuardData)
signal guard_died(guard: GuardData)
signal guard_leveled_up(guard: GuardData)

# --- Squads ---
signal squad_formed(squad: SquadData)
signal squad_disbanded(squad: SquadData)
signal squad_dispatched(squad: SquadData)
signal squad_returned(squad: SquadData)
signal squad_engaged_combat(squad: SquadData, crime: CrimeEvent)

# --- Economy ---
signal gold_changed(new_amount: int, change: int)
signal payday_processed(total_wages: int)

# --- Reputation ---
signal reputation_changed(new_value: float, change: float)

# --- UI / Notifications ---
signal notification_requested(text: String, type: String)  # type: "info", "warning", "danger", "success"
signal panel_requested(panel_name: String, data: Variant)

# --- Game Flow ---
signal day_report_ready(report: Dictionary)
signal game_over(reason: String)
