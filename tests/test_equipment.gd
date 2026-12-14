extends RefCounted
## Tests de l'équipement (GameState) : emplacements, armes 1 et 2, sauvegarde.

const GameStateScript := preload("res://autoload/game_state.gd")


func _item(slot: String, name: String = "Objet") -> Dictionary:
	return {"id": "x", "name": name, "type": "armor", "slot": slot, "stats": {"defense": 3}}


func _with_empty_equipment(check: Callable) -> String:
	var saved: Dictionary = GameState.equipment
	GameState.equipment = {}
	var result: String = check.call()
	GameState.equipment = saved
	return result


func test_item_goes_only_in_matching_slots() -> String:
	return _with_empty_equipment(func() -> String:
		var helmet := _item("head")
		GameState.equip(helmet, "chest")  # mauvais emplacement : refusé
		if GameState.is_equipped(helmet):
			return "casque porté sur le torse"
		GameState.equip(helmet, "head")
		return "" if GameState.slot_of(helmet) == "head" else "casque pas porté")


func test_weapon_moves_between_slot_1_and_2() -> String:
	return _with_empty_equipment(func() -> String:
		var sword := _item("weapon", "Épée")
		if GameState.slots_for(sword) != PackedStringArray(["weapon_1", "weapon_2"]):
			return "une arme doit aller en Arme 1 ou Arme 2"
		GameState.equip(sword, "weapon_1")
		GameState.equip(sword, "weapon_2")  # elle quitte l'arme 1
		if GameState.equipment.has("weapon_1") or GameState.slot_of(sword) != "weapon_2":
			return "l'arme est restée à deux endroits"
		GameState.swap_weapons()
		return "" if GameState.main_weapon() == sword else "échange raté")


## L'arme de rechange ne compte pas dans les stats.
func test_spare_weapon_does_not_count() -> String:
	return _with_empty_equipment(func() -> String:
		var spare := _item("weapon")
		spare.stats = {"attack": 50}
		GameState.equip(spare, "weapon_2")
		var attack: int = GameState.hero_stats().attack
		return "" if attack == int(GameState.base_stats().attack) else "rechange comptée")


## Sauvegarde puis rechargement (en passant par le texte JSON, comme le vrai fichier).
func test_save_round_trip() -> String:
	var source: Node = GameStateScript.new()
	source.inventory.add_material("iron_ore", 3)
	var sword := {
		"id": "iron_sword", "name": "Épée", "type": "weapon", "slot": "weapon",
		"quality": 1.1, "stats": {"attack": 7, "durability": 20}, "durability_left": 12,
	}
	source.inventory.items.append(sword)
	source.equip(sword, "weapon_2")
	var text := JSON.stringify(source.to_dict())
	source.free()
	var loaded: Node = GameStateScript.new()
	var ok: bool = loaded.from_dict(JSON.parse_string(text))
	var items: Array[Dictionary] = loaded.inventory.items
	var worn: Dictionary = loaded.equipment.get("weapon_2", {})
	var ore: int = loaded.inventory.count("iron_ore")
	loaded.free()
	if not ok or items.size() != 1 or ore != 3:
		return "inventaire mal relu"
	if not is_same(worn, items[0]):
		return "l'épée n'est plus portée en arme 2"
	if typeof(items[0].stats.attack) != TYPE_INT or items[0].durability_left != 12:
		return "stats ou usure pas redevenues entières"
	return ""


## XP et niveaux : passage de niveau, reste d'XP, arrêt au niveau maximum.
func test_progress_levels() -> String:
	var track := {"xp_base": 10, "xp_growth": 2.0, "max_level": 3}
	var result := Progress.add(track, 1, 5, 20)  # 25 XP : 10 pour le niv. 2, 15 sur 20
	if result != [2, 15]:
		return "niveau 1 + 25 XP : %s au lieu de [2, 15]" % [result]
	result = Progress.add(track, 2, 15, 500)
	return "" if result == [3, 0] else "niveau max : %s" % [result]
