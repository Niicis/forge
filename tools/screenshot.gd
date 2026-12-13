extends SceneTree
## Capture d'écran de vérification (besoin d'un écran : xvfb-run -a sur le serveur) :
## godot --path . --audio-driver Dummy -s tools/screenshot.gd -- <scène> <fichier.png> [appels...]
## Appels optionnels, faits dans l'ordre sur la scène : "methode" ou "methode:argument".
## Ex. : ... -- res://scenes/forge/forge.tscn screenshots/forge.png start_recipe:iron_sword

const FRAMES_TO_WAIT := 20


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/menu/main_menu.tscn"
	var output: String = args[1] if args.size() > 1 else "screenshots/capture.png"
	change_scene_to_file(scene_path)
	await process_frame
	await process_frame
	for call_text in args.slice(2):
		var parts := call_text.split(":")
		current_scene.callv(parts[0], parts.slice(1))
		await process_frame
	for i in FRAMES_TO_WAIT:
		await process_frame
	var path := ProjectSettings.globalize_path("res://" + output)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := root.get_texture().get_image().save_png(path)
	print("Capture : %s (%s)" % [path, error_string(err)])
	quit(err)
