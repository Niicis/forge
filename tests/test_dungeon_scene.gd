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
	GameState.equipment = {"weapon_1": _legend()}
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


## Après une victoire, Continuer / Rentrer restent bloqués un instant (doigt encore sur ATTAQUE).
func test_end_buttons_wait_after_a_fight() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	GameState.equipment = {"weapon_1": _legend()}
	GameState.current_dungeon = "old_mine"
	var dungeon: Node = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)
	dungeon.attack()
	var locked: bool = dungeon.get_node("%HomeButton").disabled
	dungeon._process(1.1)
	var unlocked: bool = not dungeon.get_node("%HomeButton").disabled
	dungeon.free()
	GameState.equipment = saved_equipment
	if not locked:
		return "Rentrer touchable tout de suite après la victoire"
	return "" if unlocked else "Rentrer toujours bloqué après l'attente"


## Le sac met le combat en pause ; l'arme 2 prend la place de l'arme 1 (et ses sorts).
func test_bag_pauses_and_swap_changes_spells() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	var dagger := _legend().merged({"id": "copper_dagger", "name": "Dague d'essai"}, true)
	GameState.equipment = {"weapon_1": _legend(), "weapon_2": dagger}
	GameState.current_dungeon = "old_mine"
	var dungeon: Node = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)
	dungeon.open_bag()
	var state_time: float = dungeon.combat.state_time
	dungeon._process(0.5)
	var paused: bool = dungeon.combat.state_time == state_time
	dungeon.close_bag()
	dungeon.swap_weapon()
	var spell: String = dungeon.combat.spells[0].name
	var held: String = GameState.main_weapon().name
	dungeon.free()
	GameState.equipment = saved_equipment
	if not paused:
		return "le combat continue sac ouvert"
	if held != "Dague d'essai" or spell != "Estoc éclair":
		return "échange raté : %s, sort %s" % [held, spell]
	return ""
