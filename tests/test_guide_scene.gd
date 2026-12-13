extends RefCounted
## Le guide affiche un titre et un texte par entrée de data/guide.json.

const GUIDE_SCENE := preload("res://scenes/guide/guide.tscn")


func test_guide_shows_every_section() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var screen: Node = GUIDE_SCENE.instantiate()
	tree.root.add_child(screen)
	var shown: int = screen.get_node("%Sections").get_child_count()
	screen.free()
	var expected: int = Data.get_table("guide").size() * 2
	return "" if shown == expected and expected > 0 else "%d/%d libellés" % [shown, expected]
