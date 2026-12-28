extends "res://view/side_panel.gd"
## The Family panel: each member with their face, what they are doing, and
## what they can be asked for now. A click on one opens their menu.

const Portrait := preload("res://view/portrait.gd")
const People := preload("res://view/people.gd")
const Describe := preload("res://view/describe.gd")
const Economy := preload("res://sim/systems/economy.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Choices := preload("res://view/action_choices.gd")

signal order_chosen(choice: Dictionary)
signal house_requested


func _title() -> String:
	return "Your family"


func _state() -> String:
	var parts: Array[String] = [str(int(_sim.state.households[_sim.state.player_household_id()]["pantry_meals"]))]
	for person_id: String in People.family(_sim):
		if People.is_main(_sim, person_id):
			continue
		parts.append(Describe.activity(_sim, _sim.state.people[person_id]))
		for ask: Dictionary in Choices.asks(_sim, person_id):
			parts.append(str(ask["id"]) + str(ask["reason"]))
	return "|".join(PackedStringArray(parts))


func _fill() -> void:
	var household: Dictionary = _sim.state.households[_sim.state.player_household_id()]
	var members: Array[String] = People.family(_sim)
	if members.size() < 2:
		_note("You live alone. The neighbors are only a few steps away.")
	else:
		_note("They lead their own days. You can ask them for things when they're near.")
	for person_id: String in members:
		if not People.is_main(_sim, person_id):
			_add_member(person_id)
	var bills: bool = _sim.world["scenario"].get("household_bills", false)
	var heating: int = Economy.heating_cents(_sim.tuning, int(SimDate.from_day_index(_sim.clock.day_index)["month"]))
	var money: Label = Look.wrapped("At home: %d meals in the pantry and %s. Rent is %s%s on Mondays; wages come on Fridays.%s" % [
		int(household["pantry_meals"]), Describe.money(int(household["funds_cents"])), Describe.money(int(household["weekly_rent_cents"])),
		" and heating %s" % Describe.money(heating) if bills else "", " Clothes and things for the house come on the first Monday of the month." if bills else "",
	], 12, _list_width(), Look.INK_SOFT)
	_list.add_child(money)
	if not _sim.world["life"]["things"].is_empty() and not _sim.state.life.is_empty():
		_list.add_child(Look.button("Save for something for the house", func() -> void: house_requested.emit(), "", 13))


func _add_member(person_id: String) -> void:
	var person: Dictionary = _sim.state.people[person_id]
	var card: PanelContainer = _row_card("person", person_id)
	var row: HBoxContainer = Look.row(10)
	card.add_child(row)
	var face: Portrait = Portrait.new()
	face.setup(_sim, person_id, 52.0)
	row.add_child(face)
	var words: VBoxContainer = Look.column(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var top: HBoxContainer = Look.row(7)
	words.add_child(top)
	top.add_child(Look.label(person["given_name"], 16, Look.INK, true))
	var who: Label = _tight(Look.label("%s, %d" % [People.relation(_sim, person_id), People.age(_sim, person_id)], 12, Look.INK_SOFT))
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(who)
	words.add_child(_tight(Look.label(Describe.activity(_sim, person), 13, Look.TEAL)))
	var now: String = People.LifeWords.now(_sim, person_id)
	if now != "":
		words.add_child(_tight(Look.label(now.left(1).to_upper() + now.substr(1), 12, Look.CHERRY)))
	var asks: Array[Dictionary] = Choices.asks(_sim, person_id)
	var able: Array = asks.filter(func(a: Dictionary) -> bool: return a["reason"] == "")
	if able.is_empty():
		if not asks.is_empty():
			words.add_child(Look.wrapped(asks[0]["reason"], 12, _list_width() - 82.0, Look.INK_SOFT))
		return
	var line: HFlowContainer = HFlowContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("h_separation", 5)
	line.add_theme_constant_override("v_separation", 4)
	words.add_child(line)
	for ask: Dictionary in able:
		var button: Button = Look.button(ask["label"], func() -> void: order_chosen.emit(ask), "", 12)
		button.tooltip_text = "%s %s" % [ask["hint"], str(ask["label"]).to_lower()]
		line.add_child(button)
