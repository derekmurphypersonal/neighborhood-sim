extends "res://view/hands.gd"
## Development aid: plays the first morning without a person, through real
## clicks on the real screen (hands.gd), and reports.
##   godot --path game -- --self-check        (needs a display; xvfb-run in the cloud)
## It creates a family, moves in and does the story's first steps, looks at
## every panel and page, saves and loads through the menu, sleeps, and is
## asked about work. It checks throughout that the place badge can be seen,
## that looking changes nothing in the simulation, that nothing is written to
## the player's folder and that no sound is played. Exits with 0 only if all
## is well.

const Choices := preload("res://view/action_choices.gd")
const People := preload("res://view/people.gd")
const Pace := preload("res://view/pace.gd")
const Describe := preload("res://view/describe.gd")
const Records := preload("res://sim/state/records.gd")
const BuildingInfo := preload("res://sim/reports/building_info.gd")
const PersonPage := preload("res://view/person_page.gd")
const BuildingPage := preload("res://view/building_page.gd")
const WeekPaper := preload("res://view/week_paper.gd")
const Life := preload("res://sim/systems/life.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Simulation := preload("res://sim/simulation.gd")
const SidePanel := preload("res://view/side_panel.gd")
const MAIN := preload("res://view/main.gd")

var problems: Array[String] = []
var main: Node


## Whether how a talk went has been on screen, watched for every frame: a
## neighbor may start one, and its result go again, while something else is
## being checked.
var _result_seen: bool = false


func _process(_delta: float) -> void:
	if main != null and is_instance_valid(main.screen) and main.screen.talk_card.visible and main.screen.talk_card.showing() == "result":
		_result_seen = true


func run(owner_scene: Node) -> void:
	main = owner_scene
	var folder: String = OS.get_temp_dir().path_join("neighborhood_selfcheck_%d" % OS.get_process_id())
	main.saved_game.path = folder.path_join("saved_game.json")
	var written: Dictionary = _users_files()
	problems.append_array(main.sounds.problems())
	_say("%d sounds load, loop and follow the clock as they should" % main.sounds.count())

	if await _begin():
		await _first_steps()
		_check_place()
		await _look_at_everything()
		await _pages()
		await _arrows()
		await _one_key()
		await _save_and_load()
		await _insides()
		await _covers()
		await _another_shape()
		await _night_and_work()
		await _time_goes_by()

	if main.sounds.anything_playing():
		problems.append("a sound was played")
	if _users_files() != written:
		problems.append("something was written to the player's folder")
	DirAccess.remove_absolute(main.saved_game.path)
	DirAccess.remove_absolute(folder)
	for problem: String in problems:
		print("SELF-CHECK  PROBLEM: " + problem)
	print("SELF-CHECK  %s" % ("passed" if problems.is_empty() else "FAILED"))
	get_tree().quit(0 if problems.is_empty() else 1)


func _say(text: String) -> void:
	print("SELF-CHECK  " + text)


func _check(good: bool, problem: String) -> bool:
	if not good:
		problems.append(problem)
	return good


## Waits until something is so, in real time. Returns whether it came to be.
func _wait(until: Callable, limit: float, problem: String) -> bool:
	var began: int = Time.get_ticks_msec()
	while not until.call():
		await frames(1)
		if Time.get_ticks_msec() - began > int(limit * 1000.0):
			problems.append(problem)
			return false
	return true


func _users_files() -> Dictionary:
	var found: Dictionary = {}
	for path: String in ["user://saved_game.json", "user://saved_game.png", "user://settings.cfg"]:
		found[path] = FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	found["pictures"] = DirAccess.get_files_at(MAIN.PICTURES_DIR).size() if DirAccess.dir_exists_absolute(MAIN.PICTURES_DIR) else 0
	return found


func _screen() -> MAIN.PlayScreen:
	return main.screen


func _me() -> Dictionary:
	return _screen().simulation.state.main_character()


func _badge(where: String) -> void:
	_check(_screen().badge.on_screen(), "the place badge cannot be seen %s" % where)


# --- Title, creating, moving in ------------------------------------------------

func _begin() -> bool:
	main.show_title(false)
	await seconds(2.5)
	_check(await press("New game"), "the title has no New game to press")
	if not await _wait(func() -> bool: return not main.busy and (main.creation != null or main.screen != null), 10.0, "New game led nowhere"):
		return false
	if main.creation != null:
		_say("New game opens the creation screen")
		for step: String in ["Next", "Next", "Move in"]:
			if not _check(await press(step), "the creation screen has no \"%s\" to press" % step):
				return false
			await seconds(0.3)
		if not await _wait(func() -> bool: return main.screen != null and not main.busy, 10.0, "moving in did not start the game"):
			return false
	var state: RefCounted = _screen().simulation.state
	_check(state.main_character_id != "", "the game has no main character")
	var minute: int = _screen().simulation.clock.abs_minute()
	await seconds(1.0)
	_check(_screen().simulation.clock.abs_minute() == minute and _screen().waiting, "time ran before the player did anything")
	_check(_screen().open_panel() == "home", "the home did not open by itself")
	_check(not _screen().story_card.next_step().is_empty(), "the story card shows no next step")
	_badge("after moving in")
	_say("moved in as %s %s; the clock waits at %s; next: %s" % [_me()["given_name"], _me()["family_name"], _screen().simulation.clock.describe(), _screen().story_card.next_step().get("title", "")])
	return true


# --- The first steps, by the story card ------------------------------------------

func _first_steps() -> void:
	# Fixture Street begins at midnight; its people get up first.
	if Pace.can_skip(_screen().simulation) == "asleep":
		await press("Skip ahead")
		await _wait(func() -> bool: return Pace.can_skip(_screen().simulation) == "", 40.0, "skipping the night did not end")
	if _screen().story_card.next_step().get("id", "") == "breakfast":
		await _have_breakfast()
	await press("Show me")
	await seconds(1.5)
	await click_at(_front_of_house())
	await frames(3)
	_check(not _screen().menu.is_open() and str(_me()["action"].get("kind", "")) == "walk_to", "clicking the ground did not start a walk")
	await _wait(func() -> bool: return _me()["at"] == Records.AT_OUTSIDE, 20.0, "the walk did not lead outside")
	await frames(2)
	_check(_screen().open_panel() == "", "the home stayed open after going out")
	_badge("on the street")
	_say("clicked the ground and stepped outside; the home closed by itself")
	await _say_hello()


## The arrow keys walk each way on the screen, go in at the door, from room to
## room, and out again.
## E does what its button says, at home and outdoors.
func _one_key() -> void:
	var screen: MAIN.PlayScreen = _screen()
	for place: String in ["go_home", "step_out"]:
		if screen.simulation.order_refusal(_me()["id"], {"kind": place}) == "":
			screen.give({"kind": place})
		await _wait(func() -> bool: return _me()["at"] == (Records.AT_INSIDE if place == "go_home" else Records.AT_OUTSIDE), 20.0, "%s led nowhere" % place)
		screen.give({"kind": "stop"})
		await seconds(0.3)
		var near: Dictionary = Choices.nearby(screen.simulation)
		if near.is_empty():
			continue
		_check(find("E   " + str(near["label"])) != null, "nothing on screen says that E would \"%s\"" % near["label"])
		await key(KEY_E)
		if near.has("order"):
			_check(_me()["action"]["kind"] != "wait", "E did not \"%s\"" % near["label"])
			continue
		await frames(3)
		if _check(screen.menu.is_open(), "E did not open the menu for \"%s\"" % near["label"]):
			await key(KEY_DOWN)
			await key(KEY_UP)
			await key(KEY_E)
			await frames(2)
			_check(not screen.menu.is_open(), "E did not take the choice it was on")
	_say("one key does what is in front of you")
	screen.give({"kind": "stop"})


func _arrows() -> void:
	var screen: MAIN.PlayScreen = _screen()
	var sim: RefCounted = screen.simulation
	if _me()["at"] != Records.AT_OUTSIDE:
		screen.give({"kind": "step_out"})
	screen.give({"kind": "stop"})
	await seconds(0.3)
	for arrow: Key in screen.ARROWS:
		var before: Vector2 = screen.world_view._flat(screen.world_view._shown(_me()["x"], _me()["y"]))
		var minute: int = sim.clock.abs_minute()
		await hold(arrow, true)
		await seconds(0.5)
		await hold(arrow, false)
		await frames(2)
		var moved: Vector2 = screen.world_view._flat(screen.world_view._shown(_me()["x"], _me()["y"])) - before
		_check(moved.dot(screen.ARROWS[arrow]) > 40.0 or _me()["at"] == Records.AT_INSIDE, "an arrow key did not walk its way (%s)" % moved)
		_check(sim.clock.abs_minute() - minute <= 2, "a few steps took %d minutes" % (sim.clock.abs_minute() - minute))
		var rests: Array = [_me()["x"], _me()["y"]]
		await seconds(0.2)
		_check([_me()["x"], _me()["y"]] == rests or _me()["at"] != Records.AT_OUTSIDE, "they walked on after the key was let go")
	# In at the door: from in front of it, toward it.
	var home: String = Choices.home_of(sim)
	if _me()["at"] == Records.AT_OUTSIDE:
		screen.give({"kind": "go_home"})
		await _wait(func() -> bool: return _me()["at"] == Records.AT_INSIDE, 20.0, "going home did not get there")
	screen.give({"kind": "stop"})
	if screen.simulation.area.has_interior(home):
		await hold(KEY_UP, true)
		await hold(KEY_UP, false)
		await frames(3)
		_check(_me()["at"] == Records.AT_INSIDE and _me()["spot"] != screen.home_view.front_room(), "up did not go to another room")
		await hold(KEY_DOWN, true)
		await hold(KEY_DOWN, false)
		await frames(3)
		_check(_me()["spot"] == screen.home_view.front_room(), "down did not come back to the front room")
	await hold(KEY_DOWN, true)
	await hold(KEY_DOWN, false)
	await frames(3)
	_check(_me()["at"] == Records.AT_OUTSIDE, "down did not go out of the door")
	var door: Array = sim.area.door_of(home)
	var best: Key = KEY_UP
	var most: float = -1.0
	for arrow: Key in screen.ARROWS:
		var toward: float = screen.world_view.ground_direction(screen.ARROWS[arrow]).dot(Vector2(door[0] - _me()["x"], door[1] - _me()["y"]).normalized())
		if toward > most:
			most = toward
			best = arrow
	await hold(best, true)
	await _wait(func() -> bool: return _me()["at"] == Records.AT_INSIDE, 6.0, "pushing at the door did not go in")
	await hold(best, false)
	await frames(2)
	screen.give({"kind": "step_out"})
	await seconds(0.3)
	_say("walked with the arrow keys, went in at the door, from room to room and out")


func _have_breakfast() -> void:
	await press("Show me")
	await seconds(0.8)
	_check(await _click_in_home("kitchen"), "no click in the home found the kitchen")
	var chosen: bool = await press("Eat")
	_check(chosen, "clicking the kitchen offered nothing to eat")
	_screen().choose_speed(2)
	var fed: bool = await _wait(func() -> bool: return _screen().story_card.next_step().get("id", "") != "breakfast", 20.0, "breakfast did not finish the first step")
	if chosen and fed:
		_say("clicked the kitchen, had breakfast; next: %s" % _screen().story_card.next_step().get("title", ""))


func _say_hello() -> void:
	var simulation: RefCounted = _screen().simulation
	var talks: Callable = func() -> int:
		return simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == "conversation" and (e["a"] == _me()["id"] or e["b"] == _me()["id"])).size()
	var before: int = talks.call()
	for attempt: int in 40:
		if talks.call() > before:
			break
		if Pace.doing(simulation) == "talk":
			await _wait(func() -> bool: return Pace.doing(simulation) != "talk", 40.0, "a talk did not end")
			continue
		var target: Dictionary = _screen().story_card.next_step().get("target", {})
		var next: Dictionary = _screen().story_card.next_step()
		if next.get("id", "") == "breakfast" and next["can_do_now"]:
			await _have_breakfast()
			continue
		if target.get("kind", "") != "person":
			_screen().advance(5)
			await seconds(0.3)
			continue
		await press("Show me")
		await seconds(1.5)
		var person: Dictionary = simulation.state.people[target["id"]]
		if person["at"] == Records.AT_OUTSIDE:
			await click_at(_person_point(target["id"]))
		elif person["at"] != Records.AT_INSIDE:
			continue  # gone off to work in the meantime
		else:
			await click_at(_house_point(person["place_id"]))
			await frames(3)
			await press("Call on %s" % person["given_name"])
		await frames(3)
		if not await press("Friendly chat"):
			if _screen().menu.is_open():
				await key(KEY_ESCAPE)
			_screen().advance(5)
			continue
		await _wait(func() -> bool: return Pace.doing(simulation) == "talk" or talks.call() > before, 20.0, "walking over to talk took too long")
		_check(_screen().talk_card.showing() != "", "no conversation card while talking")
	if _check(talks.call() > before, "nobody was talked with"):
		await seconds(0.5)
		_check(_result_seen, "the talk's result was not shown")
		_say("talked with a neighbor; %d known now" % People.met(simulation).size())


