extends SceneTree
## Capture d'écran de vérification (besoin d'un écran : xvfb-run -a sur le serveur) :
## godot --path . --audio-driver Dummy -s tools/screenshot.gd -- <scène> <fichier.png> [appels...]
## Appels optionnels, faits dans l'ordre sur la scène : "methode", "methode:arg1:arg2"
## ou "propriete.methode:..." (sur un objet tenu par la scène). Nombres et true/false convertis.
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
		_call(call_text)
		await process_frame
	for i in FRAMES_TO_WAIT:
		await process_frame
	var path := ProjectSettings.globalize_path("res://" + output)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	# .gdignore : Godot n'importe pas les captures (sinon elles finiraient dans l'export)
	FileAccess.open(path.get_base_dir().path_join(".gdignore"), FileAccess.WRITE)
	var err := root.get_texture().get_image().save_png(path)
	print("Capture : %s (%s)" % [path, error_string(err)])
	quit(err)


func _call(call_text: String) -> void:
	var parts := call_text.split(":")
	var target: Object = current_scene
	var method := parts[0]
	if "." in method:
		target = current_scene.get(method.get_slice(".", 0))
		method = method.get_slice(".", 1)
	var call_args: Array = []
	for arg in parts.slice(1):
		if arg == "true" or arg == "false":
			call_args.append(arg == "true")
		elif arg.is_valid_float():
			call_args.append(arg.to_float())
		else:
			call_args.append(arg)
	target.callv(method, call_args)
