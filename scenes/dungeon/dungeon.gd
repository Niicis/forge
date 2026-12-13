extends Control
## Expédition dans un donjon : `rooms` combats contre des monstres tirés au hasard, puis le boss.
## Les PV ne remontent pas entre les salles. Après chaque victoire : continuer ou rentrer avec
## le butin. Mort = butin de l'expédition perdu (l'usure et les potions bues restent).

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const LOG_LINES := 5

var dungeon: Dictionary
var room := 0
var combat: Combat
var run_loot := {}
var hero_hp: int
var _looted := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if GameState.current_dungeon.is_empty():  # scène lancée seule (éditeur, captures)
		GameState.current_dungeon = Data.get_table("dungeons").keys()[0]
	dungeon = Data.get_entry("dungeons", GameState.current_dungeon)
	hero_hp = int(GameState.hero_stats().hp)
	%AttackButton.pressed.connect(attack)
	%DefendButton.pressed.connect(defend)
	%PotionButton.pressed.connect(drink_potion)
	%ContinueButton.pressed.connect(next_room)
	%HomeButton.pressed.connect(go_home)
	%EndButton.pressed.connect(go_home)
	next_room()


func total_rooms() -> int:
	return int(dungeon.rooms) + 1  # la dernière salle est celle du boss


func next_room() -> void:
	room += 1
	_looted = false
	var monster_id: String = dungeon.boss
	if room < total_rooms():
		monster_id = dungeon.monsters[_rng.randi_range(0, dungeon.monsters.size() - 1)]
	var base := Data.get_entry("hero", "base")
	combat = Combat.new(
		base, GameState.equipment.values(), hero_hp, Data.get_entry("monsters", monster_id), _rng
	)
	_after_action()


func attack() -> void:
	combat.attack()
	_after_action()


func defend() -> void:
	combat.defend()
	_after_action()


func drink_potion() -> void:
	var potion_id := _owned_potion()
	if potion_id.is_empty():
		return
	GameState.inventory.add_material(potion_id, -1)
	var potion := Data.get_entry("consumables", potion_id)
	combat.heal(int(potion.heal), potion.name)
	_after_action()


## Rentre à la forge : le butin de l'expédition va dans l'inventaire (sauf si on est mort).
func go_home() -> void:
	bank_loot()
	get_tree().change_scene_to_file(MENU_SCENE)


func bank_loot() -> void:
	if hero_hp > 0:
		for id: String in run_loot:
			GameState.inventory.add_material(id, run_loot[id])
	run_loot.clear()


func _after_action() -> void:
	hero_hp = combat.hero_hp
	if combat.is_over() and combat.hero_won() and not _looted:
		_looted = true
		var drops := Loot.roll(combat.monster.loot, _rng)
		Loot.merge(run_loot, drops)
		combat.messages.append("Butin : " + Loot.describe(drops))
	if combat.is_over() and not combat.hero_won():
		run_loot.clear()
		combat.messages.append("Tu rentres à la forge, les mains vides.")
	_refresh()


func _owned_potion() -> String:
	for potion_id: String in Data.get_table("consumables"):
		if GameState.inventory.count(potion_id) > 0:
			return potion_id
	return ""


func _refresh() -> void:
	var boss_room := room == total_rooms()
	%TitleLabel.text = "%s — %s" % [
		dungeon.name, "Boss" if boss_room else "Salle %d/%d" % [room, int(dungeon.rooms)]
	]
	var monster := combat.monster
	%MonsterLabel.text = "%s  (Attaque %d · Défense %d · Vitesse %d)" % [
		monster.name, monster.attack, monster.defense, monster.attack_speed
	]
	%MonsterBar.max_value = monster.hp
	%MonsterBar.value = combat.monster_hp
	var stats := combat.hero_stats()
	%HeroLabel.text = "Toi : PV %d/%d · Attaque %d · Défense %d · Vitesse %d" % [
		combat.hero_hp, stats.hp, stats.attack, stats.defense, stats.attack_speed
	]
	%HeroBar.max_value = stats.hp
	%HeroBar.value = combat.hero_hp
	%GearLabel.text = _gear_text()
	var log_start := maxi(0, combat.messages.size() - LOG_LINES)
	%LogLabel.text = "\n".join(combat.messages.slice(log_start))
	%LootLabel.text = "Butin de l'expédition : " + Loot.describe(run_loot)
	var potions := GameState.inventory.count(_owned_potion()) if _owned_potion() != "" else 0
	%PotionButton.text = "Potion (%d)" % potions
	%PotionButton.disabled = potions == 0
	var won := combat.is_over() and combat.hero_won()
	%Actions.visible = not combat.is_over()
	%AfterRoom.visible = won and not boss_room
	%EndButton.visible = combat.is_over() and (boss_room or not won)
	%EndButton.text = "Victoire ! Rentrer avec le butin" if won else "Retour à la forge"


func _gear_text() -> String:
	var parts: PackedStringArray = []
	for item: Dictionary in GameState.equipment.values():
		if item.has("durability_left"):
			parts.append("%s %d/%d" % [item.name, item.durability_left, item.stats.durability])
	return "Usure : " + (", ".join(parts) if not parts.is_empty() else "rien d'équipé")
