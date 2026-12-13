extends Node
## État de la partie en cours (inventaire). Démarre avec data/starting_inventory.json.

var inventory := Inventory.new()


func _ready() -> void:
	var start := Data.get_table("starting_inventory")
	for material_id: String in start:
		inventory.add_material(material_id, int(start[material_id].count))
