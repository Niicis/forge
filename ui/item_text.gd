class_name ItemText
extends RefCounted
## Textes affichés pour un objet forgé.


## Ex. : "Épée en fer  (qualité ×1.23)  Attaque 12"
static func describe(item: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in item.stats:
		parts.append("%s %d" % [Data.get_entry("stats", stat).get("name", stat), item.stats[stat]])
	return "%s  (qualité ×%.2f)  %s" % [item.name, item.quality, "  ".join(parts)]
