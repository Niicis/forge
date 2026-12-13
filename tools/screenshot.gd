extends SceneTree
## Capture d'écran de vérification (besoin d'un écran, pas --headless) :
## godot --path . -s tools/screenshot.gd -- res://scenes/menu/main_menu.tscn screenshots/menu.png

const FRAMES_TO_WAIT := 10


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/menu/main_menu.tscn"
	var output: String = args[1] if args.size() > 1 else "screenshots/capture.png"
	change_scene_to_file(scene_path)
	for i in FRAMES_TO_WAIT:
		await process_frame
	var path := ProjectSettings.globalize_path("res://" + output)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := root.get_texture().get_image().save_png(path)
	print("Capture : %s (%s)" % [path, error_string(err)])
	quit(err)