## A point of the street on screen in front of the player's house, clear of
## the cards and of anyone standing there.
func _front_of_house() -> Vector2:
	var area: RefCounted = _screen().simulation.area
	var home: String = Choices.home_of(_screen().simulation)
	var door: Array = area.door_of(home)
	var front: Array = area.front_of(home)
	var out: Vector2 = Vector2(int(front[0]) - int(door[0]), int(front[1]) - int(door[1])).normalized() * 40.0
	return _screen().world_view.to_screen([int(front[0]) + int(out.x), int(front[1]) + int(out.y)])


func _person_point(person_id: String) -> Vector2:
	var person: Dictionary = _screen().simulation.state.people[person_id]
	return _screen().world_view.to_screen([person["x"], person["y"]]) - Vector2(0, 12)


## The middle of a building's walls on screen.
func _house_point(building_id: String) -> Vector2:
	var middle: Vector2 = Vector2.ZERO
	var corners: Array = _screen().simulation.area.buildings[building_id]["footprint"]
	for corner: Array in corners:
		middle += Vector2(corner[0], corner[1]) / float(corners.size())
	return _screen().world_view.to_screen([middle.x, middle.y]) - Vector2(0, 30)


## Clicks about the home, as someone looking for a room would, until the
## menu that opens is that room's. Returns whether it was found.
func _click_in_home(room_id: String) -> bool:
	var home: Rect2 = _screen().home_view.get_global_rect()
	for down: int in 9:
		for across: int in 9:
			await click_at(home.position + home.size * Vector2(float(across) + 0.5, float(down) + 0.5) / 9.0)
			await frames(2)
			if _screen().menu.is_open():
				if _screen().menu_target() == ["room", room_id]:
					return true
				await key(KEY_ESCAPE)
	return false


