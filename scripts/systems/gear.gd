class_name Gear
extends RefCounted
## Ce que donne l'équipement porté en plus des stats des objets : effets des objets
## (data/effects.json) et bonus de panoplie (data/sets.json, paliers de 2, 3, 4... pièces).
## Un objet brisé ne compte pas.


## L'autoload Data, trouvé à l'exécution : un script lancé par -s (simulation) ne connaît pas
## encore le nom `Data` quand il se compile.
static func db() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Data")


## Nombre de pièces portées par panoplie : { id de panoplie: nombre }.
static func set_counts(items: Array) -> Dictionary:
	var counts := {}
	for item: Dictionary in items:
		var set_id: String = db().get_entry("items", item.get("id", "")).get("set", "")
		if set_id != "" and not Combat.is_broken(item):
			counts[set_id] = counts.get(set_id, 0) + 1
	return counts


## Paliers atteints : liste de { "set": id, "pieces": palier, "stats": {...}, "effects": {...} }.
static func active_bonuses(items: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var counts := set_counts(items)
	for set_id: String in counts:
		var bonuses: Dictionary = db().get_entry("sets", set_id).get("bonuses", {})
		for pieces: String in bonuses:
			if counts[set_id] >= int(pieces):
				var bonus: Dictionary = bonuses[pieces].duplicate()
				bonus.set = set_id
				bonus.pieces = int(pieces)
				result.append(bonus)
	return result


## Stats données par les effets « stat » des objets et par les panoplies.
static func bonus_stats(items: Array) -> Dictionary:
	var stats := {}
	for item: Dictionary in items:
		if Combat.is_broken(item):
			continue
		for effect: Dictionary in item.get("effects", []):
			var entry: Dictionary = db().get_entry("effects", effect.id)
			if entry.get("type") == "stat":
				stats[entry.stat] = stats.get(entry.stat, 0) + int(effect.value)
	for bonus in active_bonuses(items):
		var set_stats: Dictionary = bonus.get("stats", {})
		for stat: String in set_stats:
			stats[stat] = stats.get(stat, 0) + int(set_stats[stat])
	return stats


## Total de chaque effet « proc » (Feu, Vol de vie...) : { id d'effet: valeur en % }.
static func proc_totals(items: Array) -> Dictionary:
	var totals := {}
	for item: Dictionary in items:
		if Combat.is_broken(item):
			continue
		for effect: Dictionary in item.get("effects", []):
			if db().get_entry("effects", effect.id).get("type") == "proc":
				totals[effect.id] = totals.get(effect.id, 0) + int(effect.value)
	for bonus in active_bonuses(items):
		var set_effects: Dictionary = bonus.get("effects", {})
		for effect_id: String in set_effects:
			totals[effect_id] = totals.get(effect_id, 0) + int(set_effects[effect_id])
	return totals
