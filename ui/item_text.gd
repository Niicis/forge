class_name ItemText
extends RefCounted
## Textes affichés pour un objet forgé.


## Icône d'un objet forgé (lue dans data/items.json d'après son id), null si inconnue.
static func icon(item: Dictionary) -> Texture2D:
	var path: String = Data.get_entry("items", item.get("id", "")).get("icon", "")
	return load(path) if path != "" else null


## Ex. : "Épée en fer  (qualité ×1.23)  Attaque 12  Vitesse 10  Résistance 18/24"
static func describe(item: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in item.stats:
		var stat_name: String = Data.get_entry("stats", stat).get("name", stat)
		if stat == "durability" and item.has("durability_left"):
			parts.append("%s %d/%d" % [stat_name, item.durability_left, item.stats[stat]])
		else:
			parts.append("%s %d" % [stat_name, item.stats[stat]])
	var text := "%s  (qualité ×%.2f)  %s" % [item.name, item.quality, "  ".join(parts)]
	return text + ("  — BRISÉ" if Combat.is_broken(item) else "")


## Ex. : "PV 60 · Attaque 12 · Défense 5 · Vitesse 15"
static func hero_text(stats: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in stats:
		var stat_name: String = "PV" if stat == "hp" else Data.get_entry("stats", stat).get("name", stat)
		parts.append("%s %d" % [stat_name, stats[stat]])
	return " · ".join(parts)


## Ex. : "Lingot d'acier : Dureté 5 · Souplesse 2 · Densité 3"
static func metal_text(metal: Dictionary) -> String:
	var parts: PackedStringArray = []
	var levels: Dictionary = metal.get("properties", {})
	for prop: String in levels:
		parts.append("%s %d" % [Data.get_entry("metal_properties", prop).name, levels[prop]])
	return "%s : %s" % [metal.name, " · ".join(parts)]
