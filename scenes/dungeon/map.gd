extends Control
## Carte : la liste des donjons (data/dungeons.json).

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon/dungeon.tscn"


func _ready() -> void:
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	%HeroLabel.text = "Toi : " + ItemText.hero_text(GameState.hero_stats())
	var dungeons := Data.get_table("dungeons")
	for dungeon_id: String in dungeons:
		var dungeon: Dictionary = dungeons[dungeon_id]
		var button := Button.new()
		button.custom_minimum_size.y = 96
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.icon = load(dungeon.background)
		button.add_theme_constant_override("icon_max_width", 60)
		button.text = "%s · niveau conseillé %d\n%d salles + boss\nOn y trouve : %s" % [
			dungeon.name, dungeon.recommended_level, dungeon.rooms, _loot_text(dungeon)
		]
		button.pressed.connect(_enter.bind(dungeon_id))
		%DungeonList.add_child(button)


## Les matériaux que lâchent les monstres de ce donjon (sans les potions).
func _loot_text(dungeon: Dictionary) -> String:
	var names: PackedStringArray = []
	for monster_id: String in dungeon.monsters + [dungeon.boss]:
		for entry: Dictionary in Data.get_entry("monsters", monster_id).loot:
			var item_name := Data.display_name(entry.item)
			if Data.get_table("materials").has(entry.item) and not item_name in names:
				names.append(item_name)
	return ", ".join(names)


func _enter(dungeon_id: String) -> void:
	GameState.current_dungeon = dungeon_id
	get_tree().change_scene_to_file(DUNGEON_SCENE)
