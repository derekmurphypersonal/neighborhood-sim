extends Node2D
## Draws the street and the people on it in an isometric projection: lawns,
## sidewalks, gabled houses with windows, trees, street lamps and small
## figures, lit by a day-and-night cycle. One of those people is the main
## character (main_id), and the view is built round them: it starts close in
## on them and follows them, they carry a marker nobody else has, and they
## show through whatever stands in front of them.
##
## Presentation only: reads simulation state, changes nothing. Decorations
## (trees, shrubs, parked cars, lamps, paint colors, a cat and a dog) are
## invented, chosen deterministically from IDs, and never stored in
## simulation state (D-058).
##
## THE CAMERA. Everything in the world hangs under one node, _stage, whose
## own coordinates are the "flat" point of a place (_flat): isometric, in
## inches. Moving or zooming the camera moves that node and draws nothing
## again. Each layer under it keeps what it drew, at the zoom it was drawn
## for; after a zoom settles they are redrawn a few a frame.
##
## WHICH WAY ROUND. The view sees two sides of each house. If the player's
## front door is not on one of them, the whole street is looked at from the
## other end: _shown() turns a place half round, for drawing only, and
## _area_of() turns a click back. area holds the turned copy; everything
## that comes in or goes out of this file is in the area's own coordinates.

## A click on open ground, in whole inches, in the area's coordinates.
signal ground_clicked(x: int, y: int)
## A click, left or right, on something: kind "person" or "building", its ID,
## and the point on the screen.
signal target_clicked(kind: String, id: String, at: Vector2)
## The camera has begun or stopped following the main character.
signal follow_changed(following: bool)

const Look := preload("res://view/look.gd")
const Simulation := preload("res://sim/simulation.gd")
const Area := preload("res://sim/world/area.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const History := preload("res://sim/systems/history.gd")
const Records := preload("res://sim/state/records.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")
const Pastimes := preload("res://sim/systems/pastimes.gd")
const Weather := preload("res://sim/systems/weather.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const FigureArt := preload("res://view/figure_art.gd")

## The part of the screen the street is framed in: all of it.
const MAP_RECT: Rect2 = Rect2(0, 0, 1280, 720)
const FOOT: float = 12.0
const STORY_HEIGHT_INCHES: float = 120.0
## A half story (1½) adds a low knee wall under a steeper roof.
const HALF_STORY_KNEE_INCHES: float = 36.0
const GARAGE_WALL_INCHES: float = 96.0
const STORE_BRICK: Color = Color(0.68, 0.38, 0.31)
const CHILD_AGE: int = 13

const ZOOM_MIN: float = 0.8
const ZOOM_MAX: float = 5.0
const ZOOM_STEP: float = 1.15
## How close the view starts: pixels to the foot, so that the home and the
## houses next to it fill the screen.
const START_PIXELS_PER_FOOT: float = 5.8
const DRAG_THRESHOLD: float = 5.0
## Pixels moved for one step of a trackpad's two-finger slide.
const PAN_GESTURE_SPEED: float = 14.0

const BUBBLE_FRESH_MS: int = 4500
const FLICKER_STEP_MS: int = 1000
const BUBBLE_POP_MS: int = 180
const FLOAT_MS: int = 2600
const TOAST_MS: int = 4500
const MAX_FLOATS: int = 14
const RIPPLE_MS: int = 480
const DOOR_SWING_MS: int = 1000
const WAVE_MS: int = 1000
const ORDER_FADE_IN_MS: int = 180
const ORDER_FADE_OUT_MS: int = 600
## How quickly the camera closes on whoever it follows (share per second).
const FOLLOW_EASE: float = 5.0
## Someone followed is never further from the middle than this share of the frame.
const FOLLOW_SLACK: float = 0.24

## Game minutes (of the day) when kitchen stoves and furnaces send smoke up
## the chimney: early morning, midday and supper. Invented, for atmosphere.
const SMOKE_TIMES: Array[Vector2i] = [Vector2i(360, 510), Vector2i(690, 810), Vector2i(1020, 1170)]
const FLOWER_COLORS: Array[Color] = [
	Color(0.86, 0.22, 0.20), Color(0.97, 0.82, 0.25), Color(0.98, 0.97, 0.93), Color(0.95, 0.58, 0.70),
]
const WASHING: Array[Color] = [
	Color(0.98, 0.97, 0.93), Color(0.70, 0.82, 0.92), Color(0.95, 0.70, 0.72), Color(0.96, 0.90, 0.62), Color(0.80, 0.88, 0.76),
]

# The interface palette (shared with the HUD).
const PAPER: Color = Color("#F3E9D2")
const TEAL: Color = Color("#2F5D62")
const TEAL_DARK: Color = Color("#22474B")
const MUSTARD: Color = Color("#E0A526")
const CHERRY: Color = Color("#B5442F")
const INK: Color = Color("#3B2F2A")

# The world palette.
const COLOR_GRASS: Color = Color(0.53, 0.65, 0.42)
const COLOR_GRASS_DARK: Color = Color(0.44, 0.56, 0.35)
const COLOR_GRASS_LIGHT: Color = Color(0.62, 0.73, 0.48)
const COLOR_LAWN: Color = Color(0.58, 0.70, 0.45)
const COLOR_ASPHALT: Color = Color(0.40, 0.40, 0.42)
const COLOR_CURB: Color = Color(0.70, 0.69, 0.65)
const COLOR_SIDEWALK: Color = Color(0.83, 0.81, 0.75)
const COLOR_PATH: Color = Color(0.80, 0.76, 0.66)
const COLOR_FENCE: Color = Color(0.95, 0.94, 0.90)
const COLOR_TRUNK: Color = Color(0.40, 0.29, 0.20)
const COLOR_TRIM: Color = Color(0.97, 0.96, 0.92)
const COLOR_GLASS: Color = Color(0.56, 0.67, 0.76)
const COLOR_LIT: Color = Color(1.0, 0.86, 0.48)
const COLOR_OUTLINE: Color = Color(0.20, 0.17, 0.15)
const COLOR_PLAYER: Color = Color(0.22, 0.42, 0.78)
const COLOR_NEIGHBOR: Color = Color(0.80, 0.45, 0.20)
const COLOR_TALK: Color = Color(1.0, 0.86, 0.30)

const SIDING: Array[Color] = [
	Color(0.94, 0.90, 0.79), Color(0.95, 0.95, 0.92), Color(0.96, 0.88, 0.62),
	Color(0.75, 0.86, 0.76), Color(0.74, 0.83, 0.90), Color(0.93, 0.76, 0.68),
	Color(0.74, 0.77, 0.69),
]
const ROOFS: Array[Color] = [
	Color(0.34, 0.34, 0.37), Color(0.46, 0.34, 0.28), Color(0.34, 0.43, 0.39), Color(0.55, 0.31, 0.26),
]
const DOORS: Array[Color] = [
	Color(0.62, 0.20, 0.17), Color(0.18, 0.36, 0.38), Color(0.16, 0.27, 0.21), Color(0.80, 0.58, 0.16),
]
const CAR_PAINT: Array[Color] = [
	Color(0.55, 0.78, 0.74), Color(0.86, 0.52, 0.46), Color(0.92, 0.86, 0.60), Color(0.50, 0.60, 0.78),
]
## Shutters are dark so they stand out against the pale siding.
const SHUTTERS: Array[Color] = [
	Color(0.18, 0.32, 0.25), Color(0.20, 0.25, 0.34), Color(0.46, 0.20, 0.18), Color(0.17, 0.17, 0.18), Color(0.28, 0.38, 0.40),
]
const CURTAINS: Array[Color] = [
	Color(0.98, 0.96, 0.90), Color(0.97, 0.84, 0.84), Color(0.98, 0.92, 0.70), Color(0.84, 0.92, 0.88),
]
const BLOSSOMS: Array[Color] = [Color(0.97, 0.76, 0.84), Color(0.99, 0.95, 0.95)]
const TULIPS: Array[Color] = [
	Color(0.88, 0.16, 0.20), Color(0.99, 0.80, 0.18), Color(0.96, 0.46, 0.62), Color(0.99, 0.97, 0.93),
]
const BIKE_PAINT: Array[Color] = [Color(0.72, 0.18, 0.16), Color(0.20, 0.38, 0.64), Color(0.20, 0.46, 0.30)]
const COLOR_HAZE: Color = Color(0.77, 0.82, 0.74)
const COLOR_CONCRETE: Color = Color(0.74, 0.72, 0.67)
const COLOR_WIRE: Color = Color(0.16, 0.15, 0.14)
const PORCH_DEPTH: float = 7.0 * FOOT
const POLE_HEIGHT: float = 25.0 * FOOT

var simulation: Simulation
## The area as drawn: the simulation's own, or a copy turned half round.
var area: Area
## True while a menu is open beside something on the street.
var camera_held: bool = false
## The person the player plays ("" = none).
var main_id: String = ""
## Who is looked at when there is no main character.
var selected_id: String = ""
var minute_fraction: float = 1.0

## How many names the street shows. HOUSEHOLD is the calm one: what the main
## character is doing, whoever they are talking with, and whoever is under the
## pointer. ALL adds a name over everyone they know. NONE: only the pointer.
const LABELS_ALL := 0
const LABELS_HOUSEHOLD := 1
const LABELS_NONE := 2
var label_mode: int = LABELS_HOUSEHOLD:
	set(value):
		label_mode = clampi(value, LABELS_ALL, LABELS_NONE)
## The small overview map in the bottom-right corner, off unless asked for.
var minimap_visible: bool = false

## The screen area the map is framed in; set_map_rect() moves it.
var map_rect: Rect2 = MAP_RECT
## An easing change of the map's frame: from, to, and when it began (ms).
var _map_from: Rect2 = MAP_RECT
var _map_to: Rect2 = MAP_RECT
var _map_since: int = -100000
const MAP_EASE_MS: int = 350
## Where labels may sit.
var _label_area: Rect2 = MAP_RECT

# The camera: the flat point in the middle of the frame, and the zoom.
var _centre: Vector2 = Vector2.ZERO
var _zoom: float = 1.0
var _zoom_target: float = 1.0
var _zoom_anchor: Vector2 = Vector2.ZERO
var _base_scale: float = 0.1
## What the drawing functions work in: pixels to the inch, and where the flat
## origin lies. On the screen's own layers they are the camera's; while a
## layer of the world is painted they are that layer's (see _paint).
var _scale: float = 0.1
var _offset: Vector2 = Vector2.ZERO
## While painting: the part of the world's plane worth drawing on.
var _clip: Rect2 = Rect2()

var _press_at: Vector2 = Vector2.ZERO
var _pressing: bool = false
var _dragging: bool = false
## The pointer; off the screen while it is over a panel.
var _hover: Vector2 = Vector2(-1000, -1000)

# Following, glancing and pointing.
var _following: bool = false
## Who is followed when it is not the main character ("" = the main character).
var _follow_id: String = ""
## A glide of the camera to somewhere: {"kind", "id", "point", "until"}.
var _focus: Dictionary = {}
## The "Show me" guide: what is marked, and the glance there and back:
## {"from" (flat point), "since" (ms)}; empty when not glancing.
var _pointer_kind: String = ""
var _pointer_id: String = ""
var _glance: Dictionary = {}
const GLANCE_GO_MS: int = 900
const GLANCE_STAY_MS: int = 1500
const GLANCE_BACK_MS: int = 900
## No glance at something this near the main character (feet) and in view.
const GLANCE_NEAR_FEET: float = 45.0

var _font: Font
var _ambient: Color = Color.WHITE
var _night: float = 0.0
var _golden: float = 0.0
var _spring: bool = false
## How far the leaves have turned, 0 to 1; whether they are down; and whether
## snow lies or is falling (the game's own weather, sim/systems/weather.gd).
var _autumn: float = 0.0
var _bare: bool = false
var _snowy: bool = false
## How much of the ground the snow hides, 0 to 1; how deep it lies, in tenths
## of an inch; how hard rain and snow fall now, 0 to 3; how wet the ground is
## and how grey the sky, 0 to 1.
var _cover: float = 0.0
var _depth: int = 0
var _raining: int = 0
var _snowing: int = 0
var _wet: float = 0.0
var _grey: float = 0.0
## Where puddles stand after rain: [place, size], in the streets.
var _puddles: Array = []
## 1, or -1 when the street is drawn turned half round.
var _turn: float = 1.0

# People as drawn. A person walks a little behind the simulation, which moves
# them a minute's walk at a time, so that the figure sets off, walks and
# arrives smoothly at every speed.
## person_id -> {"line" (PackedVector2Array of places), "total", "base",
## "done" (inches along it), "speed", "face"} for each person seen walking.
var _walkers: Dictionary = {}
## A power failure, and a storm, from the record of real events.
var _blackout: bool = false
var _stormy: bool = false
## Everyone outdoors: person_id -> place, and -> screen point of their feet.
var _places: Dictionary = {}
var _screen_positions: Dictionary = {}
## person_id -> FigureArt's subject, and -> Figure node.
var _subjects: Dictionary = {}
var _figures: Dictionary = {}
## person_id -> which way they last faced, -1 or 1.
var _faces_to: Dictionary = {}
## Who is being steered by hand ("" for nobody), and where in their stride.
var _steered: String = ""
var _stride: float = 0.0
## How tall a grown man is drawn now, and what his pictures are drawn at.
var _figure_height: float = 40.0
var _figure_baked: float = 40.0
## Pixels per foot times this is a grown man's height: people are drawn a
## good deal larger than life beside the houses, so that they can be told apart.
const FIGURE_FEET: float = 9.8
const FIGURE_MIN: float = 24.0
const FIGURE_MAX: float = 88.0
const WALK_FRAMES: int = 8
## Seconds the figure trails behind the simulation, and its slowest walk.
const WALK_LAG: float = 0.35
const WALK_MIN_SPEED: float = 14.0 * FOOT

## person_id -> {"text": String, "since": int}
var _bubbles: Dictionary = {}
## Each: {"text", "point" (place), "lift" (pixels), "since", "color"}
var _floats: Array = []
## Each: {"text", "since"}
var _toasts: Array = []
var _bubble_box: StyleBoxFlat
var _toast_box: StyleBoxFlat
var _pill_box: StyleBoxFlat
var _you_box: StyleBoxFlat
var _home_pill: StyleBoxFlat
var _mini_box: StyleBoxFlat
var _sign_box: StyleBoxFlat
var _tag_box: StyleBoxFlat

# Decoration, worked out once from the area (world inches).
var _trees: Array = []      # {"x", "y", "size", "shade", "evergreen"}
var _shrubs: Array = []     # {"x", "y", "size", "shade"}
var _lamps: Array = []      # {"x", "y"}
var _cars: Array = []       # {"x", "y", "along_x", "paint"}
var _tufts: Array = []      # {"x", "y", "light"}
var _fences: Array = []     # [[a, b], ...] world segments
var _walks: Array = []      # [door_point, street_point]
## Garage driveways: [garage_point, curb_point, width] (invented, D-058).
var _drives: Array = []
## Each street segment as drawn: {street_id, a, b, along, across, half}, with
## the ends that lead off the map (an exit there) run on into the haze. A
## street that ends at another (no exit at that end) stops at its centre line.
var _runs: Array = []
## The parts of the curb lines, gutters and wheel tracks that are not inside
## another street's roadway, as [a, b] or [a, b, width] in world inches.
var _curbs: Array = []
var _gutters: Array = []
var _tracks: Array = []
var _flowers: Array = []    # {"x", "y", "dots": [[dx, dy, Color], ...]}
var _mailboxes: Array = []  # {"x", "y", "along" (Vector2, world), "paint"}
var _clotheslines: Array = []  # {"a", "b" (world Vector2), "items": [[t, width, drop, Color], ...]}
## building_id -> Vector3(x, y, z) of the top of its chimney (houses only)
var _chimneys: Dictionary = {}
var _clouds: Array = []     # {"x", "y", "blobs": [[dx, dy, radius], ...]}
## The area cloud shadows drift across, wrapping round at the edges.
var _world_bounds: Rect2 = Rect2()
## All lots together; the world fades into haze beyond them.
var _lot_bounds: Rect2 = Rect2()
## building_id -> {"out", "along_x", "shutter", "curtain", "cafe", "porch",
## "dormer", "bay", "bay_wall", "bay_u", "awning_wall", "flicker"}
var _styles: Dictionary = {}
var _patches: Array = []    # {"x", "y", "r", "color"}: soft blotches in the grass
var _mists: Array = []      # {"x", "y", "r", "stretch", "phase", "speed"}: early-morning mist
var _stripes: Array = []    # [Vector2 corner, Vector2 opposite corner]: mowing stripes
var _poles: Array = []      # {"x", "y", "across", "transformer"}
var _wires: Array = []      # {"a", "b" (world Vector2), "across", "t0", "t1"}: pieces of a span
var _hydrants: Array = []   # {"x", "y"}
var _drains: Array = []     # {"x", "y", "along", "inward"}
var _cans: Array = []       # {"x", "y"}
var _bicycles: Array = []   # {"x", "y", "along", "lean", "paint"}
var _wagons: Array = []     # {"x", "y", "along"}
var _tulips: Array = []     # {"a", "b", "colors"}
var _glints: Array = []     # {"x", "y", "phase"}: lamplight catching the street at night
# Kinds of thing that stand up from the ground, for the drawing order.
enum {KIND_BUILDING, KIND_TREE, KIND_SHRUB, KIND_LAMP, KIND_CAR, KIND_FENCE, KIND_FLOWERS, KIND_MAILBOX, KIND_CLOTHESLINE,
		KIND_POLE, KIND_WIRE, KIND_HYDRANT, KIND_CAN, KIND_BICYCLE, KIND_WAGON, KIND_TULIPS, KIND_PERSON, KIND_CAT, KIND_DOG}
## Everything that stands still, sorted once from the back of the view to
## the front (the order does not change with zoom or panning). Each:
## [order, bias (pixels), kind, item, x, y (world), radius, height (inches)].
var _statics: Array = []
## Building IDs in order, and each building's footprint as a rectangle.
var _building_ids: Array = []
var _rects: Dictionary = {}
## building_id -> [people inside, of whom asleep], counted when they change
var _inside: Dictionary = {}

## A cat and a dog, invented like the rest of the decoration. The cat:
## {"route" (Array of Vector3: world x, y and height, from its step to its
## place on a fence), "coat", "offset" (seconds), "face"}. The dog: {"a", "b"
## (world Vector2, the ends of its run), "coat", "ear", "offset"}. Empty if
## there is no good place for one.
var _cat: Dictionary = {}
var _dog: Dictionary = {}
## Where each is this frame: {"at" (Vector3), "pose", "face" (1 right, -1 left), "step"}
var _cat_now: Dictionary = {}
var _dog_now: Dictionary = {}

## The minimap: a paper card in the map's bottom-right corner. Its picture
## of the lots, street and buildings is worked out once, in its own pixels.
const MINIMAP_RECT: Rect2 = Rect2(752, 400, 146, 98)
const MINIMAP_PAD: float = 7.0
## Unscaled isometric bounds of the area, and how they map onto the card.
var _mini_bounds: Rect2 = Rect2()
var _mini_scale: float = 1.0
var _mini_origin: Vector2 = Vector2.ZERO
## [lots, street, buildings] as polygons in screen pixels; buildings as
## [polygon, kind] with kind 0 house, 1 the player's home candidate, 2 store.
var _mini_lots: Array[PackedVector2Array] = []
var _mini_street: Array[PackedVector2Array] = []
var _mini_buildings: Array = []  # [building_id, polygon]
## How much of the minimap shows (eases between 0 and 1), and whether the
## pointer is dragging on it.
var _mini_alpha: float = 0.0
## Where the card is now (the map's bottom-right corner), and how far that is
## from where its picture was worked out.
var _minimap_rect: Rect2 = MINIMAP_RECT
var _mini_shift: Vector2 = Vector2.ZERO
var _mini_dragging: bool = false
## Whether it was last wanted, and when (ms) that last changed: the fade is
## timed by the clock on the wall, not by frames.
var _mini_want: bool = false
var _mini_since: int = -100000
const MINIMAP_FADE_MS: int = 220

## A picture that keeps what it drew until asked again. In the world it is
## drawn at some zoom ("baked", pixels to the inch) and scaled back by the
## same, so that the camera's own scale brings it to size.
class Layer extends Node2D:
	var painter: Callable
	## What the layer showed when last drawn; drawn again when it differs.
	var key: Array = []
	var baked: float = 0.0
	var shown: bool = true

	func _draw() -> void:
		painter.call(self)

## One person on the street: a node at their feet holding a picture for each
## pose they have been seen in, one of them showing. Pictures are drawn once
## and reused, whatever the light (which tints the node) or the camera.
class Figure extends Node2D:
	var person_id: String = ""
	var poses: Dictionary = {}      # pose key -> Layer
	var current: int = -1
	var baked: float = 0.0
	## For the main character: the pale edge behind each pose, and the ring.
	var edges: Dictionary = {}
	var ring: Layer = null
	var draw_index: int = -1
	var hidden_behind: bool = false

## The layers that are not one per thing. Those of the world, from the ground
## up (the things that stand on it come between SOFT and SMOKE), and then
## those of the screen.
enum {PAINT_GROUND, PAINT_SHADOWS, PAINT_SOFT, PAINT_UNDER, PAINT_SMOKE,
		PAINT_SKY, PAINT_BIRDS, PAINT_MARKS, PAINT_TOP,
		PAINT_STATIC, PAINT_DRIFT, PAINT_CAT, PAINT_DOG, PAINT_PIN, PAINT_PARTY, PAINT_INCIDENT}
const WORLD_LAYERS: int = 5
const SCREEN_LAYERS: int = 4
## Draw indices under _stage: each still thing has a block of 64.
const SLOT: int = 64
const TOP_INDEX: int = 1000000
## How many layers that are only out of date (light, zoom) are redrawn a frame.
const REDRAWS_A_FRAME: int = 5
## Things this close to the edge of the screen (pixels) are drawn ahead of need.
const DRAW_AHEAD: float = 260.0
## Steps the changing light is taken in.
const LIGHT_STEP: float = 0.03

## Where the drawing calls go: the layer being drawn.
var _cv: CanvasItem
var _stage: Node2D
var _layers: Array[Layer] = []
var _static_layers: Array[Layer] = []
## static index -> a layer just in front of it for what drifts about it:
## petals from a tree in bloom by day, moths round a lit lamp at night.
var _drift_layers: Dictionary = {}
var _cat_layer: Layer
var _dog_layer: Layer
## What stands in the middle of a gathering on the street.
var _party_layer: Layer
var _incident_layer: Layer
## The main character's pin, shown over a building they are in or at the
## screen's edge when they are out of view.
var _pin: Layer
var _pin_direction: Vector2 = Vector2.DOWN
var _silhouette: ShaderMaterial
var _edge_material: ShaderMaterial
## Set when the simulation has advanced since the people were last looked at.
var _people_changed: bool = true
## The light the still layers are to be drawn in.
var _light_now: Array = []
## The zoom the world's layers are to be drawn at: the last one settled on.
var _bake_scale: float = 0.0
## How many points of the display one of the layout's covers.
var _sharpness: float = 1.0
## The camera when the still things were last gone through, and whether some
## were left out of date.
var _swept: Vector3 = Vector3.INF
var _behind: bool = true
var _all_at_once: bool = false
var _visible_statics: PackedInt32Array = PackedInt32Array()
## Each still thing's depth and the flat rectangle it lies in, both fixed.
var _static_depths: PackedFloat32Array = PackedFloat32Array()
var _static_rects: Array[Rect2] = []
## building_id -> its place among the still things.
var _static_index: Dictionary = {}
## The children are numbered by the engine as they enter the tree, so the
## stacking is set again on each frame up to this one.
var _reindex_until: int = 0
var _blotch: ImageTexture
var _mist_puff: ImageTexture
var _no_uvs: PackedVector2Array = PackedVector2Array()
var _one_color: PackedColorArray = PackedColorArray([Color.WHITE])
## "size|text" -> width in pixels of the text in the map's font.
var _text_widths: Dictionary = {}
## building_id -> its outline as seen, in flat points: for clicks, for
## lighting it up, and for telling who stands behind it. And its depth.
var _outlines: Dictionary = {}
var _depths: Dictionary = {}
## building_id -> the ground its porch covers.
var _porches: Dictionary = {}
## Worked out once a frame.
var _home: String = ""
var _hovered_person: String = ""
var _hovered_building: String = ""

# Feedback, worked out by comparing the simulation's state with what was
# seen last frame.
## Each: {"flat", "since", "ground"}
var _ripples: Array = []
## person_id -> [at, place_id] as last seen, and whether they were talking.
var _seen_at: Dictionary = {}
var _seen_talking: Dictionary = {}
## building_id -> when (ms) its door last swung open
var _door_swings: Dictionary = {}
## person_id -> when (ms) they started waving
var _waves: Dictionary = {}
## person_id -> building they are about to be seen stepping into
var _doors_due: Dictionary = {}
var _waves_due: Dictionary = {}
## Where the main character is going: {"goal" (what it was worked out for),
## "way" (places from here on), "flag" (building ID or ""), "born", "seen",
## "live"}; empty when there is nothing to show.
var _order_mark: Dictionary = {}


func setup(sim: Simulation) -> void:
	simulation = sim
	main_id = sim.state.main_character_id
	_font = ThemeDB.fallback_font
	_bubble_box = _box(Color(0.99, 0.97, 0.90, 0.97), TEAL, 1, 9)
	_toast_box = _box(Color(TEAL_DARK, 0.94), MUSTARD, 2, 10)
	_pill_box = _box(Color(0.15, 0.13, 0.12, 0.82), Color(0, 0, 0, 0), 0, 9)
	_you_box = _box(MUSTARD, INK, 2, 10)
	_home_pill = _box(TEAL, PAPER, 1, 8)
	_mini_box = _box(PAPER, TEAL, 2, 8)
	_mini_box.shadow_color = Color(0.12, 0.08, 0.05, 0.25)
	_mini_box.shadow_size = 4
	_mini_box.shadow_offset = Vector2(0, 2)
	_sign_box = _box(Color.WHITE, CHERRY, 2, 4)
	_tag_box = _box(Color.WHITE, Color(1, 1, 1, 0.7), 1, 4)
	_silhouette = _flat_material(TEAL.lightened(0.12))
	_edge_material = _flat_material(Color("#FFF3C9"))
	_choose_side()
	_building_ids = area.sorted_building_ids()
	_blotch = _make_blotch()
	_mist_puff = _make_mist_puff()
	_measure_area()
	_plan_decoration()
	_plan_drawing_order()
	_plan_outlines()
	_plan_minimap()
	_set_map_now(map_rect)
	for person_id: String in simulation.state.people:
		_subjects[person_id] = _make_subject(person_id)
	_make_layers()
	_update_light()
	if _me() != "":
		start_on(_me())
	else:
		reset_view()


## Whoever the view is about.
func _me() -> String:
	var id: String = main_id if main_id != "" else selected_id
	return id if simulation != null and simulation.state.people.has(id) else ""


## Looks at the street from the side the player's front door is on.
func _choose_side() -> void:
	area = simulation.area
	_turn = 1.0
	_home = _player_home()
	if _home == "":
		return
	var building: Dictionary = area.buildings[_home]
	var out: Vector2 = Vector2(building["front"][0], building["front"][1]) - Vector2(building["door"][0], building["door"][1])
	if _faces_viewer(out):
		return
	_turn = -1.0
	var source: Area = simulation.area
	area = Area.new()
	area.placeholder = source.placeholder
	area.institutions = source.institutions
	area.interiors = source.interiors
	area.area_record = source.area_record
	area.streets = source.streets.duplicate(true)
	area.lots = source.lots.duplicate(true)
	area.buildings = source.buildings.duplicate(true)
	area.exits = source.exits.duplicate(true)
	for street_id: String in area.streets:
		area.streets[street_id]["centerline"] = _turned(area.streets[street_id]["centerline"])
	for lot_id: String in area.lots:
		area.lots[lot_id]["boundary"] = _turned(area.lots[lot_id]["boundary"])
	for exit_id: String in area.exits:
		area.exits[exit_id]["point"] = _turned([area.exits[exit_id]["point"]])[0]
	for building_id: String in area.buildings:
		var copy: Dictionary = area.buildings[building_id]
		copy["footprint"] = _turned(copy["footprint"])
		copy["door"] = _turned([copy["door"]])[0]
		copy["front"] = _turned([copy["front"]])[0]


static func _turned(points: Array) -> Array:
	var result: Array = []
	for point: Array in points:
		result.append([-point[0], -point[1]])
	return result


## The area's coordinates to a place as drawn.
func _shown(x: float, y: float) -> Vector2:
	return Vector2(x, y) * _turn


## A flat point back to the area's own coordinates.
func _area_of(flat: Vector2) -> Vector2:
	return Vector2(flat.x * 0.5 + flat.y, flat.x * 0.5 - flat.y) * _turn


func _flat_material(color: Color) -> ShaderMaterial:
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item;\nuniform vec4 tint : source_color;\nvoid fragment() { COLOR = vec4(tint.rgb, COLOR.a > 0.35 ? 1.0 : COLOR.a); }"
	var material_made: ShaderMaterial = ShaderMaterial.new()
	material_made.shader = shader
	material_made.set_shader_parameter("tint", color)
	return material_made


func _make_layer(what: int, index: int, under: Node) -> Layer:
	var layer: Layer = Layer.new()
	layer.painter = _paint.bind(what, index)
	under.add_child(layer)
	return layer


func _make_layers() -> void:
	_stage = Node2D.new()
	add_child(_stage)
	for what: int in WORLD_LAYERS:
		_layers.append(_make_layer(what, 0, _stage))
	for index: int in _statics.size():
		var layer: Layer = _make_layer(PAINT_STATIC, index, _stage)
		layer.shown = false
		layer.visible = false
		_static_layers.append(layer)
		var entry: Array = _statics[index]
		var kind: int = entry[2]
		if kind == KIND_LAMP or (kind == KIND_TREE and int((entry[3] as Dictionary).get("blossom", -1)) >= 0):
			_drift_layers[index] = _make_layer(PAINT_DRIFT, index, _stage)
	_cat_layer = _make_layer(PAINT_CAT, 0, _stage)
	_dog_layer = _make_layer(PAINT_DOG, 0, _stage)
	_party_layer = _make_layer(PAINT_PARTY, 0, _stage)
	_incident_layer = _make_layer(PAINT_INCIDENT, 0, _stage)
	# One figure for each person there is, made now: adding children later
	# makes the engine renumber them all.
	for person_id: String in simulation.state.sorted_person_ids():
		_add_figure(person_id)
	for what: int in SCREEN_LAYERS:
		_layers.append(_make_layer(WORLD_LAYERS + what, 0, self))
	_pin = _make_layer(PAINT_PIN, 0, self)
	# Under the labels and notices, over the street.
	move_child(_pin, _layers[PAINT_MARKS].get_index())
	_reindex_until = Engine.get_process_frames() + 3


func _add_figure(person_id: String) -> void:
	var figure: Figure = Figure.new()
	figure.person_id = person_id
	figure.visible = false
	_stage.add_child(figure)
	_figures[person_id] = figure


func _make_subject(person_id: String) -> Dictionary:
	var person: Dictionary = simulation.state.people[person_id]
	return FigureArt.subject(person_id, person["sex"], SimDate.age_on(person["birth_day"], simulation.clock.day_index),
			person["look"], person["given_name"], person["household_id"])


## Babies and new neighbors need a figure of their own.
func _welcome_newcomers() -> void:
	for person_id: String in simulation.state.people:
		if not _subjects.has(person_id):
			_subjects[person_id] = _make_subject(person_id)
			_add_figure(person_id)
			_reindex_until = Engine.get_process_frames() + 3


## Time has been passed over: everyone is simply where they are now.
func after_jump() -> void:
	for past: Dictionary in [_walkers, _places, _seen_at, _seen_talking, _waves, _waves_due, _doors_due, _bubbles]:
		past.clear()
	_people_changed = true


## Stacks the world's layers.
func _set_draw_indices() -> void:
	for what: int in WORLD_LAYERS:
		_set_draw_index(_layers[what], what if what != PAINT_SMOKE else TOP_INDEX - 1)
	for index: int in _statics.size():
		_set_draw_index(_static_layers[index], _static_slot(index) + 32)
	for index: int in _drift_layers:
		_set_draw_index(_drift_layers[index], _static_slot(index) + 33)
	for person_id: String in _figures:
		(_figures[person_id] as Figure).draw_index = -1


func _static_slot(index: int) -> int:
	return 10 + index * SLOT


func _set_draw_index(item: CanvasItem, index: int) -> void:
	RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		_reindex_until = Engine.get_process_frames() + 3


func _show(item: CanvasItem, show_it: bool) -> void:
	if item.visible != show_it:
		item.visible = show_it


## Draws a layer again if what it shows has changed, or its zoom has.
func _refresh(layer: Layer, key: Array, at_scale: float = 0.0) -> void:
	if key != layer.key or (at_scale > 0.0 and at_scale != layer.baked):
		_redraw(layer, key, at_scale)


func _redraw(layer: Layer, key: Array, at_scale: float = 0.0) -> void:
	layer.key = key
	if at_scale > 0.0:
		layer.baked = at_scale
		layer.scale = Vector2.ONE / at_scale
	layer.queue_redraw()


## Three discs laid one on another, each letting 5% through: the same
## look as drawing them one by one, as a single small picture.
func _make_blotch() -> ImageTexture:
	var size: int = 96
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var r: float = Vector2(float(x) + 0.5 - float(size) / 2.0, float(y) + 0.5 - float(size) / 2.0).length() / (float(size) / 2.0)
			var alpha: float = 0.0
			if r <= 0.4:
				alpha = 1.0 - 0.95 * 0.95 * 0.95
			elif r <= 0.7:
				alpha = 1.0 - 0.95 * 0.95
			elif r <= 1.0:
				alpha = 0.05
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	return ImageTexture.create_from_image(image)


func _make_mist_puff() -> ImageTexture:
	var size: int = 64
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var r: float = Vector2(float(x) + 0.5 - float(size) / 2.0, float(y) + 0.5 - float(size) / 2.0).length() / (float(size) / 2.0)
			var fall: float = clampf(1.0 - r * r, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, fall * fall))
	return ImageTexture.create_from_image(image)


func _box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


## The main scene has advanced the simulation: take up each person's walk.
func after_ticks() -> void:
	_people_changed = true
	for person_id: String in _walkers:
		# The minute a stretch belonged to is over.
		_walkers[person_id]["base"] = _walkers[person_id]["total"]
	for person_id: String in simulation.trails:
		var trail: Array = simulation.trails[person_id]
		if trail.size() < 2:
			continue
		var line: PackedVector2Array = PackedVector2Array()
		for point: Array in trail:
			line.append(_shown(point[0], point[1]))
		_walk_on(person_id, line)


## Adds a stretch to a person's walk. The stretch is walked as the minute it
## belongs to goes by.
func _walk_on(person_id: String, line: PackedVector2Array) -> void:
	if not _walkers.has(person_id):
		_walkers[person_id] = {"line": PackedVector2Array([_places.get(person_id, line[0])]), "total": 0.0, "base": 0.0, "done": 0.0,
				"speed": 0.0, "face": float(_faces_to.get(person_id, 1.0)), "step": 0.0}
	var walker: Dictionary = _walkers[person_id]
	var whole: PackedVector2Array = walker["line"]
	# Forget what has been walked already.
	var gone: float = 0.0
	while whole.size() > 2 and float(walker["done"]) - gone > whole[0].distance_to(whole[1]):
		gone += whole[0].distance_to(whole[1])
		whole.remove_at(0)
	var total: float = float(walker["total"]) - gone
	walker["done"] = float(walker["done"]) - gone
	var gap: float = whole[whole.size() - 1].distance_to(line[0])
	if gap > 1.0:
		whole.append(line[0])
		total += gap
	walker["base"] = total
	for index: int in range(1, line.size()):
		var length: float = line[index - 1].distance_to(line[index])
		if length > 0.5:
			whole.append(line[index])
			total += length
	walker["line"] = whole
	walker["total"] = total


## Someone has turned round partway: the rest of their walk is dropped, and the
## next one starts from where they are drawn.
func turn_walk(person_id: String) -> void:
	_walkers.erase(person_id)


func _step_walkers(delta: float) -> void:
	for person_id: String in _walkers.keys():
		var walker: Dictionary = _walkers[person_id]
		var total: float = walker["total"]
		var goal: float = lerpf(walker["base"], total, clampf(minute_fraction, 0.0, 1.0))
		var done: float = walker["done"]
		var wanted: float = maxf((goal - done) / WALK_LAG, WALK_MIN_SPEED)
		var speed: float = lerpf(walker["speed"], wanted, 1.0 - exp(-delta * 12.0))
		var next: float = minf(goal, done + speed * delta)
		walker["speed"] = speed
		walker["done"] = maxf(done, next)
		# The legs keep a brisk but believable pace however fast time runs,
		# and stop with the clock.
		if next > done + 0.01:
			walker["step"] = float(walker["step"]) + delta * clampf(speed / FOOT * 0.11, 7.0, 13.0)
		var line: PackedVector2Array = walker["line"]
		var left: float = walker["done"]
		var at: Vector2 = line[line.size() - 1]
		for index: int in line.size() - 1:
			var length: float = line[index].distance_to(line[index + 1])
			if left <= length and length > 0.0:
				at = line[index].lerp(line[index + 1], left / length)
				var along: Vector2 = _flat(line[index + 1] - line[index])
				if absf(along.x) > absf(along.y) * 0.25:
					walker["face"] = signf(along.x)
				break
			left -= length
		_places[person_id] = at
		_faces_to[person_id] = walker["face"]
		# Arrived, unless the simulation has more of this walk to come.
		if total - float(walker["done"]) < 0.5 and minute_fraction >= 0.999 or total - float(walker["done"]) < 0.5 and not simulation.trails.has(person_id):
			_walkers.erase(person_id)


func _is_walking(person_id: String) -> bool:
	return _walkers.has(person_id) or person_id == _steered


## Someone is being steered by hand, toward a side of the screen: shown just
## where they are, walking, until stop_steering().
func steer(person_id: String, toward: Vector2, delta: float) -> void:
	_steered = person_id
	_walkers.erase(person_id)
	_stride += delta * 11.0
	if absf(toward.x) > 0.01:
		_faces_to[person_id] = signf(toward.x)


func stop_steering() -> void:
	_steered = ""


## A direction on the screen as one on the ground, of length 1.
func ground_direction(toward: Vector2) -> Vector2:
	return _area_of(toward).normalized()


## Everything the view does each frame. It runs after the main scene's own
## step, which moves the simulation on and says how far into the minute it is.
func _process(delta: float) -> void:
	if simulation == null:
		return
	_map_step()
	_update_light()
	_home = _player_home()
	_step_walkers(delta)
	_notice_changes()
	_place_people()
	_update_order_mark()
	_step_camera(delta)
	_layout_people()
	_update_hover()
	_refresh_world()
	_update_figures()
	_place_animals()
	_update_animals()
	_update_pin()
	_refresh(_layers[PAINT_SKY], [map_rect, snappedf(_golden, 0.02), snappedf(_night, 0.02)])
	for what: int in [PAINT_BIRDS, PAINT_MARKS, PAINT_TOP]:
		_layers[what].queue_redraw()


# --- Things the main scene tells the view to show ---------------------------

## Sets what a person is said to be doing. A new text shows for a while.
func show_activity(person_id: String, text: String) -> void:
	if not _bubbles.has(person_id) or _bubbles[person_id]["text"] != text:
		_bubbles[person_id] = {"text": text, "since": Time.get_ticks_msec()}


## A short text that rises and fades from a point of the area.
func add_float(point: Array, lift: float, text: String, color: Color) -> void:
	_floats.append({"text": text, "point": _shown(point[0], point[1]), "lift": lift, "since": Time.get_ticks_msec(), "color": color})
	while _floats.size() > MAX_FLOATS:
		_floats.pop_front()


## Someone says a few words to the main character, with a wave.
func greet(person_id: String, words: String) -> void:
	var person: Dictionary = simulation.state.people[person_id]
	if person["at"] != Records.AT_OUTSIDE:
		return  # in the store: the notice of who is about is enough
	add_float([person["x"], person["y"]], 74.0, words, TEAL)
	_waves[person_id] = Time.get_ticks_msec()  # seen unless they are walking


## A notice across the bottom of the map.
func add_toast(text: String) -> void:
	_toasts.append({"text": text, "since": Time.get_ticks_msec()})
	while _toasts.size() > 3:
		_toasts.pop_front()


## The "Show me" guide: a marker bounces over a person or a building (or,
## for a "room", the home it is in) until clear_pointer(), with an arrow at
## the edge of the screen while it is out of view; and the camera glances
## there and back, unless the main character is close to it already.
func point_at(kind: String, id: String) -> void:
	_pointer_kind = "building" if kind == "room" else kind
	_pointer_id = _home if kind == "room" else id
	_glance = {}
	var at: Vector2 = _pointer_place()
	if at == Vector2.INF:
		return
	var me_at: Vector2 = _person_place(_me())
	var in_view: bool = map_rect.grow(-90.0).has_point(_flat(at) * _scale + _offset)
	if in_view and (me_at == Vector2.INF or me_at.distance_to(at) < GLANCE_NEAR_FEET * FOOT):
		return
	_focus = {}
	_glance = {"from": _centre, "since": Time.get_ticks_msec()}


func clear_pointer() -> void:
	_pointer_kind = ""
	_pointer_id = ""
	_glance = {}


## The place pointed at; Vector2.INF when it is nowhere on the map.
func _pointer_place() -> Vector2:
	match _pointer_kind:
		"person":
			return _person_place(_pointer_id)
		"building":
			if area.buildings.has(_pointer_id):
				return _building_rect(area.buildings[_pointer_id]).get_center()
	return Vector2.INF


# --- Projection and camera ---------------------------------------------------

## A place, in inches, on the isometric plane: x runs down-right, y up-right.
static func _flat(place: Vector2) -> Vector2:
	return Vector2(place.x + place.y, (place.x - place.y) * 0.5)


## A point of the area (inches) to the screen.
func to_screen(point: Array) -> Vector2:
	var place: Vector2 = _shown(point[0], point[1])
	return _iso(place.x, place.y)


func _iso(x: float, y: float) -> Vector2:
	return Vector2((x + y) * _scale, (x - y) * _scale * 0.5) + _offset


## A point at a height (inches) above the ground.
func _p3(x: float, y: float, z: float) -> Vector2:
	return _iso(x, y) - Vector2(0, z * _scale)


## The flat point under a screen point (inverse of the view).
func _iso_of_screen(point: Vector2) -> Vector2:
	return (point - _offset) / _scale


func _measure_area() -> void:
	var bounds: Rect2 = Rect2()
	var first: bool = true
	var points: Array = []
	for lot_id: String in area.lots:
		points.append_array(area.lots[lot_id]["boundary"])
	for street_id: String in area.streets:
		points.append_array(area.streets[street_id]["centerline"])
	for point: Array in points:
		var flat: Vector2 = _flat(Vector2(point[0], point[1]))
		bounds = Rect2(flat, Vector2.ZERO) if first else bounds.expand(flat)
		first = false
	_mini_bounds = bounds
	# At zoom 1 the whole area just fits the screen.
	_base_scale = minf(MAP_RECT.size.x / maxf(bounds.size.x, 1.0), MAP_RECT.size.y / maxf(bounds.size.y, 1.0)) * 1.04
	_centre = bounds.get_center()
	_apply_view()


## Moves the map's frame on screen, easing there over MAP_EASE_MS (or at
## once). What was in the middle stays in the middle.
func set_map_rect(rect: Rect2, animate: bool = true) -> void:
	_map_from = map_rect
	_map_to = rect
	if not animate or map_rect == rect:
		_map_since = -100000
		_set_map_now(rect)
		return
	_map_since = Time.get_ticks_msec()


## The window has changed: how many of the display's own points one of ours
## covers (2.7 on a large laptop screen), and everything drawn anew for it.
func fit() -> void:
	_sharpness = maxf(get_viewport().get_final_transform().get_scale().x, 0.5)
	_bake_scale = 0.0
	for index: int in [PAINT_GROUND, PAINT_SHADOWS, PAINT_SOFT, PAINT_SKY]:
		if index < _layers.size():
			_layers[index].key = [null]
	for layer: Layer in _static_layers:
		layer.key = [null]
	_behind = true
	_all_at_once = true


func get_map_rect() -> Rect2:
	return map_rect


func _map_step() -> void:
	if map_rect == _map_to:
		return
	var t: float = clampf(float(Time.get_ticks_msec() - _map_since) / float(MAP_EASE_MS), 0.0, 1.0)
	if t >= 1.0:
		_set_map_now(_map_to)
		return
	var k: float = t * t * (3.0 - 2.0 * t)
	_set_map_now(Rect2(_map_from.position.lerp(_map_to.position, k), _map_from.size.lerp(_map_to.size, k)))


func _set_map_now(rect: Rect2) -> void:
	map_rect = rect
	_label_area = rect.grow(-4.0).intersection(Rect2(Vector2.ZERO, Look.screen))
	_minimap_rect = Rect2(rect.end - MINIMAP_RECT.size - Vector2(10, 10), MINIMAP_RECT.size)
	_mini_shift = _minimap_rect.position - MINIMAP_RECT.position
	_apply_view()


func _apply_view() -> void:
	if _mini_bounds.has_area():
		_centre = _centre.clamp(_mini_bounds.position, _mini_bounds.end)
	_scale = _base_scale * _zoom
	_offset = map_rect.get_center() - _centre * _scale
	_figure_height = clampf(_scale * FOOT * FIGURE_FEET, FIGURE_MIN, FIGURE_MAX)
	if _stage != null:
		_stage.position = _offset
		_stage.scale = Vector2(_scale, _scale)


## At once: close in on a person with the houses round them in view, and
## keep following them.
func start_on(person_id: String) -> void:
	if simulation == null or not simulation.state.people.has(person_id):
		return
	_focus = {}
	_glance = {}
	_zoom = clampf(START_PIXELS_PER_FOOT / FOOT / _base_scale, ZOOM_MIN, ZOOM_MAX)
	_zoom_target = _zoom
	var at: Vector2 = _camera_target(person_id)
	if at != Vector2.INF:
		_centre = at
	_apply_view()
	_bake_scale = _scale
	_figure_baked = _figure_height
	_follow_id = "" if person_id == _me() else person_id
	_set_following(true)


func is_following() -> bool:
	return _following


## Keeps a person in the middle of the map, or whoever they are talking with
## and them both.
func follow_person(person_id: String) -> void:
	if simulation == null or not simulation.state.people.has(person_id):
		return
	_focus = {}
	_glance = {}
	_follow_id = "" if person_id == _me() else person_id
	_set_following(true)


func _set_following(following: bool) -> void:
	if _following != following:
		_following = following
		follow_changed.emit(following)


## The player has taken hold of the view.
func _let_go() -> void:
	_focus = {}
	_glance = {}
	_set_following(false)


## Where a person is drawn: their own place outdoors, the middle of the
## building they are in, or Vector2.INF when off the map.
func _person_place(person_id: String) -> Vector2:
	if not simulation.state.people.has(person_id):
		return Vector2.INF
	var person: Dictionary = simulation.state.people[person_id]
	if _walkers.has(person_id):
		return _places.get(person_id, Vector2.INF)
	if person["at"] == Records.AT_OUTSIDE:
		return _shown(person["x"], person["y"])
	if person["at"] == Records.AT_INSIDE and area.buildings.has(person["place_id"]):
		return _building_rect(area.buildings[person["place_id"]]).get_center()
	return Vector2.INF


## The flat point the camera wants in the middle to show a person well: a
## little above their feet; between them and whoever they are talking with;
## for a building, toward the street in front of it.
func _camera_target(person_id: String) -> Vector2:
	var at: Vector2 = _person_place(person_id)
	if at == Vector2.INF:
		return at
	var person: Dictionary = simulation.state.people[person_id]
	if not _walkers.has(person_id) and person["at"] == Records.AT_INSIDE:
		var front: Array = area.buildings[person["place_id"]]["front"]
		return _flat(at.lerp(Vector2(front[0], front[1]), 0.55)) - Vector2(0, 4.0 * FOOT)
	var action: Dictionary = person["action"]
	if not action.is_empty() and action["kind"] == "talk":
		var other: Vector2 = _person_place(action["other_id"])
		if other != Vector2.INF and other.distance_to(at) < 40.0 * FOOT:
			at = (at + other) / 2.0
	return _flat(at) - Vector2(0, 0.6 * _figure_height / _scale)


func _step_camera(delta: float) -> void:
	if absf(_zoom - _zoom_target) > 0.0005:
		var next: float = lerpf(_zoom, _zoom_target, 1.0 - exp(-delta * 12.0))
		if absf(next - _zoom_target) < 0.004:
			next = _zoom_target
		if _following:
			_zoom = next
		else:
			# Keep the point under the cursor where it is.
			var under: Vector2 = _iso_of_screen(_zoom_anchor)
			_zoom = next
			_centre = under - (_zoom_anchor - map_rect.get_center()) / (_base_scale * _zoom)
	if camera_held:
		_glance = {}  # what the open menu is about stays beside it
	elif not _glance.is_empty():
		_step_glance()
	elif not _focus.is_empty():
		var target: Vector2 = _focus["point"]
		if _focus["kind"] == "person":
			target = _camera_target(_focus["id"])
		if target == Vector2.INF or not _ease_to(target, delta, FOLLOW_EASE) or Time.get_ticks_msec() > int(_focus["until"]):
			_focus = {}
	elif _following:
		var target: Vector2 = _camera_target(_follow_id if _follow_id != "" else _me())
		if target != Vector2.INF:
			_ease_to(target, delta, FOLLOW_EASE)
			# Someone hurrying does not run off the screen.
			var slack: Vector2 = map_rect.size * FOLLOW_SLACK / _scale
			_centre = _centre.clamp(target - slack, target + slack)
	_apply_view()


## Moves the camera part of the way to a flat point. False once it is there.
func _ease_to(target: Vector2, delta: float, rate: float) -> bool:
	target = target.clamp(_mini_bounds.position, _mini_bounds.end)
	if (target - _centre).length() * _scale < 0.4:
		return false
	_centre = _centre.lerp(target, 1.0 - exp(-delta * rate))
	return true


## There, a moment's look, and back to where it was, or to the main
## character if the camera was following them.
func _step_glance() -> void:
	var at: Vector2 = _pointer_place()
	var age: int = Time.get_ticks_msec() - int(_glance["since"])
	var home_again: Vector2 = _glance["from"]
	if _following:
		var target: Vector2 = _camera_target(_follow_id if _follow_id != "" else _me())
		if target != Vector2.INF:
			home_again = target.clamp(_mini_bounds.position, _mini_bounds.end)
	if at == Vector2.INF or age >= GLANCE_GO_MS + GLANCE_STAY_MS + GLANCE_BACK_MS:
		_centre = home_again
		_glance = {}
		return
	var there: Vector2 = (_flat(at) - Vector2(0, 6.0 * FOOT)).clamp(_mini_bounds.position, _mini_bounds.end)
	if age < GLANCE_GO_MS:
		_centre = (_glance["from"] as Vector2).lerp(there, smoothstep(0.0, 1.0, float(age) / float(GLANCE_GO_MS)))
	elif age < GLANCE_GO_MS + GLANCE_STAY_MS:
		_centre = there
	else:
		_centre = there.lerp(home_again, smoothstep(0.0, 1.0, float(age - GLANCE_GO_MS - GLANCE_STAY_MS) / float(GLANCE_BACK_MS)))


## Glides the camera once so that a person comes to the middle of the map.
## Following stops, unless it was that person who was followed.
func focus_on_person(person_id: String) -> void:
	if simulation == null or not simulation.state.people.has(person_id):
		return
	if person_id != (_follow_id if _follow_id != "" else _me()):
		_set_following(false)
	_start_focus("person", person_id, Vector2.INF)


func focus_on_building(building_id: String) -> void:
	if area == null or not area.buildings.has(building_id):
		return
	_set_following(false)
	_start_focus("building", building_id, _flat(_building_rect(area.buildings[building_id]).get_center()) - Vector2(0, 4.0 * FOOT))


func _start_focus(kind: String, id: String, point: Vector2) -> void:
	_glance = {}
	_focus = {"kind": kind, "id": id, "point": point, "until": Time.get_ticks_msec() + 3000}


## Back to following the main character at the starting zoom (or, with no
## main character, the whole street).
func reset_view() -> void:
	_focus = {}
	_glance = {}
	if _me() != "":
		_zoom_target = clampf(START_PIXELS_PER_FOOT / FOOT / _base_scale, ZOOM_MIN, ZOOM_MAX)
		_zoom_anchor = map_rect.get_center()
		_follow_id = ""
		_set_following(true)
		return
	_set_following(false)
	_zoom = 1.0
	_zoom_target = 1.0
	_centre = _mini_bounds.get_center()
	_apply_view()


## Sets the zoom at once, about the middle of the map.
func set_zoom(zoom: float) -> void:
	_zoom = clampf(zoom, ZOOM_MIN, ZOOM_MAX)
	_zoom_target = _zoom
	_apply_view()
	_bake_scale = _scale
	_figure_baked = _figure_height


func _zoom_by(factor: float, at: Vector2) -> void:
	_zoom_target = clampf(_zoom_target * factor, ZOOM_MIN, ZOOM_MAX)
	_zoom_anchor = at


## Slides the view by so many pixels, as the hand moves it.
func _slide(by: Vector2) -> void:
	_let_go()
	_centre -= by / _scale
	_apply_view()


func _rng_for(key: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key.hash()
	return rng


func _pick(colors: Array[Color], key: String) -> Color:
	return colors[absi(key.hash()) % colors.size()]


## A building's footprint as a rectangle, worked out once.
func _building_rect(building: Dictionary) -> Rect2:
	var id: String = building["id"]
	if not _rects.has(id):
		_rects[id] = _rect_of(building["footprint"])
	return _rects[id]


func _rect_of(points: Array) -> Rect2:
	var rect: Rect2 = Rect2(Vector2(points[0][0], points[0][1]), Vector2.ZERO)
	for point: Array in points:
		rect = rect.expand(Vector2(point[0], point[1]))
	return rect


func _nearest_street_point(point: Vector2) -> Dictionary:
	var best: Dictionary = {}
	for street_id: String in area.streets:
		var street: Dictionary = area.streets[street_id]
		var line: Array = street["centerline"]
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var on: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
			var distance: float = on.distance_to(point)
			if best.is_empty() or distance < float(best["distance"]):
				best = {"point": on, "distance": distance, "half": float(street["width"]) / 2.0}
	return best


## How far a street runs on past an end that leads off the map, and the
## sidewalk's width (both presentation).
const STREET_RUN_ON: float = 160.0 * FOOT
const SIDEWALK_WIDTH: float = 5.0 * FOOT


## Lays out the streets as drawn: each segment, run on past ends where the
## area has an exit, and the curbs, gutters and wheel tracks cut where
## another street's roadway crosses them, so two streets meet cleanly.
func _plan_streets() -> void:
	_runs.clear()
	var roadways: Dictionary = {}
	for street_id: String in area.streets:
		var street: Dictionary = area.streets[street_id]
		var line: Array = street["centerline"]
		var half: float = float(street["width"]) / 2.0
		var roadway: Array = []
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var along: Vector2 = (b - a).normalized()
			if index == 0 and _exit_near(a):
				a -= along * STREET_RUN_ON
			if index == line.size() - 2 and _exit_near(b):
				b += along * STREET_RUN_ON
			var across: Vector2 = along.orthogonal()
			_runs.append({"street_id": street_id, "a": a, "b": b, "along": along, "across": across, "half": half})
			roadway.append(PackedVector2Array([a + across * half, b + across * half, b - across * half, a - across * half]))
		roadways[street_id] = roadway
	for run: Dictionary in _runs:
		var others: Array = []
		for street_id: String in roadways:
			if street_id != run["street_id"]:
				others.append_array(roadways[street_id])
		var a: Vector2 = run["a"]
		var b: Vector2 = run["b"]
		var across: Vector2 = run["across"]
		var half: float = run["half"]
		for side: float in [1.0, -1.0]:
			for piece: PackedVector2Array in _clip_line(a + across * side * half, b + across * side * half, others):
				_curbs.append([piece[0], piece[1]])
			var gutter: float = half - 0.7 * FOOT
			for piece: PackedVector2Array in _clip_line(a + across * side * gutter, b + across * side * gutter, others):
				_gutters.append([piece[0], piece[1], 1.4 * FOOT])
			var track: float = half * 0.45
			for piece: PackedVector2Array in _clip_line(a + across * side * track, b + across * side * track, others):
				_tracks.append([piece[0], piece[1], 3.0 * FOOT])


## The parts of the line from a to b outside every one of the polygons.
static func _clip_line(a: Vector2, b: Vector2, polygons: Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [PackedVector2Array([a, b])]
	for polygon: PackedVector2Array in polygons:
		var kept: Array[PackedVector2Array] = []
		for piece: PackedVector2Array in pieces:
			for part: PackedVector2Array in Geometry2D.clip_polyline_with_polygon(piece, polygon):
				if part.size() >= 2 and part[0].distance_to(part[part.size() - 1]) > 0.5 * FOOT:
					kept.append(PackedVector2Array([part[0], part[part.size() - 1]]))
		pieces = kept
	return pieces


## True if one of the area's exits lies at this end of a centre line.
func _exit_near(point: Vector2) -> bool:
	for exit_id: String in area.exits:
		var at: Array = area.exits[exit_id]["point"]
		if Vector2(at[0], at[1]).distance_to(point) < 3.0 * FOOT:
			return true
	return false


## True if a point lies on a street (roadway and sidewalks) or within margin
## of one, leaving out the street named by except_id.
func _on_a_street(point: Vector2, margin: float, except_id: String = "") -> bool:
	for run: Dictionary in _runs:
		if run["street_id"] == except_id:
			continue
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(point, run["a"], run["b"])
		if on.distance_to(point) < float(run["half"]) + SIDEWALK_WIDTH + margin:
			return true
	return false


func _plan_decoration() -> void:
	_plan_streets()
	var everything: Rect2 = Rect2()
	var first: bool = true
	for lot_id: String in area.lots:
		var lot_rect: Rect2 = _rect_of(area.lots[lot_id]["boundary"])
		everything = lot_rect if first else everything.merge(lot_rect)
		first = false
	_lot_bounds = everything
	_world_bounds = everything.grow(70.0 * FOOT)
	var near: Rect2 = everything.grow(40.0 * FOOT)
	everything = everything.grow(200.0 * FOOT)

	# Soft, large blotches of lighter and darker grass, and mowing stripes on the lawns.
	var patch_rng: RandomNumberGenerator = _rng_for("grass patches")
	var patch_colors: Array[Color] = [Color(0.72, 0.80, 0.52), Color(0.34, 0.47, 0.29), Color(0.70, 0.70, 0.44)]
	for index: int in 46:
		_patches.append({
			"x": patch_rng.randf_range(near.position.x, near.end.x),
			"y": patch_rng.randf_range(near.position.y, near.end.y),
			"r": patch_rng.randf_range(10.0, 30.0) * FOOT,
			"color": patch_colors[patch_rng.randi_range(0, patch_colors.size() - 1)],
		})
	# Low patches of mist over the lawns and the street, for early mornings.
	var mist_rng: RandomNumberGenerator = _rng_for("morning mist")
	var misty: Rect2 = _lot_bounds.grow(10.0 * FOOT)
	for index: int in 30:
		_mists.append({
			"x": mist_rng.randf_range(misty.position.x, misty.end.x),
			"y": mist_rng.randf_range(misty.position.y, misty.end.y),
			"r": mist_rng.randf_range(16.0, 34.0) * FOOT,
			"stretch": mist_rng.randf_range(1.3, 2.0),
			"phase": mist_rng.randf_range(0.0, TAU),
			"speed": mist_rng.randf_range(0.6, 1.4),
		})
	for lot_id: String in area.lots:
		var lawn: Rect2 = _rect_of(area.lots[lot_id]["boundary"])
		var width: float = 5.0 * FOOT
		var count: int = int(lawn.size.x / width)
		for index: int in range(0, count, 2):
			var x: float = lawn.position.x + float(index) * width
			_stripes.append([Vector2(x, lawn.position.y), Vector2(minf(x + width, lawn.end.x), lawn.end.y)])

	var rng: RandomNumberGenerator = _rng_for("grass")
	for index: int in 900:
		_tufts.append({
			"x": rng.randf_range(everything.position.x, everything.end.x),
			"y": rng.randf_range(everything.position.y, everything.end.y),
			"light": rng.randf() < 0.45,
		})

	var footprints: Array[Rect2] = []
	for building_id: String in area.sorted_building_ids():
		footprints.append(_rect_of(area.buildings[building_id]["footprint"]))

	var wash_spots: Array = []
	var fronts: Array = []  # [building_id, curb, toward, beside, door, reach] for front gardens
	for building_id: String in area.sorted_building_ids():
		var building: Dictionary = area.buildings[building_id]
		if is_garage(building):
			# An outbuilding: a driveway if one fits; no walk, garden or chimney.
			_plan_drive(building, footprints)
			continue
		var door: Vector2 = Vector2(building["door"][0], building["door"][1])
		var street: Dictionary = _nearest_street_point(door)
		var store: bool = _is_store(building)
		var deco_rng: RandomNumberGenerator = _rng_for(building_id + ":garden")
		var rect: Rect2 = _rect_of(building["footprint"])
		var along_x: bool = absf(door.y - rect.position.y) < 1.0 or absf(door.y - rect.end.y) < 1.0
		var outward: Vector2 = Vector2(0, -1 if absf(door.y - rect.position.y) < 1.0 else 1) if along_x \
				else Vector2(-1 if absf(door.x - rect.position.x) < 1.0 else 1, 0)
		var style: Dictionary = _plan_style(building, outward, along_x)
		var porch: bool = style["porch"]
		if not street.is_empty():
			var toward: Vector2 = (street["point"] as Vector2 - door).normalized()
			var reach: float = maxf(float(street["distance"]) - float(street["half"]), 0.0)
			var curb: Vector2 = door + toward * reach
			_walks.append([door, curb])
			if not store:
				# A mailbox post on the lawn side of the sidewalk, beside the walk.
				var beside: Vector2 = toward.orthogonal() * (1.0 if deco_rng.randf() < 0.5 else -1.0)
				var post: Vector2 = curb - toward * 6.5 * FOOT + beside * 3.0 * FOOT
				_mailboxes.append({"x": post.x, "y": post.y, "along": toward,
						"paint": [Color(0.22, 0.30, 0.42), Color(0.30, 0.30, 0.32), Color(0.20, 0.36, 0.26)][deco_rng.randi_range(0, 2)]})
				fronts.append([building_id, curb, toward, beside, door, reach])
				# Flower beds along both sides of some front walks.
				if deco_rng.randf() < 0.6 and reach > 16.0 * FOOT:
					for t: float in [0.3, 0.55]:
						if porch and reach * t < PORCH_DEPTH + 3.0 * FOOT:
							continue
						for side: float in [1.0, -1.0]:
							var at: Vector2 = door + toward * reach * t + toward.orthogonal() * side * 3.0 * FOOT
							_flowers.append(_flower_cluster(at, toward, deco_rng))
		# Galvanized garbage cans by the back corner of the east wall.
		if not store and absi((building_id + ":cans").hash()) % 5 != 0:
			var rear: Vector2 = -outward
			var cans: int = 1 + absi((building_id + ":cans").hash()) % 2
			for index: int in cans:
				var spot: Vector2
				if along_x:
					var rear_y: float = rect.end.y if rear.y > 0.0 else rect.position.y
					spot = Vector2(rect.end.x + 2.0 * FOOT, rear_y - rear.y * (3.0 + 2.1 * float(index)) * FOOT)
				else:
					var rear_x: float = rect.end.x if rear.x > 0.0 else rect.position.x
					spot = Vector2(rear_x - rear.x * (3.0 + 2.1 * float(index)) * FOOT, rect.position.y - 2.0 * FOOT)
				_cans.append({"x": spot.x, "y": spot.y})
		# Shrubs along the wall the door is on, leaving the door clear.
		var shrub_rng: RandomNumberGenerator = _rng_for(building_id + ":shrubs")
		var length: float = rect.size.x if along_x else rect.size.y
		var count: int = int(length / (7.0 * FOOT))
		for index: int in count:
			var u: float = (float(index) + 0.5) / float(count)
			var at: Vector2 = Vector2(rect.position.x + rect.size.x * u, door.y) if along_x \
					else Vector2(door.x, rect.position.y + rect.size.y * u)
			if at.distance_to(door) < (6.0 if porch else 5.0) * FOOT:
				continue
			at += outward * ((PORCH_DEPTH + 2.2 * FOOT) if porch else 2.5 * FOOT)
			_shrubs.append({"x": at.x, "y": at.y, "size": shrub_rng.randf_range(2.2, 3.2) * FOOT, "shade": shrub_rng.randf()})
			if not store and deco_rng.randf() < 0.55:
				var wall: Vector2 = Vector2(1, 0) if along_x else Vector2(0, 1)
				_flowers.append(_flower_cluster(at + outward * 2.2 * FOOT, wall, deco_rng))
		if not store:
			var top: Vector3 = _chimney_top(building)
			_chimneys[building_id] = top
			var back: Vector2 = -outward
			var depth: float = rect.size.y if along_x else rect.size.x
			if back.x - back.y > 0.0:  # a back yard on the viewer's side, where washing can be seen
				wash_spots.append([building_id, rect.get_center() + back * (depth / 2.0 + 11.0 * FOOT), Vector2(back.y, back.x)])

	for spot: Array in wash_spots:
		_plan_clothesline(spot[0], spot[1], spot[2], false)
	for spot: Array in wash_spots:
		if not _clotheslines.is_empty() or _plan_clothesline(spot[0], spot[1], spot[2], true):
			break

	# Rows of tulips along the front of two gardens, on the side away from the mailbox.
	fronts.sort_custom(func(a: Array, b: Array) -> bool:
		return absi((String(a[0]) + ":tulips").hash()) < absi((String(b[0]) + ":tulips").hash()))
	for front: Array in fronts.slice(0, 2):
		var curb: Vector2 = front[1]
		var toward: Vector2 = front[2]
		var away: Vector2 = -(front[3] as Vector2)
		var base: Vector2 = curb - toward * 7.5 * FOOT
		var tulip_rng: RandomNumberGenerator = _rng_for(String(front[0]) + ":tulips")
		var colors: Array = []
		var first_color: int = tulip_rng.randi_range(0, TULIPS.size() - 1)
		for index: int in 12:
			colors.append(TULIPS[(first_color + (index % 2 if tulip_rng.randf() < 0.5 else 0)) % TULIPS.size()])
		_tulips.append({"a": base + away * 4.5 * FOOT, "b": base + away * 15.0 * FOOT, "colors": colors})

	_plan_puddles()
	var corridors: Array = []
	for run: Dictionary in _runs:
		var reach: Vector2 = (run["across"] as Vector2) * (float(run["half"]) + SIDEWALK_WIDTH + 0.5 * FOOT)
		var a: Vector2 = run["a"]
		var b: Vector2 = run["b"]
		corridors.append(PackedVector2Array([a + reach, b + reach, b - reach, a - reach]))
	var lot_ids: Array = area.lots.keys()
	lot_ids.sort()
	for lot_id: String in lot_ids:
		var boundary: Array = area.lots[lot_id]["boundary"]
		var lot_rect: Rect2 = _rect_of(boundary)
		# A picket fence on every side but the one nearest the street.
		var front: int = -1
		var front_distance: float = INF
		for index: int in boundary.size():
			var a: Vector2 = Vector2(boundary[index][0], boundary[index][1])
			var b: Vector2 = Vector2(boundary[(index + 1) % boundary.size()][0], boundary[(index + 1) % boundary.size()][1])
			var edge_near: Dictionary = _nearest_street_point((a + b) / 2.0)
			if not edge_near.is_empty() and float(edge_near["distance"]) < front_distance:
				front_distance = edge_near["distance"]
				front = index
		for index: int in boundary.size():
			if index == front:
				continue
			var a: Vector2 = Vector2(boundary[index][0], boundary[index][1])
			var b: Vector2 = Vector2(boundary[(index + 1) % boundary.size()][0], boundary[(index + 1) % boundary.size()][1])
			# Never on a street or its sidewalk (a corner lot's side street).
			for piece: PackedVector2Array in _clip_line(a, b, corridors):
				# In short lengths, so that what stands near one is drawn
				# before or behind it as it should be; none in a building.
				var lengths: int = maxi(1, roundi(piece[0].distance_to(piece[1]) / (14.0 * FOOT)))
				for part: int in lengths:
					var from: Vector2 = piece[0].lerp(piece[1], float(part) / float(lengths))
					var to: Vector2 = piece[0].lerp(piece[1], float(part + 1) / float(lengths))
					if not footprints.any(func(box: Rect2) -> bool: return box.grow(1.5 * FOOT).intersects(Rect2(from, to - from).abs().grow(0.1))):
						_fences.append([from, to])
		# Two or three trees, clear of houses and front walks.
		var tree_rng: RandomNumberGenerator = _rng_for(lot_id + ":trees")
		var wanted: int = tree_rng.randi_range(2, 3)
		var tries: int = 0
		while wanted > 0 and tries < 60:
			tries += 1
			var spot: Vector2 = Vector2(
				tree_rng.randf_range(lot_rect.position.x + 6.0 * FOOT, lot_rect.end.x - 6.0 * FOOT),
				tree_rng.randf_range(lot_rect.position.y + 6.0 * FOOT, lot_rect.end.y - 6.0 * FOOT))
			var clear: bool = true
			for footprint: Rect2 in footprints:
				if footprint.grow(9.0 * FOOT).has_point(spot):
					clear = false
			for walk: Array in _walks:
				if Geometry2D.get_closest_point_to_segment(spot, walk[0], walk[1]).distance_to(spot) < 9.0 * FOOT:
					clear = false
			for line: Dictionary in _clotheslines:
				if Geometry2D.get_closest_point_to_segment(spot, line["a"], line["b"]).distance_to(spot) < 10.0 * FOOT:
					clear = false
			for drive: Array in _drives:
				if Geometry2D.get_closest_point_to_segment(spot, drive[0], drive[1]).distance_to(spot) < 9.0 * FOOT:
					clear = false
			for row: Dictionary in _tulips:
				if Geometry2D.get_closest_point_to_segment(spot, row["a"], row["b"]).distance_to(spot) < 7.0 * FOOT:
					clear = false
			for can: Dictionary in _cans:
				if Vector2(can["x"], can["y"]).distance_to(spot) < 6.0 * FOOT:
					clear = false
			var street_gap: Dictionary = _nearest_street_point(spot)
			if not street_gap.is_empty() and float(street_gap["distance"]) < float(street_gap["half"]) + 9.0 * FOOT:
				clear = false
			for tree: Dictionary in _trees:
				if Vector2(tree["x"], tree["y"]).distance_to(spot) < 14.0 * FOOT:
					clear = false
			if not clear:
				continue
			var evergreen: bool = tree_rng.randf() < 0.25
			var specks: Array = []
			for speck: int in 14:
				specks.append(Vector2(tree_rng.randf_range(-1.1, 1.1), tree_rng.randf_range(-1.0, 0.8)))
			_trees.append({
				"x": spot.x, "y": spot.y, "size": tree_rng.randf_range(7.0, 11.0) * FOOT,
				"shade": tree_rng.randf(), "evergreen": evergreen,
				# Some flowering trees, in blossom in spring.
				"blossom": -1 if evergreen or tree_rng.randf() < 0.55 else tree_rng.randi_range(0, BLOSSOMS.size() - 1),
				"specks": specks,
			})
			wanted -= 1

	_plan_yard_things(fronts)

	# Street lamps, alternating sides, and a couple of cars at the curb.
	for street_id: String in area.streets:
		var street: Dictionary = area.streets[street_id]
		var line: Array = street["centerline"]
		var half: float = float(street["width"]) / 2.0
		var side: float = 1.0
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var along: Vector2 = (b - a).normalized()
			var across: Vector2 = along.orthogonal()
			var length: float = a.distance_to(b)
			var at: float = 30.0 * FOOT
			while at < length:
				var spot: Vector2 = a + along * at + across * side * (half + 1.5 * FOOT)
				var clear: bool = not _on_a_street(spot, 2.0 * FOOT, street_id)
				for walk: Array in _walks:
					if (walk[1] as Vector2).distance_to(spot) < 6.0 * FOOT:
						clear = false
				for drive: Array in _drives:
					if Geometry2D.get_closest_point_to_segment(spot, drive[0], drive[1]).distance_to(spot) < float(drive[2]) / 2.0 + 2.0 * FOOT:
						clear = false
				if clear:
					_lamps.append({"x": spot.x, "y": spot.y})
					var glint_rng: RandomNumberGenerator = _rng_for("glints %d %d" % [roundi(spot.x), roundi(spot.y)])
					for glint: int in 7:
						var on: Vector2 = spot - across * side * glint_rng.randf_range(3.0, 13.0) * FOOT + along * glint_rng.randf_range(-10.0, 10.0) * FOOT
						_glints.append({"x": on.x, "y": on.y, "phase": glint_rng.randf() * TAU})
				side = -side
				at += 90.0 * FOOT
			var car_rng: RandomNumberGenerator = _rng_for(street_id + ":cars")
			for car: int in 2:
				var place: float = length * (0.33 + 0.4 * float(car)) + car_rng.randf_range(-6.0, 6.0) * FOOT
				var car_side: float = 1.0 if car == 0 else -1.0
				var spot: Vector2 = a + along * place + across * car_side * (half - 4.5 * FOOT)
				# Not parked at a corner, in another street, or across a driveway.
				if _on_a_street(spot, 18.0 * FOOT, street_id) or _near_drive(spot, 12.0 * FOOT):
					continue
				_cars.append({"x": spot.x, "y": spot.y, "along_x": absf(along.x) >= absf(along.y),
						"paint": CAR_PAINT[car_rng.randi_range(0, CAR_PAINT.size() - 1)]})

	_plan_street_furniture()
	_plan_animals()

	# Large, soft cloud shadows that drift over the street by day.
	var cloud_rng: RandomNumberGenerator = _rng_for("clouds")
	for cloud: int in 3:
		var blobs: Array = []
		for blob: int in 4:
			blobs.append([cloud_rng.randf_range(-40.0, 40.0) * FOOT, cloud_rng.randf_range(-24.0, 24.0) * FOOT,
					cloud_rng.randf_range(36.0, 60.0) * FOOT])
		_clouds.append({
			"x": cloud_rng.randf_range(_world_bounds.position.x, _world_bounds.end.x),
			"y": cloud_rng.randf_range(_world_bounds.position.y, _world_bounds.end.y),
			"blobs": blobs,
		})


func _near_drive(spot: Vector2, gap: float) -> bool:
	for drive: Array in _drives:
		if Geometry2D.get_closest_point_to_segment(spot, drive[0], drive[1]).distance_to(spot) < float(drive[2]) / 2.0 + gap:
			return true
	return false


## A garage's driveway: straight from its door to the curb, as wide as the
## door wall allows, if that strip stays clear of every other building.
## Invented (D-058): the map does not show driveways here.
func _plan_drive(building: Dictionary, footprints: Array[Rect2]) -> void:
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	var street: Dictionary = _nearest_street_point(door)
	if street.is_empty():
		return
	var rect: Rect2 = _rect_of(building["footprint"])
	var toward: Vector2 = (street["point"] as Vector2 - door).normalized()
	var reach: float = maxf(float(street["distance"]) - float(street["half"]), 0.0)
	var wall: float = rect.size.x if absf(toward.y) > absf(toward.x) else rect.size.y
	var width: float = clampf(wall - 2.0 * FOOT, 7.0 * FOOT, 10.0 * FOOT)
	var curb: Vector2 = door + toward * reach
	var steps: int = maxi(2, int(reach / (2.0 * FOOT)))
	for footprint: Rect2 in footprints:
		if footprint.is_equal_approx(rect):
			continue
		var grown: Rect2 = footprint.grow(width / 2.0 + 1.0 * FOOT)
		for step: int in steps + 1:
			if grown.has_point(door.lerp(curb, float(step) / float(steps))):
				return
	_drives.append([door, curb, width])


## A small cluster of flowers around a point, spread along a direction.
func _flower_cluster(at: Vector2, along: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	var dots: Array = []
	var mixed: bool = rng.randf() < 0.4
	var base: Color = FLOWER_COLORS[rng.randi_range(0, FLOWER_COLORS.size() - 1)]
	var spread: Vector2 = along.normalized()
	for index: int in rng.randi_range(4, 7):
		var offset: Vector2 = spread * rng.randf_range(-2.4, 2.4) * FOOT + spread.orthogonal() * rng.randf_range(-0.8, 0.8) * FOOT
		var color: Color = FLOWER_COLORS[rng.randi_range(0, FLOWER_COLORS.size() - 1)] if mixed else base
		dots.append([offset.x, offset.y, color])
	return {"x": at.x, "y": at.y, "dots": dots}


## A clothesline in one or two back yards, chosen from the building's ID.
## Returns whether one was put up.
func _plan_clothesline(building_id: String, middle: Vector2, along: Vector2, force: bool) -> bool:
	if _clotheslines.size() >= 2 or (not force and absi((building_id + ":washday").hash()) % 3 != 0):
		return false
	var a: Vector2 = middle - along * 7.0 * FOOT
	var b: Vector2 = middle + along * 7.0 * FOOT
	var inside: bool = false
	for lot_id: String in area.lots:
		var lot: PackedVector2Array = PackedVector2Array()
		for point: Array in area.lots[lot_id]["boundary"]:
			lot.append(Vector2(point[0], point[1]))
		if Geometry2D.is_point_in_polygon(a, lot) and Geometry2D.is_point_in_polygon(b, lot):
			inside = true
	if not inside:
		return false
	for other_id: String in area.buildings:
		var rect: Rect2 = _rect_of(area.buildings[other_id]["footprint"]).grow(2.0 * FOOT)
		if rect.has_point(a) or rect.has_point(b) or rect.has_point(middle):
			return false
	var rng: RandomNumberGenerator = _rng_for(building_id + ":washing")
	var items: Array = []
	var t: float = 0.12
	while t < 0.85:
		var width: float = rng.randf_range(1.4, 2.6) * FOOT
		items.append([t, width, rng.randf_range(1.4, 2.8) * FOOT, WASHING[rng.randi_range(0, WASHING.size() - 1)]])
		t += width / (14.0 * FOOT) + rng.randf_range(0.06, 0.14)
	_clotheslines.append({"a": a, "b": b, "items": items})
	return true


## How a building is dressed: shutters, curtains, a porch, a dormer or a bay
## window, a store awning. Invented, chosen from the building's ID (P-023).
func _plan_style(building: Dictionary, outward: Vector2, along_x: bool) -> Dictionary:
	var id: String = building["id"]
	var rng: RandomNumberGenerator = _rng_for(id + ":style")
	var store: bool = _is_store(building)
	var rect: Rect2 = _rect_of(building["footprint"])
	var porch: bool = not store and has_porch(building)
	var style: Dictionary = {
		"out": outward, "along_x": along_x,
		"shutter": SHUTTERS[rng.randi_range(0, SHUTTERS.size() - 1)],
		"curtain": CURTAINS[rng.randi_range(0, CURTAINS.size() - 1)],
		"cafe": rng.randf() < 0.4,
		"porch": porch, "dormer": false, "bay": false,
		"flicker": rng.randf() * TAU,
	}
	# The walls the viewer sees: south and east. Each is [from, to, outward].
	var south: Array = [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(0, -1)]
	var east: Array = [Vector2(rect.end.x, rect.position.y), rect.end, Vector2(1, 0)]
	if store:
		style["awning_wall"] = south if outward == Vector2(0, -1) else east
	elif not porch:
		var character: int = absi((id + ":character").hash()) % 3
		style["dormer"] = character == 0
		style["bay"] = character == 1
		var wall: Array = south if outward == Vector2(1, 0) else east
		var length: float = (wall[0] as Vector2).distance_to(wall[1])
		var count: int = maxi(1, int(length / (11.0 * FOOT)))
		style["bay_wall"] = wall
		style["bay_u"] = (float(count / 2) + 0.5) / float(count) * length
	# Rooms in a half story are lit by a dormer.
	if not store and building.get("half_story", false) == true:
		style["dormer"] = true
	_styles[id] = style
	return style


## True if nothing planned so far stands within the gap of a yard spot.
func _yard_spot_clear(spot: Vector2, gap: float) -> bool:
	if _on_a_street(spot, 0.5 * FOOT) or _near_drive(spot, gap):
		return false
	for building_id: String in area.buildings:
		if _rect_of(area.buildings[building_id]["footprint"]).grow(gap).has_point(spot):
			return false
	for tree: Dictionary in _trees:
		if Vector2(tree["x"], tree["y"]).distance_to(spot) < gap + 2.0 * FOOT:
			return false
	for walk: Array in _walks:
		if Geometry2D.get_closest_point_to_segment(spot, walk[0], walk[1]).distance_to(spot) < gap:
			return false
	for row: Dictionary in _tulips:
		if Geometry2D.get_closest_point_to_segment(spot, row["a"], row["b"]).distance_to(spot) < gap:
			return false
	for things: Array in [_flowers, _mailboxes, _cans, _shrubs]:
		for thing: Dictionary in things:
			if Vector2(thing["x"], thing["y"]).distance_to(spot) < gap:
				return false
	for line: Dictionary in _clotheslines:
		if Geometry2D.get_closest_point_to_segment(spot, line["a"], line["b"]).distance_to(spot) < gap:
			return false
	return true


## A child's wagon left in one front yard, and a bicycle leaning on one fence.
func _plan_yard_things(fronts: Array) -> void:
	var order: Array = fronts.duplicate()
	order.sort_custom(func(a: Array, b: Array) -> bool:
		return absi((String(a[0]) + ":wagon").hash()) < absi((String(b[0]) + ":wagon").hash()))
	for front: Array in order:
		if not _wagons.is_empty():
			break
		var door: Vector2 = front[4]
		var toward: Vector2 = front[2]
		for t: float in [0.45, 0.65]:
			for side: float in [1.0, -1.0]:
				var spot: Vector2 = door + toward * float(front[5]) * t + toward.orthogonal() * side * 8.0 * FOOT
				if _wagons.is_empty() and _yard_spot_clear(spot, 4.5 * FOOT):
					_wagons.append({"x": spot.x, "y": spot.y, "along": toward.orthogonal().rotated(0.45 * side)})
	var lots: Array = area.lots.keys()
	lots.sort_custom(func(a: String, b: String) -> bool:
		return absi((a + ":bicycle").hash()) < absi((b + ":bicycle").hash()))
	for lot_id: String in lots:
		var rect: Rect2 = _rect_of(area.lots[lot_id]["boundary"])
		var street: Dictionary = _nearest_street_point(rect.get_center())
		# Only lots with the street to the south, so the west fence is in plain view.
		if street.is_empty() or (street["point"] as Vector2).y > rect.get_center().y:
			continue
		for depth: float in [0.32, 0.5, 0.7]:
			var spot: Vector2 = Vector2(rect.position.x + 1.3 * FOOT, rect.position.y + rect.size.y * depth)
			if _yard_spot_clear(spot, 4.0 * FOOT):
				_bicycles.append({"x": spot.x, "y": spot.y, "along": Vector2(0, 1), "lean": Vector2(-1, 0),
						"paint": BIKE_PAINT[absi((lot_id + ":bicycle").hash()) % BIKE_PAINT.size()]})
				return


## Puts everything that stands still into one list, in the order it is
## drawn: from the back of the view to the front. That order depends only on
## where things are in the world, so it is worked out once.
func _plan_drawing_order() -> void:
	_statics.clear()
	for building_id: String in _building_ids:
		var building: Dictionary = area.buildings[building_id]
		var rect: Rect2 = _building_rect(building)
		_add_static(KIND_BUILDING, building_id, rect.get_center(), 0.0, rect.size.length() / 2.0 + 12.0 * FOOT,
				_wall_height(building) + _roof_rise(building) + 10.0 * FOOT)
	for tree: Dictionary in _trees:
		_add_static(KIND_TREE, tree, Vector2(tree["x"], tree["y"]), 0.0, float(tree["size"]) * 1.4, float(tree["size"]) * 2.6)
	for shrub: Dictionary in _shrubs:
		_add_static(KIND_SHRUB, shrub, Vector2(shrub["x"], shrub["y"]), 0.0, float(shrub["size"]) * 1.2, float(shrub["size"]) * 2.0)
	for lamp: Dictionary in _lamps:
		_add_static(KIND_LAMP, lamp, Vector2(lamp["x"], lamp["y"]), 0.0, 4.0 * FOOT, 14.0 * FOOT)
	for car: Dictionary in _cars:
		_add_static(KIND_CAR, car, Vector2(car["x"], car["y"]), 0.0, 10.0 * FOOT, 6.0 * FOOT)
	for bed: Dictionary in _flowers:
		_add_static(KIND_FLOWERS, bed, Vector2(bed["x"], bed["y"]), -1.0, 4.0 * FOOT, 2.0 * FOOT)
	for mailbox: Dictionary in _mailboxes:
		_add_static(KIND_MAILBOX, mailbox, Vector2(mailbox["x"], mailbox["y"]), 0.0, 2.0 * FOOT, 6.0 * FOOT)
	for line: Dictionary in _clotheslines:
		var a: Vector2 = line["a"]
		var b: Vector2 = line["b"]
		_add_static(KIND_CLOTHESLINE, line, (a + b) / 2.0, 0.0, a.distance_to(b) / 2.0 + FOOT, 7.0 * FOOT)
	for index: int in _fences.size():
		var a: Vector2 = _fences[index][0]
		var b: Vector2 = _fences[index][1]
		_add_static(KIND_FENCE, index, (a + b) / 2.0, -2.0, a.distance_to(b) / 2.0 + FOOT, 4.0 * FOOT)
	for pole: Dictionary in _poles:
		_add_static(KIND_POLE, pole, Vector2(pole["x"], pole["y"]), 0.0, 4.0 * FOOT, POLE_HEIGHT + FOOT)
	for index: int in _wires.size():
		var wire: Dictionary = _wires[index]
		var a: Vector2 = (wire["a"] as Vector2).lerp(wire["b"], wire["t0"])
		var b: Vector2 = (wire["a"] as Vector2).lerp(wire["b"], wire["t1"])
		_add_static(KIND_WIRE, index, (a + b) / 2.0, 0.2, a.distance_to(b) / 2.0 + 3.0 * FOOT, POLE_HEIGHT)
	for hydrant: Dictionary in _hydrants:
		_add_static(KIND_HYDRANT, hydrant, Vector2(hydrant["x"], hydrant["y"]), 0.0, 2.0 * FOOT, 3.0 * FOOT)
	for can: Dictionary in _cans:
		_add_static(KIND_CAN, can, Vector2(can["x"], can["y"]), 0.0, 2.0 * FOOT, 3.0 * FOOT)
	for bike: Dictionary in _bicycles:
		_add_static(KIND_BICYCLE, bike, Vector2(bike["x"], bike["y"]), 0.0, 4.0 * FOOT, 4.0 * FOOT)
	for wagon: Dictionary in _wagons:
		_add_static(KIND_WAGON, wagon, Vector2(wagon["x"], wagon["y"]), 0.0, 5.0 * FOOT, 2.0 * FOOT)
	for row: Dictionary in _tulips:
		var a: Vector2 = row["a"]
		var b: Vector2 = row["b"]
		_add_static(KIND_TULIPS, row, (a + b) / 2.0, -1.0, a.distance_to(b) / 2.0 + FOOT, 2.0 * FOOT)
	_statics.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_static_depths.clear()
	_static_rects.clear()
	for entry: Array in _statics:
		if int(entry[2]) == KIND_BUILDING:
			_static_index[entry[3]] = _static_depths.size()
		_static_depths.append(float(entry[0]) / _base_scale)
		var flat: Vector2 = _flat(Vector2(entry[4], entry[5]))
		var reach: float = float(entry[6]) * 1.5
		_static_rects.append(Rect2(flat.x - reach, flat.y - reach * 0.5 - float(entry[7]), reach * 2.0, reach + float(entry[7])))


## "bias" is in screen pixels: it settles which of two things at the same
## depth is drawn first. It is applied at the unzoomed scale for the order.
func _add_static(kind: int, item: Variant, at: Vector2, bias: float, radius: float, height: float) -> void:
	_statics.append([(at.x - at.y) * 0.5 * _base_scale + bias, bias, kind, item, at.x, at.y, radius, height])


func _in_one_lot(points: Array[Vector2]) -> bool:
	for lot_id: String in area.lots:
		var lot: PackedVector2Array = PackedVector2Array()
		for corner: Array in area.lots[lot_id]["boundary"]:
			lot.append(Vector2(corner[0], corner[1]))
		var inside: bool = true
		for point: Vector2 in points:
			if not Geometry2D.is_point_in_polygon(point, lot):
				inside = false
		if inside:
			return true
	return false


## A cat with a favourite front step and a favourite stretch of fence, and a
## dog with the run of one back yard. Invented, placed from building IDs
## (P-023); they are not in the simulation and nothing there knows of them.
func _plan_animals() -> void:
	var houses: Array = []
	for building_id: String in area.sorted_building_ids():
		if not _is_store(area.buildings[building_id]) and _styles.has(building_id):
			houses.append(building_id)
	houses.sort_custom(func(a: String, b: String) -> bool: return absi((a + ":cat").hash()) < absi((b + ":cat").hash()))
	var cat_home: String = ""
	for building_id: String in houses:
		var style: Dictionary = _styles[building_id]
		var out: Vector2 = style["out"]
		if not _faces_viewer(out):
			continue
		var door: Vector2 = _world_point(area.buildings[building_id]["door"])
		var along: Vector2 = out.orthogonal()
		var porch: bool = style["porch"]
		var seat: Vector2 = door + along * (3.4 if porch else 1.3) * FOOT + out * (4.0 if porch else 1.2) * FOOT
		var seat_z: float = (1.6 if porch else 1.0) * FOOT
		var ground: Vector2 = door + along * 1.3 * FOOT + out * ((PORCH_DEPTH + 3.6 * FOOT) if porch else 5.0 * FOOT)
		# The nearest fence that runs alongside, to walk the top of.
		var best: Array = []
		var best_distance: float = 60.0 * FOOT
		for fence: Array in _fences:
			var a: Vector2 = fence[0]
			var b: Vector2 = fence[1]
			var on: Vector2 = Geometry2D.get_closest_point_to_segment(ground, a, b)
			var room: float = maxf(on.distance_to(a), on.distance_to(b))
			if on.distance_to(ground) < best_distance and on.distance_to(ground) > 4.0 * FOOT and room > 12.0 * FOOT:
				best_distance = on.distance_to(ground)
				var toward: Vector2 = a if on.distance_to(a) > on.distance_to(b) else b
				best = [on, on + (toward - on).normalized() * minf(15.0 * FOOT, room - 2.0 * FOOT)]
		if best.is_empty():
			continue
		var top: float = 3.1 * FOOT
		var hop: Vector2 = best[0]
		var perch: Vector2 = best[1]
		_cat = {
			"route": [Vector3(seat.x, seat.y, seat_z), Vector3(ground.x, ground.y, 0.0), Vector3(hop.x, hop.y, 0.0),
					Vector3(hop.x, hop.y, top), Vector3(perch.x, perch.y, top)],
			"coat": [Color(0.86, 0.56, 0.26), Color(0.52, 0.52, 0.55), Color(0.17, 0.16, 0.16), Color(0.93, 0.90, 0.84)][absi((building_id + ":coat").hash()) % 4],
			"offset": float(absi((building_id + ":cat").hash()) % 64),
			"face": 1.0 if out.x + out.y >= 0.0 else -1.0,
		}
		cat_home = building_id
		break
	houses.sort_custom(func(a: String, b: String) -> bool: return absi((a + ":dog").hash()) < absi((b + ":dog").hash()))
	# First choice: a back yard on the viewer's side of its house, with
	# plenty of open grass; then whatever there is.
	for attempt: Array in [[true, 7.0], [true, 5.0], [true, 3.5], [false, 5.0], [false, 3.5]]:
		var in_view: bool = attempt[0]
		var gap: float = float(attempt[1]) * FOOT
		for building_id: String in houses:
			if not _dog.is_empty() or building_id == cat_home:
				continue
			var style: Dictionary = _styles[building_id]
			var back: Vector2 = -(style["out"] as Vector2)
			if in_view and not _faces_viewer(back):
				continue
			var rect: Rect2 = _rect_of(area.buildings[building_id]["footprint"])
			var depth: float = rect.size.y if style["along_x"] else rect.size.x
			var wall: Vector2 = Vector2(1, 0) if style["along_x"] else Vector2(0, 1)
			# Each: how far behind the house, how far along it, and half the length of the run (feet).
			for run: Array in [[11.0, 0.0, 9.0], [14.0, 0.0, 9.0], [11.0, 7.0, 8.0], [11.0, -7.0, 8.0], [15.0, 7.0, 7.0], [15.0, -7.0, 7.0], [8.0, 0.0, 7.0]]:
				var middle: Vector2 = rect.get_center() + back * (depth / 2.0 + float(run[0]) * FOOT) + wall * float(run[1]) * FOOT
				var spots: Array[Vector2] = []
				for t: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					spots.append(middle + wall * t * float(run[2]) * FOOT)
				var clear: bool = _in_one_lot(spots)
				for spot: Vector2 in spots:
					if not _yard_spot_clear(spot, gap):
						clear = false
				if clear and _dog.is_empty():
					var coat: int = absi((building_id + ":coat").hash()) % 3
					_dog = {
						"a": spots[0], "b": spots[4],
						"coat": [Color(0.78, 0.60, 0.38), Color(0.47, 0.32, 0.22), Color(0.94, 0.92, 0.87)][coat],
						"ear": [Color(0.50, 0.35, 0.22), Color(0.28, 0.19, 0.14), Color(0.36, 0.26, 0.20)][coat],
						"offset": float(absi((building_id + ":dog").hash()) % 22),
					}


func _near_furniture(spot: Vector2, gap: float) -> bool:
	for walk: Array in _walks:
		if Geometry2D.get_closest_point_to_segment(spot, walk[0], walk[1]).distance_to(spot) < gap:
			return true
	for things: Array in [_lamps, _poles, _hydrants]:
		for thing: Dictionary in things:
			if Vector2(thing["x"], thing["y"]).distance_to(spot) < gap:
				return true
	return false


## Utility poles with sagging wires along the far side of each street, fire
## hydrants at the curb and storm drain grates in the gutters.
func _plan_street_furniture() -> void:
	for street_id: String in area.streets:
		var street: Dictionary = area.streets[street_id]
		var line: Array = street["centerline"]
		var half: float = float(street["width"]) / 2.0
		var rng: RandomNumberGenerator = _rng_for(street_id + ":furniture")
		var previous: Dictionary = {}
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var along: Vector2 = (b - a).normalized()
			var across: Vector2 = along.orthogonal()
			var length: float = a.distance_to(b)
			# The far side of the street, so the wires never cross in front of it.
			var far: float = -1.0 if _faces_viewer(across) else 1.0
			var at: float = 10.0 * FOOT
			while at < length:
				var spot: Vector2 = a + along * at + across * far * (half + 0.9 * FOOT)
				var tries: int = 0
				while _near_furniture(spot, 9.0 * FOOT) and tries < 4:
					spot -= along * 7.0 * FOOT
					tries += 1
				var pole: Dictionary = {"x": spot.x, "y": spot.y, "across": across, "transformer": rng.randf() < 0.35}
				if _on_a_street(spot, 3.0 * FOOT, street_id) or _near_drive(spot, 4.0 * FOOT):
					# No pole in another street; the wires start again after it.
					previous = {}
					at += 100.0 * FOOT
					continue
				if not previous.is_empty():
					var from: Vector2 = Vector2(previous["x"], previous["y"])
					for piece: int in 6:
						_wires.append({"a": from, "b": spot, "across": across, "t0": float(piece) / 6.0, "t1": float(piece + 1) / 6.0})
				_poles.append(pole)
				previous = pole
				at += 100.0 * FOOT
			for side: float in [1.0, -1.0]:
				var hydrant_at: Vector2 = a + along * length * (0.24 if side > 0.0 else 0.66) + across * side * (half + 1.3 * FOOT)
				var tries: int = 0
				while (_near_furniture(hydrant_at, 7.0 * FOOT) or _on_a_street(hydrant_at, 3.0 * FOOT, street_id) or _near_drive(hydrant_at, 3.0 * FOOT)) and tries < 6:
					hydrant_at += along * 6.0 * FOOT
					tries += 1
				if tries < 6:
					_hydrants.append({"x": hydrant_at.x, "y": hydrant_at.y})
				for drain: int in 2:
					var u: float = length * (0.12 + 0.5 * float(drain)) + rng.randf_range(0.0, 0.25) * length
					var spot: Vector2 = a + along * u + across * side * (half - 0.8 * FOOT)
					if not _on_a_street(spot, 2.0 * FOOT, street_id):
						_drains.append({"x": spot.x, "y": spot.y, "along": along, "inward": -across * side})


# --- Light -----------------------------------------------------------------

## 0 in full daylight, 1 in the middle of the night.
func night_amount() -> float:
	return night_at(simulation.clock.minute_of_day)


## How the light of a real event changes the street (docs/YEAR.md §4).
func _light_of_history() -> void:
	_blackout = History.is_now(simulation, "lights_out")
	_stormy = History.is_now(simulation, "stay_in")
	if History.is_now(simulation, "dim_sky"):
		_ambient = _ambient.lerp(Color(0.62, 0.45, 0.30), 0.6)
		_night = maxf(_night, 0.3)  # dark enough for lamps to be lit indoors
	elif _stormy:
		_ambient = _ambient.lerp(Color(0.55, 0.60, 0.68), 0.55 * (1.0 - _night))


static func night_at(minute_of_day: int) -> float:
	var minute: float = float(minute_of_day)
	if minute >= 420.0 and minute <= 1080.0:      # 07:00 to 18:00
		return 0.0
	if minute > 1080.0:                           # dusk until 21:00
		return clampf((minute - 1080.0) / 180.0, 0.0, 1.0)
	return clampf((420.0 - minute) / 120.0, 0.0, 1.0)  # dawn from 05:00


func _update_light() -> void:
	var minute: float = float(simulation.clock.minute_of_day) + minute_fraction
	_night = night_amount()
	var golden: float = maxf(0.0, 1.0 - absf(minute - 1100.0) / 80.0) + maxf(0.0, 1.0 - absf(minute - 380.0) / 60.0)
	_golden = clampf(golden, 0.0, 1.0)
	var warm: Color = Color(1.0, 0.85, 0.68)
	# Moonlight: blue, but light enough that the street stays readable.
	var dark: Color = Color(0.27, 0.33, 0.60)
	_grey = float(Weather.cloud(simulation)) / 100.0
	_golden *= 1.0 - _grey
	_ambient = Color.WHITE.lerp(warm, _golden * 0.75).lerp(Color(0.74, 0.78, 0.84), 0.8 * _grey).lerp(dark, _night)
	_light_of_history()
	var month: int = int(SimDate.from_day_index(simulation.clock.day_index)["month"])
	_spring = month == 4 or month == 5
	var into: int = month * 100 + int(SimDate.from_day_index(simulation.clock.day_index)["day"])
	# From mid-September to mid-October the leaves turn; by mid-November they are down.
	_autumn = 0.0 if into < 915 else clampf(float((into / 100 - 9) * 30 + into % 100 - 15) / 30.0, 0.0, 1.0)
	_bare = into >= 1112 or into < 401
	_depth = Weather.depth(simulation)
	_cover = 0.0 if _depth < 2 else clampf(0.35 + float(_depth) / 30.0, 0.0, 1.0)
	_snowy = _cover > 0.0
	_raining = Weather.rain_now(simulation)
	_snowing = Weather.snow_now(simulation)
	_wet = float(Weather.wetness(simulation)) / 100.0


## Grass by the season: tired in autumn, faded in winter, white under snow.
func _grass(color: Color, under: float = 1.0) -> Color:
	var shown: Color = color.lerp(Color(0.62, 0.58, 0.36), 0.30 * _autumn if not _bare else 0.55)
	return shown.lerp(SNOW, 0.88 * under * _cover).darkened(0.10 * _wet)


## A roof, with snow on it when it lies.
func _roofed(color: Color) -> Color:
	return color.lerp(SNOW, 0.84 * _cover).darkened(0.12 * _wet)


const SNOW: Color = Color(0.93, 0.95, 0.98)
const TURNED_LEAVES: Array[Color] = [Color(0.80, 0.45, 0.16), Color(0.84, 0.64, 0.22), Color(0.68, 0.27, 0.18), Color(0.60, 0.44, 0.22)]


## The colour a tree turns, always the same for the same tree.
static func _turned_leaf(tree: Dictionary) -> Color:
	return TURNED_LEAVES[absi(int(tree["x"]) * 31 + int(tree["y"]) * 17) % TURNED_LEAVES.size()]


func _tint(color: Color) -> Color:
	return Color(color.r * _ambient.r, color.g * _ambient.g, color.b * _ambient.b, color.a)


## Where shadows fall, per inch of height: west in the morning, east in the
## evening, always a little north.
func _shadow_lean() -> Vector2:
	var minute: float = float(simulation.clock.minute_of_day)
	var t: float = clampf((minute - 750.0) / 420.0, -1.0, 1.0)
	# Long shadows when the sun is low.
	return Vector2(t * 0.9, 0.55) * (1.0 + 0.8 * _golden) * _turn


# --- Noticing what changed since the last frame ---------------------------------

## Compares where people are and whether they are talking with what was seen
## last, to start the door swings and waves. Reads the simulation only.
func _notice_changes() -> void:
	var now: int = Time.get_ticks_msec()
	var first_look: bool = _seen_at.is_empty()
	# People change only when the simulation has moved on.
	if _people_changed or first_look:
		_people_changed = false
		_welcome_newcomers()
		_inside.clear()
		for person_id: String in simulation.state.people:
			var person: Dictionary = simulation.state.people[person_id]
			var at: String = person["at"]
			var place: String = person["place_id"]
			if at == Records.AT_INSIDE:
				# Who is in each building, and how many of them are asleep.
				if not _inside.has(place):
					_inside[place] = [0, 0]
				_inside[place][0] += 1
				var doing: Dictionary = person["action"]
				if not doing.is_empty() and doing["started"] and doing["kind"] == "sleep":
					_inside[place][1] += 1
			if not first_look and _seen_at.has(person_id):
				var before: Array = _seen_at[person_id]
				if before[0] != at or before[1] != place:
					if before[0] == Records.AT_INSIDE and area.buildings.has(before[1]):
						_door_swings[before[1]] = now
					if at == Records.AT_INSIDE and area.buildings.has(place):
						_doors_due[person_id] = place
			_seen_at[person_id] = [at, place]
			var action: Dictionary = person["action"]
			var talking: bool = not action.is_empty() and action["kind"] == "talk"
			if talking and not first_look and not bool(_seen_talking.get(person_id, false)) and at == Records.AT_OUTSIDE:
				_waves_due[person_id] = true
			elif not talking:
				_waves_due.erase(person_id)
			_seen_talking[person_id] = talking
	# The figure follows a little behind the simulation, so the door opens as
	# it reaches the step and the wave waits until it has stopped.
	for person_id: String in _doors_due.keys():
		if not _is_walking(person_id) or float(_walkers[person_id]["total"]) - float(_walkers[person_id]["done"]) < 5.0 * FOOT:
			_door_swings[_doors_due[person_id]] = now
			_doors_due.erase(person_id)
	for person_id: String in _waves_due.keys():
		if not _is_walking(person_id):
			_waves[person_id] = now
			_waves_due.erase(person_id)


## Where everyone outdoors is. Someone the simulation moved without a trail
## (it was hurrying) walks there too, if it is not far.
func _place_people() -> void:
	var before: Dictionary = _places.duplicate()
	_places.clear()
	for person_id: String in simulation.state.people:
		if _walkers.has(person_id) and before.has(person_id):
			_places[person_id] = before[person_id]
			continue
		var person: Dictionary = simulation.state.people[person_id]
		if person["at"] != Records.AT_OUTSIDE:
			continue
		var at: Vector2 = _shown(person["x"], person["y"])
		if person_id != _steered and before.has(person_id) and (before[person_id] as Vector2).distance_to(_off_the_porch(at)) > 2.0 * FOOT:
			_places[person_id] = before[person_id]
			_walk_on(person_id, PackedVector2Array([before[person_id], _off_the_porch(at)]))
			continue
		_places[person_id] = _off_the_porch(at)


## The building whose porch a place is on ("" if none).
func _porch_at(place: Vector2) -> String:
	for building_id: String in _porches:
		if (_porches[building_id] as Rect2).has_point(place):
			return building_id
	return ""


## Someone standing on a porch would be hidden by its roof: they are shown at
## the foot of its steps.
func _off_the_porch(place: Vector2) -> Vector2:
	var building_id: String = _porch_at(place)
	if building_id == "":
		return place
	var porch: Rect2 = _porches[building_id]
	var out: Vector2 = _styles[building_id]["out"]
	var edge: Vector2 = porch.get_center() + out * (PORCH_DEPTH / 2.0 + 2.5 * FOOT)
	return Vector2(edge.x, place.y) if absf(out.x) > absf(out.y) else Vector2(place.x, edge.y)


## Screen points of everyone's feet, those on one spot spread out a little.
func _layout_people() -> void:
	_screen_positions.clear()
	var taken: Dictionary = {}
	for person_id: String in _places:
		var place: Vector2 = _places[person_id]
		var at: Vector2 = _iso(place.x, place.y)
		if not _is_walking(person_id):
			var spot: Vector2i = Vector2i((place / (1.5 * FOOT)).round())
			var count: int = taken.get(spot, 0)
			taken[spot] = count + 1
			if count > 0:
				var side: float = 1.0 if count % 2 == 1 else -1.0
				@warning_ignore("integer_division")
				at += Vector2(_figure_height * 0.42 * side * float((count + 1) / 2), 2.0 * float(count))
		_screen_positions[person_id] = at
	# Two people talking stand clear of one another, face to face.
	var apart: float = _figure_height * 0.72
	for person_id: String in _screen_positions:
		var action: Dictionary = simulation.state.people[person_id]["action"]
		if action.is_empty() or action["kind"] != "talk" or _walkers.has(person_id):
			continue
		var other_id: String = action["other_id"]
		if person_id > other_id or not _screen_positions.has(other_id) or _walkers.has(other_id):
			continue
		var gap: Vector2 = _screen_positions[other_id] - _screen_positions[person_id]
		if absf(gap.x) < apart:
			var push: float = (apart - absf(gap.x)) / 2.0 * (1.0 if gap.x >= 0.0 else -1.0)
			_screen_positions[person_id] -= Vector2(push, 0)
			_screen_positions[other_id] += Vector2(push, 0)


## How far open a building's door is right now, 0 to 1.
func _door_open(building_id: String) -> float:
	if not _door_swings.has(building_id):
		return 0.0
	var age: int = Time.get_ticks_msec() - int(_door_swings[building_id])
	if age >= DOOR_SWING_MS:
		_door_swings.erase(building_id)
		return 0.0
	return clampf(float(age) / 180.0, 0.0, 1.0) * clampf(float(DOOR_SWING_MS - age) / 320.0, 0.0, 1.0)


# --- Where the main character is going --------------------------------------------

func _world_point(point: Array) -> Vector2:
	return Vector2(float(point[0]), float(point[1]))


## Where this person's order or journey ends: {"point" (place), "flag"
## (building ID whose door it is, or ""), "way" (places on the way there, if
## known)}; empty if there is nowhere to show.
func _destination(person: Dictionary) -> Dictionary:
	var action: Dictionary = person["action"]
	var orders: Array = person["orders"]
	var place: String = ""
	if not orders.is_empty():
		var order: Dictionary = orders[0]
		match String(order.get("kind", "")):
			"go_home", "use_room":
				place = simulation.state.households[person["household_id"]]["home_id"]
			"go_to", "enter":
				place = str(order.get("place_id", ""))
			"talk_to":
				var other: Vector2 = _person_place(str(order.get("other_id", "")))
				return {} if other == Vector2.INF else {"point": other, "flag": "", "way": []}
	elif action.is_empty() or bool(action["started"]):
		return {}
	elif action["where"] == Records.AT_OUTSIDE:
		var kind: String = action["kind"]
		if not kind in ["go_to", "walk_to", "visit", "call_on", "bring_meals"]:
			return {}
		var end: Vector2 = _shown(action["tx"], action["ty"])
		return {"point": end, "flag": action["place_id"] if area.buildings.has(action["place_id"]) else "", "way": _way(person, "", [action["tx"], action["ty"]])}
	elif action["where"] == Records.AT_INSIDE and action["source"] == "player":
		place = action["place_id"]
	if not area.buildings.has(place) or (person["at"] == Records.AT_INSIDE and person["place_id"] == place):
		return {}
	return {"point": _world_point(area.buildings[place]["door"]), "flag": place, "way": _way(person, place, [])}


## The rest of the way: what the simulation has planned, or, before it has
## (an order just given, the game perhaps paused), the way it will plan.
func _way(person: Dictionary, to_building: String, to_point: Array) -> Array[Vector2]:
	var action: Dictionary = person["action"]
	var way: Array[Vector2] = []
	var path: Array = []
	if not action.is_empty():
		path = action["path"]
		if path.is_empty() and not bool(action["routed"]) and person["at"] != Records.AT_OFFMAP and main_id != "":
			var from: String = person["place_id"] if person["at"] == Records.AT_INSIDE else ""
			var key: Array = [from, person["x"], person["y"], to_building, to_point]
			if _planned.get("key", []) != key:
				_planned = {"key": key, "path": Footpaths.route(simulation.area, from, to_building, to_point, [person["x"], person["y"]])}
			path = _planned["path"]
	for point: Array in path:
		way.append(_shown(point[0], point[1]))
	return way

## The last way worked out ahead of the simulation: {"key", "path"}.
var _planned: Dictionary = {}


## Works out the mark for the main character and keeps the last one a moment
## so it can fade. A new place to go brings the camera back to them.
func _update_order_mark() -> void:
	var now: int = Time.get_ticks_msec()
	var id: String = _me()
	if not _order_mark.is_empty() and _order_mark["person_id"] != id:
		_order_mark = {}
	if id == "":
		return
	var person: Dictionary = simulation.state.people[id]
	var ordered: bool = main_id != "" or bool(simulation.state.households[person["household_id"]]["player_controlled"])
	var destination: Dictionary = _destination(person) if ordered and person["at"] != Records.AT_OFFMAP else {}
	var walking: bool = _is_walking(id)
	# Still good while the figure walks the last of the way there.
	var finishing: bool = destination.is_empty() and walking and not _order_mark.is_empty() and bool(_order_mark["live"])
	if destination.is_empty() and not finishing:
		if not _order_mark.is_empty():
			_order_mark["live"] = false
			if now - int(_order_mark["seen"]) > ORDER_FADE_OUT_MS:
				_order_mark = {}
		return
	var line: PackedVector2Array = PackedVector2Array()
	if walking:
		var walker: Dictionary = _walkers[id]
		line.append(_places[id])
		var left: float = walker["done"]
		var steps: PackedVector2Array = walker["line"]
		for index: int in steps.size() - 1:
			left -= steps[index].distance_to(steps[index + 1])
			if left < 0.0:
				line.append(steps[index + 1])
	elif person["at"] == Records.AT_INSIDE:
		line.append(_world_point(area.buildings[person["place_id"]]["door"]))
	else:
		line.append(_shown(person["x"], person["y"]))
	if finishing:
		_order_mark["way"] = line
		_order_mark["seen"] = now
		return
	for point: Vector2 in destination["way"]:
		line.append(point)
	var end: Vector2 = destination["point"]
	if line[line.size() - 1].distance_to(end) > 6.0:
		line.append(end)
	var action: Dictionary = person["action"]
	# Someone being walked over to moves about; that is not a new place to go.
	var goal: Array = [destination["flag"], action.get("kind", ""), action.get("other_id", "")]
	if action.get("other_id", "") == "":
		goal.append(end)
	var born: int = now
	if not _order_mark.is_empty() and bool(_order_mark["live"]) and _order_mark["goal"] == goal:
		born = _order_mark["born"]
	elif not _following and _glance.is_empty() and not _dragging and action.get("source", "") == "player":
		_follow_id = ""
		_focus = {}
		_set_following(true)
	_order_mark = {"person_id": id, "goal": goal, "way": line, "flag": destination["flag"], "born": born, "seen": now, "live": true}


## 0 to 1: fades in when the order is given and out once the person arrives.
func _order_mark_alpha() -> float:
	if _order_mark.is_empty():
		return 0.0
	var now: int = Time.get_ticks_msec()
	var fade_in: float = clampf(float(now - int(_order_mark["born"])) / float(ORDER_FADE_IN_MS), 0.0, 1.0)
	var fade_out: float = 1.0 - clampf(float(now - int(_order_mark["seen"])) / float(ORDER_FADE_OUT_MS), 0.0, 1.0)
	return fade_in * fade_out


## On the ground: a dashed line along the way the main character will walk,
## the dashes drifting that way.
func _draw_order_path() -> void:
	var alpha: float = _order_mark_alpha()
	if alpha <= 0.01:
		return
	var line: PackedVector2Array = PackedVector2Array()
	var total: float = 0.0
	for place: Vector2 in _order_mark["way"]:
		line.append(_iso(place.x, place.y))
		if line.size() > 1:
			total += line[line.size() - 2].distance_to(line[line.size() - 1])
	var size: float = clampf(_figure_height / 34.0, 0.8, 1.8)
	var skip: float = 9.0 * size
	if line.size() < 2 or total < skip * 2.0 + 4.0:
		return
	var dash: float = 7.0 * size
	var period: float = 14.0 * size
	var dashes: PackedVector2Array = PackedVector2Array()
	var segment: int = 0
	var before: float = 0.0
	var d: float = skip + fmod(float(Time.get_ticks_msec()) / 1000.0 * 20.0 * size, period) - period
	while d < total - skip and dashes.size() < 600:
		var ends: Array[Vector2] = []
		for s: float in [maxf(d, skip), minf(d + dash, total - skip)]:
			while segment < line.size() - 2 and s > before + line[segment].distance_to(line[segment + 1]):
				before += line[segment].distance_to(line[segment + 1])
				segment += 1
			var length: float = line[segment].distance_to(line[segment + 1])
			ends.append(line[segment].lerp(line[segment + 1], clampf((s - before) / maxf(length, 0.001), 0.0, 1.0)))
		if ends[0].distance_to(ends[1]) > 1.0:
			dashes.append(ends[0])
			dashes.append(ends[1])
		d += period
	if dashes.size() >= 2:
		_cv.draw_multiline(dashes, Color(TEAL_DARK, 0.45 * alpha), 5.0 * size)
		_cv.draw_multiline(dashes, Color(1.0, 0.93, 0.70, 0.95 * alpha), 2.6 * size)


## Two footprints in a ring, where the main character will walk to.
func _draw_footprints(at: Vector2, alpha: float) -> void:
	var size: float = clampf(_figure_height / 40.0, 0.8, 1.7)
	var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 260.0)
	_cv.draw_set_transform(at, 0.0, Vector2(size, size * 0.55))
	_cv.draw_circle(Vector2.ZERO, 17.0, Color(MUSTARD, 0.30 * alpha))
	_cv.draw_arc(Vector2.ZERO, 17.0 + 2.0 * pulse, 0.0, TAU, 32, Color(INK, 0.35 * alpha), 4.5, true)
	_cv.draw_arc(Vector2.ZERO, 17.0 + 2.0 * pulse, 0.0, TAU, 32, Color("#FFF3C9", alpha), 2.6, true)
	for side: float in [-1.0, 1.0]:
		var foot: Vector2 = Vector2(5.2 * side, -2.5 * side)
		for print_part: Array in [[Vector2(0, -3.0), Vector2(3.1, 5.4)], [Vector2(0, 6.2), Vector2(2.5, 3.0)]]:
			_cv.draw_colored_polygon(FigureArt._oval(foot + print_part[0], print_part[1], 14), Color(INK, 0.92 * alpha))
	_cv.draw_set_transform(Vector2.ZERO)


## Over everything: the footprints; or, for a building, a flag at its door.
func _draw_destination() -> void:
	var alpha: float = _order_mark_alpha()
	if alpha <= 0.01:
		return
	var way: PackedVector2Array = _order_mark["way"]
	if String(_order_mark["flag"]) == "":
		var end: Vector2 = way[way.size() - 1]
		_draw_footprints(_iso(end.x, end.y), alpha)
		return
	var door: Vector2 = _world_point(area.buildings[_order_mark["flag"]]["door"])
	var now: float = float(Time.get_ticks_msec())
	var size: float = clampf(_figure_height / 34.0, 0.9, 1.8)
	var foot: Vector2 = _p3(door.x, door.y, 9.6 * FOOT) - Vector2(0, 2.0 + 1.5 * sin(now / 300.0))
	var top: Vector2 = foot - Vector2(0, 17.0 * size)
	var flutter: float = sin(now / 170.0) * 1.6 * size
	_cv.draw_line(foot, top, Color(INK, alpha), 2.0)
	var pennant: PackedVector2Array = PackedVector2Array([top, top + Vector2(11.0 * size, 3.5 * size + flutter), top + Vector2(0, 8.0 * size)])
	_fill(pennant, Color(MUSTARD, alpha))
	_outline(pennant, Color(INK, alpha))
	_cv.draw_circle(top, 1.6 * size, Color(CHERRY, alpha))
	_cv.draw_circle(foot, 2.0 * size, Color(MUSTARD, alpha))


## The outline of each building as seen from here, in flat points: its walls,
## its roof with the eaves, and its porch.
func _plan_outlines() -> void:
	for building_id: String in _building_ids:
		var building: Dictionary = area.buildings[building_id]
		var rect: Rect2 = _building_rect(building)
		var h: float = _wall_height(building)
		var top: float = h + _roof_rise(building)
		var points: PackedVector2Array = _block(rect, 0.0, h)
		if _is_store(building) or is_garage(building):
			points.append_array(_block(rect, h, top))
		else:
			points.append_array(_block(rect.grow(1.5 * FOOT), h - 0.6 * FOOT, h - 0.6 * FOOT))
			var c: Vector2 = rect.get_center()
			var half: Vector2 = Vector2(rect.size.x / 2.0 + 1.5 * FOOT, 0) if rect.size.x > rect.size.y else Vector2(0, rect.size.y / 2.0 + 1.5 * FOOT)
			points.append(_flat(c - half) - Vector2(0, top))
			points.append(_flat(c + half) - Vector2(0, top))
		var outline: PackedVector2Array = Geometry2D.convex_hull(points)
		outline.remove_at(outline.size() - 1)  # the hull repeats its first point
		var porch: Rect2 = _porch_rect(building_id)
		if porch.has_area():
			_porches[building_id] = porch
			var with_porch: Array[PackedVector2Array] = Geometry2D.merge_polygons(outline, Geometry2D.convex_hull(_block(porch, 0.0, 9.5 * FOOT)))
			if with_porch.size() == 1:
				outline = with_porch[0]
		_outlines[building_id] = outline
		_depths[building_id] = _flat(rect.get_center()).y


## The corners of a box standing on the ground, from one height to another.
func _block(rect: Rect2, low: float, high: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		points.append(_flat(corner) - Vector2(0, low))
		points.append(_flat(corner) - Vector2(0, high))
	return points


## The ground a building's porch covers, if it has one.
func _porch_rect(building_id: String) -> Rect2:
	var style: Dictionary = _styles.get(building_id, {})
	if not bool(style.get("porch", false)):
		return Rect2()
	var rect: Rect2 = _building_rect(area.buildings[building_id])
	var out: Vector2 = style["out"]
	return Rect2(rect.end.x if out.x > 0.5 else (rect.position.x - PORCH_DEPTH if out.x < -0.5 else rect.position.x),
			rect.end.y if out.y > 0.5 else (rect.position.y - PORCH_DEPTH if out.y < -0.5 else rect.position.y),
			PORCH_DEPTH if absf(out.x) > 0.5 else rect.size.x, PORCH_DEPTH if absf(out.y) > 0.5 else rect.size.y)


func _refresh_world() -> void:
	if Engine.get_process_frames() <= _reindex_until:
		_set_draw_indices()
	var minute: int = simulation.clock.minute_of_day
	# The light is taken in steps, so that a slowly changing sky does not
	# redraw everything every frame.
	var light: Array = [snappedf(_ambient.r, LIGHT_STEP), snappedf(_ambient.g, LIGHT_STEP), snappedf(_ambient.b, LIGHT_STEP), snappedf(_night, 0.1), _spring, _blackout, snappedf(_autumn, 0.2), _bare, snappedf(_cover, 0.1), snappedi(_depth, 15), snappedf(_wet, 0.2), _snowing > 0]
	if light != _light_now:
		# A sudden change (a saved game loaded, time skipped) is not spread out.
		_all_at_once = _light_now.is_empty() or absf(float(light[2]) - float(_light_now[2])) > LIGHT_STEP * 4.0
		_light_now = light
		_behind = true
	# While the zoom is changing everything is only scaled; once it settles
	# it is drawn again at its new size.
	if _bake_scale <= 0.0 or (_zoom == _zoom_target and _bake_scale != _scale):
		_bake_scale = _scale
		_figure_baked = _figure_height
		_behind = true
	_refresh(_layers[PAINT_GROUND], [_light_now], _bake_scale)
	@warning_ignore("integer_division")
	_refresh(_layers[PAINT_SHADOWS], [minute / 10, snappedf(_night, 0.05), snappedf(_grey, 0.1)], _bake_scale)
	_refresh(_layers[PAINT_SOFT], [_light_now], _bake_scale)
	_redraw(_layers[PAINT_UNDER], [], _scale)
	_redraw(_layers[PAINT_SMOKE], [], _scale)

	var camera: Vector3 = Vector3(_offset.x, _offset.y, _scale)
	if camera != _swept or _behind:
		_swept = camera
		_sweep_statics()
		_all_at_once = false
	# What changes by itself on a house: a door, a lit window, a shop sign.
	for index: int in _visible_statics:
		var kind: int = _statics[index][2]
		var layer: Layer = _static_layers[index]
		if kind == KIND_CLOTHESLINE:
			layer.queue_redraw()  # the washing sways
		elif kind == KIND_BUILDING and layer.key.size() > 1:
			var state: Array = _building_state(_statics[index][3])
			if state != layer.key[1]:
				_redraw(layer, [layer.key[0], state], _bake_scale)
		if _drift_layers.has(index):
			var drifting: bool = (_night > 0.25) if kind == KIND_LAMP else ((_spring or (_autumn > 0.3 and not _bare)) and _night < 0.5)
			_show(_drift_layers[index], drifting)
			if drifting:
				_redraw(_drift_layers[index], [], _scale)


## The cat and the dog, slipped in where they belong among the still things.
func _update_animals() -> void:
	var party: Dictionary = StreetEvents.now(simulation)
	if not party.is_empty():
		var front: Array = StreetEvents.middle(simulation)
		var middle: Vector2 = _shown(front[0], front[1])
		party = {"at": Vector3(middle.x, middle.y, 0.0)}
	var incident: Dictionary = _incident_shown()
	if not incident.is_empty():
		var spot: Vector2 = _shown(incident["x"], incident["y"])
		incident = {"at": Vector3(spot.x, spot.y, 0.0)}
	for animal: Array in [[_cat_layer, _cat_now], [_dog_layer, _dog_now], [_party_layer, party], [_incident_layer, incident]]:
		var layer: Layer = animal[0]
		var now: Dictionary = animal[1]
		var at: Vector2 = Vector2.INF
		if not now.is_empty():
			var where: Vector3 = now["at"]
			at = _flat(Vector2(where.x, where.y))
		if at == Vector2.INF or not Rect2(Vector2.ZERO, Look.screen).grow(60.0).has_point(at * _scale + _offset):
			_show(layer, false)
			continue
		_show(layer, true)
		_set_draw_index(layer, _static_slot(_static_depths.bsearch(at.y, false)) + 31)
		_redraw(layer, [], _scale)


## The scenery whose turn it is to be redrawn next.
var _sweep_next: int = 0


## Goes through the things that stand still: those on the screen are drawn if
## they never were, and a few a frame of those that are out of date, or are
## about to come into view.
func _sweep_statics() -> void:
	var view: Rect2 = Rect2(-_offset / _scale, Look.screen / _scale)
	var ahead: Rect2 = view.grow(DRAW_AHEAD / _scale)
	_visible_statics.clear()
	_behind = false
	var now: Array[int] = []    # nothing drawn yet, and in sight
	var stale: Array[int] = []  # in sight, in an earlier light
	var coming: Array[int] = [] # just out of sight
	for index: int in _statics.size():
		var rect: Rect2 = _static_rects[index]
		if not ahead.intersects(rect):
			if _drift_layers.has(index):
				_show(_drift_layers[index], false)
			continue
		var layer: Layer = _static_layers[index]
		var on_screen: bool = view.intersects(rect)
		if on_screen:
			_visible_statics.append(index)
		elif _drift_layers.has(index):
			_show(_drift_layers[index], false)
		if layer.shown and layer.baked == _bake_scale and is_same(layer.key[0], _light_now):
			continue
		if on_screen and (not layer.shown or _all_at_once):
			now.append(index)
		elif on_screen:
			stale.append(index)
		else:
			coming.append(index)
	for index: int in now:
		_redraw_static(index)
	# The rest take turns, from where the last frame left off: while the light
	# keeps changing, starting over each time would leave the last ones dark.
	var left: int = REDRAWS_A_FRAME - now.size()
	for waiting: Array[int] in [stale, coming]:
		var start: int = maxi(waiting.bsearch(_sweep_next), 0)
		for turn: int in waiting.size():
			if left <= 0:
				_behind = true
				return
			var index: int = waiting[(start + turn) % waiting.size()]
			_redraw_static(index)
			_sweep_next = index + 1
			left -= 1


func _redraw_static(index: int) -> void:
	var layer: Layer = _static_layers[index]
	layer.shown = true
	_show(layer, true)
	var key: Array = [_light_now]
	if int(_statics[index][2]) == KIND_BUILDING:
		key.append(_building_state(_statics[index][3]))
	_redraw(layer, key, _bake_scale)


## What a house's picture depends on besides the light: lit windows (which
## flicker now and then, each house at its own moment), the door, the sign.
func _building_state(id: String) -> Array:
	var lit: bool = _night > 0.2 and not _blackout and _anyone_awake(id)
	var flicker: int = -1
	if lit:
		@warning_ignore("integer_division")
		flicker = (Time.get_ticks_msec() + _id_hash(id) % FLICKER_STEP_MS) / FLICKER_STEP_MS
	var open: bool = _is_store(area.buildings[id]) and area.is_open(id, simulation.clock.weekday(), simulation.clock.minute_of_day)
	return [flicker, _door_open(id), open, simulation.state.things.get("owned", {}).size() if id == _player_home() else 0]


## Draws one layer. Every layer's drawing comes through here.
func _paint(canvas: CanvasItem, what: int, index: int) -> void:
	if simulation == null:
		return
	_cv = canvas
	var layer: Layer = canvas
	if layer.baked <= 0.0:
		_paint_layer(what, index)
		return
	var scale_before: float = _scale
	var offset_before: Vector2 = _offset
	var zoom_before: float = _zoom
	_clip = Rect2(-_offset / _scale * layer.baked, Look.screen / _scale * layer.baked)
	_scale = layer.baked
	_offset = Vector2.ZERO
	_zoom = layer.baked / _base_scale
	_paint_layer(what, index)
	_scale = scale_before
	_offset = offset_before
	_zoom = zoom_before


func _paint_layer(what: int, index: int) -> void:
	match what:
		PAINT_GROUND:
			_paint_ground()
		PAINT_SHADOWS:
			_draw_shadows()
		PAINT_SOFT:
			_draw_lamp_pools()
			_draw_haze()
		PAINT_UNDER:
			_draw_cloud_shadows()
			_draw_glints()
			_draw_splashes()
			_draw_mist()
			_draw_order_path()
		PAINT_STATIC:
			_paint_static(_statics[index])
		PAINT_DRIFT:
			var entry: Array = _statics[index]
			if int(entry[2]) == KIND_LAMP:
				_draw_moths(entry[3])
			else:
				_draw_petals(entry[3])
		PAINT_CAT:
			if not _cat_now.is_empty():
				_draw_cat()
		PAINT_DOG:
			if not _dog_now.is_empty():
				_draw_dog()
		PAINT_SMOKE:
			_draw_smoke()
		PAINT_SKY:
			_draw_golden_light()
			_draw_vignette()
		PAINT_BIRDS:
			_draw_birds()
		PAINT_MARKS:
			_draw_hover_outline()
			_draw_destination()
			_draw_ripples()
			_draw_incident_mark()
			_draw_home_pill()
			_draw_conversation()
			_draw_labels()
			_draw_you()
			_draw_pointer()
		PAINT_PIN:
			_draw_pin()
		PAINT_PARTY:
			_draw_party()
		PAINT_INCIDENT:
			_draw_incident()
		PAINT_TOP:
			_draw_floats()
			_draw_minimap()
			_draw_toasts()
			_draw_hover_label()


func _paint_ground() -> void:
	_cv.draw_rect(Rect2(-60000, -60000, 120000, 120000), _tint(_grass(COLOR_GRASS)))
	_draw_tufts()
	for lot_id: String in area.lots:
		var lot: PackedVector2Array = _polygon(area.lots[lot_id]["boundary"])
		_fill(lot, _tint(_grass(COLOR_LAWN)))
	_draw_lawn_texture()
	_draw_streets()
	for drain: Dictionary in _drains:
		_draw_drain(drain)
	for drive: Array in _drives:
		_draw_strip(drive[0], drive[1], drive[2], _tint(COLOR_CONCRETE))
		_draw_strip(drive[0], drive[1], float(drive[2]) * 0.35, _tint(Color(COLOR_CONCRETE.darkened(0.08), 0.5)))
	var worn: Color = _tint(Color(0.52, 0.45, 0.32, 0.22))
	for walk: Array in _walks:
		# Grass worn thin beside the walk, where feet stray off it.
		_draw_strip(walk[0], walk[1], 5.6 * FOOT, worn)
		_ellipse(_iso((walk[1] as Vector2).x, (walk[1] as Vector2).y), 4.0 * FOOT * _scale * 1.4, 0.5, worn)
		_draw_strip(walk[0], walk[1], 3.5 * FOOT, _tint(COLOR_PATH))
		_draw_strip(walk[0], walk[1], 3.5 * FOOT * 0.18, _tint(Color(COLOR_PATH.lightened(0.12), 0.6)))
	_draw_street_names()


func _paint_static(entry: Array) -> void:
	match int(entry[2]):
		KIND_BUILDING:
			_draw_building(area.buildings[entry[3]])
		KIND_TREE:
			_draw_tree(entry[3])
		KIND_SHRUB:
			_draw_shrub(entry[3])
		KIND_LAMP:
			_draw_lamp(entry[3])
		KIND_CAR:
			_draw_car(entry[3])
		KIND_FENCE:
			_draw_fence(entry[3])
		KIND_FLOWERS:
			if not _bare:
				_draw_flowers(entry[3])
		KIND_MAILBOX:
			_draw_mailbox(entry[3])
		KIND_CLOTHESLINE:
			_draw_clothesline(entry[3])
		KIND_POLE:
			_draw_pole(entry[3])
		KIND_WIRE:
			_draw_wire(entry[3])
		KIND_HYDRANT:
			_draw_hydrant(entry[3])
		KIND_CAN:
			_draw_can(entry[3])
		KIND_BICYCLE:
			_draw_bicycle(entry[3])
		KIND_WAGON:
			_draw_wagon(entry[3])
		KIND_TULIPS:
			if _spring:
				_draw_tulips(entry[3])


func _polygon(points: Array, lift: float = 0.0) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for point: Array in points:
		result.append(_iso(point[0], point[1]) - Vector2(0, lift))
	return result


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	return closed


func _face(points: PackedVector2Array, fill: Color, edge: Color = Color(0, 0, 0, 0)) -> void:
	_fill(points, fill)
	if edge.a > 0.0:
		_outline(points, edge)


## A filled shape in one colour. Triangles and four-sided shapes (which must
## bulge outward everywhere, as walls, panes and roofs do) go to the renderer
## as they are, which is many times cheaper than handing it a polygon to cut up.
func _fill(points: PackedVector2Array, color: Color) -> void:
	if points.size() <= 4:
		_one_color[0] = color
		_cv.draw_primitive(points, _one_color, _no_uvs)
	else:
		_cv.draw_colored_polygon(points, color)


const _DOT: Array[Vector2] = [Vector2(1, 0), Vector2(0.809, 0.588), Vector2(0.309, 0.951), Vector2(-0.309, 0.951), Vector2(-0.809, 0.588),
		Vector2(-1, 0), Vector2(-0.809, -0.588), Vector2(-0.309, -0.951), Vector2(0.309, -0.951), Vector2(0.809, -0.588)]


## A small round dot. One too small to look round is drawn as a square,
## which costs the renderer far less than a circle.
func _dot(at: Vector2, radius: float, color: Color) -> void:
	var seen: float = radius * _sharpness
	if seen < 1.4:
		_cv.draw_rect(Rect2(at.x - radius, at.y - radius, radius * 2.0, radius * 2.0), color)
	elif seen < 7.0:
		var points: PackedVector2Array = PackedVector2Array()
		for corner: Vector2 in _DOT:
			points.append(at + corner * radius)
		_cv.draw_colored_polygon(points, color)
	else:
		_cv.draw_circle(at, radius, color)


## A thin smooth line around a shape.
func _outline(points: PackedVector2Array, color: Color) -> void:
	var count: int = points.size()
	for index: int in count:
		_cv.draw_line(points[index], points[(index + 1) % count], color, 1.0, true)


func _ellipse(centre: Vector2, radius: float, flat: float, color: Color) -> void:
	_cv.draw_set_transform(centre, 0.0, Vector2(1.0, flat))
	_cv.draw_circle(Vector2.ZERO, radius, color)
	_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A flat strip on the ground between two world points.
func _draw_strip(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	if a.distance_to(b) < 1.0:
		return
	var side: Vector2 = (b - a).normalized().orthogonal() * width / 2.0
	_fill(PackedVector2Array([
		_iso(a.x + side.x, a.y + side.y), _iso(b.x + side.x, b.y + side.y),
		_iso(b.x - side.x, b.y - side.y), _iso(a.x - side.x, a.y - side.y)]), color)


func _draw_tufts() -> void:
	# One batch of little strokes for the light tufts and one for the dark.
	var stroke: Vector2 = Vector2(0.6, -clampf(2.0 * _zoom, 1.5, 5.0))
	var lines: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	for tuft: Dictionary in _tufts:
		var at: Vector2 = _iso(tuft["x"], tuft["y"])
		var kind: int = int(not tuft["light"])
		lines[kind].append(at)
		lines[kind].append(at + stroke)
	for kind: int in 2:
		if lines[kind].size() >= 2:
			_cv.draw_multiline(lines[kind], _tint(_grass([COLOR_GRASS_LIGHT, COLOR_GRASS_DARK][kind], 0.8)), 1.0)


## All the streets, in three passes so that where two meet the roadway of
## each covers the other's sidewalk: sidewalks, then roadways, then the
## curbs, gutters and wheel tracks that were cut at the crossing.
func _draw_streets() -> void:
	var joint: Color = _tint(COLOR_SIDEWALK.darkened(0.12))
	for run: Dictionary in _runs:
		var a: Vector2 = run["a"]
		var b: Vector2 = run["b"]
		var along: Vector2 = run["along"]
		var across: Vector2 = run["across"]
		var half: float = run["half"]
		for side: float in [1.0, -1.0]:
			var middle: Vector2 = across * side * (half + SIDEWALK_WIDTH / 2.0)
			_draw_strip(a + middle, b + middle, SIDEWALK_WIDTH, _tint(_paved(COLOR_SIDEWALK)))
			# Joints in the sidewalk every five feet.
			var at: float = 0.0
			while at <= a.distance_to(b):
				var p: Vector2 = a + along * at + across * side * half
				var q: Vector2 = p + across * side * SIDEWALK_WIDTH
				_cv.draw_line(_iso(p.x, p.y), _iso(q.x, q.y), joint, 1.0)
				at += 5.0 * FOOT
	for run: Dictionary in _runs:
		_draw_strip(run["a"], run["b"], float(run["half"]) * 2.0, _tint(_paved(COLOR_ASPHALT)))
	# Worn, lighter wheel tracks and a darker gutter along each curb.
	# In snow the tracks are where the wheels have cleared it.
	var track: Color = _tint(Color(COLOR_ASPHALT.lightened(0.10).darkened(0.30 * _wet), 0.35 + 0.35 * _cover))
	for piece: Array in _tracks:
		_draw_strip(piece[0], piece[1], piece[2], track)
	var gutter: Color = _tint(Color(0.30, 0.30, 0.31, 0.45))
	for piece: Array in _gutters:
		_draw_strip(piece[0], piece[1], piece[2], gutter)
	var curb: Color = _tint(COLOR_CURB)
	var curb_width: float = clampf(1.5 * _zoom, 1.0, 3.0)
	for piece: Array in _curbs:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		_cv.draw_line(_iso(a.x, a.y), _iso(b.x, b.y), curb, curb_width)
	_draw_puddles()
	_draw_snowbanks()


## Something paved: dark when wet, whitened while snow is falling on it, and
## mostly cleared afterwards.
func _paved(color: Color) -> Color:
	return color.lerp(SNOW, (0.62 if _snowing > 0 else 0.28) * _cover).darkened(0.30 * _wet)


## What was cleared from street and sidewalk, heaped along the curbs: the
## deeper the snow, the higher.
func _draw_snowbanks() -> void:
	if _depth < 15:
		return
	var high: float = clampf(float(_depth) / 60.0, 0.35, 2.6) * FOOT
	var wide: float = high * 1.1 + 0.8 * FOOT
	var spots: Array[Vector3] = []
	for piece: Array in _curbs:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var steps: int = maxi(int(a.distance_to(b) / (wide * 0.62)), 1)
		for step: int in steps + 1:
			var spot: Vector2 = a.lerp(b, float(step) / float(steps))
			# Uneven, but always the same in the same place.
			spots.append(Vector3(spot.x, spot.y, 0.75 + 0.10 * float(absi(int(spot.x) * 13 + int(spot.y) * 7) % 6)))
	for spot: Vector3 in spots:
		_ellipse(_iso(spot.x, spot.y), wide * spot.z * _scale, 0.52, _tint(SNOW.darkened(0.17)))
	for spot: Vector3 in spots:
		_ellipse(_p3(spot.x, spot.y, high * 0.42 * spot.z), wide * 0.80 * spot.z * _scale, 0.52, _tint(SNOW))


func _plan_puddles() -> void:
	_puddles.clear()
	for run: Dictionary in _runs:
		var a: Vector2 = run["a"]
		var rng: RandomNumberGenerator = _rng_for("puddles:%d:%d" % [int(a.x), int(a.y)])
		var at: float = 12.0 * FOOT
		while at < a.distance_to(run["b"]):
			var side: float = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.35, 0.80) * float(run["half"])
			_puddles.append([a + (run["along"] as Vector2) * at + (run["across"] as Vector2) * side, rng.randf_range(2.2, 4.6) * FOOT])
			at += rng.randf_range(16.0, 44.0) * FOOT


## Puddles in the street, with a little of the sky in them.
func _draw_puddles() -> void:
	if _wet < 0.35:
		return
	var sky: Color = Color(0.80, 0.86, 0.92).lerp(Color(0.56, 0.63, 0.72), _grey)
	for puddle: Array in _puddles:
		var spot: Vector2 = puddle[0]
		var size: float = float(puddle[1]) * clampf(_wet * 1.2, 0.4, 1.0) * _scale
		var at: Vector2 = _iso(spot.x, spot.y)
		_ellipse(at, size, 0.46, _tint(Color(sky.darkened(0.25), 0.55)))
		_ellipse(at - Vector2(size * 0.14, size * 0.06), size * 0.66, 0.42, _tint(Color(sky, 0.55)))


## Rings where drops fall in the puddles.
func _draw_splashes() -> void:
	if _raining == 0 or _wet < 0.35:
		return
	var now: int = Time.get_ticks_msec()
	for index: int in _puddles.size():
		var spot: Vector2 = _puddles[index][0]
		if not _clip.has_point(_iso(spot.x, spot.y)):
			continue
		var reach: float = float(_puddles[index][1]) * 0.55
		for drop: int in _raining + 1:
			var beat: int = now + index * 311 + drop * 457
			var age: float = float(beat % 900) / 900.0
			@warning_ignore("integer_division")
			var key: int = absi((beat / 900) * 7919 + index * 131 + drop * 53)
			@warning_ignore("integer_division")
			var at: Vector2 = _iso(spot.x + (float(key % 21) / 10.0 - 1.0) * reach, spot.y + (float(key / 21 % 21) / 10.0 - 1.0) * reach)
			_cv.draw_set_transform(at, 0.0, Vector2(1.0, 0.48))
			_cv.draw_arc(Vector2.ZERO, (0.2 + 0.9 * age) * FOOT * _scale, 0.0, TAU, 14, Color(0.94, 0.97, 1.0, 0.55 * (1.0 - age)), 1.0, true)
	_cv.draw_set_transform(Vector2.ZERO)


func _draw_street_names() -> void:
	var named: Dictionary = {}
	for run: Dictionary in _runs:
		var a: Vector2 = _iso((run["a"] as Vector2).x, (run["a"] as Vector2).y)
		var b: Vector2 = _iso((run["b"] as Vector2).x, (run["b"] as Vector2).y)
		if named.has(run["street_id"]) or a.distance_to(b) < 1.0:
			continue
		named[run["street_id"]] = true
		if b.x < a.x:
			var swap: Vector2 = a
			a = b
			b = swap
		var size: int = clampi(int(14.0 * sqrt(_zoom)), 12, 28)
		var text: String = (area.streets[run["street_id"]]["name"] as String).to_upper()
		_cv.draw_set_transform(a.lerp(b, 0.42), (b - a).angle(), Vector2.ONE)
		_cv.draw_string(_font, Vector2(-_text_size(text, size).x / 2.0, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _tint(Color(0.92, 0.90, 0.82, 0.55)))
		_cv.draw_set_transform(Vector2.ZERO)


## The shadows of what stands still, drawn again as the sun moves. All are
## one colour, so their order does not matter.
func _draw_shadows() -> void:
	var strength: float = 0.20 * (1.0 - _night) * (1.0 - 0.7 * _grey)
	if strength <= 0.01:
		return
	var shade: Color = Color(0.10, 0.12, 0.08, strength)
	var lean: Vector2 = _shadow_lean()
	for building_id: String in _building_ids:
		var building: Dictionary = area.buildings[building_id]
		var reach: Vector2 = lean * (_wall_height(building) + _roof_rise(building) * 0.5)
		var points: PackedVector2Array = PackedVector2Array()
		for point: Array in building["footprint"]:
			points.append(_iso(float(point[0]), float(point[1])))
			points.append(_iso(float(point[0]) + reach.x, float(point[1]) + reach.y))
		var hull: PackedVector2Array = Geometry2D.convex_hull(points)
		if hull.size() >= 3:
			_fill(hull, shade)
	for tree: Dictionary in _trees:
		var reach: Vector2 = lean * float(tree["size"]) * 1.6
		var at: Vector2 = _iso(float(tree["x"]) + reach.x, float(tree["y"]) + reach.y)
		_ellipse(at, float(tree["size"]) * _scale * 1.0, 0.5, shade)


func _draw_lamp_pools() -> void:
	if _night < 0.25 or _blackout:
		return
	var strength: float = (_night - 0.25) / 0.75
	for lamp: Dictionary in _lamps:
		var at: Vector2 = _iso(lamp["x"], lamp["y"])
		for ring: int in 4:
			_ellipse(at, (16.0 - 3.0 * ring) * FOOT * _scale, 0.5, Color(1.0, 0.85, 0.50, 0.07 * strength))


# --- Buildings ---------------------------------------------------------------

func _wall_height(building: Dictionary) -> float:
	return wall_height_inches(building)


## How the exterior facts of a building record are drawn, shared with the
## building page's sketch. Heights in inches: a story is 10 ft; a half story
## (1½, as printed) adds a low knee wall under a steeper roof; a garage is one
## low story.
static func wall_height_inches(building: Dictionary) -> float:
	if is_garage(building):
		return GARAGE_WALL_INCHES
	var wall: float = float(maxi(1, int(building["stories"]))) * STORY_HEIGHT_INCHES
	if building.get("half_story", false) == true:
		wall += HALF_STORY_KNEE_INCHES
	return wall


static func is_garage(building: Dictionary) -> bool:
	return str(building.get("building_type", "")) == "garage"


## A porch is drawn where the record maps one (a dashed outline, read as a
## porch: a hypothesis, D-066) and, on a stand-in street, on its two-family
## houses as before.
static func has_porch(building: Dictionary) -> bool:
	return not (building.get("porches", []) as Array).is_empty() or str(building.get("building_type", "")) == "two-family"


## Whether the record says frame construction (clapboard is drawn).
static func is_frame(building: Dictionary) -> bool:
	return str(building.get("construction", "")) == "frame"


## A store's wall: brick unless the record says frame, when it is painted
## clapboard in a colour chosen from its ID, like the houses.
static func store_wall(building: Dictionary) -> Color:
	if is_frame(building):
		return SIDING[absi(str(building["id"]).hash()) % SIDING.size()]
	return STORE_BRICK


## A garage's wall, from the construction the record gives: concrete block,
## metal-clad frame or iron, or frame.
static func garage_wall(building: Dictionary) -> Color:
	match str(building.get("construction", "")):
		"concrete block":
			return Color(0.72, 0.71, 0.67)
		"metal-clad frame or iron":
			return Color(0.56, 0.58, 0.60)
	return SIDING[absi((str(building["id"]) + "garage").hash()) % SIDING.size()]


func _is_store(building: Dictionary) -> bool:
	return area.is_institution(building["id"])


func _roof_rise(building: Dictionary) -> float:
	if _is_store(building):
		return 2.0 * FOOT
	if is_garage(building):
		return 1.0 * FOOT
	var rect: Rect2 = _building_rect(building)
	# A half story sits under a steeper roof.
	return minf(rect.size.x, rect.size.y) * (0.6 if building.get("half_story", false) == true else 0.38)


func _player_home() -> String:
	var household_id: String = simulation.state.player_household_id()
	if household_id == "":
		return ""
	return simulation.state.households[household_id]["home_id"]


## The size of a line of text in the map's font, measured once.
func _text_size(text: String, size: int) -> Vector2:
	var key: String = "%d|%s" % [size, text]
	var found: Variant = _text_widths.get(key)
	if found != null:
		return found
	if _text_widths.size() > 2000:
		_text_widths.clear()
	var measured: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	_text_widths[key] = measured
	return measured


func _anyone_awake(building_id: String) -> bool:
	var counts: Array = _inside.get(building_id, [0, 0])
	return int(counts[0]) > int(counts[1])


func _draw_building(building: Dictionary) -> void:
	var id: String = building["id"]
	var rect: Rect2 = _building_rect(building)
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	var h: float = _wall_height(building)
	if is_garage(building):
		_draw_garage(building, rect, h)
		return
	var store: bool = _is_store(building)
	var siding: Color = store_wall(building) if store else _pick(SIDING, id)
	var roof: Color = Color(0.40, 0.38, 0.36) if store else _pick(ROOFS, id + "roof")
	var edge: Color = _tint(COLOR_OUTLINE.lerp(siding, 0.35))
	var lit: bool = _night > 0.2 and not _blackout and _anyone_awake(id)
	var style: Dictionary = _styles.get(id, {})
	var porch: bool = style.get("porch", false)
	var door_seen: bool = _faces_viewer(style.get("out", Vector2(0, 1)))
	# A porch on a wall the viewer cannot see stands behind the house.
	if porch and not door_seen:
		_draw_porch(building, style, roof)

	# Walls that face the viewer: south (y0) and east (x1).
	var south: PackedVector2Array = PackedVector2Array([_p3(x0, y0, 0), _p3(x1, y0, 0), _p3(x1, y0, h), _p3(x0, y0, h)])
	var east: PackedVector2Array = PackedVector2Array([_p3(x1, y0, 0), _p3(x1, y1, 0), _p3(x1, y1, h), _p3(x1, y0, h)])
	_face(south, _tint(siding), edge)
	_face(east, _tint(siding.darkened(0.16)), edge)
	if not store or is_frame(building):
		_draw_clapboard(Vector2(x0, y0), Vector2(x1, y0), h, _tint(siding.darkened(0.10)))
		_draw_clapboard(Vector2(x1, y0), Vector2(x1, y1), h, _tint(siding.darkened(0.24)))
		# Corner boards.
		var corner: float = maxf(1.0, 0.5 * FOOT * _scale)
		_cv.draw_line(_p3(x1, y0, 0), _p3(x1, y0, h), _tint(COLOR_TRIM), corner)
		_cv.draw_line(_p3(x0, y0, 0), _p3(x0, y0, h), _tint(COLOR_TRIM), corner)
	_draw_foundation(Vector2(x0, y0), Vector2(x1, y0), store)
	_draw_foundation(Vector2(x1, y0), Vector2(x1, y1), store)
	_draw_wall_openings(building, Vector2(x0, y0), Vector2(x1, y0), lit, store)
	_draw_wall_openings(building, Vector2(x1, y0), Vector2(x1, y1), lit, store)

	if store:
		_draw_awning(building, style)
		var top: PackedVector2Array = PackedVector2Array([_p3(x0, y0, h), _p3(x1, y0, h), _p3(x1, y1, h), _p3(x0, y1, h)])
		_face(top, _tint(roof), edge)
		var lip: float = _roof_rise(building)
		_face(PackedVector2Array([_p3(x0, y0, h), _p3(x1, y0, h), _p3(x1, y0, h + lip), _p3(x0, y0, h + lip)]), _tint(siding.darkened(0.05)), edge)
		_face(PackedVector2Array([_p3(x1, y0, h), _p3(x1, y1, h), _p3(x1, y1, h + lip), _p3(x1, y0, h + lip)]), _tint(siding.darkened(0.2)), edge)
		# A coping of light stone along the top of the parapet.
		_cv.draw_polyline(PackedVector2Array([_p3(x0, y0, h + lip), _p3(x1, y0, h + lip), _p3(x1, y1, h + lip)]), _tint(Color(0.90, 0.86, 0.78)), maxf(1.5, 0.4 * FOOT * _scale))
		_draw_store_sign(building, h + lip)
	else:
		if porch and door_seen:
			_draw_porch(building, style, roof)
		elif door_seen:
			_draw_stoop(building, style)
		if style.get("bay", false):
			_draw_bay(id, style, siding, roof, lit)
		_draw_gable_roof(building, rect, h, siding, roof, edge)
		if door_seen and id == _player_home():
			_draw_things_out_front(building, style, porch)


## What the household has bought for the front of the house.
func _draw_things_out_front(building: Dictionary, style: Dictionary, porch: bool) -> void:
	var owned: Dictionary = simulation.state.things.get("owned", {})
	if owned.is_empty():
		return
	var wall: Array = _door_wall(building, style)
	var out: Vector2 = style["out"]
	var a: Vector2 = wall[0]
	var b: Vector2 = wall[1]
	var along: Vector2 = (b - a).normalized()
	var reach: Vector2 = out * ((PORCH_DEPTH if porch else 0.0) + 2.4 * FOOT)
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	var month: int = int(SimDate.from_day_index(simulation.clock.day_index)["month"])
	if owned.has("thing_garden"):
		for side: Array in [[a + along * 1.0 * FOOT, door - along * 4.0 * FOOT], [door + along * 4.0 * FOOT, b - along * 1.0 * FOOT]]:
			var from: Vector2 = side[0] + reach
			var to: Vector2 = side[1] + reach
			if (to - from).dot(along) < 2.0 * FOOT:
				continue
			_draw_strip(from, to, 2.4 * FOOT, _tint(Color(0.36, 0.27, 0.20)))
			var row: Dictionary = {"x": from.x, "y": from.y, "dots": []}
			var count: int = int(from.distance_to(to) / (0.9 * FOOT))
			for index: int in count + 1:
				var spot: Vector2 = along * float(index) * 0.9 * FOOT + out * (0.5 if index % 2 == 0 else -0.5) * FOOT
				row["dots"].append([spot.x, spot.y, FLOWER_COLORS[index * 7 % FLOWER_COLORS.size()]])
			if month >= 4 and month <= 10:
				_draw_flowers(row)
	if owned.has("thing_swing") and porch:
		var middle: Vector2 = b - along * 4.0 * FOOT + out * PORCH_DEPTH * 0.55
		var half: Vector2 = along * 2.0 * FOOT
		var chain: Color = _tint(Color(0.35, 0.33, 0.30))
		for end: Vector2 in [middle - half, middle + half]:
			_cv.draw_line(_pv(end, 3.2 * FOOT), _pv(end, 6.8 * FOOT), chain, 1.0)
		var wood: Color = Color(0.93, 0.90, 0.82)
		_draw_prism([middle - half, middle + half, middle + half + out * 1.4 * FOOT, middle - half + out * 1.4 * FOOT], 3.0 * FOOT, 3.3 * FOOT, wood, wood)
		_face(PackedVector2Array([_pv(middle - half, 3.3 * FOOT), _pv(middle + half, 3.3 * FOOT), _pv(middle + half, 4.9 * FOOT), _pv(middle - half, 4.9 * FOOT)]), _tint(wood.darkened(0.08)), _tint(COLOR_OUTLINE))
	if owned.has("thing_bicycle"):
		_draw_bicycle({"x": (door + along * 5.4 * FOOT + reach + out * 2.0 * FOOT).x, "y": (door + along * 5.4 * FOOT + reach + out * 2.0 * FOOT).y, "along": along, "lean": -out, "paint": Color(0.72, 0.20, 0.18)})


## An outbuilding: one low story under a flat roof with a slight lip, in
## the colour of its mapped construction, and a wide door on the wall toward
## the street when that wall faces the viewer. No windows, no chimney.
func _draw_garage(building: Dictionary, rect: Rect2, h: float) -> void:
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	var wall: Color = garage_wall(building)
	var edge: Color = _tint(COLOR_OUTLINE.lerp(wall, 0.35))
	var south: PackedVector2Array = PackedVector2Array([_p3(x0, y0, 0), _p3(x1, y0, 0), _p3(x1, y0, h), _p3(x0, y0, h)])
	var east: PackedVector2Array = PackedVector2Array([_p3(x1, y0, 0), _p3(x1, y1, 0), _p3(x1, y1, h), _p3(x1, y0, h)])
	_face(south, _tint(wall), edge)
	_face(east, _tint(wall.darkened(0.16)), edge)
	if is_frame(building):
		_draw_clapboard(Vector2(x0, y0), Vector2(x1, y0), h, _tint(wall.darkened(0.10)))
		_draw_clapboard(Vector2(x1, y0), Vector2(x1, y1), h, _tint(wall.darkened(0.24)))
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	for side: Array in [[Vector2(x0, y0), Vector2(x1, y0)], [Vector2(x1, y0), Vector2(x1, y1)]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		if Geometry2D.get_closest_point_to_segment(door, a, b).distance_to(door) > 1.0:
			continue
		var along: Vector2 = (b - a).normalized()
		var half: float = minf(a.distance_to(b) / 2.0 - 1.0 * FOOT, 4.5 * FOOT)
		var p: Vector2 = door - along * half
		var q: Vector2 = door + along * half
		var leaf: PackedVector2Array = PackedVector2Array([_p3(p.x, p.y, 0), _p3(q.x, q.y, 0), _p3(q.x, q.y, 7.0 * FOOT), _p3(p.x, p.y, 7.0 * FOOT)])
		_fill(leaf, _tint(COLOR_TRIM.darkened(0.12)))
		if _scale * FOOT >= 1.2:
			var panel: float = 1.4 * FOOT
			while panel < 7.0 * FOOT:
				_cv.draw_line(_p3(p.x, p.y, panel), _p3(q.x, q.y, panel), _tint(Color(0.55, 0.52, 0.48)), 1.0)
				panel += 1.4 * FOOT
		_outline(leaf, edge)
	var lip: float = _roof_rise(building)
	var top: PackedVector2Array = PackedVector2Array([_p3(x0, y0, h + lip), _p3(x1, y0, h + lip), _p3(x1, y1, h + lip), _p3(x0, y1, h + lip)])
	_face(PackedVector2Array([_p3(x0, y0, h), _p3(x1, y0, h), _p3(x1, y0, h + lip), _p3(x0, y0, h + lip)]), _tint(wall.darkened(0.3)), edge)
	_face(PackedVector2Array([_p3(x1, y0, h), _p3(x1, y1, h), _p3(x1, y1, h + lip), _p3(x1, y0, h + lip)]), _tint(wall.darkened(0.38)), edge)
	_face(top, _tint(_roofed(Color(0.36, 0.35, 0.34))), edge)

func _draw_clapboard(a: Vector2, b: Vector2, h: float, color: Color) -> void:
	if _scale * 2.0 * FOOT < 3.0:
		return
	var z: float = 1.5 * FOOT
	while z < h:
		_cv.draw_line(_p3(a.x, a.y, z), _p3(b.x, b.y, z), color, 1.0)
		z += 1.5 * FOOT


## Windows and, where the door is on this wall, the door.
func _draw_wall_openings(building: Dictionary, a: Vector2, b: Vector2, lit: bool, store: bool) -> void:
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	var on_wall: bool = Geometry2D.get_closest_point_to_segment(door, a, b).distance_to(door) < 1.0
	var length: float = a.distance_to(b)
	var along: Vector2 = (b - a) / length
	var count: int = maxi(1, int(length / (11.0 * FOOT)))
	var style: Dictionary = _styles.get(building["id"], {})
	var glass: Color = _window_glass(building["id"], lit)
	var frame: Color = _tint(COLOR_TRIM)
	var skip_u: float = -1.0
	if style.get("bay", false) and (style["bay_wall"][0] as Vector2).is_equal_approx(a) and (style["bay_wall"][1] as Vector2).is_equal_approx(b):
		skip_u = style["bay_u"]
	var shutter: Color = _tint(_wall_shade(style.get("shutter", SHUTTERS[0]), along.orthogonal()))
	var detailed: bool = _scale * FOOT >= 1.6
	for story: int in int(building["stories"]):
		var base: float = float(story) * STORY_HEIGHT_INCHES
		for index: int in count:
			var u: float = (float(index) + 0.5) / float(count) * length
			if story == 0 and on_wall and absf(u - a.distance_to(door)) < 5.0 * FOOT:
				continue
			if story == 0 and skip_u >= 0.0 and absf(u - skip_u) < FOOT:
				continue
			var half: float = (3.5 if store and story == 0 else 1.6) * FOOT
			var low: float = base + (2.0 if store and story == 0 else 3.2) * FOOT
			var high: float = base + 7.0 * FOOT
			var p: Vector2 = a + along * (u - half)
			var q: Vector2 = a + along * (u + half)
			if not store:
				for side: Array in [[p - along * 0.95 * FOOT, p - along * 0.15 * FOOT], [q + along * 0.15 * FOOT, q + along * 0.95 * FOOT]]:
					var s0: Vector2 = side[0]
					var s1: Vector2 = side[1]
					_fill(PackedVector2Array([_p3(s0.x, s0.y, low - 0.2 * FOOT), _p3(s1.x, s1.y, low - 0.2 * FOOT),
							_p3(s1.x, s1.y, high + 0.2 * FOOT), _p3(s0.x, s0.y, high + 0.2 * FOOT)]), shutter)
			var pane: PackedVector2Array = PackedVector2Array([_p3(p.x, p.y, low), _p3(q.x, q.y, low), _p3(q.x, q.y, high), _p3(p.x, p.y, high)])
			_fill(pane, glass)
			if not lit and detailed:
				# A pale streak of reflected sky.
				_cv.draw_line(_p3(p.x, p.y, low + (high - low) * 0.35).lerp(_p3(q.x, q.y, low), 0.1),
						_p3(p.x, p.y, high).lerp(_p3(q.x, q.y, high), 0.55), Color(1, 1, 1, 0.22 * (1.0 - _night)), 1.0)
			if not store and detailed:
				_draw_curtains(p, q, low, high, style, lit)
			if store and story == 0 and detailed:
				_draw_shop_window(p, q, low, high)
			_outline(pane, frame)
			var mid: Vector2 = (p + q) / 2.0
			_cv.draw_line(_p3(mid.x, mid.y, low), _p3(mid.x, mid.y, high), frame, 1.0)
			# Sill.
			_cv.draw_line(_p3(p.x, p.y, low) - along.orthogonal() * 0.0, _p3(q.x, q.y, low), frame, maxf(1.0, 0.3 * FOOT * _scale))
			if lit:
				var centre: Vector2 = (pane[0] + pane[2]) / 2.0
				_cv.draw_circle(centre, 6.0 * _zoom, Color(1.0, 0.85, 0.45, 0.12))
	if on_wall:
		var at: float = a.distance_to(door)
		var p: Vector2 = a + along * (at - 1.8 * FOOT)
		var q: Vector2 = a + along * (at + 1.8 * FOOT)
		var color: Color = _tint(_pick(DOORS, building["id"] + "door"))
		var leaf: PackedVector2Array = PackedVector2Array([_p3(p.x, p.y, 0), _p3(q.x, q.y, 0), _p3(q.x, q.y, 7.0 * FOOT), _p3(p.x, p.y, 7.0 * FOOT)])
		var open: float = _door_open(building["id"])
		if open > 0.0:
			# Someone is going in or out: a dark doorway (warm if the lights
			# are on) and the door swung out on its hinges, seen edge-on.
			_fill(leaf, Color(0.62, 0.45, 0.22) if lit else _tint(Color(0.13, 0.10, 0.09)))
			_outline(leaf, frame)
			var angle: float = open * 1.4
			var tip: Vector2 = p + (along * cos(angle) + along.orthogonal() * sin(angle)) * 3.6 * FOOT
			var swung: PackedVector2Array = PackedVector2Array([_p3(p.x, p.y, 0), _p3(tip.x, tip.y, 0), _p3(tip.x, tip.y, 7.0 * FOOT), _p3(p.x, p.y, 7.0 * FOOT)])
			_fill(swung, color.darkened(0.12))
			_outline(swung, frame)
		else:
			_fill(leaf, color)
			_outline(leaf, frame)
		if open <= 0.0 and _scale * FOOT >= 1.6:
			# A small window in the door and a brass knob.
			var w0: Vector2 = p.lerp(q, 0.28)
			var w1: Vector2 = p.lerp(q, 0.72)
			_fill(PackedVector2Array([_p3(w0.x, w0.y, 4.6 * FOOT), _p3(w1.x, w1.y, 4.6 * FOOT),
					_p3(w1.x, w1.y, 6.2 * FOOT), _p3(w0.x, w0.y, 6.2 * FOOT)]), glass)
			var knob: Vector2 = p.lerp(q, 0.82)
			_cv.draw_circle(_p3(knob.x, knob.y, 3.4 * FOOT), maxf(1.0, 0.22 * FOOT * _scale), _tint(Color(0.85, 0.70, 0.30)))
		if not store and not bool(style.get("porch", false)):
			# A little roof over the step, standing out from the wall.
			var out: Vector2 = along.orthogonal() * 1.9 * FOOT
			var hp: Vector2 = p - along * 0.8 * FOOT
			var hq: Vector2 = q + along * 0.8 * FOOT
			var hood: PackedVector2Array = PackedVector2Array([
				_p3(hp.x, hp.y, 9.2 * FOOT), _p3(hq.x, hq.y, 9.2 * FOOT),
				_p3(hq.x + out.x, hq.y + out.y, 8.3 * FOOT), _p3(hp.x + out.x, hp.y + out.y, 8.3 * FOOT)])
			_fill(hood, _tint(_pick(ROOFS, building["id"] + "roof").lightened(0.1)))
			_cv.draw_line(hood[3], hood[2], frame, maxf(1.0, 0.3 * FOOT * _scale))
			for end: Vector2 in [hp, hq]:
				_cv.draw_line(_p3(end.x + out.x, end.y + out.y, 8.3 * FOOT), _p3(end.x, end.y, 7.4 * FOOT), frame, 1.0)
		if lit:
			# A porch light by the door while someone is up after dark.
			var strength: float = clampf((_night - 0.2) / 0.5, 0.0, 1.0)
			var bulb: Vector2 = _p3(door.x, door.y, 7.6 * FOOT) + (_p3(q.x, q.y, 0) - _p3(p.x, p.y, 0)) * 0.75
			_ellipse(_iso(door.x, door.y), 7.0 * FOOT * _scale, 0.5, Color(1.0, 0.82, 0.45, 0.14 * strength))
			for ring: int in 3:
				_cv.draw_circle(bulb, (7.0 - 2.0 * ring) * sqrt(_zoom), Color(1.0, 0.85, 0.45, 0.13 * strength))
			_cv.draw_circle(bulb, maxf(1.3, 0.9 * sqrt(_zoom)), Color(1.0, 0.95, 0.70, strength))


## A gabled roof, ridge along the longer side. Returns the roof faces drawn.
func _draw_gable_roof(building: Dictionary, rect: Rect2, h: float, siding: Color, roof: Color, edge: Color) -> void:
	var o: float = 1.5 * FOOT
	var rise: float = _roof_rise(building)
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	var roof_edge: Color = _tint(roof.darkened(0.35))
	if rect.size.y >= rect.size.x:
		var xm: float = (x0 + x1) / 2.0
		var gable: PackedVector2Array = PackedVector2Array([_p3(x0, y0, h), _p3(x1, y0, h), _p3(xm, y0, h + rise)])
		_face(gable, _tint(siding), edge)
		_draw_gable_window(Vector2(x0, y0), Vector2(x1, y0), h, rise)
		var back: PackedVector2Array = PackedVector2Array([_p3(x0 - o, y0 - o, h - o * 0.4), _p3(x0 - o, y1 + o, h - o * 0.4), _p3(xm, y1 + o, h + rise), _p3(xm, y0 - o, h + rise)])
		var front: PackedVector2Array = PackedVector2Array([_p3(x1 + o, y0 - o, h - o * 0.4), _p3(x1 + o, y1 + o, h - o * 0.4), _p3(xm, y1 + o, h + rise), _p3(xm, y0 - o, h + rise)])
		_face(back, _tint(_roofed(roof.darkened(0.12)).darkened(0.06 * _cover)), roof_edge)
		_face(front, _tint(_roofed(roof.lightened(0.08))), roof_edge)
		_draw_shingles(front, roof)
		_draw_roof_trim(front, [front[0], front[3]], [back[0], back[3]], roof)
		# This chimney stands on the front slope, so it is drawn over it.
		_draw_chimney(_chimneys.get(building["id"], Vector3.ZERO), h + rise * 0.6)
		if _styles.get(building["id"], {}).get("dormer", false):
			_draw_dormer(building, rect, h, rise, siding, roof)
	else:
		var ym: float = (y0 + y1) / 2.0
		var gable: PackedVector2Array = PackedVector2Array([_p3(x1, y0, h), _p3(x1, y1, h), _p3(x1, ym, h + rise)])
		_face(gable, _tint(siding.darkened(0.16)), edge)
		_draw_gable_window(Vector2(x1, y0), Vector2(x1, y1), h, rise)
		var back: PackedVector2Array = PackedVector2Array([_p3(x0 - o, y1 + o, h - o * 0.4), _p3(x1 + o, y1 + o, h - o * 0.4), _p3(x1 + o, ym, h + rise), _p3(x0 - o, ym, h + rise)])
		var front: PackedVector2Array = PackedVector2Array([_p3(x0 - o, y0 - o, h - o * 0.4), _p3(x1 + o, y0 - o, h - o * 0.4), _p3(x1 + o, ym, h + rise), _p3(x0 - o, ym, h + rise)])
		_face(back, _tint(_roofed(roof.darkened(0.12)).darkened(0.06 * _cover)), roof_edge)
		_draw_chimney(_chimneys.get(building["id"], Vector3.ZERO), h)
		_face(front, _tint(_roofed(roof.lightened(0.08))), roof_edge)
		_draw_shingles(front, roof)
		_draw_roof_trim(front, [front[1], front[2]], [back[1], back[2]], roof)
		if _styles.get(building["id"], {}).get("dormer", false):
			_draw_dormer(building, rect, h, rise, siding, roof)


func _draw_gable_window(a: Vector2, b: Vector2, h: float, rise: float) -> void:
	var mid: Vector2 = (a + b) / 2.0
	var along: Vector2 = (b - a).normalized()
	var p: Vector2 = mid - along * 1.2 * FOOT
	var q: Vector2 = mid + along * 1.2 * FOOT
	var low: float = h + rise * 0.2
	var high: float = h + rise * 0.55
	var pane: PackedVector2Array = PackedVector2Array([_p3(p.x, p.y, low), _p3(q.x, q.y, low), _p3(q.x, q.y, high), _p3(p.x, p.y, high)])
	_fill(pane, _tint(COLOR_GLASS.darkened(0.2)))
	_outline(pane, _tint(COLOR_TRIM))


## Faint rows of shingles across a roof face (corners 0 and 1 are the eave).
func _draw_shingles(face: PackedVector2Array, roof: Color) -> void:
	if _zoom < 1.2:
		return
	var color: Color = _tint(roof.darkened(0.2))
	for row: int in range(1, 6):
		var t: float = float(row) / 6.0
		_cv.draw_line(face[0].lerp(face[3], t), face[1].lerp(face[2], t), Color(color, 0.5), 1.0)


## Where a house's chimney stands (x, y) and how high its top is (z), in
## world inches. It sits on the back slope of the gable roof.
func _chimney_top(building: Dictionary) -> Vector3:
	var rect: Rect2 = _building_rect(building)
	var top: float = _wall_height(building) + _roof_rise(building) + 2.0 * FOOT
	if rect.size.y >= rect.size.x:
		return Vector3(rect.get_center().x + rect.size.x * 0.18, rect.position.y + rect.size.y * 0.65, top)
	return Vector3(rect.position.x + rect.size.x * 0.3, rect.get_center().y + rect.size.y * 0.18, top)


func _draw_chimney(spot: Vector3, base: float) -> void:
	if spot == Vector3.ZERO:
		return
	var at: Vector2 = Vector2(spot.x, spot.y)
	var size: float = 1.4 * FOOT
	var top: float = spot.z
	var brick: Color = Color(0.58, 0.30, 0.24)
	var x0: float = at.x - size
	var x1: float = at.x + size
	var y0: float = at.y - size
	var y1: float = at.y + size
	_face(PackedVector2Array([_p3(x0, y0, base), _p3(x1, y0, base), _p3(x1, y0, top), _p3(x0, y0, top)]), _tint(brick), _tint(brick.darkened(0.4)))
	_face(PackedVector2Array([_p3(x1, y0, base), _p3(x1, y1, base), _p3(x1, y1, top), _p3(x1, y0, top)]), _tint(brick.darkened(0.2)), _tint(brick.darkened(0.4)))
	_face(PackedVector2Array([_p3(x0, y0, top), _p3(x1, y0, top), _p3(x1, y1, top), _p3(x0, y1, top)]), _tint(brick.darkened(0.45)))


func _draw_store_sign(building: Dictionary, top: float) -> void:
	var rect: Rect2 = _building_rect(building)
	var open: bool = area.is_open(building["id"], simulation.clock.weekday(), simulation.clock.minute_of_day)
	var name: String = area.institutions[building["id"]]["name"]
	var at: Vector2 = _p3(rect.get_center().x, rect.get_center().y, top) - Vector2(0, 14.0 * sqrt(_zoom))
	var size: int = clampi(int(11.0 * sqrt(_zoom)), 10, 18)
	var width: float = _text_size(name, size).x + 14.0
	var board: Rect2 = Rect2(at - Vector2(width / 2.0, size + 6.0), Vector2(width, size + 8.0))
	_cv.draw_line(board.end - Vector2(6, 0), board.end - Vector2(6, -10), _tint(COLOR_OUTLINE), 2.0)
	_cv.draw_line(Vector2(board.position.x + 6, board.end.y), Vector2(board.position.x + 6, board.end.y + 10), _tint(COLOR_OUTLINE), 2.0)
	_sign_box.bg_color = _tint(Color(0.96, 0.92, 0.80))
	_sign_box.border_color = _tint(CHERRY)
	_cv.draw_style_box(_sign_box, board)
	_cv.draw_string(_font, board.position + Vector2(7, size + 1.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _tint(CHERRY.darkened(0.2)))
	var tag: String = "OPEN" if open else "CLOSED"
	var tag_size: int = size - 2
	var tag_width: float = _text_size(tag, tag_size).x + 10.0
	var tag_rect: Rect2 = Rect2(Vector2(board.end.x + 4.0, board.position.y + 1.5), Vector2(tag_width, tag_size + 5.0))
	var tag_fill: Color = Color(0.25, 0.60, 0.30) if open else Color(0.45, 0.42, 0.40)
	if open and _night > 0.2:
		_cv.draw_circle(tag_rect.get_center(), tag_width * 0.8, Color(0.4, 1.0, 0.5, 0.10))
	_tag_box.bg_color = tag_fill
	_cv.draw_style_box(_tag_box, tag_rect)
	_cv.draw_string(_font, tag_rect.position + Vector2(5, tag_size + 1.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size, Color.WHITE)


## A world point (inches) at a height above the ground.
func _pv(point: Vector2, z: float) -> Vector2:
	return _p3(point.x, point.y, z)


## Whether an upright face with this outward direction (world) faces the viewer.
func _faces_viewer(normal: Vector2) -> bool:
	return normal.x - normal.y > 0.01


## Walls facing south get full light, walls facing east a little less.
func _wall_shade(color: Color, normal: Vector2) -> Color:
	return color.darkened(0.16 * clampf(normal.normalized().x, 0.0, 1.0))


## An upright prism over a convex world polygon, from z0 to z1. Only the sides
## facing the viewer are drawn, so they never overlap; then the top, if given.
func _draw_prism(base: Array, z0: float, z1: float, color: Color, top: Color = Color(0, 0, 0, 0)) -> void:
	var centre: Vector2 = Vector2.ZERO
	for point: Vector2 in base:
		centre += point
	centre /= float(base.size())
	var edge: Color = _tint(color.darkened(0.42))
	for index: int in base.size():
		var a: Vector2 = base[index]
		var b: Vector2 = base[(index + 1) % base.size()]
		var normal: Vector2 = (b - a).orthogonal().normalized()
		if normal.dot((a + b) / 2.0 - centre) < 0.0:
			normal = -normal
		if not _faces_viewer(normal):
			continue
		_face(PackedVector2Array([_pv(a, z0), _pv(b, z0), _pv(b, z1), _pv(a, z1)]), _tint(_wall_shade(color, normal)), edge)
	if top.a > 0.0:
		var lid: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in base:
			lid.append(_pv(point, z1))
		_face(lid, _tint(top), edge)


## Window glass: sky-tinted by day; warm and very faintly flickering when lit.
func _window_glass(building_id: String, lit: bool) -> Color:
	if not lit:
		return _tint(COLOR_GLASS)
	var phase: float = float(_styles.get(building_id, {}).get("flicker", 0.0))
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var f: float = 0.965 + 0.025 * sin(now * 1.7 + phase) + 0.012 * sin(now * 5.3 + phase * 2.0)
	return Color(COLOR_LIT.r * f, COLOR_LIT.g * f, COLOR_LIT.b * f)


## Tie-back curtains or a cafe curtain across the lower half of a window.
func _draw_curtains(p: Vector2, q: Vector2, low: float, high: float, style: Dictionary, lit: bool) -> void:
	var cloth: Color = style.get("curtain", CURTAINS[0])
	cloth = cloth.lerp(Color(1.0, 0.74, 0.42), 0.4) if lit else _tint(cloth)
	cloth.a = 0.9
	var span: float = high - low
	if style.get("cafe", false):
		_fill(PackedVector2Array([_pv(p, low), _pv(q, low), _pv(q, low + span * 0.48), _pv(p, low + span * 0.48)]), cloth)
		_cv.draw_line(_pv(p, low + span * 0.48), _pv(q, low + span * 0.48), Color(cloth.darkened(0.2), 0.9), 1.0)
	else:
		for side: Array in [[p, q], [q, p]]:
			var edge: Vector2 = side[0]
			var other: Vector2 = side[1]
			# Gathered at the waist: drawn as an upper and a lower piece.
			var waist: Vector2 = _pv(edge.lerp(other, 0.1), low + span * 0.45)
			var hem: Vector2 = _pv(edge, low + span * 0.45)
			_fill(PackedVector2Array([_pv(edge, high), _pv(edge.lerp(other, 0.3), high), waist, hem]), cloth)
			_fill(PackedVector2Array([hem, waist, _pv(edge.lerp(other, 0.16), low), _pv(edge, low)]), cloth)
	_fill(PackedVector2Array([_pv(p, high), _pv(q, high), _pv(q, high - span * 0.14), _pv(p, high - span * 0.14)]), cloth.darkened(0.06))


## Goods on shelves behind the store window.
func _draw_shop_window(p: Vector2, q: Vector2, low: float, high: float) -> void:
	var goods: Array[Color] = [Color(0.86, 0.36, 0.26), Color(0.95, 0.82, 0.40), Color(0.45, 0.62, 0.42), Color(0.92, 0.90, 0.84)]
	for shelf: int in 2:
		var z: float = low + (high - low) * (0.08 + 0.4 * float(shelf))
		_cv.draw_line(_pv(p, z), _pv(q, z), _tint(Color(0.45, 0.34, 0.26, 0.8)), 1.0)
		for item: int in 6:
			var t0: float = (float(item) + 0.15) / 6.0
			var t1: float = (float(item) + 0.8) / 6.0
			var tall: float = (high - low) * (0.14 + 0.08 * float((item + shelf) % 3))
			_fill(PackedVector2Array([_pv(p.lerp(q, t0), z), _pv(p.lerp(q, t1), z), _pv(p.lerp(q, t1), z + tall), _pv(p.lerp(q, t0), z + tall)]),
					_tint(Color(goods[(item + shelf * 2) % goods.size()], 0.85)))


func _draw_foundation(a: Vector2, b: Vector2, store: bool) -> void:
	var color: Color = Color(0.44, 0.38, 0.35) if store else Color(0.66, 0.64, 0.60)
	var top: float = (1.0 if store else 1.3) * FOOT
	var normal: Vector2 = (b - a).normalized().orthogonal()
	_fill(PackedVector2Array([_pv(a, 0.0), _pv(b, 0.0), _pv(b, top), _pv(a, top)]), _tint(_wall_shade(color, normal)))
	_cv.draw_line(_pv(a, top), _pv(b, top), _tint(color.darkened(0.3)), 1.0)


## The two ends of the wall the door is on.
func _door_wall(building: Dictionary, style: Dictionary) -> Array:
	var rect: Rect2 = _building_rect(building)
	var out: Vector2 = style["out"]
	if style["along_x"]:
		var y: float = rect.position.y if out.y < 0.0 else rect.end.y
		return [Vector2(rect.position.x, y), Vector2(rect.end.x, y)]
	var x: float = rect.position.x if out.x < 0.0 else rect.end.x
	return [Vector2(x, rect.position.y), Vector2(x, rect.end.y)]


## A full-width front porch with posts, railings, steps and a shed roof.
func _draw_porch(building: Dictionary, style: Dictionary, roof: Color) -> void:
	var wall: Array = _door_wall(building, style)
	var out: Vector2 = style["out"]
	var a: Vector2 = wall[0]
	var b: Vector2 = wall[1]
	var along: Vector2 = (b - a).normalized()
	var p: Vector2 = a + along * 0.4 * FOOT
	var q: Vector2 = b - along * 0.4 * FOOT
	var deck: float = 1.6 * FOOT
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	var door_u: float = (door - p).dot(along)
	var front: Vector2 = out * PORCH_DEPTH
	_draw_prism([p, q, q + front, p + front], 0.0, deck, Color(0.88, 0.86, 0.80), Color(0.60, 0.54, 0.47))
	var wood: Color = Color(0.66, 0.60, 0.53)
	var s0: Vector2 = door - along * 2.4 * FOOT + front
	var s1: Vector2 = door + along * 2.4 * FOOT + front
	_draw_prism([s0, s1, s1 + out * 1.2 * FOOT, s0 + out * 1.2 * FOOT], 0.0, deck * 0.66, wood, wood.lightened(0.12))
	_draw_prism([s0 + out * 1.2 * FOOT, s1 + out * 1.2 * FOOT, s1 + out * 2.4 * FOOT, s0 + out * 2.4 * FOOT], 0.0, deck * 0.33, wood, wood.lightened(0.12))
	var fp: Vector2 = p + out * (PORCH_DEPTH - 0.4 * FOOT)
	var fq: Vector2 = q + out * (PORCH_DEPTH - 0.4 * FOOT)
	var span: float = fp.distance_to(fq)
	var bays: int = maxi(2, roundi(span / (9.0 * FOOT)))
	_draw_rail(p + out * 0.2 * FOOT, fp, deck)
	_draw_rail(q + out * 0.2 * FOOT, fq, deck)
	for index: int in bays:
		var u0: float = span * float(index) / float(bays)
		var u1: float = span * float(index + 1) / float(bays)
		if door_u > u0 and door_u < u1:
			if door_u - 2.6 * FOOT > u0:
				_draw_rail(fp + along * u0, fp + along * (door_u - 2.6 * FOOT), deck)
			if door_u + 2.6 * FOOT < u1:
				_draw_rail(fp + along * (door_u + 2.6 * FOOT), fp + along * u1, deck)
		else:
			_draw_rail(fp + along * u0, fp + along * u1, deck)
	var trim: Color = _tint(COLOR_TRIM)
	var post: float = maxf(1.5, 0.5 * FOOT * _scale)
	for index: int in bays + 1:
		var at: Vector2 = fp + along * span * float(index) / float(bays)
		_cv.draw_line(_pv(at, deck), _pv(at, 9.2 * FOOT), trim, post)
	var rp: Vector2 = a - along * 0.3 * FOOT
	var rq: Vector2 = b + along * 0.3 * FOOT
	var reach: Vector2 = out * (PORCH_DEPTH + 0.7 * FOOT)
	var top: PackedVector2Array = PackedVector2Array([_pv(rp, 10.4 * FOOT), _pv(rq, 10.4 * FOOT), _pv(rq + reach, 9.2 * FOOT), _pv(rp + reach, 9.2 * FOOT)])
	_face(top, _tint(_roofed(roof.lightened(0.12))), _tint(roof.darkened(0.35)))
	if _faces_viewer(out):
		_face(PackedVector2Array([_pv(rp + reach, 9.2 * FOOT), _pv(rq + reach, 9.2 * FOOT), _pv(rq + reach, 8.5 * FOOT), _pv(rp + reach, 8.5 * FOOT)]), trim, _tint(COLOR_TRIM.darkened(0.3)))


## A porch railing: top and bottom rails with balusters when close enough to see.
func _draw_rail(from: Vector2, to: Vector2, base: float) -> void:
	var color: Color = _tint(COLOR_TRIM.darkened(0.04))
	var top: float = base + 2.4 * FOOT
	if _scale * FOOT >= 1.6:
		var length: float = from.distance_to(to)
		var at: float = 0.6 * FOOT
		while at < length:
			var point: Vector2 = from.lerp(to, at / length)
			_cv.draw_line(_pv(point, base), _pv(point, top), Color(color, 0.85), 1.0)
			at += 0.8 * FOOT
	_cv.draw_line(_pv(from, top), _pv(to, top), color, maxf(1.0, 0.28 * FOOT * _scale))
	_cv.draw_line(_pv(from, base + 0.3 * FOOT), _pv(to, base + 0.3 * FOOT), color, 1.0)


## Two concrete steps up to the front door.
func _draw_stoop(building: Dictionary, style: Dictionary) -> void:
	var out: Vector2 = style["out"]
	var door: Vector2 = Vector2(building["door"][0], building["door"][1])
	var along: Vector2 = out.orthogonal()
	var w: Vector2 = along * 2.4 * FOOT
	_draw_prism([door - w, door + w, door + w + out * 2.4 * FOOT, door - w + out * 2.4 * FOOT], 0.0, 1.0 * FOOT, COLOR_CONCRETE, COLOR_CONCRETE.lightened(0.12))
	_draw_prism([door - w + out * 2.4 * FOOT, door + w + out * 2.4 * FOOT, door + w + out * 3.7 * FOOT, door - w + out * 3.7 * FOOT],
			0.0, 0.5 * FOOT, COLOR_CONCRETE, COLOR_CONCRETE.lightened(0.12))


## A three-sided bay window standing out from the ground floor.
func _draw_bay(id: String, style: Dictionary, siding: Color, roof: Color, lit: bool) -> void:
	var wall: Array = style["bay_wall"]
	var a: Vector2 = wall[0]
	var b: Vector2 = wall[1]
	var n: Vector2 = wall[2]
	var along: Vector2 = (b - a).normalized()
	var c: Vector2 = a + along * float(style["bay_u"])
	var bl: Vector2 = c - along * 3.6 * FOOT
	var br: Vector2 = c + along * 3.6 * FOOT
	var fl: Vector2 = c - along * 2.3 * FOOT + n * 2.2 * FOOT
	var fr: Vector2 = c + along * 2.3 * FOOT + n * 2.2 * FOOT
	var base: Array = [bl, fl, fr, br]
	_draw_prism(base, 0.0, 1.3 * FOOT, Color(0.66, 0.64, 0.60))
	_draw_prism(base, 1.3 * FOOT, 8.4 * FOOT, siding)
	var glass: Color = _window_glass(id, lit)
	var frame: Color = _tint(COLOR_TRIM)
	for pair: Array in [[bl, fl], [fl, fr], [fr, br]]:
		var p: Vector2 = pair[0]
		var q: Vector2 = pair[1]
		var normal: Vector2 = (q - p).orthogonal().normalized()
		if normal.dot((p + q) / 2.0 - c) < 0.0:
			normal = -normal
		if not _faces_viewer(normal):
			continue
		var p2: Vector2 = p.lerp(q, 0.16)
		var q2: Vector2 = p.lerp(q, 0.84)
		var pane: PackedVector2Array = PackedVector2Array([_pv(p2, 3.0 * FOOT), _pv(q2, 3.0 * FOOT), _pv(q2, 7.2 * FOOT), _pv(p2, 7.2 * FOOT)])
		_fill(pane, glass)
		if _scale * FOOT >= 1.6:
			_draw_curtains(p2, q2, 3.0 * FOOT, 7.2 * FOOT, style, lit)
		_outline(pane, frame)
		if lit:
			_cv.draw_circle((pane[0] + pane[2]) / 2.0, 5.0 * _zoom, Color(1.0, 0.85, 0.45, 0.12))
	var hood: PackedVector2Array = PackedVector2Array([
		_pv(bl - along * 0.3 * FOOT, 9.8 * FOOT), _pv(fl + n * 0.4 * FOOT - along * 0.3 * FOOT, 8.4 * FOOT),
		_pv(fr + n * 0.4 * FOOT + along * 0.3 * FOOT, 8.4 * FOOT), _pv(br + along * 0.3 * FOOT, 9.8 * FOOT)])
	_face(hood, _tint(roof.lightened(0.08)), _tint(roof.darkened(0.35)))
	_cv.draw_line(hood[1], hood[2], frame, maxf(1.0, 0.25 * FOOT * _scale))


## A light fascia along the eave, light rakes on the gable end and a lit ridge.
func _draw_roof_trim(front: PackedVector2Array, front_rake: Array, back_rake: Array, roof: Color) -> void:
	var trim: Color = _tint(COLOR_TRIM)
	var width: float = maxf(1.0, 0.32 * FOOT * _scale)
	_cv.draw_line(front[0], front[1], trim, width)
	_cv.draw_line(back_rake[0], back_rake[1], trim, width)
	_cv.draw_line(front_rake[0], front_rake[1], trim, width)
	_cv.draw_line(front[2], front[3], _tint(roof.lightened(0.4)), maxf(1.0, 0.25 * FOOT * _scale))


## A point on the front slope of a roof: u along the eave, d in from the wall.
func _on_slope(frame: Array, u: float, d: float, z: float) -> Vector2:
	return _pv((frame[0] as Vector2) + (frame[1] as Vector2) * u - (frame[2] as Vector2) * d, z)


## A small gabled dormer on the front slope of the roof.
func _draw_dormer(building: Dictionary, rect: Rect2, h: float, rise: float, siding: Color, roof: Color) -> void:
	var frame: Array
	var half_depth: float
	var u: float
	if rect.size.y >= rect.size.x:
		frame = [Vector2(rect.end.x, rect.position.y), Vector2(0, 1), Vector2(1, 0)]
		half_depth = rect.size.x / 2.0
		u = rect.size.y * 0.3
	else:
		frame = [rect.position, Vector2(1, 0), Vector2(0, -1)]
		half_depth = rect.size.y / 2.0
		u = rect.size.x * 0.55
	var along: Vector2 = frame[1]
	var out: Vector2 = frame[2]
	var w: float = 2.6 * FOOT
	var o: float = 0.5 * FOOT
	var peak: float = 1.6 * FOOT
	var d_f: float = half_depth * 0.3
	var zs: float = h + rise * d_f / half_depth
	var zt: float = minf(zs + 3.4 * FOOT, h + rise - peak - 0.4 * FOOT)
	var d_t: float = (zt - h) / rise * half_depth
	var d_e: float = (zt - 0.3 * FOOT - h) / rise * half_depth
	var d_p: float = minf(half_depth, (zt + peak - h) / rise * half_depth)
	var side: float = -1.0 if _faces_viewer(-along) else 1.0
	var edge: Color = _tint(roof.darkened(0.35))
	var lit: bool = _night > 0.2 and not _blackout and _anyone_awake(building["id"])
	_face(PackedVector2Array([_on_slope(frame, u - side * (w + o), d_f - o, zt - 0.3 * FOOT), _on_slope(frame, u, d_f - o, zt + peak),
			_on_slope(frame, u, d_p, zt + peak), _on_slope(frame, u - side * (w + o), d_e, zt - 0.3 * FOOT)]), _tint(_roofed(roof.darkened(0.1))), edge)
	_face(PackedVector2Array([_on_slope(frame, u + side * w, d_f, zs), _on_slope(frame, u + side * w, d_f, zt), _on_slope(frame, u + side * w, d_t, zt)]),
			_tint(_wall_shade(siding, along * side).darkened(0.06)))
	_face(PackedVector2Array([_on_slope(frame, u - w, d_f, zs), _on_slope(frame, u + w, d_f, zs), _on_slope(frame, u + w, d_f, zt), _on_slope(frame, u - w, d_f, zt)]),
			_tint(_wall_shade(siding, out)))
	var pane: PackedVector2Array = PackedVector2Array([_on_slope(frame, u - 1.3 * FOOT, d_f, zs + 0.5 * FOOT), _on_slope(frame, u + 1.3 * FOOT, d_f, zs + 0.5 * FOOT),
			_on_slope(frame, u + 1.3 * FOOT, d_f, zt - 0.4 * FOOT), _on_slope(frame, u - 1.3 * FOOT, d_f, zt - 0.4 * FOOT)])
	_fill(pane, _window_glass(building["id"], lit) if lit else _tint(COLOR_GLASS.darkened(0.1)))
	_outline(pane, _tint(COLOR_TRIM))
	_face(PackedVector2Array([_on_slope(frame, u - w, d_f, zt), _on_slope(frame, u + w, d_f, zt), _on_slope(frame, u, d_f, zt + peak)]), _tint(_wall_shade(siding, out)))
	_face(PackedVector2Array([_on_slope(frame, u + side * (w + o), d_f - o, zt - 0.3 * FOOT), _on_slope(frame, u, d_f - o, zt + peak),
			_on_slope(frame, u, d_p, zt + peak), _on_slope(frame, u + side * (w + o), d_e, zt - 0.3 * FOOT)]), _tint(_roofed(roof.lightened(0.1))), edge)
	_cv.draw_polyline(PackedVector2Array([_on_slope(frame, u - w - o, d_f - o, zt - 0.3 * FOOT), _on_slope(frame, u, d_f - o, zt + peak),
			_on_slope(frame, u + w + o, d_f - o, zt - 0.3 * FOOT)]), _tint(COLOR_TRIM), maxf(1.0, 0.28 * FOOT * _scale), true)


## A striped awning over the store's front, a bench under it and a round sign.
func _draw_awning(building: Dictionary, style: Dictionary) -> void:
	if not style.has("awning_wall"):
		return
	var wall: Array = style["awning_wall"]
	var a: Vector2 = wall[0]
	var b: Vector2 = wall[1]
	var n: Vector2 = wall[2]
	var along: Vector2 = (b - a).normalized()
	var length: float = a.distance_to(b)
	var u0: float = 1.2 * FOOT
	var u1: float = length - 1.2 * FOOT
	var top: float = 9.6 * FOOT
	var low: float = 8.0 * FOOT
	var reach: Vector2 = n * 4.2 * FOOT
	var drop: float = 0.9 * FOOT
	_fill(PackedVector2Array([_pv(a + along * u0, top), _pv(a + along * u1, top), _pv(a + along * u1, 6.8 * FOOT), _pv(a + along * u0, 6.8 * FOOT)]),
			Color(0, 0, 0, 0.12 * (1.0 - _night)))
	var count: int = maxi(6, int((u1 - u0) / (1.7 * FOOT)))
	var cream: Color = Color(0.97, 0.94, 0.86)
	for index: int in count:
		var wa: Vector2 = a + along * lerpf(u0, u1, float(index) / float(count))
		var wb: Vector2 = a + along * lerpf(u0, u1, float(index + 1) / float(count))
		var color: Color = CHERRY if index % 2 == 0 else cream
		_fill(PackedVector2Array([_pv(wa, top), _pv(wb, top), _pv(wb + reach, low), _pv(wa + reach, low)]), _tint(color))
		var middle: Vector2 = (wa + wb) / 2.0 + reach
		_fill(PackedVector2Array([_pv(wa + reach, low), _pv(wb + reach, low), _pv(wb + reach, low - drop * 0.55),
				_pv(middle, low - drop), _pv(wa + reach, low - drop * 0.55)]), _tint(color.darkened(0.14)))
	var seam: Color = _tint(CHERRY.darkened(0.4))
	_cv.draw_line(_pv(a + along * u0, top), _pv(a + along * u1, top), seam, 1.0)
	_cv.draw_line(_pv(a + along * u0 + reach, low), _pv(a + along * u1 + reach, low), seam, 1.0)
	for end: Array in [[u0, -along], [u1, along]]:
		if _faces_viewer(end[1]):
			var w: Vector2 = a + along * float(end[0])
			_face(PackedVector2Array([_pv(w, top), _pv(w + reach, low), _pv(w + reach, low - drop * 0.55), _pv(w, low - drop * 0.55)]), _tint(CHERRY.darkened(0.15)), seam)
	_draw_bench(a + along * length * 0.62 + n * 5.4 * FOOT, along, n)
	var sign_at: Vector2 = a + along * (length * 0.18)
	_cv.draw_line(_pv(sign_at, 13.4 * FOOT), _pv(sign_at + n * 1.0 * FOOT, 13.4 * FOOT), _tint(COLOR_OUTLINE), maxf(1.0, 0.2 * FOOT * _scale))
	_draw_round_sign(sign_at + n * 2.4 * FOOT, 12.4 * FOOT, n, 1.5 * FOOT)


## A round enamel-style sign (no lettering) standing out from a wall, drawn
## in the upright plane through the direction it stands out in.
func _draw_round_sign(centre: Vector2, z: float, n: Vector2, radius: float) -> void:
	var x_axis: Vector2 = _iso(centre.x + n.x, centre.y + n.y) - _iso(centre.x, centre.y)
	_cv.draw_set_transform_matrix(Transform2D(x_axis, Vector2(0, _scale), _pv(centre, z)))
	var cream: Color = _tint(Color(0.97, 0.95, 0.90))
	_cv.draw_circle(Vector2.ZERO, radius, cream)
	_cv.draw_circle(Vector2.ZERO, radius * 0.8, _tint(CHERRY))
	_cv.draw_rect(Rect2(-radius * 0.92, -radius * 0.22, radius * 1.84, radius * 0.44), cream)
	_cv.draw_rect(Rect2(-radius * 0.6, -radius * 0.06, radius * 1.2, radius * 0.12), _tint(Color(0.22, 0.30, 0.42)))
	_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A park-style bench: iron legs, a slatted seat and back.
func _draw_bench(c: Vector2, along: Vector2, n: Vector2) -> void:
	var half: float = 2.8 * FOOT
	var depth: float = 0.7 * FOOT
	var wood: Color = Color(0.32, 0.48, 0.36)
	var iron: Color = _tint(Color(0.18, 0.18, 0.19))
	var back: Vector2 = c - n * depth
	_ellipse(_iso(c.x, c.y), half * _scale * 1.1, 0.4, Color(0, 0, 0, 0.12 * (1.0 - _night)))
	for side: float in [-1.0, 1.0]:
		_cv.draw_line(_pv(back + along * side * half * 0.85, 0.0), _pv(back + along * side * half * 0.85, 3.1 * FOOT), iron, 1.0)
	for z: float in [2.2 * FOOT, 2.8 * FOOT]:
		_fill(PackedVector2Array([_pv(back - along * half, z - 0.22 * FOOT), _pv(back + along * half, z - 0.22 * FOOT),
				_pv(back + along * half, z + 0.15 * FOOT), _pv(back - along * half, z + 0.15 * FOOT)]), _tint(wood.darkened(0.1)))
	_draw_prism([c - along * half - n * depth, c + along * half - n * depth, c + along * half + n * depth, c - along * half + n * depth],
			1.35 * FOOT, 1.6 * FOOT, wood, wood.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		var leg: Vector2 = c + n * depth * 0.8 + along * side * half * 0.85
		_cv.draw_line(_pv(leg, 0.0), _pv(leg, 1.35 * FOOT), iron, 1.0)


# --- Street furniture and yard things -------------------------------------------

func _draw_pole(pole: Dictionary) -> void:
	var at: Vector2 = Vector2(pole["x"], pole["y"])
	var across: Vector2 = pole["across"]
	var wood: Color = _tint(Color(0.42, 0.33, 0.25))
	var width: float = maxf(1.6, 0.75 * FOOT * _scale)
	_cv.draw_line(_pv(at, 0.0), _pv(at, POLE_HEIGHT), wood, width)
	_cv.draw_line(_pv(at, 0.0) + Vector2(width * 0.25, 0), _pv(at, POLE_HEIGHT) + Vector2(width * 0.25, 0), _tint(Color(0.30, 0.23, 0.18)), width * 0.4)
	var arm: float = 23.6 * FOOT
	_cv.draw_line(_pv(at - across * 3.2 * FOOT, arm), _pv(at + across * 3.2 * FOOT, arm), wood, maxf(1.2, 0.4 * FOOT * _scale))
	for offset: float in [-2.7, 0.0, 2.7]:
		_cv.draw_circle(_pv(at + across * offset * FOOT, arm + 0.4 * FOOT), maxf(0.9, 0.28 * FOOT * _scale), _tint(Color(0.55, 0.72, 0.66)))
	if pole["transformer"]:
		var top: Vector2 = _pv(at, 21.5 * FOOT) + Vector2(width * 0.5, 0)
		var size: Vector2 = Vector2(maxf(3.0, 1.5 * FOOT * _scale), maxf(4.0, 2.6 * FOOT * _scale))
		var grey: Color = _tint(Color(0.56, 0.58, 0.60))
		_cv.draw_rect(Rect2(top, size), grey)
		_cv.draw_rect(Rect2(top + Vector2(size.x * 0.6, 0), Vector2(size.x * 0.4, size.y)), grey.darkened(0.15))
		_ellipse(top + Vector2(size.x / 2.0, 0), size.x / 2.0, 0.45, grey.lightened(0.15))


## One piece of the wires between two poles: three power lines on the
## crossarm and a telephone line lower down, each sagging between the poles.
func _draw_wire(index: int) -> void:
	var wire: Dictionary = _wires[index]
	var a: Vector2 = wire["a"]
	var b: Vector2 = wire["b"]
	var color: Color = Color(_tint(COLOR_WIRE), 0.26)
	for spec: Array in [[-2.7, 24.0, 1.8], [0.0, 24.0, 1.8], [2.7, 24.0, 1.8], [0.0, 19.6, 2.4]]:
		var off: Vector2 = (wire["across"] as Vector2) * float(spec[0]) * FOOT
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 4:
			var t: float = lerpf(wire["t0"], wire["t1"], float(step) / 3.0)
			points.append(_pv(a.lerp(b, t) + off, (float(spec[1]) - float(spec[2]) * sin(t * PI)) * FOOT))
		_cv.draw_polyline(points, color, 1.0, true)


func _draw_hydrant(hydrant: Dictionary) -> void:
	var at: Vector2 = Vector2(hydrant["x"], hydrant["y"])
	var red: Color = _tint(Color(0.80, 0.20, 0.16))
	var base: Vector2 = _iso(at.x, at.y)
	var top: Vector2 = _pv(at, 2.3 * FOOT)
	var w: float = maxf(1.6, 0.5 * FOOT * _scale)
	_ellipse(base + Vector2(w * 0.6, 0), w * 2.0, 0.4, Color(0, 0, 0, 0.18 * (1.0 - _night)))
	_cv.draw_rect(Rect2(base.x - w * 1.3, base.y - w * 0.7, w * 2.6, w * 0.7), red.darkened(0.25))
	_cv.draw_rect(Rect2(top.x - w, top.y, w * 2.0, base.y - top.y), red)
	_cv.draw_rect(Rect2(top.x + w * 0.25, top.y, w * 0.75, base.y - top.y), red.darkened(0.18))
	var nozzle: Vector2 = _pv(at, 1.5 * FOOT)
	_cv.draw_circle(nozzle - Vector2(w * 1.2, 0), w * 0.45, red.darkened(0.1))
	_cv.draw_circle(nozzle + Vector2(w * 1.2, 0), w * 0.45, red.darkened(0.25))
	_cv.draw_circle(top, w * 1.05, red.lightened(0.12))
	_cv.draw_circle(top - Vector2(0, w * 0.75), w * 0.4, _tint(Color(0.80, 0.78, 0.72)))


func _draw_drain(drain: Dictionary) -> void:
	var c: Vector2 = Vector2(drain["x"], drain["y"])
	var along: Vector2 = drain["along"]
	var inward: Vector2 = drain["inward"]
	var l: Vector2 = along * 1.5 * FOOT
	var w: Vector2 = inward * 0.7 * FOOT
	var grate: PackedVector2Array = PackedVector2Array([_iso(c.x - l.x - w.x, c.y - l.y - w.y), _iso(c.x + l.x - w.x, c.y + l.y - w.y),
			_iso(c.x + l.x + w.x, c.y + l.y + w.y), _iso(c.x - l.x + w.x, c.y - l.y + w.y)])
	_fill(grate, _tint(Color(0.21, 0.21, 0.22)))
	var bar: Color = _tint(Color(0.48, 0.48, 0.49))
	for index: int in 5:
		var u: Vector2 = along * (float(index) - 2.0) * 0.55 * FOOT
		_cv.draw_line(_iso(c.x + u.x - w.x, c.y + u.y - w.y), _iso(c.x + u.x + w.x, c.y + u.y + w.y), bar, 1.0)
	_outline(grate, bar)


func _draw_can(can: Dictionary) -> void:
	var at: Vector2 = Vector2(can["x"], can["y"])
	var base: Vector2 = _iso(at.x, at.y)
	var top: Vector2 = _pv(at, 2.6 * FOOT)
	var r: float = maxf(2.0, 1.0 * FOOT * _scale * 1.3)
	var metal: Color = Color(0.64, 0.66, 0.68)
	_ellipse(base + Vector2(r * 0.6, 0), r * 1.4, 0.45, Color(0, 0, 0, 0.15 * (1.0 - _night)))
	_ellipse(base, r, 0.45, _tint(metal.darkened(0.1)))
	_cv.draw_rect(Rect2(top.x - r, top.y, r * 2.0, base.y - top.y), _tint(metal))
	_cv.draw_rect(Rect2(top.x + r * 0.3, top.y, r * 0.7, base.y - top.y), _tint(metal.darkened(0.15)))
	for f: float in [0.35, 0.7]:
		var y: float = lerpf(top.y, base.y, f)
		_cv.draw_line(Vector2(top.x - r, y), Vector2(top.x + r, y), _tint(metal.darkened(0.28)), 1.0)
	_ellipse(top, r * 1.12, 0.45, _tint(metal.lightened(0.14)))
	_cv.draw_line(top + Vector2(-r * 0.35, -r * 0.2), top + Vector2(r * 0.35, -r * 0.2), _tint(metal.darkened(0.4)), 1.0)


func _draw_bicycle(bike: Dictionary) -> void:
	var c: Vector2 = Vector2(bike["x"], bike["y"])
	var dir: Vector2 = bike["along"]
	var lean: Vector2 = bike["lean"]
	var paint: Color = _tint(bike["paint"])
	var tire: Color = _tint(Color(0.13, 0.13, 0.13))
	var r: float = 1.15 * FOOT
	var line: float = maxf(1.0, 0.15 * FOOT * _scale)
	var tilt: Vector2 = lean * 0.12
	var hubs: Array[Vector2] = [c - dir * 1.75 * FOOT, c + dir * 1.75 * FOOT]
	for hub: Vector2 in hubs:
		var rim: PackedVector2Array = PackedVector2Array()
		for step: int in 17:
			var angle: float = TAU * float(step) / 16.0
			var z: float = r + sin(angle) * r
			rim.append(_pv(hub + dir * cos(angle) * r + tilt * z, z))
		_cv.draw_polyline(rim, tire, maxf(1.0, 0.2 * FOOT * _scale), true)
	var crank: Vector2 = _pv(c - dir * 0.15 * FOOT + tilt * FOOT, FOOT)
	var seat: Vector2 = _pv(c - dir * 0.55 * FOOT + tilt * 3.0 * FOOT, 3.0 * FOOT)
	var head: Vector2 = _pv(c + dir * 1.1 * FOOT + tilt * 3.1 * FOOT, 3.1 * FOOT)
	var rear: Vector2 = _pv(hubs[0] + tilt * r, r)
	var front: Vector2 = _pv(hubs[1] + tilt * r, r)
	_cv.draw_polyline(PackedVector2Array([rear, crank, seat, rear]), paint, line, true)
	_cv.draw_polyline(PackedVector2Array([crank, head, seat]), paint, line, true)
	_cv.draw_line(head, front, paint, line)
	_cv.draw_line(seat + Vector2(-2.0, -1.0), seat + Vector2(2.5, -1.0), tire, maxf(1.5, line * 1.4))
	var bar: Vector2 = dir.orthogonal() * 0.8 * FOOT
	var grip: float = 3.5 * FOOT
	_cv.draw_line(_pv(c + dir * 1.1 * FOOT + tilt * grip - bar, grip), _pv(c + dir * 1.1 * FOOT + tilt * grip + bar, grip), tire, line)


func _draw_wagon(wagon: Dictionary) -> void:
	var c: Vector2 = Vector2(wagon["x"], wagon["y"])
	var dir: Vector2 = (wagon["along"] as Vector2).normalized()
	var side: Vector2 = dir.orthogonal()
	var red: Color = Color(0.78, 0.20, 0.16)
	var wheel: Color = _tint(Color(0.15, 0.15, 0.15))
	_ellipse(_iso(c.x, c.y), 2.2 * FOOT * _scale * 1.3, 0.45, Color(0, 0, 0, 0.14 * (1.0 - _night)))
	for u: float in [-1.1, 1.1]:
		for v: float in [-0.95, 0.95]:
			_cv.draw_circle(_pv(c + dir * u * FOOT + side * v * FOOT, 0.35 * FOOT), maxf(1.2, 0.36 * FOOT * _scale), wheel)
	var hl: Vector2 = dir * 1.6 * FOOT
	var hw: Vector2 = side * 0.85 * FOOT
	_draw_prism([c - hl - hw, c + hl - hw, c + hl + hw, c - hl + hw], 0.5 * FOOT, 1.2 * FOOT, red, red.darkened(0.4))
	var handle: Vector2 = c + hl + dir * 2.4 * FOOT
	_cv.draw_line(_pv(c + hl, 0.8 * FOOT), _pv(handle, 0.3 * FOOT), wheel, 1.0)
	_cv.draw_line(_pv(handle - side * 0.4 * FOOT, 0.3 * FOOT), _pv(handle + side * 0.4 * FOOT, 0.3 * FOOT), wheel, 1.0)


func _draw_tulips(row: Dictionary) -> void:
	var a: Vector2 = row["a"]
	var b: Vector2 = row["b"]
	_draw_strip(a, b, 1.5 * FOOT, _tint(Color(0.45, 0.34, 0.25)))
	var colors: Array = row["colors"]
	var r: float = clampf(0.42 * FOOT * _scale, 1.1, 3.4)
	var stem: Color = _tint(Color(0.30, 0.52, 0.26))
	for index: int in colors.size():
		var p: Vector2 = a.lerp(b, (float(index) + 0.5) / float(colors.size()))
		var base: Vector2 = _iso(p.x, p.y)
		var top: Vector2 = _pv(p, 1.3 * FOOT)
		_cv.draw_line(base, top, stem, maxf(1.0, r * 0.35))
		_cv.draw_line(base, base + Vector2(-r * 0.9, -r * 1.3), stem, maxf(1.0, r * 0.45))
		_fill(PackedVector2Array([top + Vector2(-r, -r * 0.9), top + Vector2(-r * 0.35, -r * 0.4), top + Vector2(0, -r * 1.1),
				top + Vector2(r * 0.35, -r * 0.4), top + Vector2(r, -r * 0.9), top + Vector2(r * 0.8, r * 0.3), top + Vector2(0, r * 0.6),
				top + Vector2(-r * 0.8, r * 0.3)]), _tint(colors[index]))


# --- Ground, haze and light over everything -------------------------------------

func _draw_lawn_texture() -> void:
	var stripe: Color = _tint(Color(0.86, 0.95, 0.66, 0.08))
	for band: Array in _stripes:
		var p: Vector2 = band[0]
		var q: Vector2 = band[1]
		_fill(PackedVector2Array([_iso(p.x, p.y), _iso(q.x, p.y), _iso(q.x, q.y), _iso(p.x, q.y)]), stripe)
	for patch: Dictionary in _patches:
		var at: Vector2 = _iso(patch["x"], patch["y"])
		var radius: float = float(patch["r"]) * _scale * 1.4
		_cv.draw_texture_rect(_blotch, Rect2(at.x - radius, at.y - radius * 0.5, radius * 2.0, radius), false, _tint(Color(patch["color"], 1.0)))


## How thick the morning mist is: none before 05:00, settling in by 05:30,
## then thinning as the sun climbs until it is gone at 08:00.
func _mist_amount() -> float:
	var minute: float = float(simulation.clock.minute_of_day) + minute_fraction
	if minute < 300.0 or minute > 480.0:
		return 0.0
	if minute < 330.0:
		return (minute - 300.0) / 30.0
	if minute < 390.0:
		return 1.0
	var t: float = (minute - 390.0) / 90.0
	return (1.0 - t) * (1.0 - t)


## Soft low patches of mist drifting slowly across the lawns and the street.
## The drift is wall-clock time, presentation only.
func _draw_mist() -> void:
	var amount: float = _mist_amount()
	if amount < 0.01:
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var tint: Color = _tint(Color(0.94, 0.96, 0.97))
	for mist: Dictionary in _mists:
		var phase: float = mist["phase"]
		var speed: float = mist["speed"]
		var drift: float = sin(now * 0.05 * speed + phase) * 9.0 * FOOT
		var at: Vector2 = _iso(float(mist["x"]) + drift, float(mist["y"]) + drift * 0.4)
		var radius: float = float(mist["r"]) * _scale * 1.4
		var width: float = radius * float(mist["stretch"])
		if not _clip.grow(width).has_point(at):
			continue
		var breathe: float = 0.75 + 0.25 * sin(now * 0.17 * speed + phase * 2.0)
		_cv.draw_texture_rect(_mist_puff, Rect2(at.x - width, at.y - radius * 0.45, width * 2.0, radius * 0.9), false,
				Color(tint, 0.30 * amount * breathe))


## Lamplight catching the wet-looking street at night: a few faint twinkles.
func _draw_glints() -> void:
	if _night < 0.4:
		return
	var strength: float = (_night - 0.4) / 0.6
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	for glint: Dictionary in _glints:
		var twinkle: float = 0.5 + 0.5 * sin(now * 2.1 + float(glint["phase"]))
		twinkle = twinkle * twinkle * twinkle
		var at: Vector2 = _iso(glint["x"], glint["y"])
		var r: float = (1.2 + 2.0 * twinkle) * sqrt(_zoom)
		var color: Color = Color(1.0, 0.93, 0.74, 0.7 * twinkle * strength)
		_cv.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), color, 1.0)
		_cv.draw_line(at - Vector2(0, r * 0.6), at + Vector2(0, r * 0.6), color, 1.0)


func _rect_corners(rect: Rect2) -> Array[Vector2]:
	return [_iso(rect.position.x, rect.position.y), _iso(rect.end.x, rect.position.y), _iso(rect.end.x, rect.end.y), _iso(rect.position.x, rect.end.y)]


## Beyond the lots the ground fades into a soft, hazy distance, so the world
## does not stop at a hard edge.
func _draw_haze() -> void:
	var haze: Color = _tint(COLOR_HAZE)
	var rings: Array = [
		[_rect_corners(_lot_bounds.grow(24.0 * FOOT)), Color(haze, 0.0)],
		[_rect_corners(_lot_bounds.grow(70.0 * FOOT)), Color(haze, 0.32)],
		[_rect_corners(_lot_bounds.grow(130.0 * FOOT)), Color(haze, 0.88)],
		[_rect_corners(_lot_bounds.grow(6000.0 * FOOT)), Color(haze, 0.88)],
	]
	for ring: int in rings.size() - 1:
		var inner: Array[Vector2] = rings[ring][0]
		var outer: Array[Vector2] = rings[ring + 1][0]
		var c0: Color = rings[ring][1]
		var c1: Color = rings[ring + 1][1]
		for i: int in 4:
			var j: int = (i + 1) % 4
			_cv.draw_polygon(PackedVector2Array([inner[i], inner[j], outer[j], outer[i]]), PackedColorArray([c0, c0, c1, c1]))


## Low warm sunlight washing in from the sun's side at the start and end of the day.
func _draw_golden_light() -> void:
	var strength: float = _golden * (1.0 - _night)
	if strength < 0.02:
		return
	var sun: Vector2 = Vector2(-1.0, -0.5).normalized() * _turn * (1.0 if simulation.clock.minute_of_day > 750 else -1.0)
	var centre: Vector2 = map_rect.get_center()
	var corners: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(Look.screen.x, 0), Look.screen, Vector2(0, Look.screen.y)])
	var colors: PackedColorArray = PackedColorArray()
	for corner: Vector2 in corners:
		var t: float = clampf((corner - centre).normalized().dot(sun) * 0.5 + 0.5, 0.0, 1.0)
		colors.append(Color(1.0, 0.70, 0.36, strength * (0.03 + 0.22 * t * t)))
	_cv.draw_polygon(corners, colors)


## A soft darkening toward the edges of the map, like an old photograph.
func _draw_vignette() -> void:
	# The fade reaches further in on a larger frame (the postcard view), so
	# it stays as soft for its size.
	var outer: Rect2 = map_rect.grow(22.0)
	var inner: Rect2 = map_rect.grow(-clampf(minf(map_rect.size.x, map_rect.size.y) * 0.163, 40.0, 130.0))
	var edge: Color = Color(0.06, 0.08, 0.10, 0.22 + 0.10 * _night)
	var none: Color = Color(edge, 0.0)
	var o: Array[Vector2] = [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]
	var n: Array[Vector2] = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i: int in 4:
		var j: int = (i + 1) % 4
		_cv.draw_polygon(PackedVector2Array([n[i], n[j], o[j], o[i]]), PackedColorArray([none, none, edge, edge]))
	_cv.draw_rect(Rect2(0, 0, Look.screen.x, outer.position.y), edge)
	_cv.draw_rect(Rect2(0, outer.end.y, Look.screen.x, Look.screen.y - outer.end.y), edge)
	_cv.draw_rect(Rect2(0, outer.position.y, outer.position.x, outer.size.y), edge)
	_cv.draw_rect(Rect2(outer.end.x, outer.position.y, Look.screen.x - outer.end.x, outer.size.y), edge)


# --- Trees, shrubs, lamps, cars, fences ----------------------------------------

func _draw_tree(tree: Dictionary) -> void:
	var at: Vector2 = _iso(tree["x"], tree["y"])
	var size: float = float(tree["size"]) * _scale
	var shade: float = float(tree["shade"])
	var leaf: Color = Color(0.30, 0.50, 0.26).lerp(Color(0.42, 0.58, 0.28), shade)
	if _autumn > 0.0:
		leaf = leaf.lerp(_turned_leaf(tree), _autumn)
	_cv.draw_line(at, at - Vector2(0, size * 1.1), _tint(COLOR_TRUNK), maxf(2.0, size * 0.18))
	if tree["evergreen"]:
		var dark: Color = _tint(Color(0.20, 0.38, 0.26))
		for layer: int in 3:
			var base: float = size * (0.5 + 0.55 * float(layer))
			var width: float = size * (0.85 - 0.22 * float(layer))
			_fill(PackedVector2Array([at - Vector2(width, base), at - Vector2(-width, base), at - Vector2(0, base + size * 0.95)]),
				dark.lightened(0.08 * float(layer)))
			if _snowy:
				# Snow lying on the tips of the boughs.
				var tip: Vector2 = at - Vector2(0, base + size * 0.95)
				_fill(PackedVector2Array([tip, tip.lerp(at - Vector2(width, base), 0.62), tip.lerp(at - Vector2(0, base), 0.42), tip.lerp(at - Vector2(-width, base), 0.62)]), _tint(SNOW.darkened(0.04 * float(2 - layer))))
		return
	var centre: Vector2 = at - Vector2(0, size * 1.45)
	var blossom: int = tree.get("blossom", -1)
	if _bare:
		_draw_bare_tree(at, size)
		return
	if _spring and blossom >= 0:
		# A flowering tree in bloom: a soft pink or white crown scattered with petals.
		var bloom: Color = BLOSSOMS[blossom]
		_cv.draw_circle(centre + Vector2(size * 0.15, size * 0.12), size, _tint(bloom.darkened(0.22)))
		_cv.draw_circle(centre - Vector2(size * 0.35, size * 0.05), size * 0.72, _tint(bloom.darkened(0.10)))
		_cv.draw_circle(centre + Vector2(size * 0.32, -size * 0.18), size * 0.68, _tint(bloom))
		_cv.draw_circle(centre - Vector2(size * 0.08, size * 0.42), size * 0.55, _tint(bloom.lightened(0.10)))
		var light_petal: Color = _tint(bloom.lightened(0.35))
		var dark_petal: Color = _tint(bloom.darkened(0.3))
		var fallen: Color = _tint(Color(bloom, 0.8))
		for speck: Vector2 in tree["specks"]:
			_dot(centre + speck * size * 0.8, maxf(0.8, size * 0.07), light_petal if speck.y < 0.0 else dark_petal)
		# A few petals fallen on the grass beneath.
		for speck: Vector2 in tree["specks"]:
			_dot(at + Vector2(speck.x * size * 1.1, speck.y * size * 0.35 + size * 0.1), maxf(0.7, size * 0.04), fallen)
		return
	_cv.draw_circle(centre + Vector2(size * 0.15, size * 0.12), size, _tint(leaf.darkened(0.25)))
	_cv.draw_circle(centre - Vector2(size * 0.35, size * 0.05), size * 0.72, _tint(leaf.darkened(0.08)))
	_cv.draw_circle(centre + Vector2(size * 0.32, -size * 0.18), size * 0.68, _tint(leaf))
	_cv.draw_circle(centre - Vector2(size * 0.08, size * 0.42), size * 0.55, _tint(leaf.lightened(0.12)))
	if _autumn > 0.3:
		# Leaves fallen on the grass beneath.
		var fallen: Color = _tint(_turned_leaf(tree))
		var salt: int = absi(int(tree["x"]) * 7 + int(tree["y"]) * 13)
		for index: int in int(16.0 * _autumn):
			var angle: float = float((salt + index * 137) % 360) * PI / 180.0
			var reach: float = size * (0.35 + float((salt / 3 + index * 53) % 100) / 100.0)
			_dot(at + Vector2(cos(angle) * reach, sin(angle) * reach * 0.45), maxf(0.8, size * 0.05), fallen)


## A tree that has dropped its leaves: a trunk and forking boughs.
func _draw_bare_tree(at: Vector2, size: float) -> void:
	var bark: Color = _tint(COLOR_TRUNK.lightened(0.05))
	var fork: Vector2 = at - Vector2(0, size * 1.05)
	for bough: Array in [[-0.62, 0.95], [-0.28, 1.25], [0.06, 1.38], [0.36, 1.18], [0.70, 0.88]]:
		var end: Vector2 = fork + Vector2(float(bough[0]) * size, -float(bough[1]) * size * 0.85)
		_cv.draw_line(fork, end, bark, maxf(1.2, size * 0.075), true)
		var way: Vector2 = end - fork
		for twig: Array in [[0.45, 0.55], [0.62, -0.5], [0.78, 0.42]]:
			var from: Vector2 = fork + way * float(twig[0])
			_cv.draw_line(from, from + way.rotated(float(twig[1])) * 0.40, bark, maxf(0.8, size * 0.035), true)
		if _snowy:
			_cv.draw_line(fork + way * 0.25 - Vector2(0, size * 0.04), end - Vector2(0, size * 0.04), _tint(SNOW), maxf(0.8, size * 0.035), true)


## A few petals let go from a tree in bloom and drift down on the breeze, by
## day. Invented decoration: where and when each falls comes from the tree's
## place and the wall clock, never from the simulation.
func _draw_petals(tree: Dictionary) -> void:
	var fade: float = clampf(1.0 - _night * 2.0, 0.0, 1.0)
	if fade <= 0.0:
		return
	var at: Vector2 = _iso(tree["x"], tree["y"])
	var size: float = float(tree["size"]) * _scale
	var centre: Vector2 = at - Vector2(0, size * 1.45)
	var color: Color = _tint(BLOSSOMS[int(tree["blossom"])].lightened(0.2) if _spring else _turned_leaf(tree))
	var salt: int = absi(int(tree["x"]) * 73856093 ^ int(tree["y"]) * 19349663)
	var now: int = Time.get_ticks_msec()
	var petal_size: float = maxf(1.0, size * 0.06)
	for petal: int in 3:
		var key: int = (salt >> (petal * 5)) & 1023
		var period: int = 5200 + key * 3
		var t: float = float((now + key * 37 + petal * 2100) % period) / float(period)
		var drift: float = 1.0 if (key & 1) == 0 else -1.0
		var start: Vector2 = centre + Vector2((float(key % 17) / 8.0 - 1.0) * size * 0.6, (float(key % 11) / 10.0 - 0.3) * size * 0.5)
		var fall: Vector2 = Vector2(drift * t * size * 1.3 + sin(t * TAU * 1.5 + float(key)) * size * 0.18, t * (at.y - start.y + size * 0.15))
		var alpha: float = fade * minf(1.0, t * 8.0) * minf(1.0, (1.0 - t) * 4.0)
		var spin: float = float(now) / 260.0 + float(key)
		var tip: Vector2 = Vector2(cos(spin), sin(spin) * 0.5) * petal_size
		_cv.draw_line(start + fall - tip, start + fall + tip, Color(color, 0.9 * alpha), maxf(1.0, petal_size * 0.9))


## Moths circling a lit street lamp after dark: pale specks on wobbling loops.
func _draw_moths(lamp: Dictionary) -> void:
	var strength: float = clampf((_night - 0.25) / 0.5, 0.0, 1.0)
	var head: Vector2 = _iso(lamp["x"], lamp["y"]) - Vector2(0, 13.0 * FOOT * _scale)
	var bulb: Vector2 = head + Vector2(3.0 * _zoom, 2.5)
	var salt: int = absi(int(lamp["x"]) * 83492791 ^ int(lamp["y"]) * 2654435)
	var now: float = float(Time.get_ticks_msec())
	var reach: float = 5.0 * sqrt(_zoom)
	for moth: int in 2 + salt % 2:
		var phase: float = float((salt >> (moth * 4)) & 63) / 10.0
		var speed: float = 300.0 + float((salt >> (moth * 3)) & 127)
		var angle: float = now / speed + phase
		var wobble: float = sin(now / 97.0 + phase * 3.0)
		var spot: Vector2 = bulb + Vector2(cos(angle) * reach * (1.0 + 0.3 * wobble), sin(angle * 1.3) * reach * 0.7 + wobble * 1.5)
		var wing: float = (0.6 + 0.6 * absf(sin(now / 45.0 + phase))) * maxf(1.0, sqrt(_zoom) * 0.8)
		_cv.draw_line(spot - Vector2(wing, 0), spot + Vector2(wing, 0), Color(1.0, 0.96, 0.82, 0.85 * strength), 1.0)


func _draw_shrub(shrub: Dictionary) -> void:
	var at: Vector2 = _iso(shrub["x"], shrub["y"])
	var size: float = float(shrub["size"]) * _scale
	var leaf: Color = Color(0.28, 0.46, 0.25).lerp(Color(0.38, 0.52, 0.27), float(shrub["shade"]))
	_cv.draw_circle(at - Vector2(0, size * 0.7), size, _tint(leaf))
	_cv.draw_circle(at - Vector2(size * 0.3, size * 1.0), size * 0.55, _tint(SNOW if _snowy else leaf.lightened(0.10)))


func _draw_lamp(lamp: Dictionary) -> void:
	var at: Vector2 = _iso(lamp["x"], lamp["y"])
	var height: float = 13.0 * FOOT * _scale
	var head: Vector2 = at - Vector2(0, height)
	_cv.draw_line(at, head, _tint(Color(0.22, 0.22, 0.24)), maxf(1.5, 1.2 * _zoom))
	_cv.draw_line(head, head + Vector2(3.0 * _zoom, 1.0), _tint(Color(0.22, 0.22, 0.24)), maxf(1.5, 1.2 * _zoom))
	var lit: bool = _night > 0.25 and not _blackout
	var bulb: Color = Color(1.0, 0.92, 0.62) if lit else _tint(Color(0.85, 0.85, 0.80))
	if lit:
		for ring: int in 3:
			_cv.draw_circle(head + Vector2(3.0 * _zoom, 3.0), (9.0 - 2.5 * ring) * _zoom, Color(1.0, 0.85, 0.45, 0.10))
	_cv.draw_circle(head + Vector2(3.0 * _zoom, 2.5), maxf(2.0, 1.8 * _zoom), bulb)


## A boxy parked car. Its width and height are drawn from three visible faces.
func _draw_box(x0: float, y0: float, x1: float, y1: float, z0: float, z1: float, color: Color) -> void:
	var edge: Color = _tint(color.darkened(0.45))
	_face(PackedVector2Array([_p3(x0, y0, z0), _p3(x1, y0, z0), _p3(x1, y0, z1), _p3(x0, y0, z1)]), _tint(color), edge)
	_face(PackedVector2Array([_p3(x1, y0, z0), _p3(x1, y1, z0), _p3(x1, y1, z1), _p3(x1, y0, z1)]), _tint(color.darkened(0.18)), edge)
	_face(PackedVector2Array([_p3(x0, y0, z1), _p3(x1, y0, z1), _p3(x1, y1, z1), _p3(x0, y1, z1)]), _tint(color.lightened(0.15)), edge)


func _draw_car(car: Dictionary) -> void:
	var half_long: float = 8.0 * FOOT
	var half_wide: float = 3.2 * FOOT
	var x: float = car["x"]
	var y: float = car["y"]
	var paint: Color = car["paint"]
	var hx: float = half_long if car["along_x"] else half_wide
	var hy: float = half_wide if car["along_x"] else half_long
	_ellipse(_iso(x, y), maxf(hx, hy) * _scale * 1.2, 0.45, Color(0, 0, 0, 0.18 * (1.0 - _night * 0.5)))
	_draw_box(x - hx, y - hy, x + hx, y + hy, 1.0 * FOOT, 3.4 * FOOT, paint)
	var cx: float = hx * 0.5 if car["along_x"] else hx * 0.9
	var cy: float = hy * 0.9 if car["along_x"] else hy * 0.5
	_draw_box(x - cx - (FOOT if car["along_x"] else 0.0), y - cy, x + cx - (FOOT if car["along_x"] else 0.0), y + cy, 3.4 * FOOT, 5.0 * FOOT, Color(0.96, 0.95, 0.90))
	if _snowy:
		# Snow on the roof, as deep as it lies.
		var back: float = FOOT if car["along_x"] else 0.0
		_draw_box(x - cx - back, y - cy, x + cx - back, y + cy, 5.0 * FOOT, 5.0 * FOOT + clampf(float(_depth) * 0.12, 1.5, 14.0), SNOW)
	# Wheels.
	for along: float in [-0.6, 0.6]:
		var wx: float = x + (hx * along if car["along_x"] else hx)
		var wy: float = y - (hy if car["along_x"] else -hy * along)
		_cv.draw_circle(_p3(wx, wy, 1.0 * FOOT), maxf(1.5, 1.1 * FOOT * _scale), _tint(Color(0.12, 0.12, 0.12)))


func _draw_fence(index: int) -> void:
	var fence: Array = _fences[index]
	var a: Vector2 = fence[0]
	var b: Vector2 = fence[1]
	var height: float = 3.0 * FOOT
	# The pickets, as one batch of lines.
	var pickets: PackedVector2Array = PackedVector2Array()
	var step: float = (1.0 if _zoom >= 2.2 else (2.0 if _zoom >= 1.4 else 4.0)) * FOOT
	var length: float = a.distance_to(b)
	var at: float = 0.0
	while at <= length:
		var p: Vector2 = a.lerp(b, at / length)
		pickets.append(_p3(p.x, p.y, 0.0))
		pickets.append(_p3(p.x, p.y, height))
		at += step
	_cv.draw_line(_p3(a.x, a.y, height * 0.7), _p3(b.x, b.y, height * 0.7), _tint(COLOR_FENCE.darkened(0.25)), maxf(1.0, 0.25 * FOOT * _scale))
	if _depth >= 10:
		# Snow heaped along the foot of the fence.
		_cv.draw_line(_p3(a.x, a.y, height * 0.10), _p3(b.x, b.y, height * 0.10), _tint(SNOW), clampf(float(_depth) * 0.11, 2.0, 20.0) * _scale)
	if pickets.size() >= 2:
		_cv.draw_multiline(pickets, _tint(COLOR_FENCE), maxf(1.0, 0.3 * FOOT * _scale))


func _draw_flowers(bed: Dictionary) -> void:
	var x: float = bed["x"]
	var y: float = bed["y"]
	var radius: float = clampf(0.6 * FOOT * _scale, 1.4, 3.6)
	var lift: Vector2 = Vector2(0, 0.6 * FOOT * _scale)
	var leaf: Color = _tint(Color(0.26, 0.44, 0.22))
	for dot: Array in bed["dots"]:
		var at: Vector2 = _iso(x + float(dot[0]), y + float(dot[1]))
		_dot(at, radius * 1.2, leaf)
		_dot(at - lift, radius, _tint(dot[2]))


func _draw_mailbox(mailbox: Dictionary) -> void:
	var x: float = mailbox["x"]
	var y: float = mailbox["y"]
	var along: Vector2 = mailbox["along"]
	var post: Color = _tint(Color(0.45, 0.35, 0.25))
	_cv.draw_line(_p3(x, y, 0.0), _p3(x, y, 3.4 * FOOT), post, maxf(1.5, 0.35 * FOOT * _scale))
	var hx: float = 0.5 * FOOT if absf(along.x) < absf(along.y) else 0.9 * FOOT
	var hy: float = 0.9 * FOOT if absf(along.x) < absf(along.y) else 0.5 * FOOT
	_draw_box(x - hx, y - hy, x + hx, y + hy, 3.4 * FOOT, 4.4 * FOOT, mailbox["paint"])
	# The little red flag.
	var flag: Vector2 = _p3(x + hx, y - hy, 4.4 * FOOT)
	var flag_size: float = maxf(2.0, 0.7 * FOOT * _scale)
	_cv.draw_line(flag, flag - Vector2(0, flag_size * 1.4), _tint(CHERRY), maxf(1.0, flag_size * 0.4))
	_cv.draw_rect(Rect2(flag - Vector2(0, flag_size * 1.4), Vector2(flag_size, flag_size * 0.6)), _tint(CHERRY))


func _draw_clothesline(line: Dictionary) -> void:
	var a: Vector2 = line["a"]
	var b: Vector2 = line["b"]
	var high: float = 6.0 * FOOT
	var sag: float = 0.7 * FOOT
	var post: Color = _tint(Color(0.55, 0.52, 0.48))
	var width: float = maxf(1.2, 0.3 * FOOT * _scale)
	_cv.draw_line(_p3(a.x, a.y, 0.0), _p3(a.x, a.y, high), post, width)
	_cv.draw_line(_p3(b.x, b.y, 0.0), _p3(b.x, b.y, high), post, width)
	var rope: PackedVector2Array = PackedVector2Array()
	for step: int in 9:
		var t: float = float(step) / 8.0
		var p: Vector2 = a.lerp(b, t)
		rope.append(_p3(p.x, p.y, high - sag * sin(t * PI)))
	_cv.draw_polyline(rope, _tint(Color(0.85, 0.83, 0.78)), 1.0, true)
	var sway: float = sin(float(Time.get_ticks_msec()) / 900.0)
	var dir: Vector2 = (b - a).normalized()
	for item: Array in line["items"]:
		var t: float = item[0]
		var p: Vector2 = a.lerp(b, t)
		var q: Vector2 = p + dir * float(item[1])
		var tq: float = t + float(item[1]) / a.distance_to(b)
		var top_p: float = high - sag * sin(t * PI)
		var top_q: float = high - sag * sin(tq * PI)
		var drop: float = item[2]
		var swing: Vector2 = Vector2(sway * 1.2 * _scale * FOOT * 0.3, 0)
		var cloth: PackedVector2Array = PackedVector2Array([
			_p3(p.x, p.y, top_p), _p3(q.x, q.y, top_q),
			_p3(q.x, q.y, top_q - drop) + swing, _p3(p.x, p.y, top_p - drop) + swing])
		var color: Color = item[3]
		_face(cloth, _tint(color), _tint(color.darkened(0.3)))


## Soft grey puffs from the chimneys of houses where someone is up around
## breakfast, dinner and supper, or the furnace is going in the early morning.
func _draw_smoke() -> void:
	var minute: int = simulation.clock.minute_of_day
	var cooking: bool = false
	for window: Vector2i in SMOKE_TIMES:
		if minute >= window.x and minute <= window.y:
			cooking = true
	if not cooking:
		return
	var now: float = float(Time.get_ticks_msec())
	var grey: Color = Color(0.86, 0.86, 0.85).lerp(_ambient, 0.35)
	for building_id: String in _chimneys:
		if not _anyone_awake(building_id):
			continue
		var top: Vector3 = _chimneys[building_id]
		var mouth: Vector2 = _p3(top.x, top.y, top.z)
		var offset: float = float(absi(building_id.hash()) % 1000) / 1000.0
		for puff: int in 6:
			var phase: float = fmod(now / 3200.0 + offset + float(puff) / 6.0, 1.0)
			var rise: float = phase * 46.0 * sqrt(_zoom)
			var drift: Vector2 = Vector2(phase * phase * 22.0 * sqrt(_zoom) + sin(now / 700.0 + float(puff)) * 2.0, -rise)
			var radius: float = (2.5 + phase * 7.5) * sqrt(_zoom)
			var alpha: float = 0.5 * (1.0 - phase) * clampf(phase * 6.0, 0.0, 1.0)
			_cv.draw_circle(mouth + drift, radius, Color(grey, alpha))


## Large, faint cloud shadows sliding across the ground by day.
func _draw_cloud_shadows() -> void:
	var minute: float = float(simulation.clock.minute_of_day)
	var day: float = clampf((minute - 420.0) / 60.0, 0.0, 1.0) * clampf((1080.0 - minute) / 60.0, 0.0, 1.0)
	day *= 1.0 - _grey
	if day <= 0.01:
		return
	var seconds: float = float(Time.get_ticks_msec()) / 1000.0
	var travel: Vector2 = Vector2(1.0, -0.45).normalized() * 3.0 * FOOT * seconds
	var span: Vector2 = _world_bounds.size
	var shade: Color = Color(0.08, 0.12, 0.10, 0.06 * day)
	for cloud: Dictionary in _clouds:
		var x: float = _world_bounds.position.x + fposmod(float(cloud["x"]) + travel.x - _world_bounds.position.x, span.x)
		var y: float = _world_bounds.position.y + fposmod(float(cloud["y"]) + travel.y - _world_bounds.position.y, span.y)
		for blob: Array in cloud["blobs"]:
			_ellipse(_iso(x + float(blob[0]), y + float(blob[1])), float(blob[2]) * _scale, 0.5, shade)


# --- Gatherings on the street (P-068) ----------------------------------------
# Invented decoration for an invented event.

func _draw_party() -> void:
	var one: Dictionary = StreetEvents.now(simulation)
	if one.is_empty():
		return
	var front: Array = StreetEvents.middle(simulation)
	var at: Vector2 = _shown(front[0], front[1])
	var x: Vector2 = Vector2(FOOT, 0)
	var y: Vector2 = Vector2(0, FOOT)
	match str(one["look"]):
		"cookout":
			_draw_table(at + x * 2.4, Color(0.80, 0.24, 0.20))
			# A kettle of coals on legs, with its smoke.
			var pit: Vector2 = at - x * 3.4
			for leg: Vector2 in [x * 0.7, -x * 0.7, y * 0.7]:
				_cv.draw_line(_pv(pit + leg, 0), _pv(pit + leg * 0.6, 2.2 * FOOT), _tint(Color(0.2, 0.2, 0.2)), 1.5)
			_ellipse(_pv(pit, 2.4 * FOOT), 1.5 * FOOT * _scale, 0.6, _tint(Color(0.24, 0.23, 0.23)))
			_ellipse(_pv(pit, 2.7 * FOOT), 1.2 * FOOT * _scale, 0.55, Color(0.95, 0.42, 0.16))
			for puff: int in 5:
				var t: float = fposmod(float(Time.get_ticks_msec()) / 2600.0 + float(puff) * 0.2, 1.0)
				_cv.draw_circle(_pv(pit, (3.0 + 7.0 * t) * FOOT) + Vector2(sin(t * 6.0 + float(puff)) * 3.0, 0), (0.5 + 0.9 * t) * FOOT * _scale, Color(0.86, 0.86, 0.86, 0.40 * (1.0 - t)))
		"stand":
			_draw_table(at, Color(0.95, 0.80, 0.30))
			for side: float in [-2.6, 2.6]:
				_cv.draw_line(_pv(at + x * side, 0), _pv(at + x * side, 7.0 * FOOT), _tint(Color(0.55, 0.40, 0.25)), maxf(1.5, 0.3 * FOOT * _scale))
			_face(PackedVector2Array([_pv(at - x * 2.8, 5.6 * FOOT), _pv(at + x * 2.8, 5.6 * FOOT), _pv(at + x * 2.8, 7.4 * FOOT), _pv(at - x * 2.8, 7.4 * FOOT)]), _tint(Color(0.97, 0.94, 0.80)), _tint(COLOR_OUTLINE))
			_ellipse(_pv(at, 6.5 * FOOT), 0.7 * FOOT * _scale, 1.0, _tint(Color(0.96, 0.82, 0.20)))
		"leaves":
			for index: int in 90:
				var angle: float = float(index * 137 % 360) * PI / 180.0
				var far: float = sqrt(float(index % 30) / 30.0) * 4.2
				var high: float = maxf(0.0, 2.6 - far * 0.62) * float(index % 7) / 6.0
				_dot(_pv(at + (x * cos(angle) + y * sin(angle)) * far, high * FOOT), maxf(1.2, 0.36 * FOOT * _scale), _tint(TURNED_LEAVES[index % TURNED_LEAVES.size()]))
		"shovels":
			for heap: Array in [[-3.6, 0.0, 2.4], [3.2, 1.2, 2.9], [0.4, -2.6, 1.8]]:
				var foot: Vector2 = at + x * float(heap[0]) + y * float(heap[1])
				_ellipse(_pv(foot, 0), float(heap[2]) * FOOT * _scale * 1.15, 0.55, _tint(SNOW.darkened(0.16)))
				_ellipse(_pv(foot, 0.9 * FOOT), float(heap[2]) * FOOT * _scale * 0.9, 0.62, _tint(SNOW))
			var stuck: Vector2 = at + x * 3.2 + y * 1.2
			_cv.draw_line(_pv(stuck, 1.0 * FOOT), _pv(stuck + x * 0.8, 6.0 * FOOT), _tint(Color(0.55, 0.38, 0.22)), maxf(1.5, 0.25 * FOOT * _scale))
		"brooms":
			# Leaning on a barrel.
			_draw_prism([at - x * 1.1 - y * 1.1, at + x * 1.1 - y * 1.1, at + x * 1.1 + y * 1.1, at - x * 1.1 + y * 1.1], 0.0, 3.0 * FOOT, Color(0.50, 0.36, 0.24), Color(0.66, 0.58, 0.46))
			for side: float in [-1.7, -0.5, 0.8]:
				var foot: Vector2 = at + x * side - y * 1.6
				_cv.draw_line(_pv(foot, 1.2 * FOOT), _pv(foot + x * 0.7, 5.2 * FOOT), _tint(Color(0.62, 0.45, 0.28)), maxf(1.5, 0.22 * FOOT * _scale))
				_fill(PackedVector2Array([_pv(foot - x * 0.6, 0), _pv(foot + x * 0.6, 0), _pv(foot + x * 0.25, 1.4 * FOOT), _pv(foot - x * 0.15, 1.4 * FOOT)]), _tint(Color(0.86, 0.72, 0.38)))
		"lights":
			var tops: Array[Vector2] = []
			for post: Vector2 in [-x * 6.5 - y * 2.0, y * 1.0, x * 6.5 - y * 2.0]:
				_cv.draw_line(_pv(at + post, 0), _pv(at + post, 9.0 * FOOT), _tint(Color(0.35, 0.28, 0.22)), maxf(1.5, 0.3 * FOOT * _scale))
				tops.append(_pv(at + post, 9.0 * FOOT))
			for span: int in 2:
				for index: int in 9:
					var t: float = float(index) / 8.0
					var hung: Vector2 = tops[span].lerp(tops[span + 1], t) + Vector2(0, sin(t * PI) * 1.7 * FOOT * _scale)
					var glow: Color = [Color(1.0, 0.82, 0.42), Color(0.95, 0.45, 0.32), Color(0.55, 0.80, 0.55)][index % 3]
					_cv.draw_circle(hung, 1.5 * FOOT * _scale, Color(glow, 0.16))
					_dot(hung, maxf(1.6, 0.42 * FOOT * _scale), glow)


# --- What goes on from day to day (P-074) --------------------------------------

## The incident to be seen on the street, or {}.
func _incident_shown() -> Dictionary:
	var one: Dictionary = GoingsOn.now(simulation)
	return {} if one.is_empty() or GoingsOn.is_indoors(simulation, one) else one


## What an incident looks like (incidents.json).
func _incident_look(one: Dictionary) -> String:
	return str(GoingsOn.incident(simulation.world, one["id"]).get("look", ""))


func _bar(from: Vector2, to: Vector2, color: Color, feet_wide: float) -> void:
	_cv.draw_line(from, to, _tint(color), maxf(1.4, feet_wide * FOOT * _scale), true)


## What an incident is about, in the middle of those it is about. Each is
## drawn small and plain, to be made out from above.
func _draw_incident() -> void:
	var one: Dictionary = _incident_shown()
	if one.is_empty():
		return
	var at: Vector2 = _shown(one["x"], one["y"])
	var x: Vector2 = Vector2(FOOT, 0)
	var y: Vector2 = Vector2(0, FOOT)
	var beat: float = float(Time.get_ticks_msec()) / 1000.0
	var red: Color = Color(0.80, 0.24, 0.20)
	var gold: Color = Color(0.93, 0.74, 0.28)
	var teal: Color = Color(0.25, 0.50, 0.55)
	var wood: Color = Color(0.58, 0.40, 0.25)
	var f: float = FOOT * _scale
	match _incident_look(one):
		"kite":
			var top: Vector2 = _pv(at, 15.0 * FOOT) + Vector2(sin(beat * 1.3) * 0.8 * f, 0)
			_face(PackedVector2Array([top + Vector2(0, -2.0 * f), top + Vector2(1.3 * f, 0), top + Vector2(0, 2.2 * f), top + Vector2(-1.3 * f, 0)]), _tint(red), _tint(COLOR_OUTLINE))
			_cv.draw_line(top + Vector2(0, -2.0 * f), top + Vector2(0, 2.2 * f), _tint(PAPER), 1.2)
			var tail: PackedVector2Array = PackedVector2Array()
			for bit: int in 9:
				tail.append(top + Vector2(sin(beat * 2.0 + float(bit) * 0.8) * 0.5 * f, (2.2 + 0.7 * float(bit)) * f))
			_cv.draw_polyline(tail, _tint(gold), 1.4, true)
		"ball":
			for shard: int in 7:
				var angle: float = float(shard) * 0.9
				var place: Vector2 = _pv(at + (x * cos(angle) + y * sin(angle)) * (1.0 + 0.35 * float(shard % 3)), 0)
				_fill(PackedVector2Array([place, place + Vector2(0.5 * f, -0.3 * f), place + Vector2(0.3 * f, 0.25 * f)]), Color(0.80, 0.93, 0.98, 0.9))
			_dot(_pv(at + y * 1.4, 0.5 * FOOT), 0.55 * f, _tint(red))
		"cat":
			var sits: Vector2 = _pv(at, 12.0 * FOOT)
			_bar(sits + Vector2(-2.4 * f, 0.7 * f), sits + Vector2(2.2 * f, 0.5 * f), wood, 0.4)
			_ellipse(sits, 0.95 * f, 0.75, _tint(Color(0.35, 0.33, 0.33)))
			_dot(sits + Vector2(0.8 * f, -0.7 * f), 0.55 * f, _tint(Color(0.35, 0.33, 0.33)))
			_cv.draw_arc(sits + Vector2(-1.2 * f, 0.3 * f), 0.8 * f, 0.6 + 0.3 * sin(beat * 3.0), 2.6, 10, _tint(Color(0.35, 0.33, 0.33)), maxf(1.2, 0.3 * f), true)
		"groceries":
			for fruit: int in 11:
				var angle: float = float(fruit * 137 % 360) * PI / 180.0
				_dot(_pv(at + (x * cos(angle) * 1.5 + y * sin(angle)) * (0.8 + 0.28 * float(fruit % 8)), 0.25 * FOOT), maxf(1.4, 0.33 * f), _tint([Color(0.68, 0.52, 0.33), red, Color(0.55, 0.66, 0.30)][fruit % 5 % 3]))
			_fill(PackedVector2Array([_pv(at - x * 0.9, 0), _pv(at + x * 0.7, 0), _pv(at + x * 1.0, 1.3 * FOOT), _pv(at - x * 0.5, 1.5 * FOOT)]), _tint(Color(0.80, 0.66, 0.46)))
		"hood":
			for wheel: float in [-3.4, 3.4]:
				_dot(_pv(at + x * wheel + y * 1.9, 1.0 * FOOT), 1.05 * f, _tint(Color(0.14, 0.14, 0.15)))
			_draw_prism([at - x * 5.6 - y * 2.2, at + x * 5.6 - y * 2.2, at + x * 5.6 + y * 2.2, at - x * 5.6 + y * 2.2], 0.9 * FOOT, 3.0 * FOOT, teal.darkened(0.12), teal)
			_draw_prism([at - x * 3.6 - y * 1.9, at + x * 1.4 - y * 1.9, at + x * 1.4 + y * 1.9, at - x * 3.6 + y * 1.9], 3.0 * FOOT, 5.0 * FOOT, Color(0.70, 0.84, 0.88), teal.lightened(0.1))
			for side: float in [-1.7, 1.7]:
				_dot(_pv(at + x * 5.6 + y * side, 2.2 * FOOT), 0.4 * f, _tint(Color(1.0, 0.95, 0.72)))
			_face(PackedVector2Array([_pv(at + x * 1.8 - y * 2.0, 3.1 * FOOT), _pv(at + x * 1.8 + y * 2.0, 3.1 * FOOT), _pv(at + x * 3.4 + y * 2.0, 6.0 * FOOT), _pv(at + x * 3.4 - y * 2.0, 6.0 * FOOT)]), _tint(teal.lightened(0.12)), _tint(COLOR_OUTLINE))
			for puff: int in 4:
				var t: float = fposmod(beat * 0.4 + float(puff) * 0.25, 1.0)
				_cv.draw_circle(_pv(at + x * 4.4, (3.4 + 6.0 * t) * FOOT), (0.4 + 1.0 * t) * f, Color(0.9, 0.9, 0.9, 0.45 * (1.0 - t)))
		"words":
			for side: int in 2:
				var said: Vector2 = _pv(at + x * (-2.8 if side == 0 else 2.8), 8.6 * FOOT)
				if int(beat * 1.6) % 2 == side:
					for ray: int in 5:
						var angle: float = -PI * (0.1 + 0.2 * float(ray))
						_cv.draw_line(said + Vector2.from_angle(angle) * 0.7 * f, said + Vector2.from_angle(angle) * 1.7 * f, CHERRY, maxf(1.6, 0.3 * f), true)
		"pie":
			_ellipse(_pv(at, 3.4 * FOOT), 1.1 * f, 0.5, _tint(Color(0.72, 0.74, 0.76)))
			_ellipse(_pv(at, 3.7 * FOOT), 0.9 * f, 0.5, _tint(Color(0.85, 0.60, 0.30)))
			for puff: int in 3:
				_cv.draw_arc(_pv(at + x * (float(puff) * 0.5 - 0.5), 4.6 * FOOT), 0.4 * f, -1.4 + sin(beat * 2.0), 1.0, 8, Color(1, 1, 1, 0.6), 1.2, true)
		"duck":
			_cv.draw_arc(_pv(at, 0.1 * FOOT), 1.1 * f, 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.6, true)
			_cv.draw_string(_font, _pv(at, 0.2 * FOOT) + Vector2(-0.45 * f, 0.55 * f), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(9, int(1.7 * f)), Color(1, 1, 1, 0.9))
		"wagon":
			for wheel: Vector2 in [-x * 1.4 + y * 0.8, x * 1.4 + y * 0.8]:
				_dot(_pv(at + wheel, 0.5 * FOOT), 0.52 * f, _tint(Color(0.16, 0.16, 0.17)))
			_draw_prism([at - x * 1.9 - y * 0.9, at + x * 1.9 - y * 0.9, at + x * 1.9 + y * 0.9, at - x * 1.9 + y * 0.9], 0.8 * FOOT, 1.6 * FOOT, red.darkened(0.12), red)
			_bar(_pv(at + x * 1.9, 1.0 * FOOT), _pv(at + x * 3.9, 2.6 * FOOT), Color(0.2, 0.2, 0.2), 0.18)
		"band":
			for pan: Array in [[-1.5, 0.3, 0.9], [0.0, 0.9, 1.1], [1.5, 0.2, 0.75]]:
				var foot: Vector2 = at + x * float(pan[0]) + y * float(pan[1])
				_ellipse(_pv(foot, 0.3 * FOOT), float(pan[2]) * f, 0.62, _tint(Color(0.50, 0.52, 0.55)))
				_ellipse(_pv(foot, 1.0 * FOOT), float(pan[2]) * f, 0.55, _tint(Color(0.78, 0.80, 0.82)))
			for note: int in 3:
				var t: float = fposmod(beat * 0.5 + float(note) * 0.33, 1.0)
				var up: Vector2 = _pv(at + x * (float(note) * 1.6 - 1.6), (5.0 + 5.0 * t) * FOOT)
				var ink: Color = Color(INK, 0.9 * (1.0 - t))
				_dot(up, maxf(1.5, 0.35 * f), ink)
				_cv.draw_line(up + Vector2(0.3 * f, 0), up + Vector2(0.3 * f, -1.2 * f), ink, 1.4, true)
		"sofa":
			_draw_prism([at - x * 3.0 - y * 1.2, at + x * 3.0 - y * 1.2, at + x * 3.0 + y * 1.2, at - x * 3.0 + y * 1.2], 0.6 * FOOT, 1.8 * FOOT, Color(0.60, 0.34, 0.42), Color(0.70, 0.42, 0.50))
			_draw_prism([at - x * 3.0 - y * 1.2, at + x * 3.0 - y * 1.2, at + x * 3.0 - y * 0.5, at - x * 3.0 - y * 0.5], 1.8 * FOOT, 3.4 * FOOT, Color(0.60, 0.34, 0.42), Color(0.70, 0.42, 0.50))
		"cement":
			_fill(PackedVector2Array([_pv(at - x * 2.6 - y * 1.6, 0), _pv(at + x * 2.6 - y * 1.6, 0), _pv(at + x * 2.6 + y * 1.6, 0), _pv(at - x * 2.6 + y * 1.6, 0)]), _tint(Color(0.66, 0.67, 0.68)))
			_bar(_pv(at - x * 0.4, 0.1 * FOOT), _pv(at + x * 1.2, 3.4 * FOOT), wood, 0.2)
		"washing":
			for shirt: int in 4:
				var drift: Vector2 = x * (float(shirt) * 2.0 - 3.0 + sin(beat * 0.9 + float(shirt)) * 0.8) + y * (float(shirt % 2) * 1.4 - 0.7)
				var c: Vector2 = _pv(at + drift, (1.0 + 2.2 * absf(sin(beat * 1.1 + float(shirt) * 1.7))) * FOOT)
				var cloth: Color = _tint([Color.WHITE, Color(0.70, 0.82, 0.92), Color(0.95, 0.86, 0.62), Color(0.92, 0.70, 0.68)][shirt])
				_fill(PackedVector2Array([c + Vector2(-0.6, 0.9) * f, c + Vector2(-0.6, -0.3) * f, c + Vector2(-1.2, 0.0) * f, c + Vector2(-0.9, -0.8) * f, c + Vector2(0.9, -0.8) * f, c + Vector2(1.2, 0.0) * f, c + Vector2(0.6, -0.3) * f, c + Vector2(0.6, 0.9) * f]), cloth)
		"skunk":
			_ellipse(_pv(at, 0.6 * FOOT), 1.1 * f, 0.6, _tint(Color(0.12, 0.12, 0.13)))
			_dot(_pv(at + x * 1.1, 0.8 * FOOT), 0.45 * f, _tint(Color(0.12, 0.12, 0.13)))
			_cv.draw_line(_pv(at - x * 0.9, 1.2 * FOOT), _pv(at + x * 0.9, 1.3 * FOOT), Color.WHITE, maxf(1.4, 0.28 * f), true)
			_ellipse(_pv(at - x * 1.3, 1.9 * FOOT), 0.6 * f, 1.5, _tint(Color(0.12, 0.12, 0.13)))
			_ellipse(_pv(at - x * 1.3, 2.0 * FOOT), 0.25 * f, 2.6, Color.WHITE)
		"hose":
			var line: PackedVector2Array = PackedVector2Array()
			for bend: int in 14:
				line.append(_pv(at - x * (3.6 - 0.45 * float(bend)) + y * sin(float(bend) * 0.9) * 0.9, 0.1 * FOOT))
			_cv.draw_polyline(line, _tint(Color(0.22, 0.48, 0.30)), maxf(1.6, 0.32 * f), true)
			for drop: int in 34:
				var t: float = fposmod(beat * 1.1 + float(drop) * 0.0294, 1.0)
				var way: float = float(drop * 53 % 17) / 16.0 - 0.5
				_dot(_pv(at + x * (2.4 + 5.0 * t) + y * way * 5.0 * t, (3.0 + 6.0 * t - 9.0 * t * t) * FOOT), maxf(1.0, 0.16 * f), Color(0.75, 0.90, 1.0, 0.9))
		"chalk":
			for square: int in 9:
				var c: Vector2 = at + x * (float(square) * 1.7 - 7.0)
				var box: PackedVector2Array = PackedVector2Array([_pv(c, 0), _pv(c + x * 1.5, 0), _pv(c + x * 1.5 + y * 1.5, 0), _pv(c + y * 1.5, 0), _pv(c, 0)])
				_cv.draw_polyline(box, Color(1, 1, 1, 0.85), maxf(1.2, 0.14 * f), true)
				if square % 3 == 1:
					_cv.draw_polyline(PackedVector2Array([_pv(c - y * 1.5, 0), _pv(c + x * 1.5 - y * 1.5, 0), _pv(c + x * 1.5, 0), _pv(c, 0), _pv(c - y * 1.5, 0)]), Color(1, 1, 1, 0.85), maxf(1.2, 0.14 * f), true)
		"bees":
			for bee: int in 46:
				var angle: float = beat * (1.5 + 0.1 * float(bee % 7)) + float(bee) * 2.4
				var far: float = 0.3 + 0.045 * float(bee)
				_dot(_pv(at + (x * cos(angle) + y * sin(angle)) * far, (7.0 + sin(angle * 1.7) * far) * FOOT), maxf(1.0, 0.15 * f), _tint(Color(0.35, 0.24, 0.05) if bee % 2 == 0 else gold))
		"ladder":
			for side: float in [-0.7, 0.7]:
				_bar(_pv(at + x * side + y * 1.6, 0), _pv(at + x * side - y * 0.6, 11.0 * FOOT), wood.lightened(0.15), 0.22)
			for rung: int in 9:
				var t: float = (float(rung) + 0.6) / 9.6
				_bar(_pv(at - x * 0.7 + y * (1.6 - 2.2 * t), 11.0 * FOOT * t), _pv(at + x * 0.7 + y * (1.6 - 2.2 * t), 11.0 * FOOT * t), wood.lightened(0.15), 0.16)
		"marbles":
			_cv.draw_arc(_pv(at, 0), 1.6 * f, 0.0, TAU, 28, Color(1, 1, 1, 0.8), 1.3, true)
			for marble: int in 7:
				_dot(_pv(at + (x * cos(float(marble) * 2.1) + y * sin(float(marble) * 2.1)) * 0.25 * float(marble), 0.1 * FOOT), maxf(1.4, 0.24 * f), _tint([red, teal, gold, Color(0.36, 0.45, 0.80)][marble % 4]))
		"grass":
			for blade: int in 24:
				var foot: Vector2 = at + x * (float(blade * 37 % 23) / 5.0 - 2.2) + y * (float(blade * 17 % 13) / 5.0 - 1.2)
				_cv.draw_line(_pv(foot, 0), _pv(foot, (0.8 + 0.1 * float(blade % 5)) * FOOT), _tint(Color(0.38, 0.58, 0.28)), maxf(1.0, 0.13 * f), true)
			_dot(_pv(at + x * 0.7, 0.3 * FOOT), maxf(1.2, 0.2 * f), Color.WHITE)
		"dog":
			var trot: float = sin(beat * 3.0) * 0.8
			var body: Vector2 = at + x * trot
			for leg: float in [-0.8, -0.4, 0.5, 0.9]:
				_bar(_pv(body + x * leg, 1.0 * FOOT), _pv(body + x * (leg + 0.25 * sin(beat * 9.0 + leg * 5.0)), 0), Color(0.52, 0.35, 0.20), 0.26)
			_ellipse(_pv(body, 1.4 * FOOT), 1.3 * f, 0.55, _tint(Color(0.60, 0.41, 0.24)))
			_dot(_pv(body + x * 1.5, 2.1 * FOOT), 0.62 * f, _tint(Color(0.60, 0.41, 0.24)))
			_bar(_pv(body - x * 1.2, 1.7 * FOOT), _pv(body - x * 1.9, (2.7 + 0.4 * sin(beat * 10.0)) * FOOT), Color(0.60, 0.41, 0.24), 0.28)
			_ellipse(_pv(body + x * 2.3, 1.8 * FOOT), 0.55 * f, 0.7, _tint(Color(0.72, 0.30, 0.22)))
		"icecream":
			_draw_prism([at - x * 1.3 - y * 1.0, at + x * 1.3 - y * 1.0, at + x * 1.3 + y * 1.0, at - x * 1.3 + y * 1.0], 0.0, 2.8 * FOOT, Color(0.85, 0.87, 0.88), Color(0.98, 0.93, 0.84))
			for cone: float in [-0.7, 0.0, 0.7]:
				_dot(_pv(at + x * cone, 3.2 * FOOT), 0.5 * f, _tint([Color(0.98, 0.80, 0.82), Color(1.0, 0.97, 0.86), Color(0.62, 0.42, 0.30)][int(cone + 1.0)]))
		"snowballs":
			for side: float in [-4.0, 4.0]:
				for lump: int in 5:
					_ellipse(_pv(at + x * side + y * (float(lump) - 2.0), 0.7 * FOOT), 0.9 * f, 0.8, _tint(SNOW.darkened(0.04 * float(lump % 2 + 1))))
			for ball: int in 4:
				var t: float = fposmod(beat * 0.9 + float(ball) * 0.27, 1.0)
				var way: float = 1.0 if ball % 2 == 0 else -1.0
				_dot(_pv(at + x * way * (8.0 * t - 4.0) + y * (float(ball) - 1.5) * 0.7, (3.0 + 8.0 * t - 8.0 * t * t) * FOOT), maxf(1.6, 0.36 * f), Color.WHITE)
		"snowman":
			for part: Array in [[1.3, 1.5], [3.4, 1.1], [5.0, 0.75]]:
				_dot(_pv(at, float(part[0]) * FOOT), float(part[1]) * f, _tint(SNOW.darkened(0.10)))
				_dot(_pv(at, float(part[0]) * FOOT) + Vector2(-0.12, -0.12) * f, float(part[1]) * 0.86 * f, _tint(SNOW))
			_bar(_pv(at, 5.0 * FOOT), _pv(at, 5.0 * FOOT) + Vector2(0.9 * f, 0.15 * f), Color(0.92, 0.50, 0.16), 0.22)
			for eye: float in [-0.25, 0.25]:
				_dot(_pv(at, 5.3 * FOOT) + Vector2(eye * f, 0), maxf(1.0, 0.10 * f), INK)
		"sled":
			_bar(_pv(at - x * 2.4 + y * 0.7, 0.2 * FOOT), _pv(at + x * 2.6 + y * 0.7, 0.2 * FOOT), red, 0.2)
			_draw_prism([at - x * 2.2 - y * 0.7, at + x * 2.2 - y * 0.7, at + x * 2.2 + y * 0.7, at - x * 2.2 + y * 0.7], 0.7 * FOOT, 1.0 * FOOT, wood, wood.lightened(0.2))
		"puddle":
			_ellipse(_pv(at, 0), 2.9 * f, 0.5, Color(0.55, 0.68, 0.78, 0.85))
			for ring: int in 3:
				var t: float = fposmod(beat * 0.8 + float(ring) * 0.33, 1.0)
				_cv.draw_set_transform(_pv(at + x * (float(ring) - 1.0) * 1.1, 0), 0.0, Vector2(1.0, 0.5))
				_cv.draw_arc(Vector2.ZERO, 1.6 * f * t + 0.5, 0.0, TAU, 20, Color(1, 1, 1, 0.7 * (1.0 - t)), 1.3, true)
				_cv.draw_set_transform(Vector2.ZERO)
		"umbrella":
			var hub: Vector2 = _pv(at, 7.6 * FOOT) + Vector2(sin(beat * 4.0) * 0.5 * f, 0)
			_bar(hub, _pv(at, 3.6 * FOOT), Color(0.2, 0.2, 0.2), 0.16)
			_face(PackedVector2Array([hub, hub + Vector2(-2.0, -1.6) * f, hub + Vector2(-0.8, -1.1) * f, hub + Vector2(0, -1.8) * f, hub + Vector2(0.8, -1.1) * f, hub + Vector2(2.0, -1.6) * f]), _tint(Color(0.22, 0.28, 0.42)), _tint(COLOR_OUTLINE))
		"leaves":
			for index: int in 70:
				var angle: float = float(index * 137 % 360) * PI / 180.0
				var far: float = sqrt(float(index % 30) / 30.0) * 3.4
				var flung: float = 4.0 * maxf(0.0, sin(beat * 2.2 + float(index))) if index % 5 == 0 else 0.0
				_dot(_pv(at + (x * cos(angle) + y * sin(angle)) * far, (maxf(0.0, 2.2 - far * 0.6) * float(index % 7) / 6.0 + flung) * FOOT), maxf(1.2, 0.33 * f), _tint(TURNED_LEAVES[index % TURNED_LEAVES.size()]))
		"camera":
			for leg: Vector2 in [x * 0.9, -x * 0.9, y * 0.9]:
				_bar(_pv(at + leg, 0), _pv(at, 4.0 * FOOT), wood, 0.16)
			_draw_prism([at - x * 0.6 - y * 0.5, at + x * 0.6 - y * 0.5, at + x * 0.6 + y * 0.5, at - x * 0.6 + y * 0.5], 4.0 * FOOT, 5.1 * FOOT, Color(0.16, 0.16, 0.18), Color(0.25, 0.25, 0.28))
			if fposmod(beat, 4.0) < 0.12:
				_cv.draw_circle(_pv(at, 5.0 * FOOT), 5.0 * f, Color(1, 1, 0.92, 0.55))
		"bicycle":
			for wheel: float in [-1.5, 1.5]:
				_cv.draw_arc(_pv(at + x * wheel, 1.2 * FOOT), 1.15 * f, 0.0, TAU, 24, _tint(Color(0.15, 0.15, 0.16)), maxf(1.4, 0.22 * f), true)
			for tube: Array in [[-1.5, 1.2, -0.4, 2.7], [-0.4, 2.7, 1.1, 2.8], [1.5, 1.2, 1.0, 3.5], [-0.4, 2.7, 0.2, 1.1], [0.2, 1.1, 1.1, 2.8], [-1.5, 1.2, 0.2, 1.1], [0.6, 3.6, 1.4, 3.5], [-0.8, 3.1, 0.0, 3.1]]:
				_bar(_pv(at + x * float(tube[0]), float(tube[1]) * FOOT), _pv(at + x * float(tube[2]), float(tube[3]) * FOOT), red, 0.2)
		"checkers":
			_draw_table(at, Color(0.60, 0.42, 0.28))
			for square: int in 12:
				var c: Vector2 = at + x * (float(square % 4) * 0.5 - 0.75) + y * (float(square / 4) * 0.5 - 0.5)
				_dot(_pv(c, 2.8 * FOOT), maxf(1.0, 0.2 * f), _tint(red if (square + square / 4) % 2 == 0 else Color(0.12, 0.12, 0.12)))


## Over an incident: a mark that something is up, until the main character has
## had a look. It can be clicked.
func _draw_incident_mark() -> void:
	var one: Dictionary = _incident_shown()
	if one.is_empty() or int(one["joined"]) == 1:
		return
	var at: Vector2 = _incident_mark_at(one)
	if not _label_area.has_point(at):
		return
	var size: float = clampf(_figure_height / 48.0, 0.8, 1.15)
	var over: bool = at.distance_to(_hover) < 20.0 * size
	_cv.draw_circle(at + Vector2(0, 2), 14.0 * size, Color(0.15, 0.08, 0.04, 0.28), true, -1.0, true)
	_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 10) * size, at + Vector2(6, 10) * size, at + Vector2(0, 21) * size]), MUSTARD if over else PAPER)
	_cv.draw_circle(at, 14.0 * size, MUSTARD if over else PAPER, true, -1.0, true)
	_cv.draw_arc(at, 14.0 * size, 0.0, TAU, 32, CHERRY, 2.2, true)
	_cv.draw_line(at + Vector2(0, -7.5) * size, at + Vector2(0, 2.0) * size, CHERRY, 4.0 * size, true)
	_cv.draw_circle(at + Vector2(0, 7.0) * size, 2.4 * size, CHERRY, true, -1.0, true)


func _incident_mark_at(one: Dictionary) -> Vector2:
	var middle: Vector2 = _shown(one["x"], one["y"])
	var high: float = {"kite": 20.0, "cat": 15.5, "ladder": 14.0, "umbrella": 14.0}.get(_incident_look(one), 13.5)
	return _pv(middle, high * FOOT) + Vector2(0, -8.0 - 3.0 * absf(sin(float(Time.get_ticks_msec()) / 420.0)))


## Whether a point on the screen is on the mark, or on what it stands over.
func _incident_at(point: Vector2) -> bool:
	var one: Dictionary = _incident_shown()
	if one.is_empty() or int(one["joined"]) == 1:
		return false
	return point.distance_to(_incident_mark_at(one)) < 22.0 or point.distance_to(_pv(_shown(one["x"], one["y"]), 2.0 * FOOT)) < maxf(16.0, 2.6 * FOOT * _scale)


func _draw_table(at: Vector2, cloth: Color) -> void:
	var x: Vector2 = Vector2(2.3 * FOOT, 0)
	var y: Vector2 = Vector2(0, 1.2 * FOOT)
	_draw_prism([at - x - y, at + x - y, at + x + y, at - x + y], 0.9 * FOOT, 2.6 * FOOT, cloth.darkened(0.12), cloth)
	for index: int in 5:
		_ellipse(_pv(at + x * (float(index) / 2.5 - 0.8) + y * (0.4 if index % 2 == 0 else -0.4), 2.7 * FOOT), 0.42 * FOOT * _scale, 0.6, _tint([Color.WHITE, Color(0.93, 0.76, 0.34), Color(0.98, 0.94, 0.82)][index % 3]))


## Rain: in an ordinary fall nearly straight down, in a storm driven by the
## wind. Drops are spread over the whole map, whatever its size.
func _draw_rain(strength: int, wind: float) -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var ink: Color = Color(0.88, 0.93, 0.99, 0.26 + 0.05 * float(strength))
	var span: Vector2 = map_rect.size + Vector2(40.0, 40.0)
	var lines: PackedVector2Array = PackedVector2Array()
	for drop: int in int(span.x * span.y / 1000000.0 * [0.0, 70.0, 130.0, 230.0][strength]):
		var speed: float = 620.0 + float(drop * 37 % 260)
		var y: float = fposmod(float(drop * 97 % 733) / 733.0 * span.y + now * speed, span.y) - 20.0
		var x: float = fposmod(float(drop * 211 % 1291) / 1291.0 * span.x - now * speed * wind, span.x) - 20.0
		var at: Vector2 = map_rect.position + Vector2(x, y)
		lines.append(at)
		lines.append(at + Vector2(-wind, 1.0) * (12.0 + 2.0 * float(strength)))
	if lines.size() >= 2:
		_cv.draw_multiline(lines, ink, 1.1)


func _draw_snowfall() -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var flake: Color = Color(1, 1, 1, 0.85 - 0.25 * _night)
	var span: Vector2 = map_rect.size + Vector2(20.0, 20.0)
	var wind: float = [0.0, 5.0, 12.0, 34.0][_snowing]
	for index: int in int(span.x * span.y / 1000000.0 * [0.0, 110.0, 210.0, 380.0][_snowing]):
		var speed: float = 34.0 + float(index * 37 % 40) + wind * 0.6
		var y: float = fposmod(float(index * 97 % 733) / 733.0 * span.y + now * speed, span.y) - 10.0
		var x: float = fposmod(float(index * 211 % 1291) / 1291.0 * span.x + sin(now * 0.7 + float(index)) * 16.0 - now * wind, span.x) - 10.0
		_dot(map_rect.position + Vector2(x, y), 1.0 + float(index % 3) * 0.5, flake)


## Whatever falls; and when it is dry, by day, now and then a few small birds.
func _draw_birds() -> void:
	if _stormy:
		_draw_rain(3, 0.55)
		return
	if _raining > 0:
		_draw_rain(_raining, 0.10 * float(_raining))
		return
	if _snowing > 0:
		_draw_snowfall()
		return
	if _night > 0.3:
		return
	var now: int = Time.get_ticks_msec()
	var cycle: int = now / 26000
	var age: float = float(now % 26000) / 11000.0
	if age > 1.0 or absi(str(cycle).hash()) % 3 == 0:
		return
	var key: int = absi(("birds" + str(cycle)).hash())
	var leftward: bool = key % 2 == 0
	var y: float = map_rect.position.y + 30.0 + float(key % 110)
	var x: float = lerpf(map_rect.position.x - 20.0, map_rect.end.x + 20.0, 1.0 - age if leftward else age)
	var ink: Color = Color(INK, 0.75 * (1.0 - _night))
	for bird: int in 1 + key % 3:
		var at: Vector2 = Vector2(x + float(bird) * (14.0 if leftward else -14.0), y + float(bird) * 7.0 + sin(age * 9.0 + float(bird)) * 3.0)
		var flap: float = sin(float(now) / 120.0 + float(bird) * 1.7) * 2.5
		_cv.draw_polyline(PackedVector2Array([at + Vector2(-5, -2 - flap), at, at + Vector2(5, -2 - flap)]), ink, 1.3, true)


# --- A cat and a dog ---------------------------------------------------------------


## Where the cat and the dog are this frame. They keep wall-clock time, not
## the game's, so they go about their business while the game is paused;
## after dark both are curled up asleep.
func _place_animals() -> void:
	var seconds: float = float(Time.get_ticks_msec()) / 1000.0
	var asleep: bool = _night > 0.6
	_cat_now = {}
	_dog_now = {}
	if not _cat.is_empty():
		var route: Array = _cat["route"]
		var face: float = _cat["face"]
		# A minute or so: on the step, over to the fence and along it, a
		# while up there, and back again.
		var t: float = fmod(seconds + float(_cat["offset"]), 64.0)
		var along: float = 0.0   # 0 on the step, 1 on the fence
		var pose: String = "sit"
		if asleep:
			pose = "sleep"
		elif t >= 22.0 and t < 31.0:
			along = (t - 22.0) / 9.0
			pose = "walk"
		elif t >= 31.0 and t < 52.0:
			along = 1.0
		elif t >= 52.0 and t < 61.0:
			along = 1.0 - (t - 52.0) / 9.0
			pose = "walk"
		var total: float = 0.0
		for index: int in route.size() - 1:
			total += (route[index] as Vector3).distance_to(route[index + 1])
		var remaining: float = total * along
		var at: Vector3 = route[0]
		for index: int in route.size() - 1:
			var from: Vector3 = route[index]
			var to: Vector3 = route[index + 1]
			var length: float = from.distance_to(to)
			if remaining <= length:
				at = from.lerp(to, remaining / maxf(length, 0.001))
				if pose == "walk" and absf(to.x + to.y - from.x - from.y) > 1.0:
					face = signf(to.x + to.y - from.x - from.y) * (1.0 if t < 40.0 else -1.0)
				break
			remaining -= length
			at = to
		if along >= 1.0:
			var last: Vector3 = route[route.size() - 1]
			var previous: Vector3 = route[route.size() - 2]
			face = -signf(last.x + last.y - previous.x - previous.y)
		_cat_now = {"at": at, "pose": pose, "face": face if face != 0.0 else 1.0, "step": seconds * 9.0}
	if not _dog.is_empty():
		var a: Vector2 = _dog["a"]
		var b: Vector2 = _dog["b"]
		var t: float = fmod(seconds + float(_dog["offset"]), 22.0)
		var along: float = 0.0
		var pose: String = "sit"
		var face: float = signf(b.x + b.y - a.x - a.y)
		if asleep:
			pose = "sleep"
		elif t < 5.0:
			along = t / 5.0
			pose = "trot"
		elif t < 9.0:
			along = 1.0
			pose = "stand"
		elif t < 14.0:
			along = 1.0 - (t - 9.0) / 5.0
			pose = "trot"
			face = -face
		var spot: Vector2 = a.lerp(b, along)
		_dog_now = {"at": Vector3(spot.x, spot.y, 0.0), "pose": pose, "face": face if face != 0.0 else 1.0, "step": seconds * 11.0}


func _animal_light(color: Color) -> Color:
	return _lit_by(Color.WHITE.lerp(_ambient, 0.7), color)


func _draw_zzz(at: Vector2, k: float) -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	for index: int in 2:
		var t: float = fmod(now * 0.45 + 0.5 * float(index), 1.0)
		_cv.draw_string(_font, at + Vector2(3.0 * k + 5.0 * t * k, -4.0 * k - 9.0 * t * k), "z", HORIZONTAL_ALIGNMENT_LEFT, -1,
				clampi(int((6.0 + 3.0 * t) * k), 7, 16), Color(0.95, 0.95, 1.0, 0.75 * sin(t * PI)))


func _draw_cat() -> void:
	var at: Vector3 = _cat_now["at"]
	var feet: Vector2 = _p3(at.x, at.y, at.z)
	var k: float = _figure_height / 26.0
	var f: float = _cat_now["face"]
	var coat: Color = _animal_light(_cat["coat"])
	var dark: Color = _animal_light((_cat["coat"] as Color).darkened(0.35))
	var pose: String = _cat_now["pose"]
	if at.z < 1.0:
		_ellipse(feet, 3.6 * k, 0.4, Color(0.10, 0.12, 0.08, 0.16 * (1.0 - _night)))
	var head: Vector2
	if pose == "sleep":
		_ellipse(feet - Vector2(0, 1.5 * k), 3.3 * k, 0.6, coat)
		head = feet + Vector2(2.0 * f * k, -1.7 * k)
		_cv.draw_arc(feet - Vector2(0, 1.2 * k), 3.2 * k, 0.15 * PI, 0.85 * PI, 8, dark, maxf(1.0, 0.9 * k))
		_draw_zzz(feet, k)
	elif pose == "walk":
		var swing: float = sin(float(_cat_now["step"])) * 1.3 * k
		for leg: Array in [[-2.4, 1.0], [-1.6, -1.0], [1.8, -1.0], [2.6, 1.0]]:
			_cv.draw_line(feet + Vector2(float(leg[0]) * f * k, -2.6 * k), feet + Vector2(float(leg[0]) * f * k + swing * float(leg[1]), 0), dark, maxf(1.0, 0.8 * k))
		_cv.draw_set_transform(feet - Vector2(0, 3.3 * k), 0.0, Vector2(1.0, 0.48))
		_cv.draw_circle(Vector2.ZERO, 3.5 * k, coat)
		_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		head = feet + Vector2(3.9 * f * k, -4.6 * k)
		var sway: float = sin(float(_cat_now["step"]) * 0.35) * 1.2 * k
		_cv.draw_polyline(PackedVector2Array([feet + Vector2(-3.2 * f * k, -3.6 * k), feet + Vector2(-4.6 * f * k, -5.6 * k),
				feet + Vector2(-4.4 * f * k + sway, -8.2 * k)]), coat, maxf(1.0, 0.9 * k), true)
	else:
		var flick: float = sin(float(Time.get_ticks_msec()) / 500.0) * 0.8 * k
		_cv.draw_polyline(PackedVector2Array([feet + Vector2(-1.6 * f * k, -0.8 * k), feet + Vector2(-3.6 * f * k, -0.4 * k),
				feet + Vector2(-4.4 * f * k, -1.8 * k + flick)]), dark, maxf(1.0, 0.9 * k), true)
		_cv.draw_set_transform(feet - Vector2(0.4 * f * k, 2.6 * k), 0.0, Vector2(0.78, 1.0))
		_cv.draw_circle(Vector2.ZERO, 2.8 * k, coat)
		_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_cv.draw_circle(feet + Vector2(0.9 * f * k, -1.5 * k), 1.5 * k, _animal_light((_cat["coat"] as Color).lightened(0.25)))
		head = feet + Vector2(0.9 * f * k, -5.9 * k)
	_cv.draw_circle(head, 1.9 * k, coat)
	for ear: float in [-1.0, 1.0]:
		_fill(PackedVector2Array([head + Vector2((ear * 1.7 - 0.5) * k, -0.9 * k), head + Vector2((ear * 1.7 + 0.5) * k, -1.3 * k),
				head + Vector2(ear * 1.5 * k, -3.0 * k)]), coat if pose == "sleep" else dark)


func _draw_dog() -> void:
	var at: Vector3 = _dog_now["at"]
	var feet: Vector2 = _p3(at.x, at.y, 0.0)
	var k: float = _figure_height / 22.0
	var f: float = _dog_now["face"]
	var coat: Color = _animal_light(_dog["coat"])
	var ear: Color = _animal_light(_dog["ear"])
	var pose: String = _dog_now["pose"]
	var now: float = float(Time.get_ticks_msec())
	_ellipse(feet, 5.0 * k, 0.4, Color(0.10, 0.12, 0.08, 0.16 * (1.0 - _night)))
	if pose == "sleep":
		_ellipse(feet - Vector2(0, 1.8 * k), 4.6 * k, 0.5, coat)
		_cv.draw_circle(feet + Vector2(3.6 * f * k, -1.5 * k), 2.0 * k, coat)
		_fill(PackedVector2Array([feet + Vector2(2.6 * f * k, -3.0 * k), feet + Vector2(4.2 * f * k, -2.6 * k), feet + Vector2(2.8 * f * k, -0.6 * k)]), ear)
		_cv.draw_arc(feet - Vector2(0, 1.4 * k), 4.4 * k, 0.2 * PI, 0.8 * PI, 8, ear, maxf(1.0, 0.9 * k))
		_draw_zzz(feet + Vector2(2.0 * f * k, 0), k)
		return
	var trot: bool = pose == "trot"
	var sitting: bool = pose == "sit"
	var stride: float = sin(float(_dog_now["step"])) * 1.9 * k if trot else 0.0
	var bounce: float = absf(sin(float(_dog_now["step"]))) * 0.7 * k if trot else 0.0
	var body: Vector2 = feet - Vector2(0, 4.6 * k + bounce)
	var legs: Color = _animal_light((_dog["coat"] as Color).darkened(0.22))
	var rump: float = 2.0 * k if sitting else 0.0
	for leg: Array in [[-3.0, 1.0], [-2.1, -1.0], [2.3, -1.0], [3.2, 1.0]]:
		var top: Vector2 = body + Vector2(float(leg[0]) * f * k, 1.2 * k + (rump if float(leg[0]) < 0.0 else 0.0))
		_cv.draw_line(top, feet + Vector2(float(leg[0]) * f * k + stride * float(leg[1]), 0), legs, maxf(1.2, 1.1 * k))
	# The tail wags, faster when standing about.
	var wag: float = sin(now / (90.0 if not trot else 150.0)) * 1.8 * k
	_cv.draw_line(body + Vector2(-3.8 * f * k, -0.4 * k + rump), body + Vector2(-5.6 * f * k + wag * 0.4, -3.6 * k + rump + absf(wag) * 0.3), coat, maxf(1.2, 1.1 * k))
	_cv.draw_set_transform(body + Vector2(0, rump * 0.5), -0.35 * f if sitting else 0.0, Vector2(1.0, 0.5))
	_cv.draw_circle(Vector2.ZERO, 4.2 * k, coat)
	_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var head: Vector2 = body + Vector2(4.6 * f * k, -2.6 * k)
	_cv.draw_circle(head, 2.2 * k, coat)
	_cv.draw_circle(head + Vector2(2.1 * f * k, 0.7 * k), 1.2 * k, coat)
	_cv.draw_circle(head + Vector2(3.1 * f * k, 0.5 * k), maxf(0.7, 0.5 * k), _animal_light(Color(0.14, 0.12, 0.12)))
	_fill(PackedVector2Array([head + Vector2(-1.9 * f * k, -1.6 * k), head + Vector2(0.2 * f * k, -1.9 * k), head + Vector2(-1.5 * f * k, 1.9 * k)]), ear)


func _lit_by(light: Color, color: Color) -> Color:
	return Color(color.r * light.r, color.g * light.g, color.b * light.b, color.a)


# --- People ------------------------------------------------------------------

enum {POSE_STAND, POSE_WALK, POSE_SIT, POSE_WAVE}
const POSE_WORDS: Array[String] = ["stand", "walk", "sit", "wave"]
const MOODS: Array[String] = ["happy", "fine", "low"]


## Puts each figure where its person is, in the right pose, at the right
## depth among the houses and trees. Nothing is drawn but a pose not seen
## before at this size.
func _update_figures() -> void:
	var now: int = Time.get_ticks_msec()
	var light: Color = Color.WHITE.lerp(_ambient, 0.6)
	var me: String = _me()
	var view: Rect2 = Rect2(Vector2.ZERO, Look.screen).grow(_figure_height * 1.6)
	var size: float = _figure_height / _figure_baked / _scale
	var used: Dictionary = {}
	for person_id: String in _figures:
		var figure: Figure = _figures[person_id]
		if not _screen_positions.has(person_id) or not view.has_point(_screen_positions[person_id]):
			_show(figure, false)
			continue
		_show(figure, true)
		var at: Vector2 = (_screen_positions[person_id] - _offset) / _scale
		figure.position = at
		figure.scale = Vector2(size, size)
		var mine: bool = person_id == me
		var porch: String = _porch_at(_places[person_id]) if _is_walking(person_id) else ""
		var hidden_now: bool = mine and (porch != "" or _stands_behind(at))
		# In front of the last still thing that stands behind them; the main
		# character, when something hides them, is shown over it as a shape.
		var index: int = TOP_INDEX
		if not hidden_now:
			var slot: int = _static_depths.bsearch(at.y + 1.0, false)
			var count: int = used.get(slot, 0)
			used[slot] = count + 1
			index = _static_slot(slot) + mini(count, 31)
			if porch != "":
				# Under the porch roof, on the way in or out.
				index = _static_slot(_static_index[porch])
		if index != figure.draw_index:
			figure.draw_index = index
			_set_draw_index(figure, index)
		if hidden_now != figure.hidden_behind:
			figure.hidden_behind = hidden_now
			figure.material = _silhouette if hidden_now else null
		figure.self_modulate = light
		_show_pose(figure, _pose_of(simulation.state.people[person_id], now), mine, light)


## The pose, step, way of facing and mood a person is drawn in, as one number.
func _pose_of(person: Dictionary, now: int) -> int:
	var id: String = person["id"]
	var pose: int = POSE_STAND
	var held: int = 0
	var step: int = 0
	var facing: int = 1 if float(_faces_to.get(id, 1.0)) < 0.0 else 2   # half turned, left or right
	var action: Dictionary = person["action"]
	var kind: String = action["kind"] if not action.is_empty() else ""
	if _is_walking(id):
		pose = POSE_WALK
		step = int((float(_walkers[id]["step"]) if _walkers.has(id) else _stride) / TAU * float(WALK_FRAMES)) % WALK_FRAMES
		facing = 0 if facing == 1 else 3
	elif kind == "talk" and _screen_positions.has(action["other_id"]):
		facing = 0 if (_screen_positions[action["other_id"]] as Vector2).x < (_screen_positions[id] as Vector2).x else 3
		_faces_to[id] = -1.0 if facing == 0 else 1.0
	elif kind == "sit_out" and bool(action["started"]):
		pose = POSE_SIT
	elif kind == "potter" and bool(action["started"]):
		held = _held_by(action)
		if held == HELD.find("paper"):
			pose = POSE_SIT
		else:
			var beat: int = now + _id_hash(id) % 5000
			@warning_ignore("integer_division")
			step = beat / 420 % 2
			@warning_ignore("integer_division")
			facing = 1 if beat / 4600 % 2 == 0 else 2
	elif kind == "attend" and bool(action["started"]):
		var one: Dictionary = GoingsOn.now(simulation)
		if not one.is_empty() and _screen_positions.has(id):
			var middle: Vector2 = _pv(_shown(one["x"], one["y"]), 0)
			facing = 0 if middle.x < (_screen_positions[id] as Vector2).x else 3
			if LIVELY.has(_incident_look(one)) and id != _me():
				var beat: int = now + _id_hash(id) % 5000
				@warning_ignore("integer_division")
				if beat / 1900 % 3 != 0:
					pose = POSE_WALK
					@warning_ignore("integer_division")
					step = beat / 100 % WALK_FRAMES
	elif (kind == "play" or kind == "play_together") and bool(action["started"]):
		# Skipping about on the spot, turning now and then.
		var beat: int = now + _id_hash(id) % 5000
		@warning_ignore("integer_division")
		if beat / 2600 % 3 != 0:
			pose = POSE_WALK
			@warning_ignore("integer_division")
			step = beat / 90 % WALK_FRAMES
			@warning_ignore("integer_division")
			facing = 0 if beat / 5200 % 2 == 0 else 3
		held = _held_by(action)
	if _waves.has(id):
		var age: int = now - int(_waves[id])
		if age >= WAVE_MS:
			_waves.erase(id)
		elif pose == POSE_STAND:
			pose = POSE_WAVE
			@warning_ignore("integer_division")
			step = age / 110 % 4
	var needs: Dictionary = person["needs"]
	var least: int = mini(mini(int(needs["hunger"]), int(needs["rest"])), mini(int(needs["company"]), int(needs["fun"])))
	var mood: int = 2 if least < Records.NEED_MAX / 5 else (1 if least < Records.NEED_MAX / 2 else 0)
	return held * POSES_EACH + (((mood + 3 * int(_under_umbrella(person, pose))) * 4 + facing) * 4 + pose) * 16 + step


## What a pastime puts in someone's hands (data/fiction/life/pastimes.json).
const HELD: Array[String] = ["", "broom", "shovel", "rake", "can", "shears", "brush", "basket", "hammer", "paper", "stick", "rope", "ball", "hoop"]
## How many poses there are with nothing in the hands.
const POSES_EACH: int = 1536
## Incidents nobody stands still at.
const LIVELY: Array[String] = ["wagon", "band", "hose", "chalk", "snowballs", "sled", "puddle", "leaves", "dog"]


func _held_by(action: Dictionary) -> int:
	return maxi(0, HELD.find(str(Pastimes.record(simulation, str(action.get("what", ""))).get("holds", ""))))


## A broom, a watering can, a skipping rope: in the hand on the side faced.
func _draw_held(canvas: CanvasItem, held: String, feet: Vector2, tall: float, facing: float, step: int) -> void:
	var side: float = signf(facing)
	var sway: float = 0.07 if step % 2 == 0 else -0.05
	var hand: Vector2 = feet + Vector2(side * 0.20 * tall, -tall * 0.44)
	var line: float = maxf(1.3, tall * 0.035)
	var wood: Color = Color(0.62, 0.45, 0.28)
	match held:
		"broom", "rake", "shovel":
			var foot: Vector2 = feet + Vector2(side * (0.34 + sway) * tall, -tall * 0.02)
			var top: Vector2 = foot + (hand - foot) * 1.7
			canvas.draw_line(top, foot, wood, line, true)
			if held == "broom":
				canvas.draw_colored_polygon(PackedVector2Array([foot + Vector2(-0.03, -0.12) * tall, foot + Vector2(0.03, -0.12) * tall, foot + Vector2(0.09, 0.02) * tall, foot + Vector2(-0.09, 0.02) * tall]), Color(0.86, 0.72, 0.38))
			elif held == "rake":
				canvas.draw_line(foot + Vector2(-0.11, 0) * tall, foot + Vector2(0.11, 0) * tall, Color(0.35, 0.35, 0.37), line, true)
				for tooth: int in 5:
					canvas.draw_line(foot + Vector2(-0.10 + 0.05 * float(tooth), 0) * tall, foot + Vector2(-0.10 + 0.05 * float(tooth), 0.05) * tall, Color(0.35, 0.35, 0.37), 1.0, true)
			else:
				canvas.draw_colored_polygon(PackedVector2Array([foot + Vector2(-0.07, -0.14) * tall, foot + Vector2(0.07, -0.14) * tall, foot + Vector2(0.06, 0.03) * tall, foot + Vector2(-0.06, 0.03) * tall]), Color(0.46, 0.48, 0.52))
		"can":
			var can: Vector2 = hand + Vector2(side * 0.06, 0.05) * tall
			canvas.draw_rect(Rect2(can - Vector2(0.07, 0.05) * tall, Vector2(0.14, 0.12) * tall), Color(0.36, 0.55, 0.52))
			canvas.draw_line(can + Vector2(side * 0.06, 0.04) * tall, can + Vector2(side * 0.17, -0.05 + sway * 0.6) * tall, Color(0.36, 0.55, 0.52), line, true)
			canvas.draw_arc(can - Vector2(0, 0.05) * tall, 0.05 * tall, PI, TAU, 10, Color(0.26, 0.42, 0.40), line * 0.7, true)
		"shears", "brush", "hammer", "stick":
			var end: Vector2 = hand + Vector2(side * 0.16, -0.10 + sway * 1.6) * tall
			canvas.draw_line(hand, end, wood, line, true)
			if held == "shears":
				canvas.draw_line(hand + Vector2(0, 0.03) * tall, end + Vector2(0, 0.07) * tall, Color(0.62, 0.64, 0.67), line, true)
				canvas.draw_line(hand, end, Color(0.62, 0.64, 0.67), line, true)
			elif held == "brush":
				canvas.draw_circle(end, 0.045 * tall, Color(0.93, 0.93, 0.90), true, -1.0, true)
			elif held == "hammer":
				canvas.draw_line(end + Vector2(-side * 0.02, -0.05) * tall, end + Vector2(side * 0.02, 0.05) * tall, Color(0.38, 0.39, 0.42), line * 2.0, true)
		"basket":
			var basket: Rect2 = Rect2(feet + Vector2(-0.15 + side * 0.10, -0.46) * tall, Vector2(0.30, 0.16) * tall)
			canvas.draw_colored_polygon(FigureArt._oval(basket.get_center() - Vector2(0, 0.08) * tall, Vector2(0.14, 0.07) * tall, 16), Color(0.96, 0.96, 0.94))
			canvas.draw_rect(basket, Color(0.76, 0.58, 0.36))
			canvas.draw_rect(basket, Color(0.46, 0.33, 0.20), false, 1.0)
		"paper":
			var lap: Vector2 = feet + Vector2(0, -tall * 0.42)
			canvas.draw_colored_polygon(PackedVector2Array([lap + Vector2(-0.18, -0.12) * tall, lap + Vector2(0, -0.09) * tall, lap + Vector2(0.18, -0.12) * tall, lap + Vector2(0.18, 0.08) * tall, lap + Vector2(0, 0.11) * tall, lap + Vector2(-0.18, 0.08) * tall]), Color(0.95, 0.93, 0.87))
			canvas.draw_line(lap + Vector2(0, -0.09) * tall, lap + Vector2(0, 0.11) * tall, Color(INK, 0.5), 1.0, true)
		"rope":
			var over: bool = step % 8 < 4
			canvas.draw_arc(feet - Vector2(0, 0.42) * tall, 0.40 * tall, PI if over else 0.0, TAU if over else PI, 16, Color(0.80, 0.62, 0.36), maxf(1.1, tall * 0.022), true)
		"ball":
			var bounce: float = absf(sin(float(step) * 0.8))
			canvas.draw_circle(feet + Vector2(side * 0.32, -0.08 - 0.34 * bounce) * tall, 0.075 * tall, Color(0.80, 0.26, 0.22), true, -1.0, true)
		"hoop":
			canvas.draw_arc(feet + Vector2(side * 0.36, -0.24) * tall, 0.22 * tall, 0.0, TAU, 24, Color(0.72, 0.50, 0.28), maxf(1.3, tall * 0.03), true)


## Whether someone holds an umbrella: out in the rain, and not sitting.
func _under_umbrella(person: Dictionary, pose: int) -> bool:
	return (_raining > 0 or _stormy) and pose != POSE_SIT and SimDate.age_on(person["birth_day"], simulation.clock.day_index) >= 5


const UMBRELLAS: Array[Color] = [Color(0.17, 0.18, 0.22), Color(0.24, 0.30, 0.42), Color(0.55, 0.20, 0.20), Color(0.22, 0.38, 0.32), Color(0.17, 0.18, 0.22)]


## An open umbrella over a head: a scalloped canopy, its ribs and its handle.
func _draw_umbrella(canvas: CanvasItem, person_id: String, feet: Vector2, h: float, facing: float) -> void:
	var cloth: Color = UMBRELLAS[_id_hash(person_id) % UMBRELLAS.size()]
	var lean: float = 0.07 * h * signf(facing)
	var top: Vector2 = feet + Vector2(lean, -h * 1.30)
	var half: float = h * 0.36
	var rim: float = top.y + h * 0.22
	var dome: PackedVector2Array = PackedVector2Array()
	for step: int in 13:
		var turn: float = PI + PI * float(step) / 12.0
		dome.append(Vector2(top.x + cos(turn) * half, rim + sin(turn) * h * 0.22))
	for scallop: int in 4:
		var right: float = top.x + half - half * 0.5 * float(scallop)
		dome.append(Vector2(right - half * 0.25, rim - h * 0.035))
		if scallop < 3:
			dome.append(Vector2(right - half * 0.5, rim))
	canvas.draw_colored_polygon(dome, cloth)
	for rib: float in [-0.5, 0.0, 0.5]:
		canvas.draw_line(top, Vector2(top.x + half * rib, rim - h * 0.004), Color(cloth.lightened(0.22), 0.8), maxf(0.8, h * 0.012), true)
	dome.append(dome[0])
	canvas.draw_polyline(dome, Color(INK, 0.75), maxf(0.8, h * 0.014), true)


func _show_pose(figure: Figure, pose: int, mine: bool, light: Color) -> void:
	if figure.baked != _figure_baked:
		# The zoom has settled on another size: draw the poses again as they
		# come up.
		figure.baked = _figure_baked
		for old: Layer in figure.poses.values() + figure.edges.values():
			old.queue_free()
		figure.poses.clear()
		figure.edges.clear()
		figure.current = -1
	if mine != (figure.ring != null):
		if mine:
			figure.ring = _figure_layer(figure, _paint_ring)
			figure.ring.material = null
			figure.move_child(figure.ring, 0)
		else:
			figure.ring.queue_free()
			figure.ring = null
	if pose != figure.current or mine == figure.edges.is_empty():
		if figure.poses.has(figure.current):
			(figure.poses[figure.current] as Layer).visible = false
		if figure.edges.has(figure.current):
			(figure.edges[figure.current] as Layer).visible = false
		figure.current = pose
		if mine and not figure.edges.has(pose):
			var edge: Layer = _figure_layer(figure, _paint_edge.bind(figure.person_id, pose))
			edge.material = _edge_material
			figure.move_child(edge, 1 if figure.ring != null else 0)
			figure.edges[pose] = edge
		elif not mine and not figure.edges.is_empty():
			for edge: Layer in figure.edges.values():
				edge.queue_free()
			figure.edges.clear()
		if not figure.poses.has(pose):
			var picture: Layer = _figure_layer(figure, _paint_pose.bind(figure.person_id, pose))
			picture.use_parent_material = true
			figure.poses[pose] = picture
		(figure.poses[pose] as Layer).visible = true
		if figure.edges.has(pose):
			(figure.edges[pose] as Layer).visible = true
	(figure.poses[pose] as Layer).modulate = light if not figure.hidden_behind else Color.WHITE


func _figure_layer(figure: Figure, painter: Callable) -> Layer:
	var layer: Layer = Layer.new()
	layer.painter = painter
	figure.add_child(layer)
	return layer


func _draw_pose(canvas: CanvasItem, person_id: String, pose: int, feet: Vector2, with_ground: bool) -> void:
	@warning_ignore("integer_division")
	var held: String = HELD[pose / POSES_EACH]
	var plain: int = pose % POSES_EACH
	var step: int = pose % 16
	@warning_ignore("integer_division")
	var kind: int = pose / 16 % 4
	@warning_ignore("integer_division")
	var facing: float = [-0.9, -0.3, 0.3, 0.9][pose / 64 % 4]
	@warning_ignore("integer_division")
	var mood: String = MOODS[pose / 256 % 3]
	var who: Dictionary = _subjects[person_id]
	var h: float = _figure_baked
	if with_ground:
		var reach: float = h * 0.17 * FigureArt.height_factor(who["sex"], who["age"])
		canvas.draw_colored_polygon(FigureArt._oval(feet, Vector2(reach, reach * 0.42), 18), Color(0.08, 0.10, 0.06, 0.26))
	if kind == POSE_SIT:
		_draw_porch_chair(canvas, feet, h * FigureArt.height_factor(who["sex"], who["age"]))
	var phase: float = 0.0
	if kind == POSE_WALK:
		phase = TAU * float(step) / float(WALK_FRAMES)
	elif kind == POSE_WAVE:
		phase = PI * 0.5 * float(step)
	var tall: float = h * FigureArt.height_factor(who["sex"], who["age"])
	if plain >= 768:
		canvas.draw_line(feet + Vector2(0.07 * tall * signf(facing), -tall * 1.30), feet + Vector2(0.16 * tall * signf(facing), -tall * 0.52), Color(0.30, 0.22, 0.16), maxf(1.0, tall * 0.022), true)
	FigureArt.figure(canvas, feet, h, who, POSE_WORDS[kind], phase, facing, mood)
	if held != "":
		_draw_held(canvas, held, feet, tall, facing, step)
	if plain >= 768:
		_draw_umbrella(canvas, person_id, feet, tall, facing)


func _paint_pose(canvas: CanvasItem, person_id: String, pose: int) -> void:
	_draw_pose(canvas, person_id, pose, Vector2.ZERO, true)


## The main character's pale edge: the same shape, a little to every side.
func _paint_edge(canvas: CanvasItem, person_id: String, pose: int) -> void:
	var reach: float = clampf(_figure_baked * 0.045, 1.5, 3.2)
	for side: int in 6:
		_draw_pose(canvas, person_id, pose, Vector2.from_angle(TAU * float(side) / 6.0) * reach, false)


## The soft ring at the main character's feet.
func _paint_ring(canvas: CanvasItem) -> void:
	var r: float = _figure_baked * 0.36
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	for glow: int in 3:
		canvas.draw_circle(Vector2.ZERO, r * (1.0 + 0.16 * float(glow)), Color(1.0, 0.84, 0.36, 0.22))
	canvas.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(INK, 0.55), maxf(4.0, r * 0.22), true)
	canvas.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, MUSTARD.lightened(0.15), maxf(2.6, r * 0.14), true)
	canvas.draw_set_transform(Vector2.ZERO)


## A plain wooden chair for someone sitting out in front of their home.
func _draw_porch_chair(canvas: CanvasItem, feet: Vector2, h: float) -> void:
	var wood: Color = Color(0.62, 0.42, 0.26)
	var dark: Color = wood.darkened(0.35)
	var w: float = h * 0.17
	var seat: float = h * 0.27
	canvas.draw_rect(Rect2(feet + Vector2(-w, -h * 0.62), Vector2(w * 2.0, h * 0.36)), wood)
	for slat: int in 3:
		canvas.draw_rect(Rect2(feet + Vector2(-w * 0.72 + w * 0.56 * float(slat), -h * 0.58), Vector2(w * 0.32, h * 0.28)), wood.lightened(0.18))
	canvas.draw_rect(Rect2(feet + Vector2(-w, -h * 0.62), Vector2(w * 2.0, h * 0.36)), dark, false, 1.0)
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(feet + Vector2(side * w * 0.9, -seat), feet + Vector2(side * w * 0.9, 0), dark, maxf(1.5, h * 0.035))
	canvas.draw_rect(Rect2(feet + Vector2(-w * 1.05, -seat - h * 0.03), Vector2(w * 2.1, h * 0.05)), wood)


## Whether something taller stands between the viewer and this flat point:
## most of a figure there would be covered by a house, or a tree's crown.
func _stands_behind(at: Vector2) -> bool:
	var tall: float = _figure_height / _scale
	var covered: int = 0
	var spots: Array[Vector2] = [at - Vector2(0, tall * 0.12), at - Vector2(0, tall * 0.4), at - Vector2(0, tall * 0.65), at - Vector2(0, tall * 0.9)]
	for spot: Vector2 in spots:
		var hit: bool = false
		for building_id: String in _outlines:
			if float(_depths[building_id]) > at.y and Geometry2D.is_point_in_polygon(spot, _outlines[building_id]):
				hit = true
				break
		if not hit:
			for tree: Dictionary in _trees:
				var foot: Vector2 = _flat(Vector2(tree["x"], tree["y"]))
				var size: float = tree["size"]
				if foot.y > at.y and spot.distance_to(foot - Vector2(0, size * 1.45)) < size * 1.05:
					hit = true
					break
		covered += int(hit)
	return covered >= 2


## The top of a person's head on the screen.
func _head_top(person_id: String) -> Vector2:
	var who: Dictionary = _subjects[person_id]
	var tall: float = FigureArt.height_factor(who["sex"], who["age"])
	var action: Dictionary = simulation.state.people[person_id]["action"]
	if not action.is_empty() and (action["kind"] == "sit_out" or (action["kind"] == "potter" and str(action["what"]) == "pas_paper")) and not _walkers.has(person_id):
		tall *= 0.84
	elif _under_umbrella(simulation.state.people[person_id], POSE_STAND):
		tall *= 1.27
	return (_screen_positions[person_id] as Vector2) - Vector2(0, _figure_height * tall * 1.04)


# --- The main character's marks ----------------------------------------------

## Where the pin goes, if one is needed: over the building the main character
## is in, or at the edge of the view on the side they are when out of it.
func _update_pin() -> void:
	var me: String = _me()
	var place: Vector2 = _person_place(me) if me != "" else Vector2.INF
	if place == Vector2.INF:
		_show(_pin, false)
		return
	var tip: Vector2 = _iso(place.x, place.y)
	var indoors: bool = not _screen_positions.has(me)
	if indoors:
		tip = _roof_top(simulation.state.people[me]["place_id"]) - Vector2(0, 2)
	else:
		tip = _head_top(me)
	var frame: Rect2 = map_rect.grow(-34.0)
	var inside: Rect2 = map_rect.grow(-8.0)
	var out_of_view: bool = not inside.has_point(tip) or tip.y < map_rect.position.y + 58.0
	if not indoors and not out_of_view:
		_show(_pin, false)
		return
	_show(_pin, true)
	var direction: Vector2 = Vector2.DOWN
	if out_of_view:
		var held: Vector2 = tip.clamp(frame.position, frame.end)
		direction = (tip - held).normalized() if tip.distance_to(held) > 1.0 else Vector2.UP
		tip = held + direction * 26.0
	_pin.position = tip.round()
	var angle: float = snappedf(direction.angle(), 0.05)
	_pin_direction = Vector2.from_angle(angle)
	_refresh(_pin, [me, angle])


## Where the middle of a building's roof is on the screen.
func _roof_top(building_id: String) -> Vector2:
	var building: Dictionary = area.buildings[building_id]
	var c: Vector2 = _building_rect(building).get_center()
	return _p3(c.x, c.y, _wall_height(building) + _roof_rise(building))


## A round pin with the main character's face in it, its point at the origin.
func _draw_pin() -> void:
	var r: float = 22.0
	var c: Vector2 = -_pin_direction * (r + 11.0)
	var across: Vector2 = _pin_direction.orthogonal()
	_cv.draw_circle(c + Vector2(0, 2), r + 5.0, Color(0, 0, 0, 0.22), true, -1.0, true)
	_fill(PackedVector2Array([c + across * 14.0, Vector2.ZERO, c - across * 14.0]), INK)
	_cv.draw_circle(c, r + 4.5, INK, true, -1.0, true)
	_fill(PackedVector2Array([c + across * 11.5, -_pin_direction * 3.5, c - across * 11.5]), MUSTARD)
	_cv.draw_circle(c, r + 2.5, MUSTARD, true, -1.0, true)
	FigureArt.portrait(_cv, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), _subjects[_me()], "happy", PAPER, INK)


## The steady marker over the main character's head: their name on a gold
## tag that points down at them. Nobody else has one.
func _draw_you() -> void:
	var me: String = _me()
	if me == "" or _pin.visible or not _screen_positions.has(me):
		return
	var tip: Vector2 = _head_top(me) - Vector2(0, 5)
	var text: String = simulation.state.people[me]["given_name"]
	var size: Vector2 = Vector2(_text_size(text, 15).x + 18.0, 22.0)
	var at: Vector2 = tip - Vector2(size.x / 2.0, size.y + 8.0)
	_fill(PackedVector2Array([tip + Vector2(-9, -9), tip + Vector2(9, -9), tip + Vector2(0, 2)]), INK)
	_cv.draw_style_box(_you_box, Rect2(at, size))
	_fill(PackedVector2Array([tip + Vector2(-6.5, -10.5), tip + Vector2(6.5, -10.5), tip + Vector2(0, -2)]), MUSTARD)
	_cv.draw_string(_font, at + Vector2(9, 16.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)


## Which house is home, while the main character is somewhere else.
func _draw_home_pill() -> void:
	if _home == "" or (_pin.visible and simulation.state.people[_me()]["place_id"] == _home):
		return
	var top: Vector2 = _roof_top(_home)
	if not _label_area.has_point(top):
		return
	var text: String = "Home"
	var size: Vector2 = Vector2(_text_size(text, 13).x + 32.0, 20)
	var at: Vector2 = _nudge_in(top - Vector2(size.x / 2.0, size.y + 6.0), size).round()
	var me: String = _me()
	if me != "" and _screen_positions.has(me) and Rect2(at, size).grow(4.0).intersects(Rect2(_head_top(me) - Vector2(45, 36), Vector2(90, 36))):
		return
	_cv.draw_style_box(_home_pill, Rect2(at, size))
	var roof: Vector2 = at + Vector2(13, 10)
	_fill(PackedVector2Array([roof + Vector2(-6, 0), roof + Vector2(0, -5.5), roof + Vector2(6, 0)]), PAPER)
	_cv.draw_rect(Rect2(roof + Vector2(-4, 0), Vector2(8, 5)), PAPER)
	_cv.draw_string(_font, at + Vector2(24, 14.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)


## The "Show me" marker: a big red arrow bouncing over what is pointed at,
## or at the edge of the view, pointing that way, while it is out of it.
func _draw_pointer() -> void:
	if _pointer_kind == "":
		return
	var place: Vector2 = _pointer_place()
	if place == Vector2.INF:
		return
	var tip: Vector2
	if _pointer_kind == "person" and _screen_positions.has(_pointer_id):
		tip = _head_top(_pointer_id) - Vector2(0, 6)
		var feet: Vector2 = _screen_positions[_pointer_id]
		var spread: float = fmod(float(Time.get_ticks_msec()) / 1200.0, 1.0)
		_cv.draw_set_transform(feet, 0.0, Vector2(1.0, 0.45))
		_cv.draw_arc(Vector2.ZERO, _figure_height * (0.3 + 0.4 * spread), 0.0, TAU, 36, Color(CHERRY, 1.0 - spread), 3.0, true)
		_cv.draw_set_transform(Vector2.ZERO)
	else:
		var building_id: String = _pointer_id if _pointer_kind == "building" else str(simulation.state.people[_pointer_id]["place_id"])
		tip = _roof_top(building_id) - Vector2(0, 8)
		if _pin.visible and building_id == str(simulation.state.people[_me()]["place_id"]):
			tip.x += 52.0
		var line: PackedVector2Array = _outline_on_screen(building_id)
		_cv.draw_polyline(_closed(line), Color(PAPER, 0.8), 5.0, true)
		_cv.draw_polyline(_closed(line), CHERRY, 2.5, true)
	var beat: float = absf(sin(float(Time.get_ticks_msec()) / 260.0))
	var frame: Rect2 = map_rect.grow(-46.0)
	if frame.grow(24.0).has_point(tip - Vector2(0, 24)):
		draw_arrow(_cv, tip - Vector2(0, 14.0 * beat), Vector2.DOWN, 1.0)
		return
	var held: Vector2 = tip.clamp(frame.position, frame.end)
	var direction: Vector2 = (tip - held).normalized() if tip.distance_to(held) > 1.0 else Vector2.UP
	# Beside the main character's own pin if both are at the same edge.
	if _pin.visible and _pin.position.distance_to(held) < 70.0:
		held += direction.orthogonal() * 70.0
	draw_arrow(_cv, held + direction * (30.0 - 12.0 * beat), direction, 1.15)


## The guide's arrow, its point at tip (used by the home view too).
static func draw_arrow(canvas: CanvasItem, tip: Vector2, direction: Vector2, size: float) -> void:
	var across: Vector2 = direction.orthogonal()
	var shape: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [Vector2(0, 0), Vector2(17, 19), Vector2(8, 19), Vector2(8, 40), Vector2(-8, 40), Vector2(-8, 19), Vector2(-17, 19)]:
		shape.append(tip + (across * corner.x - direction * corner.y) * size)
	var line: PackedVector2Array = shape.duplicate()
	line.append(shape[0])
	canvas.draw_polyline(line, Color(0.15, 0.08, 0.05, 0.45), 8.0, true)
	canvas.draw_polyline(line, PAPER, 5.0, true)
	canvas.draw_colored_polygon(shape, CHERRY)


# --- Names and what people are doing -------------------------------------------

## Whether the player has a name for someone: the family, and anyone the main
## character has met. With no main character everybody is known.
func _knows(person_id: String) -> bool:
	if main_id == "" or person_id == main_id:
		return true
	var people: Dictionary = simulation.state.people
	return people[person_id]["household_id"] == people[main_id]["household_id"] or simulation.state.have_met(main_id, person_id)


## Who the main character is talking with outdoors ("" if nobody).
func _partner() -> String:
	var me: String = _me()
	if me == "":
		return ""
	var action: Dictionary = simulation.state.people[me]["action"]
	if not action.is_empty() and action["kind"] == "talk" and _screen_positions.has(action["other_id"]) and _screen_positions.has(me):
		return action["other_id"]
	return ""


func _draw_labels() -> void:
	var me: String = _me()
	var partner: String = _partner()
	for person_id: String in _screen_positions:
		if person_id == me or person_id == _hovered_person or not _label_area.has_point(_screen_positions[person_id]):
			continue
		if person_id == partner or (label_mode == LABELS_ALL and _knows(person_id)) or (label_mode == LABELS_HOUSEHOLD and me != "" \
				and simulation.state.people[person_id]["household_id"] == simulation.state.people[me]["household_id"]):
			_draw_name_tag(_head_top(person_id), _name_of(person_id) if _knows(person_id) else "Someone new")
	# What the main character has just begun to do, for a few seconds, beside
	# their marker; the panel says it the rest of the time.
	if me == "" or label_mode == LABELS_NONE or partner != "" or not _screen_positions.has(me) or not _bubbles.has(me):
		return
	var age: int = Time.get_ticks_msec() - int(_bubbles[me]["since"])
	if age < BUBBLE_FRESH_MS:
		_draw_bubble(_head_top(me) + Vector2(_text_size(simulation.state.people[me]["given_name"], 15).x / 2.0 + 16.0, -14.0), _bubbles[me]["text"], age)


func _name_of(person_id: String) -> String:
	return simulation.state.people[person_id]["given_name"] if _knows(person_id) else "Someone you haven't met"


## A small dark tag with a name, just over the head.
func _draw_name_tag(head_top: Vector2, text: String) -> void:
	var size: Vector2 = _text_size(text, 13) + Vector2(14, 3)
	var at: Vector2 = _nudge_in(head_top - Vector2(size.x / 2.0, size.y + 4.0), size).round()
	_cv.draw_style_box(_pill_box, Rect2(at, size))
	_cv.draw_string(_font, at + Vector2(7, size.y - 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


## A rounded label whose lower left corner is at anchor. It pops out and
## fades at the end of its time.
func _draw_bubble(anchor: Vector2, text: String, age_ms: int) -> void:
	var size: Vector2 = _text_size(text, 13) + Vector2(16, 7)
	anchor = _nudge_in(anchor - Vector2(0, size.y), size) + Vector2(0, size.y)
	var grow: float = 1.0
	if age_ms < BUBBLE_POP_MS:
		grow = 0.5 + 0.65 * float(age_ms) / float(BUBBLE_POP_MS)   # overshoots slightly, then settles
	elif age_ms < BUBBLE_POP_MS * 2:
		grow = 1.15 - 0.15 * float(age_ms - BUBBLE_POP_MS) / float(BUBBLE_POP_MS)
	var fade: float = clampf(float(BUBBLE_FRESH_MS - age_ms) / 500.0, 0.0, 1.0)
	_cv.draw_set_transform(anchor, 0.0, Vector2(grow, grow))
	_bubble_box.bg_color.a = 0.97 * fade
	_bubble_box.border_color.a = fade
	_cv.draw_style_box(_bubble_box, Rect2(Vector2(0, -size.y), size))
	_cv.draw_string(_font, Vector2(8, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, fade))
	_cv.draw_set_transform(Vector2.ZERO)


## The top-left corner that keeps a box of this size where labels may sit,
## moving it no further than it must.
func _nudge_in(at: Vector2, size: Vector2) -> Vector2:
	var x: float = clampf(at.x, _label_area.position.x, maxf(_label_area.position.x, _label_area.end.x - size.x))
	var y: float = clampf(at.y, _label_area.position.y, maxf(_label_area.position.y, _label_area.end.y - size.y))
	return Vector2(x, y)


# --- Conversation pictures ----------------------------------------------------
# Invented everyday subjects, not claims about what anyone said. The timing
# comes from the wall clock and a hash of IDs, never from the simulation.

enum {TOPIC_WEATHER, TOPIC_GARDEN, TOPIC_CHILDREN, TOPIC_FOOD, TOPIC_WORK, TOPIC_RADIO, TOPIC_STORE}
const TOPIC_COUNT: int = 7
## How long one person speaks before the other takes a turn (ms).
const TOPIC_TURN_MS: int = 3400
## id -> its hash, so each frame does not hash every name again.
var _id_hashes: Dictionary = {}
## The thought bubble's outline, worked out once.
var _thought_shape: PackedVector2Array = PackedVector2Array()
var _thought_line: PackedVector2Array = PackedVector2Array()


## The outline of a union of discs ([x, y, radius] each), as a closed polygon
## found by casting rays from the origin, which lies inside every disc's
## union here: the far edge along each ray.
func _round_shape(discs: Array[Vector3], steps: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in steps:
		var d: Vector2 = Vector2.from_angle(float(i) * TAU / float(steps))
		var reach: float = 0.0
		for disc: Vector3 in discs:
			var c: Vector2 = Vector2(disc.x, disc.y)
			var along: float = c.dot(d)
			var off: float = disc.z * disc.z - (c.length_squared() - along * along)
			if off >= 0.0:
				reach = maxf(reach, along + sqrt(off))
		points.append(d * reach)
	return points


func _id_hash(id: String) -> int:
	if not _id_hashes.has(id):
		_id_hashes[id] = absi(id.hash())
	return _id_hashes[id]


## Who is speaking in a pair now and about what: [speaker_id, topic, phase 0..1].
func _topic_now(a: String, b: String, now: int) -> Array:
	var h: int = _id_hash(a + "|" + b)
	var t: int = now + h % 5003
	var turn: int = t / TOPIC_TURN_MS
	var speaker: String = a if (turn + h) % 2 == 0 else b
	var topic: int = absi(hash(Vector2i(h, turn))) % TOPIC_COUNT
	return [speaker, topic, float(t % TOPIC_TURN_MS) / float(TOPIC_TURN_MS)]


## Pops in with a small overshoot and fades at the end; returns [scale, alpha].
func _pop(phase: float, length_ms: float) -> Array:
	var ms: float = phase * length_ms
	var grow: float = 1.0
	if ms < 160.0:
		grow = 0.4 + 0.75 * ms / 160.0
	elif ms < 320.0:
		grow = 1.15 - 0.15 * (ms - 160.0) / 160.0
	var alpha: float = clampf((length_ms - ms) / 350.0, 0.0, 1.0) * clampf(ms / 90.0, 0.0, 1.0)
	return [grow, alpha]


## A filled oval drawn as a polygon, so it keeps the transform in force
## (_ellipse sets its own).
func _oval(centre: Vector2, rx: float, ry: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 12:
		var d: Vector2 = Vector2.from_angle(float(i) * TAU / 12.0)
		points.append(centre + Vector2(d.x * rx, d.y * ry))
	_cv.draw_colored_polygon(points, color)


## A thought bubble over someone speaking, with a small picture of an
## everyday subject. Each turn pops in, holds and fades.
func _draw_thought(head_top: Vector2, s: float, topic: int, phase: float) -> void:
	var pop: Array = _pop(phase, float(TOPIC_TURN_MS))
	var g: float = float(pop[0]) * s
	var a: float = pop[1]
	var paper: Color = Color(1.0, 0.99, 0.95, 0.95 * a)
	var edge: Color = Color(INK, 0.45 * a)
	_cv.draw_circle(head_top + Vector2(-3.0, -1.0) * s, 1.2 * s, paper)
	_cv.draw_circle(head_top + Vector2(-6.0, -4.0) * s, 1.8 * s, paper)
	var centre: Vector2 = head_top + Vector2(-12.0, -12.0) * s
	_cv.draw_set_transform(centre, 0.0, Vector2(g, g))
	# A cloud-edged bubble: one disc with three bumps, outlined once.
	if _thought_shape.is_empty():
		_thought_shape = _round_shape([Vector3(0, 0, 8.0), Vector3(-5.5, -3.0, 4.0), Vector3(5.5, -3.0, 4.0), Vector3(0, -5.5, 4.0)], 24)
		_thought_line = _closed(_thought_shape)
	_cv.draw_colored_polygon(_thought_shape, paper)
	_cv.draw_polyline(_thought_line, edge, 1.0, true)
	match topic:
		TOPIC_WEATHER:
			var sun: Color = Color(MUSTARD, a)
			_cv.draw_circle(Vector2(-1.5, -1.5), 3.0, sun)
			for ray: int in 6:
				var d: Vector2 = Vector2.from_angle(float(ray) * TAU / 6.0 + 0.3)
				_cv.draw_line(Vector2(-1.5, -1.5) + d * 3.8, Vector2(-1.5, -1.5) + d * 5.0, sun, 0.8)
			var cloud: Color = Color(0.70, 0.74, 0.80, a)
			_cv.draw_circle(Vector2(1.2, 2.2), 2.2, cloud)
			_cv.draw_circle(Vector2(3.6, 1.4), 2.6, cloud)
			_cv.draw_rect(Rect2(0.8, 2.2, 5.0, 2.0), cloud)
		TOPIC_GARDEN:
			var stem: Color = Color(0.30, 0.52, 0.28, a)
			_cv.draw_line(Vector2(0, 0), Vector2(0, 5.0), stem, 1.0)
			_cv.draw_line(Vector2(0, 3.2), Vector2(2.4, 1.8), stem, 1.0)
			for petal: int in 5:
				_cv.draw_circle(Vector2.from_angle(float(petal) * TAU / 5.0) * 2.0 + Vector2(0, -1.8), 1.6, Color(0.95, 0.58, 0.70, a))
			_cv.draw_circle(Vector2(0, -1.8), 1.1, Color(MUSTARD, a))
		TOPIC_CHILDREN:
			_cv.draw_circle(Vector2(0, 0), 4.2, Color(CHERRY, a))
			_cv.draw_arc(Vector2(0, 0), 4.2, -0.6, 0.6, 6, Color(1, 1, 1, 0.8 * a), 1.0)
			_cv.draw_line(Vector2(-4.0, 0.6), Vector2(4.0, 0.6), Color(1, 1, 1, 0.8 * a), 1.0)
		TOPIC_FOOD:
			var crust: Color = Color(0.82, 0.60, 0.32, a)
			_fill(PackedVector2Array([Vector2(-5.0, 0), Vector2(5.0, 0), Vector2(4.0, 3.0), Vector2(-4.0, 3.0)]), Color(0.62, 0.62, 0.66, a))
			_cv.draw_arc(Vector2(0, 0.4), 5.0, PI, TAU, 10, crust, 2.6)
			for vent: int in 3:
				_cv.draw_line(Vector2(-2.0 + 2.0 * float(vent), -2.6), Vector2(-1.4 + 2.0 * float(vent), -1.6), Color(0.55, 0.30, 0.18, a), 0.8)
		TOPIC_WORK:
			_cv.draw_line(Vector2(-3.6, 4.0), Vector2(2.0, -1.6), Color(0.55, 0.38, 0.22, a), 1.6)
			_fill(PackedVector2Array([Vector2(-0.4, -4.6), Vector2(4.8, 0.6), Vector2(3.4, 2.0), Vector2(-1.8, -3.2)]), Color(0.40, 0.40, 0.44, a))
		TOPIC_RADIO:
			var wood: Color = Color(0.55, 0.36, 0.22, a)
			_fill(PackedVector2Array([Vector2(-5.0, 4.0), Vector2(5.0, 4.0), Vector2(5.0, -1.0), Vector2(0, -4.2), Vector2(-5.0, -1.0)]), wood)
			_cv.draw_circle(Vector2(-1.8, 0.8), 2.0, Color(0.93, 0.86, 0.66, a))
			_cv.draw_circle(Vector2(2.8, -0.2), 0.8, Color(MUSTARD, a))
			_cv.draw_circle(Vector2(2.8, 2.2), 0.8, Color(MUSTARD, a))
		TOPIC_STORE:
			var cane: Color = Color(0.78, 0.60, 0.34, a)
			_cv.draw_arc(Vector2(0, -0.2), 3.6, PI, TAU, 10, Color(0.55, 0.38, 0.22, a), 1.0)
			_fill(PackedVector2Array([Vector2(-5.0, -0.2), Vector2(5.0, -0.2), Vector2(3.6, 4.4), Vector2(-3.6, 4.4)]), cane)
			_cv.draw_line(Vector2(-4.4, 2.0), Vector2(4.4, 2.0), Color(0.55, 0.38, 0.22, a), 0.7)
			_cv.draw_circle(Vector2(-1.6, -1.0), 1.2, Color(0.80, 0.22, 0.20, a))
			_cv.draw_circle(Vector2(1.2, -1.2), 1.1, Color(0.40, 0.62, 0.28, a))
	_cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The main character's conversation: dots passing between the two, and a
## small picture of an everyday subject over whoever is speaking.
func _draw_conversation() -> void:
	var partner: String = _partner()
	if partner == "":
		return
	var me: String = _me()
	var now: int = Time.get_ticks_msec()
	var a: Vector2 = _screen_positions[me] - Vector2(0, _figure_height * 0.62)
	var b: Vector2 = _screen_positions[partner] - Vector2(0, _figure_height * 0.62)
	var dots: int = maxi(3, int(a.distance_to(b) / 10.0))
	for index: int in dots:
		var t: float = (float(index) + fmod(float(now) / 500.0, 1.0)) / float(dots)
		_cv.draw_circle(a.lerp(b, t) - Vector2(0, sin(t * PI) * 8.0), 2.0, Color(COLOR_TALK, 0.9))
	var turn: Array = _topic_now(me if me < partner else partner, partner if me < partner else me, now)
	var size: float = clampf(_figure_height / 36.0, 1.1, 2.0)
	_draw_thought(_head_top(turn[0]) + Vector2(12.0 * size, -28.0), size, int(turn[1]), float(turn[2]))


# --- The pointer -------------------------------------------------------------

## Whether the pointer is over a panel or a button rather than the street.
func _over_a_panel() -> bool:
	if not is_inside_tree():
		return false
	var control: Control = get_viewport().gui_get_hovered_control()
	return control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP


func _update_hover() -> void:
	_hovered_person = ""
	_hovered_building = ""
	if _dragging or _mini_dragging or _minimap_has(_hover) or not Rect2(Vector2.ZERO, Look.screen).has_point(_hover) or _over_a_panel():
		return
	_hovered_person = _person_at(_hover)
	if _hovered_person == "":
		_hovered_building = _building_at(_hover)


## The person at a point on the screen. The whole figure can be clicked and a
## margin round it; the nearest wins, and somebody else before the main
## character. A person a house hides cannot be clicked through it.
func _person_at(point: Vector2) -> String:
	var best_id: String = ""
	var best: float = INF
	var me: String = _me()
	for person_id: String in _screen_positions:
		var feet: Vector2 = _screen_positions[person_id]
		var head: Vector2 = _head_top(person_id)
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(point, feet, head)
		var distance: float = on.distance_to(point)
		if distance > maxf(15.0, _figure_height * 0.32):
			continue
		if person_id == me:
			distance += 10.0
		if distance < best and (person_id == me or not _stands_behind((feet - _offset) / _scale)):
			best = distance
			best_id = person_id
	return best_id


## The building drawn at a point on the screen ("" if none), the frontmost
## where two overlap.
func _building_at(point: Vector2) -> String:
	var flat: Vector2 = _iso_of_screen(point)
	var found: String = ""
	for building_id: String in _building_ids:
		if (found == "" or float(_depths[building_id]) > float(_depths[found])) and Geometry2D.is_point_in_polygon(flat, _outlines[building_id]):
			found = building_id
	return found


func _outline_on_screen(building_id: String) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(_scale, _scale), 0.0, _offset) * (_outlines[building_id] as PackedVector2Array)


## Lights up what the pointer is on, so that it plainly can be clicked.
func _draw_hover_outline() -> void:
	if _hovered_building != "":
		var line: PackedVector2Array = _outline_on_screen(_hovered_building)
		_cv.draw_colored_polygon(line, Color(1.0, 0.96, 0.80, 0.13))
		_cv.draw_polyline(_closed(line), Color(INK, 0.35), 5.5, true)
		_cv.draw_polyline(_closed(line), Color("#FFF3C9"), 3.0, true)
	elif _hovered_person != "" and _hovered_person != _me():
		_cv.draw_set_transform(_screen_positions[_hovered_person], 0.0, Vector2(1.0, 0.45))
		_cv.draw_arc(Vector2.ZERO, _figure_height * 0.33, 0.0, TAU, 36, Color(INK, 0.4), 5.5, true)
		_cv.draw_arc(Vector2.ZERO, _figure_height * 0.33, 0.0, TAU, 36, Color("#FFF3C9"), 3.0, true)
		_cv.draw_set_transform(Vector2.ZERO)


## By the pointer: who somebody is and what they are doing, if the main
## character knows them; or which house it is and how many are in it.
func _draw_hover_label() -> void:
	var title: String = ""
	var line: String = ""
	if _incident_at(_hover) and not _over_a_panel():
		title = GoingsOn.incident(simulation.world, _incident_shown()["id"])["title"]
		line = "Click to go and see"
	elif _hovered_person != "":
		var person: Dictionary = simulation.state.people[_hovered_person]
		title = _name_of(_hovered_person)
		if _knows(_hovered_person):
			if _hovered_person == main_id:
				title += " (you)"
			elif main_id == "" or person["household_id"] != simulation.state.people[main_id]["household_id"]:
				title += " " + str(person["family_name"])
			line = _bubbles.get(_hovered_person, {}).get("text", "")
	elif _hovered_building != "":
		title = area.buildings[_hovered_building]["label"]
		if _hovered_building == _home:
			title += " (home)"
		var counts: Array = _inside.get(_hovered_building, [0, 0])
		if int(counts[0]) > 0:
			line = "%d inside" % int(counts[0]) if int(counts[1]) == 0 else ("%d inside, asleep" % int(counts[0]) if counts[0] == counts[1] else "%d inside, %d asleep" % counts)
	if title == "":
		return
	var size: Vector2 = Vector2(maxf(_text_size(title, 14).x, _text_size(line, 12).x) + 18.0, 26.0 if line == "" else 43.0)
	var at: Vector2 = _hover + Vector2(16, 22)
	if at.x + size.x > _label_area.end.x:
		at.x = _hover.x - 12.0 - size.x
	if at.y + size.y > _label_area.end.y:
		at.y = _hover.y - 12.0 - size.y
	at = _nudge_in(at, size).round()
	_cv.draw_style_box(_pill_box, Rect2(at, size))
	_cv.draw_string(_font, at + Vector2(9, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if line != "":
		_cv.draw_string(_font, at + Vector2(9, 35), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(PAPER, 0.85))


# --- Floats and toasts -------------------------------------------------------

func _draw_floats() -> void:
	var now: int = Time.get_ticks_msec()
	var kept: Array = []
	for item: Dictionary in _floats:
		var age: int = now - int(item["since"])
		if age > FLOAT_MS:
			continue
		kept.append(item)
		var progress: float = float(age) / float(FLOAT_MS)
		var at: Vector2 = _iso((item["point"] as Vector2).x, (item["point"] as Vector2).y) - Vector2(0, float(item["lift"]) + 34.0 * progress)
		var color: Color = item["color"]
		var alpha: float = 1.0 - progress * progress
		var text: String = item["text"]
		var width: float = _text_size(text, 16).x
		# A rise or fall ("+3", "-$1.20") also gets a drawn chevron, so it
		# reads without telling green from red.
		var sign: int = _float_sign(text)
		var mark: float = 13.0 if sign != 0 else 0.0
		var corner: Vector2 = _nudge_in(at - Vector2((width + mark) / 2.0, 16.0), Vector2(width + mark, 20.0)) + Vector2(mark, 16.0)
		if sign != 0:
			_draw_chevron(corner + Vector2(-7.0, -6.0), sign, Color(color, alpha), Color(1, 0.98, 0.92, alpha))
		_cv.draw_string_outline(_font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(1, 0.98, 0.92, alpha))
		_cv.draw_string(_font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(color, alpha))
	_floats = kept


## 1 for a text that reports a rise ("+3", "+$0.50"), -1 for a fall, 0 otherwise.
func _float_sign(text: String) -> int:
	if text.length() < 2 or not (text[1] == "$" or text[1].is_valid_int()):
		return 0
	if text[0] == "+":
		return 1
	return -1 if text[0] == "-" else 0


## A small chevron pointing up (1) or down (-1), with a pale outline.
func _draw_chevron(centre: Vector2, direction: int, color: Color, edge: Color) -> void:
	var d: float = float(direction)
	var points: PackedVector2Array = PackedVector2Array([centre + Vector2(-4.5, 2.5 * d), centre + Vector2(0, -2.5 * d), centre + Vector2(4.5, 2.5 * d)])
	_cv.draw_polyline(points, edge, 5.0, true)
	_cv.draw_polyline(points, color, 2.4, true)


func _draw_toasts() -> void:
	var now: int = Time.get_ticks_msec()
	var kept: Array = []
	var row: int = 0
	for index: int in range(_toasts.size() - 1, -1, -1):
		var toast: Dictionary = _toasts[index]
		var age: int = now - int(toast["since"])
		if age > TOAST_MS:
			continue
		kept.push_front(toast)
		var text: String = toast["text"]
		var size: Vector2 = _text_size(text, 15) + Vector2(28, 14)
		# Stacked upward from the bottom of the map, newest lowest; slides in.
		var slide: float = clampf(float(age) / 220.0, 0.0, 1.0)
		var top_left: Vector2 = Vector2(map_rect.get_center().x - size.x / 2.0,
				map_rect.end.y - (row + 1) * (size.y + 6.0) + (1.0 - slide) * 16.0)
		# Kept to the left of the minimap while it shows.
		if _mini_alpha > 0.01:
			top_left.x = maxf(map_rect.position.x + 4.0, minf(top_left.x, _minimap_rect.position.x - 8.0 - size.x))
		var fade: float = clampf(float(TOAST_MS - age) / 600.0, 0.0, 1.0) * slide
		modulate_box(_toast_box, fade)
		_cv.draw_style_box(_toast_box, Rect2(top_left, size))
		_cv.draw_string(_font, top_left + Vector2(14, size.y - 10.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PAPER, fade))
		row += 1
	modulate_box(_toast_box, 1.0)
	_toasts = kept


func modulate_box(box: StyleBoxFlat, alpha: float) -> void:
	box.bg_color.a = 0.94 * alpha
	box.border_color.a = alpha


# --- Minimap -----------------------------------------------------------------

func _mini_of_iso(u: Vector2) -> Vector2:
	return _mini_origin + (u - _mini_bounds.position) * _mini_scale


func _iso_of_mini(point: Vector2) -> Vector2:
	return (point - _mini_origin) / _mini_scale + _mini_bounds.position


func _mini_polygon(points: Array) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for point: Variant in points:
		var p: Vector2 = Vector2(point[0], point[1]) if point is Array else point
		result.append(_mini_of_iso(_flat(p)))
	return result


## Works out the minimap's still picture once: the card's inner area holds
## the area's bounds at one scale, centred.
func _plan_minimap() -> void:
	_mini_lots.clear()
	_mini_street.clear()
	_mini_buildings.clear()
	if _mini_bounds.size.x <= 0.0 or _mini_bounds.size.y <= 0.0:
		return
	var inner: Rect2 = MINIMAP_RECT.grow(-MINIMAP_PAD)
	_mini_scale = minf(inner.size.x / _mini_bounds.size.x, inner.size.y / _mini_bounds.size.y)
	_mini_origin = inner.get_center() - _mini_bounds.size * _mini_scale / 2.0
	for lot_id: String in area.lots:
		_mini_lots.append(_mini_polygon(area.lots[lot_id]["boundary"]))
	var clip: PackedVector2Array = PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	for street_id: String in area.streets:
		var street: Dictionary = area.streets[street_id]
		var line: Array = street["centerline"]
		var half: float = float(street["width"]) / 2.0
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var along: Vector2 = (b - a).normalized()
			var across: Vector2 = along.orthogonal() * half
			# Run on past the ends, then cut to the card.
			a -= along * 400.0 * FOOT
			b += along * 400.0 * FOOT
			var strip: PackedVector2Array = _mini_polygon([a + across, b + across, b - across, a - across])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(strip, clip):
				_mini_street.append(piece)
	for building_id: String in _building_ids:
		_mini_buildings.append([building_id, _mini_polygon(area.buildings[building_id]["footprint"])])


## Whether the minimap is worth showing: asked for, and some of the area is
## out of the map's view.
func _minimap_wanted() -> bool:
	if not minimap_visible or _mini_lots.is_empty():
		return false
	if _mini_dragging:
		return true
	var view: Rect2 = map_rect.grow(20.0)
	var b: Rect2 = _mini_bounds
	for corner: Vector2 in [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]:
		if not view.has_point(corner * _scale + _offset):
			return true
	return false


func _minimap_has(point: Vector2) -> bool:
	return _mini_alpha > 0.5 and _minimap_rect.has_point(point)


func _draw_minimap() -> void:
	var now: int = Time.get_ticks_msec()
	var want: bool = _minimap_wanted()
	if want != _mini_want:
		_mini_want = want
		# Start the new fade from where the old one had got to.
		var done: float = _mini_alpha if want else 1.0 - _mini_alpha
		_mini_since = now - int(done * float(MINIMAP_FADE_MS))
	var t: float = clampf(float(now - _mini_since) / float(MINIMAP_FADE_MS), 0.0, 1.0)
	_mini_alpha = t if _mini_want else 1.0 - t
	if _mini_alpha < 0.01:
		return
	var a: float = _mini_alpha
	# The card's picture is worked out once at its normal place; it is moved
	# with the map's corner when the map's frame changes.
	_cv.draw_set_transform(_mini_shift)
	var card: Rect2 = MINIMAP_RECT
	var inner: Rect2 = card.grow(-MINIMAP_PAD)
	modulate_box(_mini_box, a)
	_cv.draw_style_box(_mini_box, card)
	modulate_box(_mini_box, 1.0)
	_cv.draw_rect(inner, Color(0.80, 0.84, 0.70, a))
	for lot: PackedVector2Array in _mini_lots:
		_cv.draw_colored_polygon(lot, Color(0.66, 0.76, 0.54, a))
		_cv.draw_polyline(_closed(lot), Color(0.95, 0.94, 0.88, 0.8 * a), 1.0)
	for piece: PackedVector2Array in _mini_street:
		_cv.draw_colored_polygon(piece, Color(0.48, 0.48, 0.50, a))
	for item: Array in _mini_buildings:
		var id: String = item[0]
		var shape: PackedVector2Array = item[1]
		var fill: Color = Color(0.93, 0.89, 0.80)
		if id == _home:
			fill = TEAL
		elif _is_store(area.buildings[id]):
			fill = CHERRY
		_cv.draw_colored_polygon(shape, Color(fill, a))
		_cv.draw_polyline(_closed(shape), Color(INK, 0.7 * a), 1.0)
	# People outdoors, the player's household on top.
	var players: String = simulation.state.player_household_id()
	for pass_players: bool in [false, true]:
		for person_id: String in _screen_positions:
			var person: Dictionary = simulation.state.people[person_id]
			if (person["household_id"] == players) != pass_players:
				continue
			var at: Vector2 = _mini_of_iso(_iso_of_screen(_screen_positions[person_id]))
			if not inner.grow(-1.0).has_point(at):
				continue
			var color: Color = COLOR_PLAYER if pass_players else COLOR_NEIGHBOR
			_cv.draw_circle(at, 2.6, Color(PAPER, a))
			_cv.draw_circle(at, 1.8, Color(color, a))
	# What the map shows now, cut to the card.
	var view: Rect2 = Rect2(_mini_of_iso(_iso_of_screen(map_rect.position)), map_rect.size / _scale * _mini_scale)
	view = view.intersection(inner)
	if view.has_area():
		_cv.draw_rect(view, Color(1, 1, 1, 0.16 * a))
		_cv.draw_rect(view, Color(TEAL_DARK, 0.95 * a), false, 1.5)
	_cv.draw_set_transform(Vector2.ZERO)


## Glides the camera so the minimap point comes to the middle of the map.
func _minimap_go(point: Vector2) -> void:
	var inner: Rect2 = MINIMAP_RECT.grow(-MINIMAP_PAD)
	var p: Vector2 = (point - _mini_shift).clamp(inner.position, inner.end)
	_set_following(false)
	_start_focus("point", "", _iso_of_mini(p))


# --- Input -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if simulation == null:
		return
	if event is InputEventMouseMotion:
		_on_motion(event)
	elif event is InputEventMagnifyGesture:
		# A Mac trackpad sends gestures, not wheel clicks: pinch zooms about
		# the fingers, and a two-finger slide moves the view.
		var pinch: InputEventMagnifyGesture = event
		if pinch.factor > 0.0:
			_zoom_by(pinch.factor, pinch.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventPanGesture:
		_slide(-(event as InputEventPanGesture).delta * PAN_GESTURE_SPEED)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if event.is_pressed() and _on_key((event as InputEventKey).keycode):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		_on_button(event)


func _on_motion(motion: InputEventMouseMotion) -> void:
	_hover = motion.position
	if _mini_dragging:
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_minimap_go(motion.position)
		else:
			_mini_dragging = false
		get_viewport().set_input_as_handled()
		return
	if _pressing and (motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE)) != 0:
		if not _dragging and motion.position.distance_to(_press_at) > DRAG_THRESHOLD:
			_dragging = true
		if _dragging:
			_slide(motion.relative)
	_update_hover()
	var on_something: bool = _hovered_person != "" or _hovered_building != ""
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if _dragging else (Input.CURSOR_POINTING_HAND if on_something else Input.CURSOR_ARROW))


## Moves or zooms the view by a key; false if the key means nothing here.
func _on_key(key: Key) -> bool:
	match key:
		KEY_A:
			_slide(Vector2(40, 0))
		KEY_D:
			_slide(Vector2(-40, 0))
		KEY_W:
			_slide(Vector2(0, 40))
		KEY_S:
			_slide(Vector2(0, -40))
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			_zoom_by(ZOOM_STEP, map_rect.get_center())
		KEY_MINUS, KEY_KP_SUBTRACT:
			_zoom_by(1.0 / ZOOM_STEP, map_rect.get_center())
		KEY_HOME, KEY_R:
			reset_view()
		_:
			return false
	return true


func _on_button(click: InputEventMouseButton) -> void:
	_hover = click.position
	match click.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if click.pressed:
				_zoom_by(ZOOM_STEP if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP, click.position)
		MOUSE_BUTTON_MIDDLE:
			_pressing = click.pressed
			_dragging = false
			_press_at = click.position
		MOUSE_BUTTON_RIGHT:
			if click.pressed:
				_click(click.position, false)
		MOUSE_BUTTON_LEFT:
			if _mini_dragging and not click.pressed:
				_mini_dragging = false
			elif click.pressed and _minimap_has(click.position):
				_mini_dragging = true
				_minimap_go(click.position)
			elif click.pressed:
				_pressing = true
				_dragging = false
				_press_at = click.position
			else:
				# A click, unless the hand has dragged the view about.
				var clicked: bool = _pressing and not _dragging
				_pressing = false
				_dragging = false
				if clicked:
					_click(click.position, true)


## A click is a click: on someone, on a building, or (left button) on the
## ground, where the main character is to walk.
func _click(point: Vector2, on_ground: bool) -> void:
	if _incident_at(point):
		_add_ripple(point, false)
		target_clicked.emit("incident", GoingsOn.now(simulation)["id"], point)
		return
	var person_id: String = _person_at(point)
	if person_id != "":
		_add_ripple(point, false)
		target_clicked.emit("person", person_id, point)
		return
	var building_id: String = _building_at(point)
	if building_id != "":
		_add_ripple(point, false)
		target_clicked.emit("building", building_id, point)
		return
	if on_ground:
		_add_ripple(point, true)
		var at: Vector2 = _area_of(_iso_of_screen(point))
		ground_clicked.emit(roundi(at.x), roundi(at.y))


## Something to see at once where the player clicked: footprints on open
## ground (until the way there is shown), a ring on anything else.
func _add_ripple(point: Vector2, ground: bool) -> void:
	_ripples.append({"flat": _iso_of_screen(point), "since": Time.get_ticks_msec(), "ground": ground})
	while _ripples.size() > 6:
		_ripples.pop_front()


func _draw_ripples() -> void:
	var now: int = Time.get_ticks_msec()
	var kept: Array = []
	for ripple: Dictionary in _ripples:
		var t: float = float(now - int(ripple["since"])) / float(RIPPLE_MS)
		if t >= 1.0:
			continue
		kept.append(ripple)
		var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
		var at: Vector2 = (ripple["flat"] as Vector2) * _scale + _offset
		if ripple["ground"] and _order_mark_alpha() < 0.5:
			_draw_footprints(at, 1.0 - t * t)
		_cv.draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
		_cv.draw_arc(Vector2.ZERO, 5.0 + 24.0 * eased, 0.0, TAU, 28, Color(1, 1, 1, 0.55 * (1.0 - t)), 4.5, true)
		_cv.draw_arc(Vector2.ZERO, 5.0 + 24.0 * eased, 0.0, TAU, 28, Color(MUSTARD, 1.0 - t * t), 2.4, true)
		_cv.draw_set_transform(Vector2.ZERO)
	_ripples = kept