# --- Looking changes nothing --------------------------------------------------------

func _check_place() -> void:
	var simulation: RefCounted = _screen().simulation
	var place: Dictionary = Describe.place(simulation.area, Choices.home_of(simulation))
	_check(_screen().badge.lines() == Array(place["badge"], TYPE_STRING, "", null), "the place badge does not say what the area data says")
	_check(place["fictional"] == simulation.area.placeholder, "the place words disagree with the area about whether it is made up")
	var documented: int = 0
	for building_id: String in simulation.area.sorted_building_ids():
		var exterior: Dictionary = BuildingInfo.describe(simulation, building_id)["exterior"]
		if exterior["documented"]:
			documented += 1
			_check(not (exterior["readings"] as Array).is_empty() and str(exterior["credit_line"]) != "", "%s has no readings or no credit line" % building_id)
	_check(documented == (0 if simulation.area.placeholder else simulation.area.buildings.size()), "%d buildings show a record" % documented)
	_say("badge: %s; %d of %d buildings show a historical record" % [" / ".join(PackedStringArray(_screen().badge.lines())), documented, simulation.area.buildings.size()])


## Each button opens its panel, on screen, and a second press or Esc puts it
## away; the badge stays.
func _look_at_everything() -> void:
	_screen().choose_speed(0)
	var hash_before: String = _screen().simulation.state_hash()
	for entry: Array in [["Home", "home"], ["Family", "family"], ["Neighbors", "neighbors"], ["News", "news"]]:
		if _screen().open_panel() == entry[1]:
			await press(entry[0])
		await press(entry[0])
		await seconds(0.4)
		if not _check(_screen().open_panel() == entry[1], "%s did not open" % entry[0]):
			continue
		var shown: Control = _screen().home_view if entry[1] == "home" else _screen().panel()
		_check(visible_rect().encloses(shown.get_global_rect()) and shown.size.x > 100.0, "%s is not wholly on screen: %s" % [entry[0], str(shown.get_global_rect())])
		_check(not shown.get_global_rect().intersects(_screen().story_card.get_global_rect()), "%s covers the story card" % entry[0])
		_badge("with %s open" % entry[0])
		await press(entry[0])
		_check(_screen().open_panel() != entry[1], "a second press did not close %s" % entry[0])
	await press("Family")
	await key(KEY_ESCAPE)
	_check(_screen().open_panel() != "family", "Esc did not close Family")
	await press("This week")
	await seconds(0.4)
	_check(_screen().sheet.page() is WeekPaper, "This week did not open the paper")
	_badge("with the paper open")
	await key(KEY_ESCAPE)
	_check(not _screen().sheet.is_open(), "Esc did not close the paper")
	await _check_menus()
	_check(_screen().simulation.state_hash() == hash_before, "looking at the panels changed the game")
	_say("every panel opened on screen beside the story, closed again and changed nothing")


