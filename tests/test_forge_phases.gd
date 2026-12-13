extends RefCounted
## Tests des trois phases du mini-jeu, avec les vrais réglages de data/forge_phases.json.
## On fait avancer le temps à la main en appelant _process().

const STEP := 0.05


func _run(phase: ForgePhase, max_time: float, each_step: Callable = func() -> void: pass) -> float:
	var result: Array[float] = []
	phase.done.connect(func(score: float) -> void: result.append(score))
	var time := 0.0
	while result.is_empty() and time < max_time:
		each_step.call()
		phase._process(STEP)
		time += STEP
	phase.free()
	return result[0] if not result.is_empty() else -1.0


func _params(phase_id: String) -> Dictionary:
	return Data.get_entry("forge_phases", phase_id)


func test_heat_well_controlled_scores_full() -> String:
	var phase := HeatPhase.new(_params("heat"))
	# Souffle seulement sous la cible : la chaleur reste dans la zone.
	var score := _run(phase, 60.0, func() -> void: phase.holding = phase.heat < phase.params.target)
	return "" if score == 1.0 else "score %s au lieu de 1" % score


func test_heat_never_blowing_scores_zero() -> String:
	var score := _run(HeatPhase.new(_params("heat")), 60.0)
	return "" if score == 0.0 else "score %s au lieu de 0" % score


func test_heat_always_blowing_overheats() -> String:
	var phase := HeatPhase.new(_params("heat"))
	var score := _run(phase, 60.0, func() -> void: phase.holding = true)
	return "" if score < 0.5 else "garder le doigt appuyé ne devrait pas réussir (%s)" % score


func test_hammer_quick_taps_score_high() -> String:
	var phase := HammerPhase.new(_params("hammer"))
	phase.size = Vector2(500, 300)
	var score := _run(phase, 60.0, func() -> void: phase.tap(phase.spot * phase.size))
	return "" if score > 0.9 else "score %s, plus de 0.9 attendu" % score


func test_hammer_tap_outside_spot_is_ignored() -> String:
	var phase := HammerPhase.new(_params("hammer"))
	phase.size = Vector2(500, 300)
	phase.tap(phase.spot * phase.size + Vector2(200, 0))
	var hits := phase.hits_done
	phase.free()
	return "" if hits == 0 else "un toucher à côté a compté"


func test_hammer_no_taps_scores_zero() -> String:
	var phase := HammerPhase.new(_params("hammer"))
	phase.size = Vector2(500, 300)
	var score := _run(phase, 60.0)
	return "" if score == 0.0 else "score %s au lieu de 0" % score


func test_quench_at_target_scores_full() -> String:
	var phase := QuenchPhase.new(_params("quench"))
	phase.heat = phase.params.target
	var result: Array[float] = []
	phase.done.connect(func(score: float) -> void: result.append(score))
	phase.plunge()
	phase.free()
	return "" if result == [1.0] else "score %s au lieu de 1" % [result]


func test_quench_too_late_scores_zero() -> String:
	var score := _run(QuenchPhase.new(_params("quench")), 60.0)
	return "" if score == 0.0 else "score %s au lieu de 0" % score


func test_metal_color_gets_brighter_when_hot() -> String:
	var cold := ForgePhase.metal_color(0.0)
	var hot := ForgePhase.metal_color(1.0)
	return "" if hot.get_luminance() > cold.get_luminance() else "le chaud devrait être plus clair"
