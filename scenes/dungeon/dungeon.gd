extends Control
## Expédition dans un donjon : `rooms` duels contre des monstres tirés au hasard, puis le boss.
## Duel en temps réel (Combat) : bouton ATTAQUE, bouton Roulade, et les 3 sorts de l'arme portée.
## Les PV ne remontent pas entre les salles. Après chaque victoire : continuer, boire une
## potion ou rentrer avec le butin.
## Mort = butin de l'expédition perdu (l'usure et les potions bues restent).

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const INVENTORY_SCENE := preload("res://scenes/inventory/inventory.tscn")
const LOG_LINES := 2
## Après un combat, les boutons Continuer / Rentrer attendent un peu : sinon un doigt qui
## tapait encore sur ATTAQUE les touche sans le vouloir.
const END_LOCK := 1.0

var dungeon: Dictionary
var room := 0
var combat: Combat
var run_loot := {}
var hero_hp: int
var _looted := false
var _end_lock := 0.0
var _bag: Node = null  ## inventaire ouvert pendant le donjon (le combat est en pause)
var _rng := RandomNumberGenerator.new()
@onready var _spell_buttons: Array[Button] = [%Spell1, %Spell2, %Spell3]


func _ready() -> void:
	_rng.randomize()
	if GameState.current_dungeon.is_empty():  # scène lancée seule (éditeur, captures)
		GameState.current_dungeon = Data.get_table("dungeons").keys()[0]
	dungeon = Data.get_entry("dungeons", GameState.current_dungeon)
	%Backdrop.texture = load(dungeon.background)
	hero_hp = int(GameState.hero_stats().hp)
	%AttackButton.pressed.connect(attack)
	%RollButton.pressed.connect(roll)
	%SwapButton.pressed.connect(swap_weapon)
	%BagButton.pressed.connect(open_bag)
	for i in _spell_buttons.size():
		_spell_buttons[i].pressed.connect(cast.bind(i))
	%PotionButton.pressed.connect(drink_potion)
	%ContinueButton.pressed.connect(next_room)
	%HomeButton.pressed.connect(go_home)
	%EndButton.pressed.connect(go_home)
	next_room()


func _process(delta: float) -> void:
	if _bag != null:
		return  # sac ouvert : tout attend
	if _end_lock > 0.0:
		_end_lock = maxf(0.0, _end_lock - delta)
		_refresh()
	if not combat.is_over():
		combat.update(delta)
		_after_action()


func total_rooms() -> int:
	return int(dungeon.rooms) + 1  # la dernière salle est celle du boss


func next_room() -> void:
	room += 1
	_looted = false
	var monster_id: String = dungeon.boss
	if room < total_rooms():
		monster_id = dungeon.monsters[_rng.randi_range(0, dungeon.monsters.size() - 1)]
	combat = Combat.new(
		GameState.base_stats(), GameState.worn_items(), hero_hp,
		Data.get_entry("monsters", monster_id), _rng, weapon_spells()
	)
	%DuelView.combat = combat
	_after_action()


## Les 3 sorts de l'arme portée (rien sans arme, ou si elle est brisée).
static func weapon_spells() -> Array:
	var weapon := GameState.main_weapon()
	if weapon.is_empty() or Combat.is_broken(weapon):
		return []
	var spells: Array = []
	for spell_id: String in Data.get_entry("items", weapon.id).get("spells", []):
		spells.append(Data.get_entry("spells", spell_id))
	return spells


func attack() -> void:
	combat.attack()
	_after_action()


## Prend l'arme 2 en main (l'arme 1 passe en rechange).
func swap_weapon() -> void:
	if not GameState.equipment.has("weapon_2"):
		return
	GameState.swap_weapons()
	_apply_gear()


func open_bag() -> void:
	_bag = INVENTORY_SCENE.instantiate()
	_bag.embedded = true
	_bag.closed.connect(close_bag)
	add_child(_bag)


func close_bag() -> void:
	_bag.queue_free()
	_bag = null
	_apply_gear()


## L'équipement a pu changer : le combat en cours suit (stats, sorts, image du héros).
func _apply_gear() -> void:
	combat.set_gear(GameState.worn_items(), weapon_spells())
	%DuelView.combat = combat
	_refresh()


func roll() -> void:
	combat.roll()
	_after_action()


func cast(slot: int) -> void:
	combat.cast(slot)
	_after_action()


