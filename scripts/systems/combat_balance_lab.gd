class_name CombatBalanceLab
extends RefCounted
## Deterministic batch metrics for tests and manual balance work. Never touches managers.

static func run_batch(snapshot: Dictionary, seed_start: int, sample_count: int = 128) -> Dictionary:
	var samples := clampi(sample_count, 1, 10_000)
	var metrics := {
		"samples": samples,
		"full_successes": 0,
		"partial_successes": 0,
		"failures": 0,
		"guard_injury_runs": 0,
		"guards_downed": 0,
		"criminals_caught": 0,
		"criminals_killed": 0,
		"criminals_escaped": 0,
		"civilian_harm_runs": 0,
	}
	for index in range(samples):
		var result := CombatSimulation.simulate(snapshot, seed_start + index * 104729, false)
		if result == null:
			metrics.failures += 1
			continue
		match result.objective_status:
			CombatResult.ObjectiveStatus.FULL:
				metrics.full_successes += 1
			CombatResult.ObjectiveStatus.PARTIAL:
				metrics.partial_successes += 1
			_:
				metrics.failures += 1
		if result.guards_injured > 0:
			metrics.guard_injury_runs += 1
		metrics.guards_downed += result.guards_injured
		metrics.criminals_caught += result.criminals_caught
		metrics.criminals_killed += result.criminals_killed
		metrics.criminals_escaped += result.criminals_escaped
		if result.civilians_injured > 0 or result.civilians_killed > 0:
			metrics.civilian_harm_runs += 1
	return metrics

static func success_rate(metrics: Dictionary) -> float:
	var samples := maxi(1, int(metrics.get("samples", 1)))
	return float(
		int(metrics.get("full_successes", 0))
		+ int(metrics.get("partial_successes", 0))
	) / float(samples)

static func full_success_rate(metrics: Dictionary) -> float:
	return float(metrics.get("full_successes", 0)) / float(maxi(1, int(metrics.get("samples", 1))))

static func run_force_policy_comparison(
	snapshot: Dictionary,
	seed_start: int,
	sample_count: int = 128
) -> Dictionary:
	var comparison := {}
	for policy in [
		CombatEncounter.ForcePolicy.ARREST_FIRST,
		CombatEncounter.ForcePolicy.PROPORTIONAL,
		CombatEncounter.ForcePolicy.LETHAL,
	]:
		var policy_snapshot := snapshot.duplicate(true)
		policy_snapshot["force_policy"] = policy
		comparison[policy] = run_batch(policy_snapshot, seed_start, sample_count)
	return comparison
