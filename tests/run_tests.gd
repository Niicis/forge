extends SceneTree
## Mini-lanceur de tests, sans bibliothèque : godot --headless --path . -s tests/run_tests.gd
## Chaque fichier tests/test_*.gd a des fonctions test_*() qui renvoient "" si tout va bien,
## sinon un message d'échec. Code de sortie 1 si un test échoue.
# shortcut: pas de GUT/gdUnit4 (installation à valider par Nicolas) ;
# à remplacer si les tests se multiplient.


func _initialize() -> void:
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests/"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var suite: Object = load("res://tests/" + file).new()
		for method in suite.get_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var failure: String = suite.call(test_name)
			if failure.is_empty():
				passed += 1
				print("  OK    %s.%s" % [file, test_name])
			else:
				failed += 1
				print("  ÉCHEC %s.%s : %s" % [file, test_name, failure])
	print("%d réussi(s), %d échoué(s)" % [passed, failed])
	quit(1 if failed > 0 else 0)
