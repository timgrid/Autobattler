extends Node
## Event Bus — central signal hub for all game systems.
## All managers communicate through this singleton.

# --- Time ---
@warning_ignore("unused_signal")
signal hour_passed(hour: int)
@warning_ignore("unused_signal")
signal day_started(day: int)
@warning_ignore("unused_signal")
signal phase_changed(phase_name: String)  # "morning", "day", "evening", "night"

# --- Crimes ---
@warning_ignore("unused_signal")
signal crime_occurred(crime: CrimeEvent)
@warning_ignore("unused_signal")
signal crime_detected(crime: CrimeEvent, squad_id: int)
@warning_ignore("unused_signal")
signal crime_resolved(crime: CrimeEvent, result: CombatResult)
@warning_ignore("unused_signal")
signal crime_went_cold(crime: CrimeEvent)

# --- Guards ---
@warning_ignore("unused_signal")
signal guard_hired(guard: GuardData)
@warning_ignore("unused_signal")
signal guard_fired(guard: GuardData)
@warning_ignore("unused_signal")
signal guard_injured(guard: GuardData)
@warning_ignore("unused_signal")
signal guard_died(guard: GuardData)
@warning_ignore("unused_signal")
signal guard_leveled_up(guard: GuardData)

# --- Squads ---
signal squad_formed(squad: SquadData)
signal squad_disbanded(squad: SquadData)
signal squad_dispatched(squad: SquadData)
signal squad_returned(squad: SquadData)
signal squad_engaged_combat(squad: SquadData, crime: CrimeEvent)

# --- Combat ---
signal combat_encounter_requested(encounter_id: int)
signal combat_resolved(encounter_id: int, result: CombatResult)
signal combat_replay_available(encounter_id: int)

# --- Economy ---
signal gold_changed(new_amount: int, change: int)
signal payday_processed(total_wages: int)

# --- Reputation ---
signal reputation_changed(new_value: float, change: float)

# --- UI / Notifications ---
signal notification_requested(text: String, type: String)  # type: "info", "warning", "danger", "success"
signal panel_requested(panel_name: String, data: Variant)

# --- Factions ---
signal faction_standing_changed(faction: FactionData, change: float)

# --- Dilemmas ---
signal dilemma_triggered(dilemma: Dictionary)
signal dilemma_resolved(dilemma_id: String, choice_index: int)

# --- Game Flow ---
signal new_game_requested
signal game_loaded(slot: int)
signal day_report_ready(report: Dictionary)
signal game_over(reason: String)
