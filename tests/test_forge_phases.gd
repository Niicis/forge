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
	var params := Data.get_entry("forge_phases", phase_id).duplicate()
	params.shape_from = Data.get_entry("shapes", "ingot").points
	params.shape_to = Data.get_entry("shapes", "sword").points
	return params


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
	var score := _run(phase, 60.0, func() -> void: phase.tap(phase.spot_position()))
	return "" if score > 0.9 else "score %s, plus de 0.9 attendu" % score


func test_hammer_tap_outside_spot_is_ignored() -> String:
	var phase := HammerPhase.new(_params("hammer"))
	phase.size = Vector2(500, 300)
	phase.tap(phase.spot_position() + Vector2(200, 0))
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


## Le métal part du lingot et finit à la forme de l'épée ; les points chauds sont sur le métal.
func test_hammer_shapes_metal_into_the_weapon() -> String:
	var phase := HammerPhase.new(_params("hammer"))
	phase.size = Vector2(500, 500)
	var ingot := HammerPhase.resample(HammerPhase._to_points(_params("hammer").shape_from), 48)
	var sword := HammerPhase.resample(HammerPhase._to_points(_params("hammer").shape_to), 48)
	if phase.current_shape() != ingot:
		phase.free()
		return "le martelage doit commencer par le lingot"
	for i in int(phase.params.hits) - 1:
		if not Geometry2D.is_point_in_polygon(phase.spot, phase.current_shape()):
			phase.free()
			return "point chaud hors du métal au coup %d" % i
		phase.tap(phase.spot_position())
	phase.hits_done = int(phase.params.hits)  # tous les coups donnés
	var final := phase.current_shape()
	phase.free()
	for i in final.size():
		if not final[i].is_equal_approx(sword[i]):
			return "à la fin, le métal doit avoir la forme de l'épée"
	return ""


func test_resample_keeps_the_outline() -> String:
	var square := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var points := HammerPhase.resample(square, 8)
	if points.size() != 8 or points[2] != Vector2(1, 0) or points[5] != Vector2(0.5, 1):
		return "points inattendus : %s" % points
	return ""