## The action menu offers what the simulation allows and gives its reasons.
func _check_menus() -> void:
	var simulation: RefCounted = _screen().simulation
	var asked: int = 0
	for kind: String in ["person", "building", "room"]:
		var ids: Array = simulation.state.sorted_person_ids() if kind == "person" else simulation.area.sorted_building_ids()
		if kind == "room":
			ids = simulation.area.interiors[Choices.home_of(simulation)]["rooms"].keys()
		for id: String in ids:
			var made: Dictionary = Choices.menu_for(simulation, kind, id)
			_check(made["title"] != "" and not (made["choices"] as Array).is_empty(), "nothing is offered for %s %s" % [kind, id])
			for choice: Dictionary in made["choices"]:
				asked += 1
				if not (choice["order"] as Dictionary).is_empty():
					_check(simulation.order_refusal(_me()["id"], choice["order"]) == choice["reason"], "%s on %s does not give the simulation's reason" % [choice["label"], id])
				elif choice["then"] == "":
					_check(choice["reason"] != "", "%s on %s does nothing" % [choice["label"], id])
	_screen().open_menu("building", Choices.home_of(simulation), Vector2(1270, 715))
	await frames(3)
	_check(find("About this house") != null and visible_rect().encloses(find("About this house").get_global_rect()), "a menu at the edge of the screen is cut off")
	_badge("with a menu open")
	await key(KEY_ESCAPE)
	_check(not _screen().menu.is_open(), "Esc did not close the menu")
	_say("%d menu choices agree with the simulation" % asked)


