class_name Loot
extends RefCounted
## Butin d'un monstre : chaque ligne { item, chance (0 à 1), min, max } est tirée à part.


## Renvoie { id: nombre } des objets obtenus.
static func roll(table: Array, rng: RandomNumberGenerator) -> Dictionary:
	var drops := {}
	for entry: Dictionary in table:
		if rng.randf() < entry.chance:
			drops[entry.item] = drops.get(entry.item, 0) + rng.randi_range(int(entry.min), int(entry.max))
	return drops


## Ajoute `drops` dans `into` (même format).
static func merge(into: Dictionary, drops: Dictionary) -> void:
	for id: String in drops:
		into[id] = into.get(id, 0) + drops[id]


## Ex. : "2 Minerai de fer, 1 Lingot d'acier" (ou "rien").
static func describe(drops: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id: String in drops:
		parts.append("%d %s" % [drops[id], Data.display_name(id)])
	return ", ".join(parts) if not parts.is_empty() else "rien"
