extends RefCounted
## Expédition de bout en bout dans la vraie scène du donjon, avec un héros très bien équipé.

const DUNGEON_SCENE := preload("res://scenes/dungeon/dungeon.tscn")


func _legend() -> Dictionary:
	return {
		"id": "iron_sword", "name": "Lame d'essai", "type": "weapon", "slot": "weapon",
		"quality": 1.0, "stats": {"attack": 500, "attack_speed": 100, "durability": 999},
		"durability_left": 999,
	}


func test_full_run_to_the_boss_banks_loot() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	GameState.equipment = {"weapon": _legend()}
	GameState.current_dungeon = "old_mine"
	var steel_before := GameState.inventory.count("steel_ingot")
	var dungeon: Node = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)
	var spell_text: String = dungeon.get_node("%Spell1").text
	var rooms: int = dungeon.total_rooms()
	for i in rooms:
		dungeon.attack()  # un seul coup suffit avec 500 d'attaque
		if not dungeon.combat.hero_won():
			return "salle %d non gagnée" % dungeon.room
		if i < rooms - 1:
			if not dungeon.get_node("%AfterRoom").visible:
				return "choix Continuer/Rentrer absent après la salle %d" % dungeon.room
			dungeon.next_room()
	var end_visible: bool = dungeon.get_node("%EndButton").visible
	var boss_name: String = dungeon.combat.monster.name
	dungeon.bank_loot()
	dungeon.free()
	GameState.equipment = saved_equipment
	if spell_text != "Taille puissante":
		return "sorts de l'épée absents (%s)" % spell_text
	if not end_visible or boss_name != "Golem ancien":
		return "fin de donjon inattendue (boss : %s)" % boss_name
	# Le boss donne toujours 2 à 3 lingots d'acier (chance 1).
	return "" if GameState.inventory.count("steel_ingot") >= steel_before + 2 else "butin non rangé"


## Sans rien faire, le héros à 1 PV tombe au premier coup du monstre et perd le butin.
func test_death_loses_run_loot() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	GameState.equipment = {}
	GameState.current_dungeon = "old_mine"
	var dungeon: Node = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)
	dungeon.run_loot = {"steel_ingot": 5}
	var steel_before := GameState.inventory.count("steel_ingot")
	dungeon.combat.hero_hp = 1
	var steps := 0
	while not dungeon.combat.is_over() and steps < 400:
		dungeon._process(0.05)
		steps += 1
	dungeon.bank_loot()
	var lost: bool = dungeon.combat.is_over() and not dungeon.combat.hero_won()
	var end_visible: bool = dungeon.get_node("%EndButton").visible
	dungeon.free()
	GameState.equipment = saved_equipment
	if not lost or not end_visible:
		return "le héros à 1 PV sans réagir aurait dû perdre"
	if GameState.inventory.count("steel_ingot") != steel_before:
		return "butin gardé malgré la mort"
	return ""
