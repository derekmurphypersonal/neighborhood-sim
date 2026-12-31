extends Node
## One game on screen: the street (world_view.gd), the home seen from inside
## (home_view.gd) and the few cards around them (docs/MAIN_CHARACTER.md §6),
## all following the one main character. It advances the simulation in step
## with real time (pace.gd), turns clicks into the action menu and the
## choices into orders, and says what happens to the main character.
##
## main.gd makes one for each game started or loaded, and tells it when
## something of its own (settings, help) covers the screen. Rules live in
## res://sim; nothing here is saved with a game.

signal menu_requested
signal sound_wanted(name: String)
signal tip_shown(tip_id: String)

const Simulation := preload("res://sim/simulation.gd")
const Story := preload("res://sim/reports/story.gd")
const BuildingInfo := preload("res://sim/reports/building_info.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")
const Records := preload("res://sim/state/records.gd")
const WorldView := preload("res://view/world_view.gd")
const HomeView := preload("res://view/home_view.gd")
const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")
const Pace := preload("res://view/pace.gd")
const Choices := preload("res://view/action_choices.gd")
const TalkWords := preload("res://view/talk_words.gd")
const Noticer := preload("res://view/noticer.gd")
const ClockCard := preload("res://view/clock_card.gd")
const YouCard := preload("res://view/you_card.gd")
const StoryCard := preload("res://view/story_card.gd")
const TalkCard := preload("res://view/talk_card.gd")
const ActionMenu := preload("res://view/action_menu.gd")
const AskCard := preload("res://view/ask_card.gd")
const Notices := preload("res://view/notices.gd")
const ButtonRow := preload("res://view/button_row.gd")
const PlaceBadge := preload("res://view/place_badge.gd")
const SidePanel := preload("res://view/side_panel.gd")
const FamilyPanel := preload("res://view/family_panel.gd")
const NeighborsPanel := preload("res://view/neighbors_panel.gd")
const NewsPanel := preload("res://view/news_panel.gd")
const Sheet := preload("res://view/sheet.gd")
const PersonPage := preload("res://view/person_page.gd")
const BuildingPage := preload("res://view/building_page.gd")
const WeekPaper := preload("res://view/week_paper.gd")
const ScreenFx := preload("res://view/screen_fx.gd")
const Tips := preload("res://view/tips.gd")
const SkipCard := preload("res://view/skip_card.gd")
const AwayPage := preload("res://view/away_page.gd")
const HousePage := preload("res://view/house_page.gd")
const NewsPage := preload("res://view/news_page.gd")
const LifeWords := preload("res://view/life_words.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const Skip := preload("res://sim/systems/skip.gd")
const WhileAway := preload("res://sim/reports/while_away.gd")
const History := preload("res://sim/systems/history.gd")
const Weather := preload("res://sim/systems/weather.gd")

const MAX_TICKS_PER_FRAME: int = 240
## While time is passed over, how long each frame may spend simulating.
const SKIP_MS_A_FRAME: int = 28
## The whole screen is the street. With something open on the right, the
## middle of the view moves over to what is left of it.
const MAP_ASIDE: Vector2 = Vector2(-405, -20)
const HOME_LEFT: float = 462.0
const HOME_TOP: float = 84.0
## Left free under the home, for the row of buttons.
const HOME_FOOT: float = 116.0
## The home is not stretched beyond this, however tall the screen.
const HOME_TALLEST: float = 620.0
## The story's facts come from the whole log; often enough, not every frame.
const STORY_EVERY_MS: int = 200
## Orders that send the main character nowhere.
const STAYING: Array[String] = ["ask", "invite", "ask_in", "take_day_off", "stop", "decide", "save_for", "put_by", "take_back", "buy"]
## How long before a guest is due the player is reminded, in minutes.
const GUEST_NOTICE_MINUTES: int = 45
const NIGHT_TIP_MINUTE: int = 22 * 60

var simulation: Simulation
var world_view: WorldView
var home_view: HomeView
var pace: Pace = Pace.new()
var clock_card: ClockCard
var skip_card: SkipCard
var you_card: YouCard
var story_card: StoryCard
var talk_card: TalkCard
var menu: ActionMenu
var ask_card: AskCard
var notices: Notices
var buttons: ButtonRow
var badge: PlaceBadge
var sheet: Sheet
var tips: Tips
## Set by main.gd while settings or help cover the screen.
var covered: bool = false
## Set by main.gd while the window is in the background.
var in_background: bool = false
## True from the start of a game until the player does something.
var waiting: bool = true

var _layer: CanvasLayer
var _root: Control
var _fx: ScreenFx
var _left: VBoxContainer
var _skip_button: Button
var _find_me: Button
## What the one key would do now (P-064), as a button that does it too.
var _nearby_button: Button
var _nearby: Dictionary = {}
var _nearby_ms: int = 0
var _panel: SidePanel
## What is open on the right: "", "home" (the inside of the building the main
## character is in, or home), "family", "neighbors" or "news".
var _open_panel: String = ""
## The player put the home away: it stays so until they come home again.
var _home_dismissed: bool = false
## The building seen from inside, while the main character is in it.
var _was_in: String = ""
var _pending: float = 0.0
var _seen_events: int = 0
var _last_doing: String = ""
var _last_at: String = ""
## How the main character stood with everyone when last looked at.
var _words: Dictionary = {}
var _menu_at: Vector2 = Vector2.ZERO
var _menu_target: Array[String] = ["", ""]
var _story_due: bool = true
var _story_ms: int = 0
var _pointed_step: String = ""
var _day: int = -1
var _week: int = 0
var _map_beside: bool = false
var _slowed_day: int = -1
## The stretch of time being passed over (skip.gd), or {}.
var _skip: Dictionary = {}
## What the open question is: "work" or "life".
var _asked: String = ""
## The arrow keys held down, each as a side of the screen.
var _held: Dictionary = {}
## Something else has begun (a talk, going indoors, work): the arrows do
## nothing until all are let go.
var _arrows_spent: bool = false
## Where the player is steering to, with its fractions; INF when not.
var _steer_at: Vector2 = Vector2.INF
## Lies over the street while time is passed over, so that nothing is clicked.
var _veil: ColorRect
var _veil_day: Label
## Real events of today still to be shown, by ID, until their hour.
var _news_due: Array[String] = []


# --- Setting up ----------------------------------------------------------------

func setup(sim: Simulation) -> void:
	simulation = sim
	name = "PlayScreen"
	if MainCharacter.living_on(sim):
		Skip.end(sim)  # saved while time was being passed over
	world_view = WorldView.new()
	world_view.setup(sim)
	world_view.main_id = main_id()
	world_view.selected_id = main_id()
	add_child(world_view)
	Look.measure(get_viewport())
	world_view.set_map_rect(_map_frame(false), false)
	get_viewport().size_changed.connect(_fit)
	world_view.ground_clicked.connect(_on_ground_clicked)
	world_view.target_clicked.connect(open_menu)
	world_view.follow_changed.connect(func(following: bool) -> void: _find_me.visible = not following)
	_layer = CanvasLayer.new()
	add_child(_layer)
	pace.start(sim)
	_day = sim.clock.day_index
	_week = WeekSummary.week_start(_day)
	_seen_events = sim.state.event_log.size()
	for person_id: String in sim.state.sorted_person_ids():
		if person_id != main_id():
			_words[person_id] = People.standing(sim, person_id)
	_build()
	_was_in = Choices.inside(sim)
	if _was_in != "":
		_look_into(_was_in)
		_set_panel("home", false)
	_after_change(true)
	world_view.start_on(main_id())
	_find_me.visible = false


## Where the middle of the street's view is: aside, with something open on
## the right.
static func _map_frame(beside: bool) -> Rect2:
	return Rect2(MAP_ASIDE if beside else Vector2.ZERO, Look.screen)


static func _home_size() -> Vector2:
	return Vector2(minf(Look.screen.x - float(Look.px(StoryCard.WIDTH)) - 56.0 - HOME_LEFT, 640.0), minf(Look.screen.y - HOME_TOP - HOME_FOOT, HOME_TALLEST))


## The window has changed its size or shape.
func _fit() -> void:
	Look.measure(get_viewport())
	menu.close()
	world_view.set_map_rect(_map_frame(_map_beside), false)
	world_view.fit()
	home_view.size = _home_size()
	if home_view.visible:
		home_view.refresh()
	sheet.fit()
	_clear_the_notch()


## The two things at the middle of the top edge keep below a camera housing.
func _clear_the_notch() -> void:
	for item: Control in [badge, notices]:
		item.position.y += Look.notch - float(item.get_meta("lowered", 0.0))
		item.set_meta("lowered", Look.notch)


func main_id() -> String:
	return simulation.state.main_character_id


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Look.make_theme()
	_layer.add_child(_root)
	_fx = ScreenFx.new()
	_root.add_child(_fx)
	home_view = HomeView.new()
	home_view.position = Vector2(HOME_LEFT, HOME_TOP)
	home_view.size = _home_size()
	home_view.visible = false
	_root.add_child(home_view)
	home_view.setup(simulation, Choices.home_of(simulation))
	home_view.target_clicked.connect(open_menu)

	clock_card = ClockCard.new()
	_root.add_child(clock_card)
	clock_card.setup(simulation)
	clock_card.speed_chosen.connect(choose_speed)
	_veil = ColorRect.new()
	_veil.color = Color(Look.TEAL_DARK, 0.82)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	_veil_day = Look.label("", 40, Look.PAPER, true)
	_veil_day.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_day.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_veil.add_child(_veil_day)
	skip_card = SkipCard.new()
	skip_card.position = Vector2(12, 90)
	_root.add_child(skip_card)
	skip_card.setup()
	skip_card.skip_chosen.connect(start_skip)
	skip_card.stop_requested.connect(stop_skip)
	story_card = StoryCard.new()
	_root.add_child(story_card)
	story_card.setup()
	story_card.show_me.connect(show_me)
	story_card.step_finished.connect(func(_title: String) -> void: sound_wanted.emit("goal"))
	_build_left()
	buttons = ButtonRow.new()
	_root.add_child(buttons)
	buttons.setup()
	buttons.pressed.connect(press)
	tips = Tips.new()
	_root.add_child(tips)
	tips.tip_shown.connect(func(tip_id: String) -> void: tip_shown.emit(tip_id))
	notices = Notices.new()
	_root.add_child(notices)
	notices.setup()

	menu = ActionMenu.new()
	_root.add_child(menu)
	menu.setup(simulation)
	menu.chosen.connect(_on_choice)
	sheet = Sheet.new()
	_root.add_child(sheet)
	sheet.setup()
	sheet.closed.connect(func() -> void:
		sound_wanted.emit("sheet_close")
		buttons.show_open(_open_panel))
	ask_card = AskCard.new()
	_root.add_child(ask_card)
	ask_card.setup()
	ask_card.answered.connect(_on_answered)
	# Over everything, so that it can be read in every view.
	badge = PlaceBadge.new()
	_root.add_child(badge)
	_root.add_child(_veil)
	badge.setup(Describe.place(simulation.area, Choices.home_of(simulation)))
	_clear_the_notch()


## The lower left corner: you, and above you what goes with what you are
## doing now (a conversation, skipping ahead, the way back to you).
func _build_left() -> void:
	_left = Look.column(8)
	_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_left.offset_left = 12
	_left.offset_right = 12
	_left.offset_top = -12
	_left.offset_bottom = -12
	_root.add_child(_left)
	_find_me = Look.button("Back to you", func() -> void: world_view.follow_person(main_id()), "", 13)
	_find_me.tooltip_text = "Bring yourself back to the middle of the view  (F)"
	_find_me.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_find_me.visible = false
	_left.add_child(_find_me)
	_nearby_button = Look.button("", interact, "", 15)
	_nearby_button.tooltip_text = "Press E, or Enter"
	_nearby_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_nearby_button.visible = false
	_left.add_child(_nearby_button)
	_skip_button = Look.button("", _on_skip_pressed, "GoButton", 16)
	_skip_button.custom_minimum_size = Vector2(0, 40)
	_skip_button.visible = false
	_left.add_child(_skip_button)
	talk_card = TalkCard.new()
	_left.add_child(talk_card)
	talk_card.setup(simulation)
	talk_card.end_requested.connect(func() -> void: give({"kind": "stop"}))
	you_card = YouCard.new()
	_left.add_child(you_card)
	you_card.setup(simulation)
	you_card.clicked.connect(func(at: Vector2) -> void: open_menu("person", main_id(), at))


## Large or normal text: the cards are made anew; the game goes on.
func set_large_text(large: bool) -> void:
	if Look.large_text == large:
		return
	Look.large_text = large
	var panel: String = _open_panel
	var seen: Array[String] = tips.seen()
	var tips_on: bool = tips.is_on()
	_root.free()
	_panel = null
	_open_panel = ""
	_build()
	tips.setup(seen, tips_on)
	_find_me.visible = not world_view.is_following()
	if panel != "":
		_set_panel(panel, false)
	_after_change(true)


## After loading: the game waits, and says so.
func welcome_back() -> void:
	_fx.show_day(simulation.clock.day_index, "WELCOME BACK")
	notices.say("Your saved game. Do something, or press play, to carry on.")


## The street alone, without the cards, as a small picture for the saved game.
func picture(picture_size: Vector2i) -> Image:
	_layer.visible = false
	await RenderingServer.frame_post_draw
	var shot: Image = get_viewport().get_texture().get_image()
	_layer.visible = true
	if shot == null or shot.is_empty():
		return null
	# The middle of the view, in the picture's own shape.
	var middle: Vector2 = get_viewport().get_final_transform() * world_view.get_map_rect().get_center()
	var tall: float = float(shot.get_height()) * 0.62
	var wide: float = tall * float(picture_size.x) / float(picture_size.y)
	var part: Rect2i = Rect2i(Rect2(middle - Vector2(wide, tall) / 2.0, Vector2(wide, tall))).intersection(Rect2i(Vector2i.ZERO, shot.get_size()))
	if part.size.x < 8 or part.size.y < 8:
		return null
	var small: Image = shot.get_region(part)
	small.resize(picture_size.x, picture_size.y, Image.INTERPOLATE_LANCZOS)
	return small


# --- Time ------------------------------------------------------------------------

## Whether the clock stands still for something on screen, whatever its speed.
func is_held() -> bool:
	return is_skipping() or covered or in_background or menu.is_open() or sheet.is_open() or ask_card.is_open()


func _process(delta: float) -> void:
	if is_skipping():
		if not covered and not in_background:
			_pass_time()
	elif not is_held():
		_ask_or_tell()
	_steer(delta)
	if not is_held():
		_pending += delta * pace.rate(simulation)
		var ticks: int = mini(int(_pending), MAX_TICKS_PER_FRAME)
		_pending -= float(ticks)
		if ticks > 0:
			advance(ticks)
	# How far into the current minute we are, for smooth walking.
	world_view.camera_held = menu.visible
	world_view.minute_fraction = clampf(_pending, 0.0, 1.0)
	world_view.queue_redraw()
	clock_card.refresh(pace.speed, pace.skipping)
	_fx.set_paused(pace.speed == 0 and not waiting and not is_held())
	notices.set_blocked(_fx.banner_showing())
	tips.set_blocked(is_held() or _fx.banner_showing())
	if _story_due and Time.get_ticks_msec() - _story_ms >= STORY_EVERY_MS:
		_refresh_story(false)


## Passes over time to tomorrow, next week or the next thing that happens.
func start_skip(kind: String) -> void:
	if is_held():
		return
	waiting = false
	menu.close()
	notices.forget_waiting()
	pace.choose(simulation, 0)
	_news_due.clear()
	_skip = Skip.begin(simulation, kind)
	_veil.visible = true
	_root.move_child(skip_card, -1)  # its Stop must be over the veil
	_veil_day.text = Describe.long_date(simulation.clock.day_index)
	# The street holds still: drawing every passing night would only slow it.
	world_view.set_process(false)
	_pending = 0.0


func stop_skip() -> void:
	if is_skipping():
		_skip["target"] = 0


func is_skipping() -> bool:
	return not _skip.is_empty()


## As many minutes as a frame has time for. The street is not drawn walking;
## only the day goes by.
func _pass_time() -> void:
	var until: int = Time.get_ticks_msec() + SKIP_MS_A_FRAME
	var over: bool = simulation.clock.abs_minute() >= int(_skip["target"])
	while not over and Time.get_ticks_msec() < until:
		over = Skip.step(simulation, _skip)
	skip_card.show_passing(simulation.clock.day_index)
	_veil_day.text = Describe.long_date(simulation.clock.day_index)
	if over:
		_end_skip()


func _end_skip() -> void:
	var done: Dictionary = _skip
	_skip = {}
	_veil.visible = false
	_root.move_child(skip_card, clock_card.get_index() + 1)  # under the sheets again
	Skip.end(simulation, done)
	skip_card.show_choices()
	pace.start(simulation)
	pace.choose(simulation, 1)
	@warning_ignore("integer_division")
	var from_day: int = int(done["from"]) / 1440
	for person_id: String in simulation.state.sorted_person_ids():
		if person_id != main_id():
			_words[person_id] = People.standing(simulation, person_id)
	world_view.set_process(true)
	world_view.after_jump()
	_seen_events = simulation.state.event_log.size()
	_day = simulation.clock.day_index
	_week = WeekSummary.week_start(_day)
	_was_in = "?"  # so that the inside is shown afresh
	_after_change(true)
	_note_news(int(done["first_event"]))
	var page: AwayPage = AwayPage.new()
	page.setup(simulation, WhileAway.facts(simulation, done["first_event"], from_day))
	page.news_chosen.connect(show_news)
	_open_sheet("While time went by", page, [], "Carry on")


## Real events of today that have not been shown yet.
func _note_news(first_event: int) -> void:
	var log: Array = simulation.state.event_log
	for index: int in range(first_event, log.size()):
		if log[index]["type"] == "news" and int(log[index]["day"]) == simulation.clock.day_index:
			_news_due.append(log[index]["event_id"])


## A choice in the family waits for an answer, and the day's real news for
## its hour; both only once the main character is up and not in a talk.
func _ask_or_tell() -> void:
	var doing: String = Pace.doing(simulation)
	if waiting or _fx.banner_showing() or doing == "talk" or (doing == "sleep" and simulation.state.main_character()["action"]["started"]):
		return
	var question: Dictionary = LifeWords.question(simulation)
	if not question.is_empty():
		_asked = "life"
		pace.skipping = false
		ask_card.ask(question["title"], question["text"], question["answers"])
		sound_wanted.emit("notice")
		return
	for event_id: String in _news_due:
		var event: Dictionary = History.event_by_id(simulation.world, event_id)
		if simulation.clock.minute_of_day >= History.told_from(event):
			_news_due.erase(event_id)
			show_news(event_id)
			return


## How loud the rain is, 0 to 1: softer from indoors.
func rain_heard() -> float:
	var rain: int = 3 if History.is_now(simulation, "stay_in") else Weather.rain_now(simulation)
	return [0.0, 0.45, 0.7, 1.0][rain] * (0.45 if simulation.state.main_character().get("at", "") == Records.AT_INSIDE else 1.0)


func show_news(event_id: String) -> void:
	var page: NewsPage = NewsPage.new()
	page.setup(History.event_by_id(simulation.world, event_id))
	_news_due.erase(event_id)
	_open_sheet("In the news", page, [], "Carry on")


## Advances the game by some minutes, stopping early when the player is needed.
func advance(minutes: int) -> void:
	for minute: int in minutes:
		simulation.tick()
		if not simulation.state.invitation.is_empty() and int(simulation.state.invitation["at"]) - simulation.clock.abs_minute() == GUEST_NOTICE_MINUTES:
			notices.say("%s. Be at home to let them in." % Describe.invitation_note(simulation))
		var what: String = pace.after_minute(simulation)
		if what != "":
			_pending = 0.0
			_on_pace(what)
			break
	world_view.after_ticks()
	_after_change(false)
	_new_day()


func choose_speed(index: int) -> void:
	waiting = false
	pace.choose(simulation, index)


## Space: stop, or carry on.
func toggle_pause() -> void:
	choose_speed(0 if pace.speed != 0 else 1)


func _on_pace(what: String) -> void:
	match what:
		"ask_work":
			_ask_about_work()
		"skipped":
			notices.forget_waiting()
			if Pace.can_skip(simulation) == "":
				notices.say(_after_skip())
		"slowed":
			# Said once a day; the clock's buttons show it every time.
			if _slowed_day != simulation.clock.day_index:
				_slowed_day = simulation.clock.day_index
				notices.say("Nothing planned just now, so time has slowed. What would you like to do?")


func _after_skip() -> String:
	if _last_doing == "work":
		return "You're finished with work for today."
	if simulation.clock.minute_of_day < 720:
		return "Good morning, %s." % simulation.state.main_character()["given_name"]
	return "You're up and about again."


func _new_day() -> void:
	if simulation.clock.day_index == _day:
		if simulation.clock.minute_of_day >= NIGHT_TIP_MINUTE:
			tips.offer("night")
		return
	_day = simulation.clock.day_index
	_news_due.clear()  # yesterday's
	_note_news(maxi(simulation.state.event_log.size() - 400, 0))
	_fx.show_day(_day)
	var week_now: int = WeekSummary.week_start(_day)
	if week_now != _week:
		var last: int = _week
		_week = week_now
		show_week(last, "The week that was")


func _on_skip_pressed() -> void:
	if pace.skipping:
		pace.skipping = false
	else:
		waiting = false
		pace.skip(simulation)
	_refresh_left()


func _ask_about_work() -> void:
	pace.work_asked(simulation)
	_asked = "work"
	menu.close()
	var work: Dictionary = simulation.work_today()
	var pay: String = Describe.money(int(simulation.state.main_character()["daily_wage_cents"]))
	ask_card.ask("It's nearly time for work", "You leave at %s and are back at about %s." % [Describe.twelve_hour(work["leave"]), Describe.twelve_hour(work["back"])], [
		["go", "Go to work", "Earns %s, paid on Friday" % pay],
		["off", "Take today off", "The day is yours, but you lose %s" % pay],
	])
	sound_wanted.emit("notice")


func _on_answered(answer: String) -> void:
	if _asked == "life":
		give({"kind": "decide", "option": answer})
		return
	if answer == "off":
		give({"kind": "take_day_off"})
	elif not ["talk", "eat", "shop"].has(Pace.doing(simulation)):
		give({"kind": "go_to_work"})
	# In the middle of a talk, a meal or the shopping they finish first, then go.


# --- What the player does --------------------------------------------------------

## Gives the main character an order, or says why not. Doing something sets
## the clock going if it stood still.
func give(order: Dictionary) -> void:
	if _pending < 1.0 and order["kind"] != "decide":
		# Partway through a minute's walk: turn from where they are seen to be.
		order = order.duplicate()
		order["walked_percent"] = roundi(_pending * 100.0)
	var refusal: String = simulation.give_order(main_id(), order)
	if refusal != "":
		notices.say(refusal)
		return
	if order["kind"] != "decide":
		world_view.turn_walk(main_id())
	_pending = 1.0  # it begins at once, not at the next minute
	sound_wanted.emit("order")
	world_view.clear_pointer()
	home_view.clear_pointer()
	if order["kind"] == "take_day_off":
		notices.say("You're taking the day off." if _last_doing != "work" else "You're taking the rest of the day off.")
	if pace.speed == 0 or waiting:
		choose_speed(1)
	# Back to watching yourself, after a look at where to go.
	if not STAYING.has(order["kind"]) and not world_view.is_following():
		world_view.follow_person(main_id())
	_after_change(false)


# --- The arrow keys (P-063) ----------------------------------------------------------

## The one key for whatever is in front of you.
const DO_KEYS: Array[Key] = [KEY_E, KEY_ENTER, KEY_KP_ENTER]
const ARROWS: Dictionary = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
## How near a door, in inches, pushing against the wall goes in.
const DOOR_REACH: float = 66.0


## A key let go is noticed whatever is open.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.is_pressed() and ARROWS.has((event as InputEventKey).keycode):
		_held.erase((event as InputEventKey).keycode)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: Key = (event as InputEventKey).keycode if event is InputEventKey else KEY_NONE
	if DO_KEYS.has(key) and event.is_pressed() and not event.is_echo() and not covered and not is_skipping():
		get_viewport().set_input_as_handled()
		if menu.is_open():
			menu.take()
		elif sheet.is_open():
			sheet.close()
		elif not is_held():
			interact()
		return
	if not ARROWS.has(key) or not event.is_pressed():
		return
	if menu.is_open() and not covered and [KEY_UP, KEY_DOWN].has(key):
		get_viewport().set_input_as_handled()
		menu.move_on(-1 if key == KEY_UP else 1)
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or is_held():
		return
	if _held.is_empty():
		_arrows_spent = false
	_held[key] = ARROWS[key]
	if not _arrows_spent and simulation.state.main_character()["at"] == Records.AT_INSIDE:
		_arrow_indoors(ARROWS[key])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held.clear()


## One press is one move: to the room on that side, or out of the street door
## where the front room has none. Asleep or in the middle of the shopping an
## arrow does nothing.
func _arrow_indoors(toward: Vector2) -> void:
	var me: Dictionary = simulation.state.main_character()
	if me["action"].get("started", false) and ["sleep", "shop"].has(me["action"]["kind"]):
		return
	if Choices.inside(simulation) != "":
		_look_into(me["place_id"])
		var here: String = me["spot"] if me["spot"] != "" else home_view.front_room()
		var room: String = home_view.room_beside(here, toward)
		if room != "":
			give({"kind": "stand_in", "room_id": room})
			return
		# The door is on the right of the front room, toward the street.
		if here != home_view.front_room() or not [Vector2.RIGHT, Vector2.DOWN].has(toward):
			return
	give({"kind": "step_out"})
	_arrows_spent = true


## Walks the main character while arrows are held, straight to where the hand
## says, with no waiting for the next minute.
func _steer(delta: float) -> void:
	var toward: Vector2 = Vector2.ZERO
	for side: Vector2 in _held.values():
		toward += side
	if is_held():
		_arrows_spent = true
	var me: Dictionary = simulation.state.main_character()
	if toward == Vector2.ZERO or _arrows_spent or me["at"] == Records.AT_INSIDE:
		_stop_steering()
		return
	if _steer_at == Vector2.INF:
		if not _begin_steering():
			_arrows_spent = true
			return
	elif me["action"].get("kind", "") != "walk_to" or not me["action"]["started"]:
		# A neighbor has begun a talk, or it is time for work.
		_arrows_spent = true
		_stop_steering()
		return
	if toward.x != 0.0 and toward.y != 0.0:
		toward.y *= 0.5  # two keys: along the way the streets are drawn
	var way: Vector2 = world_view.ground_direction(toward)
	var reach: float = pace.steer_speed() * minf(delta, 0.1)
	var next: Vector2 = Footpaths.step(simulation.area, _steer_at, way * reach)
	if next.distance_to(_steer_at) < reach * 0.9 and _go_in(way):
		return
	_steer_at = next
	simulation.give_order(main_id(), {"kind": "steer", "x": roundi(next.x), "y": roundi(next.y)})
	world_view.steer(main_id(), toward, delta)
	if Time.get_ticks_msec() - _nearby_ms >= STORY_EVERY_MS:
		_nearby_ms = Time.get_ticks_msec()
		_refresh_nearby()


## Takes over from whatever the main character was doing, where they are seen.
func _begin_steering() -> bool:
	var order: Dictionary = {"kind": "stop"}
	if _pending < 1.0:
		order["walked_percent"] = roundi(_pending * 100.0)
	var refusal: String = simulation.give_order(main_id(), order)
	if refusal != "":
		notices.say(refusal)
		return false
	world_view.turn_walk(main_id())
	world_view.clear_pointer()
	if pace.speed == 0 or waiting:
		choose_speed(1)
	pace.skipping = false
	if not world_view.is_following():
		world_view.follow_person(main_id())
	var me: Dictionary = simulation.state.main_character()
	var at: Array = Footpaths.clear_point(simulation.area, int(me["x"]), int(me["y"]))
	_steer_at = Vector2(at[0], at[1])
	simulation.give_order(main_id(), {"kind": "steer", "x": at[0], "y": at[1]})
	pace.steering = true
	_after_change(false)
	return true


func _stop_steering() -> void:
	if _steer_at == Vector2.INF:
		return
	_steer_at = Vector2.INF
	pace.steering = false
	world_view.stop_steering()
	_after_change(false)


## Pushing against the wall beside a door one may use goes in: home, the
## store while it is open, or where one would be asked in.
func _go_in(way: Vector2) -> bool:
	for place: String in simulation.area.sorted_building_ids():
		var door: Array = simulation.area.door_of(place)
		var to_door: Vector2 = Vector2(door[0], door[1]) - _steer_at
		if to_door.length() > DOOR_REACH or to_door.dot(way) <= 0.0:
			continue
		var order: Dictionary = {"kind": "enter" if simulation.area.is_institution(place) else "go_in", "place_id": place}
		if place == Choices.home_of(simulation):
			order = {"kind": "go_home"}
		if simulation.order_refusal(main_id(), order) != "":
			continue
		_arrows_spent = true
		_stop_steering()
		give(order)
		return true
	return false


## Does what is in front of the main character: talk, go in, eat, sleep.
func interact() -> void:
	_nearby = Choices.nearby(simulation)
	if _nearby.is_empty():
		return
	if _nearby.has("order"):
		give(_nearby["order"])
		return
	var at: Vector2 = Look.screen / 2.0
	if simulation.state.main_character()["at"] == Records.AT_OUTSIDE and _nearby["kind"] == "person":
		var person: Dictionary = simulation.state.people[_nearby["id"]]
		at = world_view.to_screen([person["x"], person["y"]])
	open_menu(_nearby["kind"], _nearby["id"], at, true)


func _refresh_nearby() -> void:
	_nearby = Choices.nearby(simulation)
	_nearby_button.visible = not _nearby.is_empty()
	if not _nearby.is_empty():
		_nearby_button.text = "E   %s" % _nearby["label"]


func _on_ground_clicked(x: int, y: int) -> void:
	give({"kind": "walk_to", "x": x, "y": y})


## The menu for something clicked, on the street, in the home or in a panel.
func open_menu(kind: String, id: String, at: Vector2, by_key: bool = false) -> void:
	var made: Dictionary = Choices.menu_for(simulation, kind, id)
	if made.is_empty():
		return
	_menu_target = [kind, id]
	_menu_at = at
	menu.open(made, at, by_key)


## What the menu is about: [kind, id].
func menu_target() -> Array:
	return _menu_target


func _on_choice(choice: Dictionary) -> void:
	match choice["then"]:
		"about":
			if _menu_target[0] == "person":
				show_person(_menu_target[1])
			else:
				show_building(_menu_target[1])
		"house":
			show_house()
		"talk":
			_menu_target = ["person", choice["person_id"]]
			menu.open(Choices.approaches(simulation, choice["person_id"]), _menu_at)
		_:
			give(choice["order"])


## "Show me": points at the next step's place or person, at home or outside.
func show_me(target: Dictionary) -> void:
	world_view.clear_pointer()
	home_view.clear_pointer()
	var kind: String = target["kind"]
	var id: String = target["id"]
	var at_home: bool = kind == "room"
	if kind == "person":
		if id == main_id():
			world_view.follow_person(id)
			return
		var person: Dictionary = simulation.state.people[id]
		at_home = person["at"] == Records.AT_INSIDE and [Choices.home_of(simulation), Choices.inside(simulation)].has(person["place_id"])
		if at_home:
			_look_into(person["place_id"])
	elif at_home:
		_look_into(Choices.home_of(simulation))
	if at_home:
		_set_panel("home")
		home_view.point_at(kind, id)
		return
	if _open_panel == "home":
		_home_dismissed = true
		_set_panel("")
	world_view.point_at(kind, id)


## Shows where someone or something is, from the lists and pages.
func find(kind: String, id: String) -> void:
	if kind == "news":
		show_news(id)
		return
	sheet.close()
	if kind == "person" and simulation.state.people[id]["at"] == Records.AT_OFFMAP:
		notices.say("%s isn't on the street just now." % Describe.given_name(simulation, id))
		return
	show_me({"kind": kind, "id": id})


# --- Panels and sheets -------------------------------------------------------------

## One of the buttons at the lower right: opens its panel, or puts it away.
func press(id: String) -> void:
	match id:
		"week":
			show_week(_week, "Your week so far")
			buttons.show_open("week")
		"menu":
			menu_requested.emit()
			buttons.show_open("menu")
		_:
			if id == "home":
				_home_dismissed = _open_panel == "home"
				_look_into(Choices.inside(simulation))
			_set_panel("" if _open_panel == id else id)
			sound_wanted.emit("sheet_open" if _open_panel != "" else "sheet_close")


func open_panel() -> String:
	return _open_panel


func panel() -> SidePanel:
	return _panel


func _set_panel(id: String, animate: bool = true) -> void:
	# A list put away gives the home its place back while you are in it.
	if id == "" and _open_panel != "home" and not _home_dismissed and Choices.inside(simulation) != "":
		id = "home"
	_open_panel = id
	if _panel != null:
		_panel.queue_free()
		_panel = null
	home_view.visible = id == "home"
	if id == "home":
		home_view.refresh()
	elif id != "":
		_panel = {"family": FamilyPanel, "neighbors": NeighborsPanel, "news": NewsPanel}[id].new()
		_root.add_child(_panel)
		_root.move_child(_panel, home_view.get_index() + 1)
		_panel.setup(simulation)
		_panel.close_requested.connect(func() -> void: _set_panel(""))
		_panel.target_clicked.connect(open_menu)
		_panel.find_requested.connect(find)
		if _panel is FamilyPanel:
			(_panel as FamilyPanel).order_chosen.connect(func(choice: Dictionary) -> void: give(choice["order"]))
			(_panel as FamilyPanel).house_requested.connect(show_house)
	buttons.show_open(id)
	var beside: bool = id != ""
	if beside != _map_beside:
		_map_beside = beside
		world_view.set_map_rect(_map_frame(beside), animate)


## Esc: puts away whatever is on top. Returns false if there was nothing.
func escape() -> bool:
	if ask_card.is_open():
		return true  # it wants an answer
	if menu.is_open():
		menu.close()
	elif sheet.is_open():
		sheet.close()
	elif _open_panel != "":
		_home_dismissed = _open_panel == "home" or _home_dismissed
		_set_panel("")
	else:
		return false
	return true


func show_person(person_id: String) -> void:
	var page: PersonPage = PersonPage.new()
	page.setup(simulation, person_id)
	page.person_chosen.connect(show_person)
	var actions: Array = [["Find on the street", find.bind("person", person_id), "Close this page and show where they are"]]
	_open_sheet("About you" if person_id == main_id() else "About %s" % Describe.given_name(simulation, person_id), page, actions)


func show_building(building_id: String) -> void:
	var page: BuildingPage = BuildingPage.new()
	page.setup(simulation, BuildingInfo.describe(simulation, building_id), main_id())
	page.person_chosen.connect(show_person)
	_open_sheet("About %s" % simulation.area.buildings[building_id]["label"], page)


## What to save up for. Stays open while the player puts money by.
func show_house() -> void:
	var page: HousePage = HousePage.new()
	page.setup(simulation)
	page.order_chosen.connect(func(order: Dictionary) -> void:
		var refusal: String = simulation.give_order(main_id(), order)
		if refusal != "":
			notices.say(refusal)
		else:
			sound_wanted.emit("payday" if order["kind"] == "buy" else "order")
		_after_change(false)
		page.fill()
		sheet.fit())
	_open_sheet("For the house", page, [], "Done")


func show_week(first_day: int, title: String) -> void:
	var page: WeekPaper = WeekPaper.new()
	page.setup(simulation, first_day)
	_open_sheet(title, page, [], "Carry on")


func _open_sheet(title: String, page: Control, actions: Array = [], close_label: String = "Close") -> void:
	menu.close()
	sound_wanted.emit("sheet_open")
	sheet.open(title, page, actions, close_label)


# --- What happens ------------------------------------------------------------------

## Brings the cards up to date with the simulation, and says what is new.
func _after_change(quietly: bool) -> void:
	var me: Dictionary = simulation.state.main_character()
	for person_id: String in simulation.state.sorted_person_ids():
		var doing: String = "Walking" if person_id == main_id() and pace.steering else Describe.activity(simulation, simulation.state.people[person_id])
		world_view.show_activity(person_id, doing)
	var log: Array = simulation.state.event_log
	for index: int in range(_seen_events, log.size()):
		if not quietly:
			_announce(log[index])
	_seen_events = log.size()
	if not quietly:
		_hear(me)
	_last_doing = Pace.doing(simulation)
	_last_at = me["at"]
	_follow_home(quietly)
	you_card.refresh("Walking" if pace.steering else "")
	talk_card.refresh()
	_refresh_left()
	if home_view.visible:
		home_view.refresh()
	if _panel != null:
		_panel.refresh()
	_story_due = true
	if quietly:
		_refresh_story(true)


func _announce(event: Dictionary) -> void:
	if event["type"] == "greeted" and event["how"] == "hello":
		if simulation.state.main_character()["at"] == Records.AT_INSIDE:
			notices.say(Describe.event(simulation, event) if People.have_met(simulation, event["person_id"]) else "Someone in here says hello.")
		else:
			world_view.greet(event["person_id"], _hello(event["person_id"]))
		tips.offer("hello")
		return
	if Noticer.is_conversation_of(event, main_id()):
		var other: String = event["b"] if event["a"] == main_id() else event["a"]
		talk_card.show_result(TalkWords.result(simulation, event, _words.get(other, "Stranger")))
		_words[other] = People.standing(simulation, other)
		tips.offer("talk")
		return
	var line: String = Noticer.line(simulation, event)
	if line == "":
		return
	notices.say(line)
	if event["type"] == "incident":
		tips.offer("mark")
	sound_wanted.emit("payday" if event["type"] == "payday" else "notice")
	if event["type"] == "payday":
		tips.offer("payday")


## What a neighbor calls out: warmer the better they know you.
func _hello(person_id: String) -> String:
	var minute: int = simulation.clock.minute_of_day
	var time: String = "Good morning" if minute < 720 else ("Good afternoon" if minute < 1080 else "Good evening")
	var mine: String = simulation.state.main_character()["given_name"]
	match People.standing(simulation, person_id):
		"Stranger", "Acquaintance": return "%s!" % time
		"Friendly": return "%s, %s!" % [time, mine]
		"Friend": return "%s! There you are!" % mine
	return "%s." % time


## A door for going out and coming in, and a chime as a talk begins.
func _hear(me: Dictionary) -> void:
	if _last_at != me["at"] and (_last_at == Records.AT_INSIDE or me["at"] == Records.AT_INSIDE):
		sound_wanted.emit("door_close" if me["at"] == Records.AT_INSIDE else "door_open")
	if me["at"] == Records.AT_OUTSIDE:
		tips.offer("look")
	if Pace.doing(simulation) == "talk" and _last_doing != "talk":
		sound_wanted.emit("talk")


## The inside of a building opens by itself when the main character comes in,
## at home, in the store or at a neighbor's (P-072), and closes when they go out.
func _follow_home(quietly: bool) -> void:
	var now_in: String = Choices.inside(simulation)
	if now_in == _was_in:
		return
	_was_in = now_in
	_home_dismissed = false
	_look_into(now_in)
	if now_in != "" and now_in != Choices.home_of(simulation) and not quietly:
		tips.offer("inside")
	if now_in != "" and _open_panel == "":
		_set_panel("home", not quietly)
	elif now_in == "" and _open_panel == "home":
		_set_panel("", not quietly)


## Which building the inside view shows; home when it is none in particular.
func _look_into(building_id: String) -> void:
	var shown: String = building_id if building_id != "" else Choices.home_of(simulation)
	buttons.show_inside(shown == Choices.home_of(simulation))
	if home_view.building_id != shown:
		home_view.setup(simulation, shown)


func _refresh_left() -> void:
	_refresh_nearby()
	var why: String = Pace.can_skip(simulation)
	_skip_button.visible = why != "" or pace.skipping
	if pace.skipping:
		_skip_button.text = "Skipping ahead...  (press to stop)"
	elif why != "":
		_skip_button.text = "Skip ahead until you're %s" % ("up" if why == "asleep" else "back from work")


## What the main character is doing about the story's next step already.
func _under_way(story: Dictionary) -> String:
	var action: Dictionary = simulation.state.main_character()["action"]
	for step: Dictionary in story["steps"]:
		if step["id"] != story["next_id"] or action.is_empty() or action["source"] != "player":
			continue
		var target: Dictionary = step["target"]
		var about_it: bool = false
		match str(target["kind"]):
			"person":
				about_it = action["kind"] == "call_on" and action["other_id"] == target["id"]
			"building":
				about_it = ["shop", "bring_meals"].has(action["kind"]) and action["place_id"] == target["id"]
			"room":
				about_it = action["place_id"] == Choices.home_of(simulation) \
						and simulation.area.room_of_kind(action["place_id"], str(action["room_kind"])) == target["id"]
		if about_it:
			return Describe.activity(simulation, simulation.state.main_character())
	return ""


func _refresh_story(quietly: bool) -> void:
	_story_due = false
	_story_ms = Time.get_ticks_msec()
	var story: Dictionary = Story.current(simulation.state, simulation.world, simulation.clock)
	for step: Dictionary in story["steps"]:
		# A room that is of no use just now says why (you're not hungry yet).
		if step["target"]["kind"] == "room" and not step["done"] and not step["can_do_now"]:
			var why: String = simulation.order_refusal(main_id(), {"kind": "use_room", "room_id": step["target"]["id"]})
			if why != "" and not Pace.doing(simulation) == "work":
				step["how"] = why + " This will keep."
	story_card.refresh(story, _under_way(story), quietly)
	# The very first step is pointed out without being asked.
	if waiting and _pointed_step == "" and not story_card.next_step().is_empty():
		_pointed_step = story["next_id"]
		if story_card.next_step()["target"]["kind"] == "room" and _open_panel == "home":
			home_view.point_at("room", story_card.next_step()["target"]["id"])