func _pages() -> void:
	var simulation: RefCounted = _screen().simulation
	var hash_before: String = simulation.state_hash()
	for building_id: String in simulation.area.sorted_building_ids():
		_screen().show_building(building_id)
		await frames(2)
		_check(_screen().sheet.page() is BuildingPage and visible_rect().encloses(_screen().sheet.card_rect()), "the page about %s is not on screen" % building_id)
	_badge("over a page")
	for person_id: String in [_me()["id"], simulation.state.sorted_person_ids()[-1]]:
		_screen().show_person(person_id)
		await frames(2)
		var page: PersonPage = _screen().sheet.page() as PersonPage
		if not _check(page != null, "the page about %s did not open" % person_id):
			continue
		var warmth: int = 1000000
		for other: String in page.neighbor_ids():
			var both: int = simulation.state.regard(person_id, other) + simulation.state.regard(other, person_id)
			_check(both <= warmth, "the page about %s does not list people warmest first" % person_id)
			warmth = both
		var talks: int = simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == "conversation" and (e["a"] == person_id or e["b"] == person_id)).size()
		_check(page.week_counts()["talks"] == talks, "the page about %s counts %d talks, the log %d" % [person_id, page.week_counts()["talks"], talks])
	await key(KEY_ESCAPE)
	_check(simulation.state_hash() == hash_before, "reading pages changed the game")
	_say("the pages about people and buildings opened and changed nothing")


