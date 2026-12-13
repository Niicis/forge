extends RefCounted
## Tests des tables de butin (Loot).


func test_sure_and_impossible_drops() -> String:
	var rng := RandomNumberGenerator.new()
	var table := [
		{"item": "iron_ore", "chance": 1.0, "min": 2, "max": 3},
		{"item": "steel_ingot", "chance": 0.0, "min": 1, "max": 1},
	]
	for i in 50:
		var drops := Loot.roll(table, rng)
		if drops.has("steel_ingot"):
			return "chance 0 : ne doit jamais tomber"
		if not drops.has("iron_ore") or drops.iron_ore < 2 or drops.iron_ore > 3:
			return "chance 1 : 2 à 3 attendus, obtenu %s" % drops
	return ""


func test_chance_is_respected() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var table := [{"item": "wolf_fang", "chance": 0.3, "min": 1, "max": 1}]
	var dropped := 0
	for i in 2000:
		dropped += Loot.roll(table, rng).get("wolf_fang", 0)
	return "" if dropped > 500 and dropped < 700 else "%d sur 2000 pour 30 %% de chance" % dropped


func test_merge_adds_counts() -> String:
	var into := {"iron_ore": 1}
	Loot.merge(into, {"iron_ore": 2, "wolf_fang": 1})
	return "" if into == {"iron_ore": 3, "wolf_fang": 1} else "fusion : %s" % into
