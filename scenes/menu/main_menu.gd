extends Control
## Menu principal : titre, état du chargement des données, boutons.

@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	if Data.errors.is_empty():
		status_label.text = "%d matériaux chargés" % Data.get_table("materials").size()
	else:
		status_label.text = "Erreur dans les données :\n" + "\n".join(Data.errors)
		status_label.modulate = Color.TOMATO
	%QuitButton.pressed.connect(get_tree().quit)
