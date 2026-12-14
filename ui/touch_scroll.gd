class_name TouchScroll
extends RefCounted
## Glisser le doigt n'importe où dans une liste qui défile la fait défiler, même en partant
## d'un bouton : les contrôles du contenu laissent passer le toucher (MOUSE_FILTER_PASS)
## jusqu'au ScrollContainer. À rappeler après avoir ajouté des boutons dans la liste.


static func pass_through(node: Node) -> void:
	for child in node.get_children():
		if child is Control and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		pass_through(child)
