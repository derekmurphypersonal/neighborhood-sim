extends "res://view/side_panel.gd"
## The Neighbors panel: the people the main character has met, warmest first,
## with how they stand, where they are if one could tell, and "Find". A click
## on one opens their menu.

const Portrait := preload("res://view/portrait.gd")
const People := preload("res://view/people.gd")
const Describe := preload("res://view/describe.gd")


func _title() -> String:
	return "People you know"


func _state() -> String:
	var parts: Array[String] = [Describe.invitation_note(_sim)]
	for person_id: String in People.met(_sim):
		parts.append(person_id + People.standing(_sim, person_id) + People.lately(_sim, person_id) + People.cares(_sim, person_id))
	return "|".join(PackedStringArray(parts))


func _fill() -> void:
	var known: Array[String] = People.met(_sim)
	if known.is_empty():
		_note("Nobody yet. Click someone on the street and say hello, or knock at a door.")
		return
	var coming: String = Describe.invitation_note(_sim)
	if coming != "":
		_note(coming + ".")
	for person_id: String in known:
		_add_person(person_id)


func _add_person(person_id: String) -> void:
	var person: Dictionary = _sim.state.people[person_id]
	var card: PanelContainer = _row_card("person", person_id)
	var row: HBoxContainer = Look.row(10)
	card.add_child(row)
	var face: Portrait = Portrait.new()
	face.setup(_sim, person_id, 44.0)
	row.add_child(face)
	var words: VBoxContainer = Look.column(-1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var word: String = People.standing(_sim, person_id)
	words.add_child(_tight(Look.label("%s %s" % [person["given_name"], person["family_name"]], 15, Look.INK, true)))
	var second: HBoxContainer = Look.row(8)
	words.add_child(second)
	second.add_child(Look.label(word, 13, Look.WORD_COLORS[word], true))
	second.add_child(_tight(Look.label(People.lately(_sim, person_id), 13, Look.INK_SOFT)))
	var cares: String = People.cares(_sim, person_id)
	if cares != "":
		words.add_child(Look.wrapped(cares, 12, _list_width() - 130.0, Look.INK_SOFT))
	if person["at"] == "offmap":
		return
	var find: Button = Look.button("Find", func() -> void: find_requested.emit("person", person_id), "", 12)
	find.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	find.tooltip_text = "Show where %s is" % person["given_name"]
	row.add_child(find)