## Going into the store and into a neighbor's home shows the inside of each
## (P-072), and going out puts it away. Tried on a copy of the game, which is
## put back afterwards.
func _insides() -> void:
	var kept: String = SaveGame.to_text(_screen().simulation)
	var simulation: Simulation = _screen().simulation
	var tried: Array[String] = []
	for person_id: String in simulation.state.sorted_person_ids():
		simulation.state.add_regard(person_id, _me()["id"], 1)  # everyone has been met
	simulation.advance_minutes(maxi(0, 660 - simulation.clock.minute_of_day))
	for building_id: String in simulation.area.sorted_building_ids():
		var kind: String = "enter" if simulation.area.is_institution(building_id) else "go_in"
		if tried.has(kind) or not simulation.area.has_interior(building_id) or simulation.order_refusal(_me()["id"], {"kind": kind, "place_id": building_id}) != "":
			continue
		tried.append(kind)
		_screen().give({"kind": kind, "place_id": building_id})
		_screen().choose_speed(0)
		for minute: int in 30:
			if _me()["at"] == Records.AT_INSIDE and _me()["place_id"] == building_id:
				break
			simulation.tick()
		_screen()._after_change(false)
		await seconds(0.3)
		_check(_screen().open_panel() == "home" and _screen().home_view.visible and _screen().home_view.building_id == building_id, "going into %s did not show its inside" % building_id)
		_check(visible_rect().encloses(_screen().home_view.get_global_rect()), "the inside of %s is not wholly on screen" % building_id)
		_screen().give({"kind": "step_out"})
		_screen()._after_change(false)
		await seconds(0.3)
		_check(_screen().open_panel() == "", "the inside of %s stayed open after leaving" % building_id)
	_check(simulation.area.placeholder or tried.size() == 2, "neither the store nor a neighbor's home could be gone into: %s" % [tried])
	main.show_game(SaveGame.restore(kept, simulation.world)["simulation"])
	await seconds(0.3)
	_say("the inside is shown on going in: %s" % (", ".join(PackedStringArray(tried)) if not tried.is_empty() else "none to go into here"))


# --- Saving, settings, help -----------------------------------------------------------

