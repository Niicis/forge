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
		button.custom_minimum_size.y = 72
		button.text = "%s\nNiveau conseillé %d · %d salles + boss" % [
			dungeon.name, dungeon.recommended_level, dungeon.rooms
		]
		button.pressed.connect(_enter.bind(dungeon_id))
		%DungeonList.add_child(button)


func _enter(dungeon_id: String) -> void:
	GameState.current_dungeon = dungeon_id
	get_tree().change_scene_to_file(DUNGEON_SCENE)
