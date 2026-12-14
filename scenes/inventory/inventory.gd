extends Control
## Inventaire : le corps du héros avec ses emplacements autour (data/slots.json), puis les objets
## qui vont dans l'emplacement choisi (toucher = porter / enlever), puis les matériaux.
## Les autres objets forgés suivent, sous « Autres objets ». Nom en couleur du rang.
## Un objet brisé a un bouton « Fondre » (rend une partie des matériaux de sa recette).
## Ouvert depuis le menu, ou en combat (`embedded` : le bouton du haut émet `closed`).

signal closed

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const SLOT_SIZE := Vector2(84, 84)
const ICON_WIDTH := 52
const SELECTED := Color(1, 0.75, 0.35)
const BROKEN := Color(1, 0.45, 0.45)

var embedded := false
var selected_slot := "weapon_1"
var _slot_buttons: Dictionary = {}  ## emplacement -> Button
var _melt_text := ""  ## résultat de la dernière fonte, montré en haut de la liste


func _ready() -> void:
	if embedded:
		%BackButton.text = "Retour au combat"
	%BackButton.pressed.connect(_on_back)
	for slot_id: String in Data.get_table("slots"):
		var button := Button.new()
		button.size = SLOT_SIZE
		button.expand_icon = true
		button.clip_text = true
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 15)
		button.pressed.connect(select_slot.bind(slot_id))
		%BodyPanel.add_child(button)
		_slot_buttons[slot_id] = button
	%BodyPanel.resized.connect(_place_slots)
	_place_slots()
	refresh()


func select_slot(slot_id: String) -> void:
	selected_slot = slot_id
	refresh()


## Toucher un objet de la liste : il va dans l'emplacement choisi (ou en sort s'il y était).
## Un objet d'un autre emplacement va dans le sien (le premier : une arme va en « Arme 1 »).
func use_item(item: Dictionary) -> void:
	if not selected_slot in GameState.slots_for(item):
		selected_slot = GameState.slots_for(item)[0]
	if GameState.slot_of(item) == selected_slot:
		GameState.unequip(selected_slot)
	else:
		GameState.equip(item, selected_slot)
	GameState.save()
	refresh()


func melt_item(item: Dictionary) -> void:
	var returned := GameState.melt(item)
	var parts: PackedStringArray = []
	for material_id: String in returned:
		parts.append("%s × %d" % [Data.display_name(material_id), returned[material_id]])
	_melt_text = "%s fondu : %s" % [item.name, ", ".join(parts)]
	refresh()


func refresh() -> void:
	var slots := Data.get_table("slots")
	for slot_id: String in _slot_buttons:
		var button: Button = _slot_buttons[slot_id]
		var item: Dictionary = GameState.equipment.get(slot_id, {})
		button.icon = null if item.is_empty() else ItemText.icon(item)
		button.text = slots[slot_id].name if item.is_empty() else ""
		button.modulate = SELECTED if slot_id == selected_slot else Color.WHITE
		if not item.is_empty() and Combat.is_broken(item):
			button.modulate = BROKEN
	%HeroLabel.text = ItemText.hero_text(GameState.hero_stats())
	var sets := ItemText.sets_text(GameState.worn_items())
	if sets != "":
		%HeroLabel.text += "\n" + sets
	var slot: Dictionary = slots[selected_slot]
	%SlotTitle.text = slot.name + (" (arme de rechange)" if slot.get("spare", false) else "")
	_fill_items(slot.accepts)
	_fill_materials()


func _fill_items(accepts: String) -> void:
	_clear(%ItemsList)
	if _melt_text != "":
		var notice := Label.new()
		notice.text = _melt_text
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notice.add_theme_color_override("font_color", SELECTED)
		%ItemsList.add_child(notice)
		_melt_text = ""
	var others: Array[Dictionary] = []
	for item: Dictionary in GameState.inventory.items:
		if item.slot == accepts:
			%ItemsList.add_child(_item_row(item))
		else:
			others.append(item)
	if %ItemsList.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "Aucun objet pour cet emplacement : va le forger !"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%ItemsList.add_child(empty)
	if not others.is_empty():
		var title := Label.new()
		title.text = "Autres objets"
		title.add_theme_color_override("font_color", SELECTED)
		%ItemsList.add_child(title)
		for item in others:
			%ItemsList.add_child(_item_row(item))


## Le bouton de l'objet, suivi de « Fondre » s'il est brisé.
func _item_row(item: Dictionary) -> Control:
	var button := _item_button(item)
	if not Combat.is_broken(item):
		return button
	var row := HBoxContainer.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var melt := Button.new()
	melt.text = "Fondre"
	melt.custom_minimum_size = Vector2(96, 64)
	melt.pressed.connect(melt_item.bind(item))
	row.add_child(button)
	row.add_child(melt)
	return row


func _item_button(item: Dictionary) -> Button:
	var slots := Data.get_table("slots")
	var button := Button.new()
	button.custom_minimum_size.y = 64
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.icon = ItemText.icon(item)
	button.add_theme_constant_override("icon_max_width", ICON_WIDTH)
	var worn_in := GameState.slot_of(item)
	var mark := "" if worn_in == "" else "[%s] " % slots[worn_in].name
	button.text = mark + ItemText.describe(item)
	button.add_theme_color_override("font_color", ItemText.rank_color(item))
	button.pressed.connect(use_item.bind(item))
	return button


func _fill_materials() -> void:
	_clear(%MaterialsList)
	var inventory: Inventory = GameState.inventory
	for id: String in inventory.materials:
		if inventory.count(id) <= 0:
			continue
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icon := TextureRect.new()
		icon.texture = load(Data.stack_entry(id).icon)
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var label := Label.new()
		label.text = "%s × %d" % [Data.display_name(id), inventory.count(id)]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 18)
		row.add_child(icon)
		row.add_child(label)
		%MaterialsList.add_child(row)


func _place_slots() -> void:
	var slots := Data.get_table("slots")
	var area: Vector2 = %BodyPanel.size
	for slot_id: String in _slot_buttons:
		var button: Button = _slot_buttons[slot_id]
		button.size = SLOT_SIZE
		button.position = Vector2(slots[slot_id].x, slots[slot_id].y) * area - SLOT_SIZE / 2.0
		# Pas de débordement sur un écran étroit.
		button.position.x = clampf(button.position.x, 0.0, maxf(0.0, area.x - SLOT_SIZE.x))


func _on_back() -> void:
	if embedded:
		closed.emit()
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