func _save_and_load() -> void:
	_screen().choose_speed(0)  # not a minute more until it is saved
	await frames(3)  # but for one an order has just begun
	var saved_hash: String = _screen().simulation.state_hash()
	await press("Menu")
	await seconds(0.4)
	for label: String in MAIN.MENU_BUTTONS:
		_check(find(label) != null, "the menu has no %s" % label)
	_badge("over the menu")
	_check(await press("Save game"), "Save game could not be pressed")
	await seconds(0.3)
	_check(FileAccess.file_exists(main.saved_game.path) and not FileAccess.file_exists(main.saved_game.picture_path()), "the game was not saved, or a picture was written")
	_check(main.saved_game.preview()["exists"], "the saved game cannot be previewed")
	_screen().simulation.advance_minutes(120)
	# A saved game loads with the scenario it records, whatever New game
	# would start: here it is pointed at no scenario at all.
	main.saved_game.fallback_scenario = "(none)"
	_check(await press("Load game"), "Load game could not be pressed")
	await seconds(0.5)
	main.saved_game.fallback_scenario = main.scenario_id
	_check(_screen().simulation.state_hash() == saved_hash, "the loaded game is not the game that was saved")
	_check(_screen().waiting and _screen().pace.speed == 0, "a loaded game did not wait for the player")
	_check(_screen().talk_card.showing() != "result" and _screen().notices.said.size() <= 1, "a loaded game announced what was already so")
	_badge("after loading")
	_say("saved and loaded through the menu; the state is identical and the game waits")


## A window of another shape, as in full screen on a laptop: the street fills
## it and the cards keep to its edges.
func _another_shape() -> void:
	var before: Vector2i = get_window().size
	for shape: Vector2i in [Vector2i(1382, 894), Vector2i(1600, 700)]:
		get_window().size = shape
		await seconds(0.6)
		var whole: Rect2 = visible_rect()
		var ours: Vector2 = whole.size * get_viewport().get_final_transform().get_scale()
		_check(ours.distance_to(Vector2(shape)) < 3.0, "a window of %s is not filled: %s" % [shape, ours])
		_check(_screen().world_view.get_map_rect().size.distance_to(whole.size) < 2.0, "the street does not fill a window of %s" % shape)
		_check(whole.end.distance_to(_screen().buttons.get_global_rect().end) < 40.0 and whole.encloses(_screen().buttons.get_global_rect()), "the buttons are not in the corner of a window of %s" % shape)
		_badge("in a window of %s" % shape)
	get_window().size = before
	await seconds(0.6)
	_say("the street fills windows of other shapes")


func _covers() -> void:
	_screen().choose_speed(2)
	main.open_help()
	await seconds(0.5)
	_check(_screen().is_held(), "the clock ran under How to play")
	_check(visible_rect().encloses(main.help_sheet.card_rect()), "How to play does not fit on the screen")
	await key(KEY_ESCAPE)
	main.open_settings()
	await seconds(0.4)
	_check(await press("Large"), "Settings has no Large text")
	await seconds(0.4)
	_check(visible_rect().encloses(main.settings_sheet.card_rect()), "Settings does not fit on the screen in Large text")
	await key(KEY_ESCAPE)
	_check(not _screen().is_held(), "the clock did not go on after Settings")
	for panel: String in ["Family", "News"]:
		await press(panel)
		await seconds(0.3)
		_check(visible_rect().encloses(_screen().panel().get_global_rect()), "%s does not fit on the screen in Large text" % panel)
		await press(panel)
	_badge("in Large text")
	main.open_help()
	await seconds(0.4)
	_check(visible_rect().encloses(main.help_sheet.card_rect()), "How to play does not fit on the screen in Large text")
	await key(KEY_ESCAPE)
	main.open_settings()
	await seconds(0.3)
	await press("Normal")
	await key(KEY_ESCAPE)
	main.on_background(true)
	_check(_screen().is_held(), "the clock did not stop in the background")
	main.on_background(false)
	_check(not _screen().is_held() and _screen().pace.speed > 0, "the clock did not go on after the background")
	_check(main.save_picture() == "", "F12 saved a picture during the check")
	_say("help, settings and Large text fit the screen; the clock stood still meanwhile")


# --- A night and a working morning ------------------------------------------------------

