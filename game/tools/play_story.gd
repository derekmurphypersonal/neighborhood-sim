extends SceneTree
## Plays the first week by following the story card, for three families, and
## reports when each step was offered, could first be done, and was done, and
## anything the card asked for that could not be done.
##
##   godot --headless --path game --script res://tools/play_story.gd
##   ... -- --words            also print each card as it comes up
##   ... -- --seed 7 --days 9  (defaults: the scenario's seed, 8 days)
##   ... -- --scenario <id>    (default: maynard_street_spring_1950)

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Family := preload("res://sim/family.gd")
const Families := preload("res://tools/families.gd")
const StoryPlayer := preload("res://tools/story_player.gd")

const DEFAULT_SCENARIO: String = "maynard_street_spring_1950"


func _init() -> void:
	var world: Dictionary = WorldLoader.load_world(_arg("--scenario", DEFAULT_SCENARIO))
	if not world["errors"].is_empty():
		print("Could not load: ", world["errors"])
		quit(1)
		return
	var seed_value: int = _arg("--seed", str(world["scenario"].get("default_seed", 1))).to_int()
	var days: int = _arg("--days", "8").to_int()
	var families: Dictionary = Families.all(world)
	var troubles: int = 0
	for label: String in families:
		var simulation: Simulation = Simulation.new_game(Family.apply(world, families[label]), seed_value)
		var player: StoryPlayer = StoryPlayer.new(simulation)
		player.aloud = OS.get_cmdline_user_args().has("--words")
		print("\n=== %s: the %s family, seed %d ===" % [label, families[label]["family_name"], seed_value])
		var started: int = simulation.clock.abs_minute()
		player.play(days * 1440)
		print("  %-32s %-13s %-13s %-13s %s" % ["step", "offered", "possible", "done", "took"])
		for id: String in player.order_of_steps:
			var step: Dictionary = player.steps[id]
			print("  %-32s %-13s %-13s %-13s %s" % [step["title"], _when(step["offered"]), _when(step["possible"]), _when(step["finished"]),
					_length(step["finished"] - step["offered"]) if step["finished"] >= 0 else ""])
		for event: Dictionary in simulation.state.event_log:
			if event["type"] == "conversation" and event["approach"] != "":
				@warning_ignore("integer_division")
				print("  First talk over %s after the start." % _length(event["day"] * 1440 + event["minute"] - started))
				break
		print("  %d orders given; %d trouble(s)" % [player.orders_given, player.troubles.size()])
		for trouble: String in player.troubles.slice(0, 12):
			print("    " + trouble)
		troubles += player.troubles.size()
		print("  State hash: %s" % simulation.state_hash())
	quit(0 if troubles == 0 else 1)


static func _when(at: int) -> String:
	return "-" if at < 0 else StoryPlayer._time(at)


static func _length(minutes: int) -> String:
	@warning_ignore("integer_division")
	return "%d min" % minutes if minutes < 120 else "%d h" % (minutes / 60)


static func _arg(name: String, otherwise: String) -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = args.find(name)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else otherwise
