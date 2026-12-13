class_name ItemText
extends RefCounted
## Textes affichés pour un objet forgé.


## Ex. : "Épée en fer  (qualité ×1.23)  Attaque 12  Vitesse 10  Résistance 24"
static func describe(item: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in item.stats:
		parts.append("%s %d" % [Data.get_entry("stats", stat).get("name", stat), item.stats[stat]])
	return "%s  (qualité ×%.2f)  %s" % [item.name, item.quality, "  ".join(parts)]


## Ex. : "Lingot d'acier : Dureté 5 · Souplesse 2 · Densité 3"
static func metal_text(metal: Dictionary) -> String:
	var parts: PackedStringArray = []
	var levels: Dictionary = metal.get("properties", {})
	for prop: String in levels:
		parts.append("%s %d" % [Data.get_entry("metal_properties", prop).name, levels[prop]])
	return "%s : %s" % [metal.name, " · ".join(parts)]