func _night_and_work() -> void:
	var simulation: RefCounted = _screen().simulation
	for minute: int in 1440:
		if Pace.can_skip(simulation) == "asleep":
			break
		_screen().advance(1)
		if _screen().ask_card.is_open():
			await press("Take today off")
	await frames(3)
	var day: int = simulation.clock.day_index
	if not _check(await press("Skip ahead"), "asleep, there was no Skip ahead to press"):
		return
	await _wait(func() -> bool: return Pace.can_skip(simulation) != "asleep", 60.0, "skipping the night did not end")
	_check(not _screen().pace.skipping, "the skip went on after waking")
	_say("slept and skipped to %s" % simulation.clock.describe())
	var work: Dictionary = simulation.work_today()
	if work.is_empty() or work["day_off"] or simulation.clock.day_index == day and simulation.clock.minute_of_day > int(work["leave"]):
		return
	for minute: int in 720:
		if _screen().ask_card.is_open():
			break
		_screen().advance(1)
	if not _check(_screen().ask_card.is_open(), "nobody asked about work"):
		return
	await seconds(0.4)
	_check(_screen().is_held(), "time ran while the player was asked about work")
	_badge("over the question about work")
	_check(await press("Go to work"), "Go to work could not be pressed")
	_screen().choose_speed(3)
	await _wait(func() -> bool: return Pace.can_skip(simulation) == "at_work" or _screen().ask_card.is_open(), 20.0, "the main character did not get to work")
	_check(not _screen().ask_card.is_open(), "asked about work twice")
	await frames(3)
	_check(await press("Skip ahead"), "at work, there was no Skip ahead to press")
	await _wait(func() -> bool: return Pace.can_skip(simulation) != "at_work", 60.0, "skipping the working day did not end")
	_say("asked about work once, went, and skipped to %s" % simulation.clock.describe())


# --- Passing over time, choices and real news -----------------------------------------

func _time_goes_by() -> void:
	var simulation: RefCounted = _screen().simulation
	for minute: int in 600:
		if not _screen().is_held() and Pace.doing(simulation) != "talk":
			break
		if _screen().sheet.is_open():
			_screen().sheet.close()
		elif not _screen().is_held():
			_screen().advance(1)
		await frames(1)
	var day: int = simulation.clock.day_index
	if not _check(await press("Tomorrow"), "Skip to Tomorrow could not be pressed"):
		return
	await frames(2)
	_check(_screen().is_skipping(), "pressing Tomorrow passed over nothing")
	_check(find("Stop here") != null, "there is no way to stop while time goes by")
	_badge("while time goes by")
	await _wait(func() -> bool: return not _screen().is_skipping(), 90.0, "tomorrow never came")
	_check(simulation.clock.day_index == day + 1, "tomorrow was not the next day")
	await seconds(0.4)
	_check(_screen().sheet.is_open(), "nothing told what happened meanwhile")
	_badge("over what happened meanwhile")
	await press("Carry on")
	_check(await press("Next week"), "Skip to Next week could not be pressed")
	await seconds(0.5)
	await press("Stop here")
	await _wait(func() -> bool: return not _screen().is_skipping(), 10.0, "Stop here did not stop")
	await press("Carry on")
	_say("passed over a day, and stopped a week partway on %s" % simulation.clock.describe())
	if simulation.state.life.is_empty():
		return
	for event: Dictionary in simulation.world["timeline"]:
		_screen().show_news(event["id"])
		await frames(4)
		_check(visible_rect().encloses(_screen().sheet.card_rect()), "%s does not fit on the screen" % event["id"])
	_screen().sheet.close()
	var member: String = simulation.state.households[simulation.state.player_household_id()]["member_ids"][0]
	Life._ask(simulation, "better_job", member, "", ["take", "stay"], "stay")
	var wage: int = simulation.state.people[member]["daily_wage_cents"]
	for minute: int in 900:
		if _screen().ask_card.is_open():
			break
		if not _screen().is_held():
			_screen().advance(1)
		await frames(1)
	await seconds(0.4)
	if _check(await press("Take it"), "a choice in the family was not put to the player"):
		await frames(3)
		_check(int(simulation.state.people[member]["daily_wage_cents"]) > wage, "taking the better job changed nothing")
	_say("%d real events fit their page; a choice was put and answered" % simulation.world["timeline"].size())
