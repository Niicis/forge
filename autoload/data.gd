extends Node
## Charge tout le contenu du jeu depuis data/*.json.
## Chaque fichier est un objet { "id": { ...champs... } } ; la table porte le nom du fichier.

const DATA_DIR := "res://data/"

## Champs obligatoires de chaque entrée, par table. Une table absente d'ici n'est pas vérifiée.
const REQUIRED_FIELDS := {
	"materials": ["name", "rarity", "icon"],
	"items": ["name", "type", "slot", "stats", "shape", "icon"],
	"slots": ["name", "accepts", "x", "y"],
	"shapes": ["points"],
	"spells": ["name", "type", "cooldown"],
	"recipes": ["result", "metal", "materials", "forge_level"],
	"metal_properties": ["name", "stat_bonus"],
	"hero": ["hp", "attack", "defense", "attack_speed"],
	"consumables": ["name", "heal", "icon"],
	"monsters": ["name", "sprite", "hp", "attack", "defense", "attack_speed", "loot", "xp"],
	"sprites": ["path"],
	"dungeons": ["name", "monsters", "boss", "rooms", "recommended_level", "background"],
	"stats": ["name"],
	"starting_inventory": ["count"],
	"forge_phases": ["type", "name", "hint"],
	"guide": ["title", "text"],
	"ranks": ["name", "color", "stat_mult", "effects"],
	"effects": ["name", "type", "types", "min", "max"],
	"sets": ["name", "bonuses"],
	"progression": ["name", "xp_base", "xp_growth", "max_level"],
}

var tables: Dictionary = {}
var errors: PackedStringArray = []


func _ready() -> void:
	load_all()


## Recharge toutes les tables de `dir`.
## Renvoie false si une erreur a été trouvée (détail dans `errors`).
func load_all(dir: String = DATA_DIR) -> bool:
	tables.clear()
	errors.clear()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "json":
			_load_table(dir, file)
	for table: String in REQUIRED_FIELDS:
		if not tables.has(table):
			_fail("fichier manquant : %s.json" % table)
	return errors.is_empty()


func get_table(table: String) -> Dictionary:
	return tables.get(table, {})


func get_entry(table: String, id: String) -> Dictionary:
	return get_table(table).get(id, {})


## Nom affiché d'un objet qui s'empile dans l'inventaire (matériau ou consommable).
func display_name(id: String) -> String:
	return stack_entry(id).get("name", id)


## Entrée d'un matériau ou d'une potion (ce qui s'empile dans l'inventaire), {} sinon.
func stack_entry(id: String) -> Dictionary:
	for table: String in ["materials", "consumables"]:
		if get_table(table).has(id):
			return get_table(table)[id]
	return {}


func _load_table(dir: String, file: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + file))
	if not parsed is Dictionary:
		_fail("%s : JSON invalide, ou ce n'est pas un objet { id: {...} }" % file)
		return
	var table := file.get_basename()
	for id: String in parsed:
		var entry: Variant = parsed[id]
		if not entry is Dictionary:
			_fail("%s : l'entrée '%s' n'est pas un objet" % [file, id])
			continue
		for field: String in REQUIRED_FIELDS.get(table, []):
			if not entry.has(field):
				_fail("%s : l'entrée '%s' n'a pas le champ obligatoire '%s'" % [file, id, field])
	tables[table] = parsed


func _fail(message: String) -> void:
	errors.append(message)
	push_error("Data : " + message)
