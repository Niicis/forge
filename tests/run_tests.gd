extends SceneTree
## Mini-lanceur de tests, sans bibliothèque : godot --headless --path . -s tests/run_tests.gd
## Chaque fichier tests/test_*.gd a des fonctions test_*() qui renvoient "" si tout va bien,
## sinon un message d'échec. Une erreur de script pendant un test le fait échouer aussi.
## Code de sortie 1 si un test échoue.
# shortcut: pas de GUT/gdUnit4 ; à remplacer si les tests se multiplient.


## Compte les erreurs de script (une fonction qui plante renvoie "" : sans ça, elle passerait).
class ScriptErrorCounter:
	extends Logger
	var count := 0

	func _log_error(
		_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	await process_frame  # laisse l'arbre de scène démarrer (sinon pas de _ready dans les tests)
	var errors := ScriptErrorCounter.new()
	OS.add_logger(errors)
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests/"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var errors_before_load := errors.count
		var script: GDScript = load("res://tests/" + file)
		if errors.count > errors_before_load or not script.can_instantiate():
			failed += 1
			print("  ÉCHEC %s : le fichier ne compile pas (voir au-dessus)" % file)
			continue  # sinon .new() planterait le lanceur, qui ne s'arrêterait jamais
		var suite: Object = script.new()
		for method in suite.get_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var errors_before := errors.count
			var failure: Variant = suite.call(test_name)
			if errors.count > errors_before or not failure is String:
				failure = "erreur de script (voir au-dessus)"
			if failure.is_empty():
				passed += 1
				print("  OK    %s.%s" % [file, test_name])
			else:
				failed += 1
				print("  ÉCHEC %s.%s : %s" % [file, test_name, failure])
	print("%d réussi(s), %d échoué(s)" % [passed, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)
