extends VBoxContainer
## "For the house" (P-067): what the household could save up for, what each
## costs and does, and what has been put by. A page for the large sheet; what
## the player chooses goes to its owner as an order. Presentation only.

signal order_chosen(order: Dictionary)

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")

const WIDTH: int = 740
const PUT_BY_CENTS: Array[int] = [500, 1000]

var _sim: RefCounted


func setup(sim: RefCounted) -> void:
	_sim = sim
	add_theme_constant_override("separation", 6)
	fill()


func fill() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var width: float = float(Look.px(WIDTH))
	custom_minimum_size = Vector2(width, 0)
	var state: RefCounted = _sim.state
	var funds: int = state.households[state.player_household_id()]["funds_cents"]
	var goal: Dictionary = HouseholdThings.thing(_sim, HouseholdThings.goal(state))
	var words: String = "In the house: %s. Choose something to save for, and a third of what's over each payday is put by for it. The prices are invented." % Describe.money(funds)
	if not goal.is_empty():
		words = "In the house: %s. Put by for %s: %s of %s. A third of what's over is added each payday." % [
			Describe.money(funds), goal["name"], Describe.money(HouseholdThings.saved(state)), Describe.money(int(goal["price_cents"]))]
	add_child(Look.wrapped(words, 14, width, Look.PAPER))
	if not goal.is_empty() or HouseholdThings.saved(state) > 0:
		var row: HBoxContainer = Look.row(8)
		add_child(row)
		for cents: int in PUT_BY_CENTS:
			_button(row, "Put %s by" % Describe.money(cents), {"kind": "put_by", "cents": cents})
		_button(row, "Take it back", {"kind": "take_back"})
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for one: Dictionary in _sim.world["life"]["things"]:
		_add(grid, one, (width - 8.0) / 2.0 - 26.0)


func _add(grid: GridContainer, one: Dictionary, width: float) -> void:
	var card: PanelContainer = PanelContainer.new()
	var owned: bool = HouseholdThings.owns(_sim.state, one["id"])
	var chosen: bool = HouseholdThings.goal(_sim.state) == one["id"]
	card.add_theme_stylebox_override("panel", Look.with_border(Look.box(Look.PANEL if not owned else Look.PAPER_DARK, 8, 12, 6), Look.MUSTARD if chosen else Color(Look.INK, 0.2), 2 if chosen else 1))
	grid.add_child(card)
	var column: VBoxContainer = Look.column(2)
	column.custom_minimum_size = Vector2(width, 0)
	card.add_child(column)
	column.add_child(Look.label("%s   %s" % [str(one["name"]).left(1).to_upper() + str(one["name"]).substr(1), Describe.money(int(one["price_cents"]))], 15, Look.INK, true))
	column.add_child(Look.wrapped(str(one["why"]), 12, width, Look.INK_SOFT))
	var row: HBoxContainer = Look.row(8)
	column.add_child(row)
	if owned:
		row.add_child(Look.label("In the house", 13, Look.LEAF, true))
		return
	if chosen:
		row.add_child(Look.label("Saving for it", 13, Look.LEAF, true))
	else:
		_button(row, "Save for it", {"kind": "save_for", "thing_id": one["id"]})
	_button(row, "Buy it", {"kind": "buy", "thing_id": one["id"]})


func _button(row: HBoxContainer, text: String, order: Dictionary) -> void:
	var why: String = _sim.order_refusal(_sim.state.main_character_id, order)
	var button: Button = Look.button(text, func() -> void: order_chosen.emit(order), "", 13)
	button.disabled = why != ""
	button.tooltip_text = why
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
