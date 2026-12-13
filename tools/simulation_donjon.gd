extends SceneTree
## Équilibrage : simule beaucoup d'expéditions dans un donjon avec différents équipements.
## godot --headless --path . -s tools/simulation_donjon.gd -- [donjon] [nombre]
## Joueur simulé : esquive `DODGE_RATE` des coups annoncés (roulade juste avant le coup),
## lance chaque sort dès qu'il est prêt, attaque dès qu'il peut,
## boit une potion entre deux salles sous 30 PV (3 potions), enchaîne jusqu'au boss.

const POTION_HEAL := 25
const STEP := 0.05
const DODGE_RATE := 0.5
const ROLL_BEFORE_HIT := 0.25
const SETS := {
	"Mains nues": [],
	"Dague en cuivre": [["copper_dagger", "copper_ore"]],
	"Épée en fer + casque": [["iron_sword", "iron_ore"], ["iron_helmet", "iron_ore"]],
	"Fer complet (épée, casque, bouclier, jambières)": [
		["iron_sword", "iron_ore"], ["iron_helmet", "iron_ore"], ["iron_shield", "iron_ore"],
		["iron_greaves", "iron_ore"],
	],
	"Épée en acier + casque + plastron": [
		["steel_sword", "steel_ingot"], ["iron_helmet", "iron_ore"],
		["silver_chestplate", "silver_ingot"],
	],
	"Lance + fer complet + cuir et soie": [
		["hunting_spear", "iron_ore"], ["iron_helmet", "iron_ore"], ["iron_shield", "iron_ore"],
		["iron_greaves", "iron_ore"], ["boar_hide_boots", "boar_hide"],
		["silk_bracers", "spider_silk"],
	],
	"Obsidienne + écailles + acier/argent": [
		["obsidian_blade", "obsidian"], ["iron_helmet", "iron_ore"],
		["drake_scale_shield", "iron_ore"], ["drake_scale_mail", "steel_ingot"],
		["iron_greaves", "iron_ore"], ["silk_bracers", "spider_silk"],
	],
}


var _data: Node  # l'autoload Data (son nom n'est pas connu d'un script lancé avec -s)


func _initialize() -> void:
	await process_frame
	_data = root.get_node("Data")
	var args := OS.get_cmdline_user_args()
	var dungeon_id: String = args[0] if args.size() > 0 else "old_mine"
	var runs: int = int(args[1]) if args.size() > 1 else 500
	var dungeon: Dictionary = _data.get_entry("dungeons", dungeon_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for set_name: String in SETS:
		var wins := 0
		var rooms_total := 0
		for i in runs:
			var reached := _run(dungeon, _forge_set(SETS[set_name]), rng)
			rooms_total += reached
			if reached > int(dungeon.rooms) + 1:
				wins += 1
		print("%-36s boss battu %3d %%   salle atteinte en moyenne %.1f (boss = %d)" % [
			set_name, 100 * wins / runs, float(rooms_total) / runs, int(dungeon.rooms) + 1
		])
	quit()


## Objets forgés en qualité ×1 avec le métal de leur recette.
func _forge_set(pieces: Array) -> Array:
	var items: Array = []
	for piece: Array in pieces:
		var recipe: Dictionary = _data.get_entry("recipes", piece[0])
		var inventory := Inventory.new()
		for material_id: String in recipe.materials:
			inventory.add_material(material_id, 99)
		var metal: Dictionary = _data.get_entry("materials", recipe.metal)
		var mults := Craft.metal_multipliers(metal, _data.get_table("metal_properties"))
		items.append(Craft.craft(recipe, _data.get_entry("items", recipe.result), 1.0, inventory, mults))
	return items


## Renvoie le numéro de la salle atteinte (rooms + 2 = boss battu).
func _run(dungeon: Dictionary, equipment: Array, rng: RandomNumberGenerator) -> int:
	var base: Dictionary = _data.get_entry("hero", "base")
	var hp := int(Combat.total_stats(base, equipment).hp)
	var potions := 3
	for room in range(1, int(dungeon.rooms) + 2):
		var monster_id: String = dungeon.boss
		if room <= int(dungeon.rooms):
			monster_id = dungeon.monsters[rng.randi_range(0, dungeon.monsters.size() - 1)]
		var spells: Array = []
		if not equipment.is_empty() and equipment[0].type == "weapon":
			for spell_id: String in _data.get_entry("items", equipment[0].id).spells:
				spells.append(_data.get_entry("spells", spell_id))
		if hp < 30 and potions > 0:
			potions -= 1
			hp = mini(hp + POTION_HEAL, int(Combat.total_stats(base, equipment).hp))
		var combat := Combat.new(
			base, equipment, hp, _data.get_entry("monsters", monster_id), rng, spells
		)
		var will_dodge := rng.randf() < DODGE_RATE
		while not combat.is_over():
			_play(combat, will_dodge)
			var before := combat.monster_state
			combat.update(STEP)
			if before != combat.monster_state and combat.monster_state == Combat.MonsterState.WINDUP:
				will_dodge = rng.randf() < DODGE_RATE
		hp = combat.hero_hp
		if not combat.hero_won():
			return room
	return int(dungeon.rooms) + 2


func _play(combat: Combat, will_dodge: bool) -> void:
	var windup := combat.monster_state == Combat.MonsterState.WINDUP
	if windup and will_dodge and combat.state_time < ROLL_BEFORE_HIT and combat.guard_time <= 0.0:
		combat.roll()
		return
	for slot in combat.spells.size():
		if combat.can_cast(slot):
			combat.cast(slot)
			return
	combat.attack()