## Entre deux salles seulement.
func drink_potion() -> void:
	var potion_id := _owned_potion()
	if potion_id.is_empty():
		return
	GameState.inventory.add_material(potion_id, -1)
	var potion := Data.get_entry("consumables", potion_id)
	var before := hero_hp
	hero_hp = mini(int(GameState.hero_stats().hp), hero_hp + int(potion.heal))
	combat.hero_hp = hero_hp
	combat.messages.append("%s : +%d PV." % [potion.name, hero_hp - before])
	_refresh()


## Rentre à la forge : le butin de l'expédition va dans l'inventaire (sauf si on est mort).
func go_home() -> void:
	bank_loot()
	GameState.save()
	get_tree().change_scene_to_file(MENU_SCENE)


func bank_loot() -> void:
	if hero_hp > 0:
		for id: String in run_loot:
			GameState.inventory.add_material(id, run_loot[id])
	run_loot.clear()


func _after_action() -> void:
	hero_hp = combat.hero_hp
	if combat.is_over() and not _looted:
		_looted = true
		_end_lock = END_LOCK
		if combat.hero_won():
			_gain_xp()
			var drops := Loot.roll(combat.monster.loot, _rng)
			Loot.merge(run_loot, drops)
			combat.messages.append("Butin : " + Loot.describe(drops))
		else:
			run_loot.clear()
			combat.messages.append("Tu rentres à la forge, les mains vides.")
	_refresh()


## XP du monstre vaincu ; un niveau gagné rend aussi les PV en plus.
func _gain_xp() -> void:
	var level_before := GameState.hero_level
	var hp_before := int(GameState.hero_stats().hp)
	combat.messages.append("+%d XP" % GameState.note_victory(combat.monster))
	if GameState.hero_level > level_before:
		hero_hp += int(GameState.hero_stats().hp) - hp_before
		combat.hero_hp = hero_hp
		combat.messages.append("Niveau %d !" % GameState.hero_level)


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
	%MonsterLabel.text = monster.name
	%MonsterBar.max_value = monster.hp
	%MonsterBar.value = combat.monster_hp
	var stats := combat.hero_stats()
	%HeroLabel.text = "Toi : PV %d/%d · Attaque %d · Défense %d · Vitesse %d" % [
		combat.hero_hp, stats.hp, stats.attack, stats.defense, stats.attack_speed
	]
	%HeroBar.max_value = stats.hp
	%HeroBar.value = combat.hero_hp
	var log_start := maxi(0, combat.messages.size() - LOG_LINES)
	%LogLabel.text = "\n".join(combat.messages.slice(log_start))
	%AttackButton.disabled = not combat.can_act()
	%RollButton.disabled = not combat.can_roll()
	for i in _spell_buttons.size():
		_refresh_spell(_spell_buttons[i], i)
	var potions := GameState.inventory.count(_owned_potion()) if _owned_potion() != "" else 0
	%PotionButton.text = "Boire une potion (%d)" % potions
	%PotionButton.disabled = potions == 0 or hero_hp >= int(stats.hp)
	var won := combat.is_over() and combat.hero_won()
	%Actions.visible = not combat.is_over()
	%AfterRoom.visible = won and not boss_room
	%EndButton.visible = combat.is_over() and (boss_room or not won)
	%EndButton.text = "Victoire ! Rentrer avec le butin" if won else "Retour à la forge"
	# Le bouton d'échange montre l'arme de rechange.
	var spare: Dictionary = GameState.equipment.get("weapon_2", {})
	%SwapButton.icon = null if spare.is_empty() else ItemText.icon(spare)
	%SwapButton.text = "Arme 2" if spare.is_empty() else ""
	%SwapButton.disabled = spare.is_empty() or not combat.can_act()
	var locked := _end_lock > 0.0
	for button: Button in [%ContinueButton, %HomeButton, %EndButton]:
		button.disabled = locked
	%PotionButton.disabled = %PotionButton.disabled or locked
	%LootLabel.text = "Butin : " + Loot.describe(run_loot)
	%GearLabel.text = _gear_text()


func _refresh_spell(button: Button, slot: int) -> void:
	if slot >= combat.spells.size():
		button.text = "—"
		button.disabled = true
		return
	var cooldown := combat.cooldowns[slot]
	button.text = combat.spells[slot].name
	if cooldown > 0.0:
		button.text += "\n%d s" % ceili(cooldown)
	button.disabled = not combat.can_cast(slot)


func _gear_text() -> String:
	var parts: PackedStringArray = []
	for item: Dictionary in GameState.equipment.values():
		if item.has("durability_left"):
			parts.append("%s %d/%d" % [item.name, item.durability_left, item.stats.durability])
	return "Usure : " + (", ".join(parts) if not parts.is_empty() else "rien d'équipé")
