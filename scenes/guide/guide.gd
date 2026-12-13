extends Control
## Guide des actions du jeu : une section par entrée de data/guide.json.

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const TITLE_COLOR := Color(1, 0.6, 0.2)


func _ready() -> void:
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	for entry: Dictionary in Data.get_table("guide").values():
		var title := Label.new()
		title.text = entry.title
		title.add_theme_color_override("font_color", TITLE_COLOR)
		title.add_theme_font_size_override("font_size", 22)
		%Sections.add_child(title)
		var text := Label.new()
		text.text = entry.text
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%Sections.add_child(text)
