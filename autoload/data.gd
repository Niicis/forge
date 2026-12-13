extends Node
## Charge tout le contenu du jeu depuis data/*.json.
## Chaque fichier est un objet { "id": { ...champs... } } ; la table porte le nom du fichier.

const DATA_DIR := "res://data/"

## Champs obligatoires de chaque entrée, par table. Une table absente d'ici n'est pas vérifiée.
const REQUIRED_FIELDS := {
	"materials": ["name", "rarity"],
	"items": ["name", "type", "slot", "stats"],
	"recipes": ["result", "metal", "materials", "forge_level"],
	"metal_properties": ["name", "stat_bonus"],
	"stats": ["name"],
	"starting_inventory": ["count"],
	"forge_phases": ["type", "name", "hint"],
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
