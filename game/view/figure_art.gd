extends RefCounted
## People, drawn in code (D-058): the one place that turns a person's look
## into a picture, so that a portrait, a figure on the street and a figure on
## the creation screen are plainly the same person. Presentation only.
##
## Every function takes a "subject", a plain Dictionary:
##   {"id": String, "sex": "female" | "male" | "", "age": int,
##    "look": {"skin", "hair", "hair_color", "clothes"}}
## subject() makes one. Where a look (or part of one) is missing, it is chosen
## from the person's ID, always the same way, so people in older data still
## have a face of their own. This file uses no other view script, so any of
## them can use it.

const INK: Color = Color("#3B2F2A")
const PAPER: Color = Color("#F3E9D2")
const PAPER_DARK: Color = Color("#E4D3AE")
const TEAL: Color = Color("#2F5D62")
const MUSTARD: Color = Color("#E0A526")
const CREAM: Color = Color("#F7F0E0")
const SHOE: Color = Color("#3A2A22")
const BLUSH: Color = Color(0.88, 0.36, 0.30, 0.26)
const RIBBON: Color = Color("#B5442F")

const SKINS: Array[Color] = [
	Color("#F7DAC3"), Color("#EEC6A4"), Color("#DBA67B"), Color("#BD8558"), Color("#90603F"), Color("#64422F"),
]
const HAIR_COLORS: Array[Color] = [
	Color("#4A3122"), Color("#2A211E"), Color("#7B4A2A"), Color("#A9793F"), Color("#DDB565"), Color("#B0532B"), Color("#B4B0AA"),
]
const CLOTHES: Array[Color] = [
	Color("#3F70B8"), Color("#C04A3A"), Color("#5E9150"), Color("#E3AE3C"), Color("#87598F"),
	Color("#2F7F82"), Color("#DE8495"), Color("#94663F"), Color("#E9DFC6"), Color("#3B4766"),
]
const SKIN_COUNT: int = 6
const HAIR_COUNT: int = 8
const HAIR_COLOR_COUNT: int = 7
const CLOTHES_COUNT: int = 10

## Plain words for each choice, for tooltips.
const SKIN_WORDS: Array[String] = ["Very fair", "Fair", "Tan", "Light brown", "Brown", "Deep brown"]
const HAIR_WORDS: Array[String] = ["Side parting", "Cropped short", "Soft waves", "Swept back", "Bob", "Curls", "Ponytail", "Pinned up"]
const HAIR_COLOR_WORDS: Array[String] = ["Dark brown", "Black", "Chestnut", "Light brown", "Blond", "Red", "Gray"]
const CLOTHES_WORDS: Array[String] = ["Blue", "Red", "Green", "Yellow", "Purple", "Teal", "Pink", "Brown", "Cream", "Navy"]

## How each set of clothes is cut or patterned.
enum {PLAIN, DOTS, CARDIGAN, CHECK, STRIPES, JACKET, VEST}
const CUT_FEMALE: Array[int] = [PLAIN, DOTS, CARDIGAN, PLAIN, CHECK, JACKET, STRIPES, CARDIGAN, DOTS, JACKET]
const CUT_MALE: Array[int] = [PLAIN, CHECK, CARDIGAN, VEST, PLAIN, VEST, STRIPES, JACKET, CARDIGAN, JACKET]
## Trousers that go with each set of clothes.
const TROUSERS: Array[Color] = [
	Color("#6A5A4A"), Color("#3F4657"), Color("#6B5B45"), Color("#4F5560"), Color("#4A4A52"),
	Color("#74634E"), Color("#55606B"), Color("#5B4636"), Color("#7A5E46"), Color("#33394B"),
]
## Hair styles offered to people whose look is not recorded.
const HAIR_FEMALE: Array[int] = [2, 4, 5, 7, 2, 4]
const HAIR_GIRL: Array[int] = [4, 6, 2, 6, 5]
const HAIR_MALE: Array[int] = [0, 1, 3, 0, 5]
const HAIR_BOY: Array[int] = [0, 1, 5, 0]
## Which of the game's offered given names (data/fiction/names.json) are drawn
## as a man's when nothing else says. Drawing only; nobody's record depends
## on it, and the player may give any name to anyone.
const MALE_GIVEN: Array[String] = [
	"Albert", "Arthur", "Bernard", "Charles", "Dennis", "Donald", "Edward", "Ernest", "Eugene", "Frank", "Fred",
	"George", "Gerald", "Harold", "Henry", "Howard", "James", "Kenneth", "Lawrence", "Leo", "Michael", "Paul",
	"Peter", "Philip", "Ralph", "Raymond", "Richard", "Robert", "Roger", "Stanley", "Thomas", "Walter", "William",
]

## Below this figure height in pixels only the main shapes are drawn.
const DETAIL_HEIGHT: float = 46.0
## Round things smaller across than this many pixels are drawn without edge
## smoothing, which costs a good deal and could not be seen.
const SMOOTH_SIZE: float = 9.0
const FACE_RADIUS: float = 5.5


## Shapes worked out once, in units of the head's radius, and only moved and
## scaled after that: a street has dozens of people redrawn every frame.
static var _ovals: Dictionary = {}
static var _faces: Dictionary = {}
static var _caps: Dictionary = {}
static var _backs: Dictionary = {}


# --- Who ---------------------------------------------------------------------

## Gathers what the drawing needs. sex may be "" and look {} when unknown;
## family (a family name or household ID) then keeps relatives alike.
static func subject(id: String, sex: String, age: int, look: Dictionary, given_name: String = "", family: String = "") -> Dictionary:
	var shown_sex: String = sex
	if shown_sex == "" and given_name != "":
		shown_sex = sex_for_name(given_name)
	return {"id": id, "sex": shown_sex, "age": age, "look": look_of(id, shown_sex, age, look, family)}


static func sex_for_name(given_name: String) -> String:
	return "male" if MALE_GIVEN.has(given_name) else "female"


## The look given, with anything missing chosen from the ID and every index
## brought into range.
static func look_of(id: String, sex: String, age: int, look: Dictionary, family: String = "") -> Dictionary:
	var styles: Array[int] = HAIR_FEMALE
	if sex == "male":
		styles = HAIR_BOY if age < 14 else HAIR_MALE
	elif age < 14:
		styles = HAIR_GIRL
	var kin: String = family if family != "" else id
	var gray: bool = age >= 62 and _choice(id + "gray", 4) > 0
	var made: Dictionary = {
		"skin": _choice(kin + "skin", SKIN_COUNT),
		"hair": styles[_choice(id + "style", styles.size())],
		"hair_color": 6 if gray else _choice(id + "hair", HAIR_COLOR_COUNT - 1),
		"clothes": _choice(id + "clothes", CLOTHES_COUNT),
	}
	var counts: Dictionary = {"skin": SKIN_COUNT, "hair": HAIR_COUNT, "hair_color": HAIR_COLOR_COUNT, "clothes": CLOTHES_COUNT}
	for key: String in counts:
		if look.has(key):
			made[key] = clampi(int(look[key]), 0, int(counts[key]) - 1)
	return made


static func _choice(key: String, count: int) -> int:
	return absi(key.hash()) % count


static func skin_color(who: Dictionary) -> Color:
	return SKINS[int(who["look"]["skin"])]


## Hair grays a little with the years, whatever colour was chosen.
static func hair_color(who: Dictionary) -> Color:
	var color: Color = HAIR_COLORS[int(who["look"]["hair_color"])]
	return color.lerp(HAIR_COLORS[6], 0.38 * smoothstep(48.0, 78.0, float(int(who["age"]))))


static func clothes_color(who: Dictionary) -> Color:
	return CLOTHES[int(who["look"]["clothes"])]


# --- Proportions -------------------------------------------------------------

## A value read off a line drawn through (age, value) points.
static func _by_age(age: float, points: Array[Vector2]) -> float:
	if age <= points[0].x:
		return points[0].y
	for index: int in range(1, points.size()):
		if age <= points[index].x:
			return lerpf(points[index - 1].y, points[index].y, (age - points[index - 1].x) / (points[index].x - points[index - 1].x))
	return points[points.size() - 1].y


## How tall a person stands beside a grown man (1.0).
static func height_factor(sex: String, age: int) -> float:
	var years: float = float(age)
	var tall: float = _by_age(years, [Vector2(0, 0.40), Vector2(3, 0.52), Vector2(6, 0.63), Vector2(9, 0.73), Vector2(12, 0.83), Vector2(15, 0.94), Vector2(18, 1.0), Vector2(62, 1.0), Vector2(82, 0.95)])
	return tall * (0.955 if sex == "female" and age >= 14 else 1.0)


## The measures of a figure, in hundredths of a grown man's height.
static func _measure(who: Dictionary) -> Dictionary:
	var age: float = float(int(who["age"]))
	var female: bool = who["sex"] == "female"
	var total: float = height_factor(who["sex"], int(age)) * 100.0
	var head: float = _by_age(age, [Vector2(0, 11.2), Vector2(3, 11.8), Vector2(9, 12.4), Vector2(18, 12.8)])
	var broad: float = _by_age(age, [Vector2(0, 7.6), Vector2(3, 8.0), Vector2(9, 9.4), Vector2(14, 10.6), Vector2(18, 11.0 if female else 13.2)])
	var middle: float = total - head * 1.06
	var shoulder: float = middle - head * 1.06 - 1.4
	return {
		"total": total, "head": head, "broad": broad, "middle": middle, "shoulder": shoulder,
		"hip": shoulder * _by_age(age, [Vector2(1, 0.42), Vector2(6, 0.47), Vector2(16, 0.53)]),
		"arm": _by_age(age, [Vector2(0, 3.8), Vector2(9, 4.2), Vector2(18, 4.6 if female else 5.6)]),
	}


# --- Shapes ------------------------------------------------------------------

## A smooth closed line through the points given.
static func _smooth(points: Array[Vector2], steps: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var count: int = points.size()
	for index: int in count:
		var a: Vector2 = points[(index + count - 1) % count]
		var b: Vector2 = points[index]
		var d: Vector2 = points[(index + 1) % count]
		var e: Vector2 = points[(index + 2) % count]
		for step: int in steps:
			out.append(b.cubic_interpolate(d, a, e, float(step) / float(steps)))
	return out


static func _shape(c: CanvasItem, points: PackedVector2Array, fill: Color, edge: Color, width: float) -> void:
	c.draw_colored_polygon(points, fill)
	var line: PackedVector2Array = points
	line.append(points[0])
	c.draw_polyline(line, edge, width, true)


static func _oval(at: Vector2, radius: Vector2, steps: int = 24) -> PackedVector2Array:
	if not _ovals.has(steps):
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in steps:
			points.append(Vector2.from_angle(TAU * float(step) / float(steps)))
		_ovals[steps] = points
	return Transform2D(0.0, radius, 0.0, at) * (_ovals[steps] as PackedVector2Array)


## A limb: a thick line with round ends and a darker edge.
static func _limb(c: CanvasItem, path: Array[Vector2], width: float, fill: Color, edge: Color, line: float) -> void:
	# Without an edge (a small figure) one plain stroke is enough.
	for pass_index: int in ([0, 1] if line > 0.0 else [1]):
		var color: Color = edge if pass_index == 0 else fill
		var thick: float = width + line * 2.0 if pass_index == 0 else width
		for index: int in path.size() - 1:
			c.draw_line(path[index], path[index + 1], color, thick, line > 0.0)
		if line <= 0.0:
			return
		for point: Vector2 in path:
			c.draw_circle(point, thick / 2.0, color, true, -1.0, thick >= SMOOTH_SIZE)


static func _lit(color: Color, light: Color) -> Color:
	return Color(color.r * light.r, color.g * light.g, color.b * light.b, color.a)


# --- The whole figure --------------------------------------------------------

## A standing figure with its feet at feet. grown_height is how many pixels
## tall a grown man would be; children come out smaller by themselves.
## pose: "stand", "walk", "sit" or "wave"; phase is the pose's own clock in
## radians (steps for a walk, wagging for a wave, breathing for a stand).
## facing runs from -1 (left) through 0 (to the viewer) to 1 (right).
## mood as in portrait(). light tints everything, for evening on the street.
static func figure(c: CanvasItem, feet: Vector2, grown_height: float, who: Dictionary, pose: String = "stand",
		phase: float = 0.0, facing: float = 0.0, mood: String = "happy", light: Color = Color.WHITE) -> void:
	var u: float = grown_height / 100.0
	var m: Dictionary = _measure(who)
	var age: int = int(who["age"])
	var female: bool = who["sex"] == "female"
	var fine: bool = grown_height >= DETAIL_HEIGHT
	var line: float = maxf(0.7, u * 0.55)
	var index: int = int(who["look"]["clothes"])
	var cut: int = CUT_FEMALE[index] if female else CUT_MALE[index]
	var main: Color = _lit(CLOTHES[index], light)
	var main_edge: Color = main.darkened(0.32)
	var skin: Color = _lit(skin_color(who), light)
	var skin_edge: Color = skin.darkened(0.28)
	var trousers: Color = _lit(TROUSERS[index], light)
	var shoe: Color = _lit(SHOE, light)
	var cream: Color = _lit(CREAM, light)
	var baby: bool = age < 1
	var walking: bool = pose == "walk" and not baby
	var sitting: bool = pose == "sit" or baby
	var step: float = sin(phase) if walking else 0.0
	var bob: float = absf(cos(phase)) * 1.6 if walking else (sin(phase) * 0.25 if pose == "stand" else 0.0)
	var broad: float = m["broad"]
	var hip: float = m["hip"]
	var drop: float = 0.0
	if baby:
		drop = hip - 5.0
	elif sitting:
		drop = hip * 0.36
	hip = hip - drop + bob
	var shoulder: float = float(m["shoulder"]) - drop + bob
	var middle: float = float(m["middle"]) - drop + bob
	# An older person's head sits a little forward and low.
	middle -= 1.6 * smoothstep(66.0, 84.0, float(age))
	var head_at: Vector2 = feet + Vector2(facing * 0.7, -middle) * u
	var head_r: float = float(m["head"]) * u

	_hair_back(c, head_at, head_r, who, light, facing, fine)

	# Legs and feet.
	var leg_x: float = broad * 0.42
	var skirt: bool = female and not baby
	var bare: bool = skirt or age < 11
	for side: float in [-1.0, 1.0]:
		var lift: float = maxf(0.0, side * step) * 4.0
		var foot: Vector2 = feet + Vector2(side * leg_x + side * step * 1.2 + facing * side * step * 3.0, -2.0 - lift) * u
		var top: Vector2 = feet + Vector2(side * leg_x, -hip) * u
		var leg: Color = trousers
		var leg_w: float = broad * 0.74 * u
		if baby:
			_limb(c, [feet + Vector2(side * 3.0, -4.5) * u, feet + Vector2(side * 8.5, -3.2) * u], 5.4 * u, main, main_edge, line if fine else 0.0)
			c.draw_circle(feet + Vector2(side * 10.6, -3.6) * u, 2.8 * u, cream, true, -1.0, true)
			continue
		if bare:
			leg = skin
			leg_w = (4.0 if female else 4.6) * u * (0.85 if age < 11 else 1.0)
		_limb(c, [top, foot + Vector2(0, -1.0) * u], leg_w, leg, leg.darkened(0.28), line if fine else 0.0)
		if bare and age < 14:
			# Short socks.
			_limb(c, [foot + Vector2(0, -4.6) * u, foot], leg_w * 1.12, cream, cream.darkened(0.2), line if fine else 0.0)
		var toe: Vector2 = foot + Vector2(facing * 1.6 + side * 0.5, 0.4) * u
		if not fine:
			c.draw_circle(toe, 2.9 * u, shoe)
			continue
		_shape(c, _oval(toe, Vector2(4.2 if not skirt else 3.5, 2.5) * u * (0.85 if age < 9 else 1.0), 20), shoe, shoe.darkened(0.15), line)

	# Seated: thighs or lap come toward the viewer.
	if sitting and not baby and not skirt:
		var thigh: Color = trousers
		for side: float in [-1.0, 1.0]:
			_limb(c, [feet + Vector2(side * leg_x, -hip) * u, feet + Vector2(side * leg_x * 1.15, -hip + 4.5) * u], broad * 0.86 * u, thigh, thigh.darkened(0.28), line if fine else 0.0)
	elif not skirt and not baby and age < 11:
		# Short trousers.
		for side: float in [-1.0, 1.0]:
			_limb(c, [feet + Vector2(side * leg_x, -hip) * u, feet + Vector2(side * (leg_x + step * 0.4), -hip * 0.72) * u], broad * 0.84 * u, trousers, trousers.darkened(0.28), line if fine else 0.0)

	# Neck.
	var neck_w: float = float(m["head"]) * (0.52 if female or age < 14 else 0.66)
	c.draw_rect(Rect2(feet + Vector2(-neck_w / 2.0, -(shoulder + 4.0)) * u, Vector2(neck_w, 6.0) * u), skin.darkened(0.10))

	# The body.
	var body: PackedVector2Array
	var waist: float = hip + (shoulder - hip) * 0.26
	if skirt:
		var hem: float = hip * (0.40 if age >= 14 else 0.56) if not sitting else maxf(hip - 11.0, 4.0)
		var flare: float = broad * (1.36 if not sitting else 1.28)
		var sway: float = step * 1.4
		body = _path(feet, u, [
			Vector2(-broad * 0.50, shoulder + 0.6), Vector2(-broad * 0.94, shoulder - 2.2), Vector2(-broad * 0.90, shoulder - 8.0),
			Vector2(-broad * 0.68, waist), Vector2(-broad * 1.02, hip - 1.0), Vector2(-flare + sway, hem + 0.8),
			Vector2(-flare * 0.5 + sway, hem - 0.8), Vector2(flare * 0.5 + sway, hem - 0.8),
			Vector2(flare + sway, hem + 0.8), Vector2(broad * 1.02, hip - 1.0), Vector2(broad * 0.68, waist),
			Vector2(broad * 0.90, shoulder - 8.0), Vector2(broad * 0.94, shoulder - 2.2), Vector2(broad * 0.50, shoulder + 0.6),
		], 4 if fine else 1)
	else:
		var low: float = hip - (1.4 if not baby else 3.0)
		body = _path(feet, u, [
			Vector2(-broad * 0.46, shoulder + 0.7), Vector2(-broad * 0.96, shoulder - 2.6), Vector2(-broad * 0.94, shoulder - 9.0),
			Vector2(-broad * 0.88, hip + 3.0), Vector2(-broad * 0.88, low), Vector2(-broad * 0.6, low - 0.5), Vector2(broad * 0.6, low - 0.5),
			Vector2(broad * 0.88, low), Vector2(broad * 0.88, hip + 3.0),
			Vector2(broad * 0.94, shoulder - 9.0), Vector2(broad * 0.96, shoulder - 2.6), Vector2(broad * 0.46, shoulder + 0.7),
		], 4 if fine else 1)
	_shape(c, body, main, main_edge, line)
	if fine:
		_clothes_detail(c, feet, u, body, broad, shoulder, waist, hip, cut, main, cream, skin, skirt, not female and age >= 14, facing)

	# Arms: sleeves, then hands.
	var arm_w: float = float(m["arm"]) * u
	var long_sleeve: bool = age >= 14 and (not female or cut == CARDIGAN or cut == JACKET)
	var sleeve: Color = main.darkened(0.07)
	if cut == VEST and not baby:
		sleeve = cream
	for side: float in [-1.0, 1.0]:
		var top: Vector2 = Vector2(side * (broad - float(m["arm"]) * 0.42), shoulder - float(m["arm"]) * 0.75)
		var swing: float = -side * step
		var elbow: Vector2 = Vector2(side * (broad + 1.8), lerpf(shoulder, hip, 0.50) + absf(swing) * 0.8)
		var hand: Vector2 = Vector2(side * (broad + 1.0) + facing * swing * 5.0, hip - 0.5 + maxf(0.0, swing) * 5.0)
		if sitting and not baby:
			hand = Vector2(side * broad * 0.46, hip + 1.5)
		elif baby:
			elbow = Vector2(side * (broad + 1.6), hip + 5.0)
			hand = Vector2(side * (broad + 2.2), hip + 2.0 + sin(phase + side) * 0.8)
		elif pose == "wave" and side > 0.0:
			elbow = Vector2(broad + 6.0, shoulder - 6.5)
			hand = Vector2(broad + 7.5 + sin(phase) * 3.0, shoulder + float(m["head"]) * 0.95)
		var path: Array[Vector2] = [_at(feet, u, top), _at(feet, u, elbow), _at(feet, u, hand)]
		if long_sleeve or baby:
			c.draw_circle(path[2] + (path[2] - path[1]).normalized() * arm_w * 0.45, arm_w * 0.52, skin, true, -1.0, fine)
			_limb(c, path, arm_w, sleeve, sleeve.darkened(0.30), line * 0.8 if fine else 0.0)
		else:
			_limb(c, path, arm_w * 0.82, skin, skin_edge, line * 0.8 if fine else 0.0)
			_limb(c, [path[0], path[0].lerp(path[1], 0.62)], arm_w * 1.12, sleeve, sleeve.darkened(0.30), line * 0.8 if fine else 0.0)

	_head(c, head_at, head_r, who, mood, light, facing)


static func _at(feet: Vector2, u: float, point: Vector2) -> Vector2:
	return feet + Vector2(point.x, -point.y) * u


static func _path(feet: Vector2, u: float, points: Array[Vector2], steps: int) -> PackedVector2Array:
	var placed: Array[Vector2] = []
	for point: Vector2 in points:
		placed.append(_at(feet, u, point))
	return _smooth(placed, steps)


## Patterns, collars, buttons and belts, kept inside the body's outline.
static func _clothes_detail(c: CanvasItem, feet: Vector2, u: float, body: PackedVector2Array, broad: float, shoulder: float,
		waist: float, hip: float, cut: int, main: Color, cream: Color, skin: Color, skirt: bool, tied: bool, facing: float) -> void:
	var turn: float = facing * broad * 0.16
	var dark: Color = main.darkened(0.24)
	var pale: Color = Color(cream, 0.55) if main.get_luminance() < 0.72 else Color(0.70, 0.36, 0.30, 0.55)
	var low: float = shoulder - (shoulder - hip) * 2.1
	match cut:
		STRIPES:
			var y: float = shoulder - 3.5
			while y > low:
				_inside_line(c, body, _at(feet, u, Vector2(-60, y)), _at(feet, u, Vector2(60, y)), pale, 1.5 * u)
				y -= 4.4
		CHECK:
			var across: float = shoulder - 3.0
			while across > low:
				_inside_line(c, body, _at(feet, u, Vector2(-60, across)), _at(feet, u, Vector2(60, across)), Color(pale, 0.42), 1.1 * u)
				across -= 4.6
			for column: int in range(-5, 6):
				var x: float = float(column) * 4.6 + 2.3
				_inside_line(c, body, _at(feet, u, Vector2(x, shoulder + 4.0)), _at(feet, u, Vector2(x, 0.0)), Color(pale, 0.42), 1.1 * u)
		DOTS:
			var row: int = 0
			var reach: int = ceili(broad * 1.4 / 4.8)
			var y: float = shoulder - 4.5
			while y > low:
				for column: int in range(-reach, reach + 1):
					var spot: Vector2 = _at(feet, u, Vector2(float(column) * 4.8 + (2.4 if row % 2 == 1 else 0.0), y))
					if Geometry2D.is_point_in_polygon(spot + Vector2(1.4, 0) * u, body) and Geometry2D.is_point_in_polygon(spot - Vector2(1.4, 0) * u, body):
						c.draw_circle(spot, 0.95 * u, Color(pale, 0.85), true, -1.0, u > 1.2)
				row += 1
				y -= 3.7
		CARDIGAN, JACKET:
			# Open at the front over a pale shirt or blouse.
			var bottom: float = waist if skirt or cut == JACKET else hip + 1.0
			var front: PackedVector2Array = PackedVector2Array([
				_at(feet, u, Vector2(-broad * 0.40 + turn, shoulder + 0.4)), _at(feet, u, Vector2(broad * 0.40 + turn, shoulder + 0.4)),
				_at(feet, u, Vector2(broad * (0.20 if cut == CARDIGAN else 0.04) + turn, bottom)),
				_at(feet, u, Vector2(-broad * (0.20 if cut == CARDIGAN else 0.04) + turn, bottom)),
			])
			_inside_shape(c, body, front, cream, dark, 0.7 * u)
			if cut == JACKET and tied:
				var tie: Color = RIBBON if main.b > main.r else TEAL
				_inside_shape(c, body, PackedVector2Array([
					_at(feet, u, Vector2(-1.3 + turn, shoulder - 1.4)), _at(feet, u, Vector2(1.3 + turn, shoulder - 1.4)),
					_at(feet, u, Vector2(1.9 + turn, bottom + 8.0)), _at(feet, u, Vector2(turn, bottom + 4.0)), _at(feet, u, Vector2(-1.9 + turn, bottom + 8.0)),
				]), tie, tie.darkened(0.2), 0.4 * u)
			if cut == JACKET:
				for side: float in [-1.0, 1.0]:
					c.draw_polyline(PackedVector2Array([
						_at(feet, u, Vector2(side * broad * 0.40 + turn, shoulder)), _at(feet, u, Vector2(side * broad * 0.56 + turn, shoulder - 6.5)),
						_at(feet, u, Vector2(side * broad * 0.34 + turn, shoulder - 8.0)),
					]), dark, 0.8 * u, true)
				_button(c, body, _at(feet, u, Vector2(turn, bottom - 2.6)), 0.8 * u, dark)
			elif not skirt:
				for button: int in 3:
					_button(c, body, _at(feet, u, Vector2(broad * 0.33 + turn, lerpf(shoulder - 9.0, hip + 2.0, float(button) / 2.0))), 0.7 * u, dark)
		VEST:
			c.draw_colored_polygon(PackedVector2Array([
				_at(feet, u, Vector2(-broad * 0.40 + turn, shoulder + 0.4)), _at(feet, u, Vector2(broad * 0.40 + turn, shoulder + 0.4)),
				_at(feet, u, Vector2(turn, shoulder - 9.5)),
			]), cream)
			for rib: float in [0.0, 1.6]:
				_inside_line(c, body, _at(feet, u, Vector2(-60, hip + 1.0 + rib)), _at(feet, u, Vector2(60, hip + 1.0 + rib)), dark, 0.5 * u)
		PLAIN:
			if not skirt:
				_inside_line(c, body, _at(feet, u, Vector2(turn, shoulder - 3.0)), _at(feet, u, Vector2(turn, hip - 0.5)), Color(dark, 0.7), 0.6 * u)
				for button: int in 3:
					_button(c, body, _at(feet, u, Vector2(turn, lerpf(shoulder - 8.0, hip + 4.0, float(button) / 2.0))), 0.65 * u, cream)
	if cut != CARDIGAN and cut != JACKET and cut != VEST:
		# An open neck with a turned-down collar.
		var collar: Color = cream if skirt or main.get_luminance() < 0.6 else main.lightened(0.3)
		c.draw_colored_polygon(PackedVector2Array([
			_at(feet, u, Vector2(-broad * 0.30 + turn, shoulder + 1.0)), _at(feet, u, Vector2(broad * 0.30 + turn, shoulder + 1.0)), _at(feet, u, Vector2(turn, shoulder - 4.4)),
		]), skin.darkened(0.06))
		for side: float in [-1.0, 1.0]:
			_shape(c, PackedVector2Array([
				_at(feet, u, Vector2(side * broad * 0.26 + turn, shoulder + 1.6)), _at(feet, u, Vector2(side * broad * 0.54 + turn, shoulder - 0.6)),
				_at(feet, u, Vector2(side * broad * 0.40 + turn, shoulder - 5.0)), _at(feet, u, Vector2(turn + side * 0.2, shoulder - 4.6)),
			]), collar, collar.darkened(0.22), 0.5 * u)
	if skirt:
		# A belt, and folds falling from it.
		_inside_line(c, body, _at(feet, u, Vector2(-60, waist)), _at(feet, u, Vector2(60, waist)), dark.darkened(0.12), 2.0 * u)
		for fold: float in [-0.55, 0.0, 0.55]:
			c.draw_line(_at(feet, u, Vector2(broad * fold * 0.7, waist - 5.0)), _at(feet, u, Vector2(broad * fold * 1.45, lerpf(hip, waist, -0.95))), Color(dark, 0.6), 0.6 * u, true)


## A line cut off where it leaves the polygon.
static func _inside_line(c: CanvasItem, polygon: PackedVector2Array, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	for piece: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), polygon):
		if piece.size() >= 2:
			c.draw_polyline(piece, color, width)


## A shape cut off where it leaves the polygon.
static func _inside_shape(c: CanvasItem, polygon: PackedVector2Array, points: PackedVector2Array, fill: Color, edge: Color, width: float) -> void:
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(points, polygon):
		if piece.size() >= 3:
			_shape(c, piece, fill, edge, width)


static func _button(c: CanvasItem, polygon: PackedVector2Array, at: Vector2, r: float, color: Color) -> void:
	if Geometry2D.is_point_in_polygon(at + Vector2(0, r * 2.0), polygon):
		c.draw_circle(at, r, color, true, -1.0, true)


# --- Portraits ---------------------------------------------------------------

## Head and shoulders in a circle that fills rect. mood is "happy", "fine",
## "low" or "asleep".
static func portrait(c: CanvasItem, rect: Rect2, who: Dictionary, mood: String = "happy", backdrop: Color = PAPER_DARK,
		ring: Color = Color(TEAL, 0.45)) -> void:
	var r: float = minf(rect.size.x, rect.size.y) / 2.0
	var at: Vector2 = rect.get_center()
	c.draw_circle(at, r, backdrop, true, -1.0, true)
	bust(c, at, r, who, mood)
	c.draw_arc(at, r - 0.5, 0.0, TAU, 48, ring, maxf(1.5, r * 0.045), true)


## The head and shoulders alone, cut to a circle of radius r round at.
static func bust(c: CanvasItem, at: Vector2, r: float, who: Dictionary, mood: String = "happy") -> void:
	var m: Dictionary = _measure(who)
	var age: int = int(who["age"])
	var female: bool = who["sex"] == "female"
	var grown: float = clampf((float(m["head"]) - 11.2) / 1.6, 0.0, 1.0)
	var head_r: float = r * 0.47
	var u: float = head_r / float(m["head"])
	var head_at: Vector2 = at + Vector2(0, r * lerpf(0.02, -0.10, grown))
	var skin: Color = skin_color(who)
	var index: int = int(who["look"]["clothes"])
	var main: Color = CLOTHES[index]
	var broad: float = float(m["broad"]) * 1.06
	var shoulder: float = -(float(m["head"]) * 1.06 + 1.6)
	_hair_back(c, head_at, head_r, who, Color.WHITE, 0.0, r >= 12.0)
	var neck_w: float = float(m["head"]) * (0.52 if female or age < 14 else 0.66)
	c.draw_rect(Rect2(head_at + Vector2(-neck_w / 2.0, -(shoulder + 4.0)) * u, Vector2(neck_w, 6.0) * u), skin.darkened(0.10))
	var whole: PackedVector2Array = _path(head_at, u, [
		Vector2(-broad * 0.46, shoulder + 0.7), Vector2(-broad * 1.08, shoulder - 2.4), Vector2(-broad * 1.32, shoulder - 10.0), Vector2(-broad * 1.34, shoulder - 34.0),
		Vector2(broad * 1.34, shoulder - 34.0), Vector2(broad * 1.32, shoulder - 10.0), Vector2(broad * 1.08, shoulder - 2.4), Vector2(broad * 0.46, shoulder + 0.7),
	], 5)
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(whole, _oval(at, Vector2(r, r) * 0.985, 40)):
		if piece.size() < 3:
			continue
		_shape(c, piece, main, main.darkened(0.32), maxf(0.7, u * 0.55))
		if r >= 14.0:
			var cut: int = CUT_FEMALE[index] if female else CUT_MALE[index]
			_clothes_detail(c, head_at, u, piece, broad, shoulder, shoulder - 40.0, shoulder - 30.0, cut, main, CREAM, skin, false, not female and age >= 14, 0.0)
	_head(c, head_at, head_r, who, mood, Color.WHITE, 0.0)


## Only the head, with its hair (for choosing a hair style).
static func head(c: CanvasItem, at: Vector2, r: float, who: Dictionary, mood: String = "fine") -> void:
	_hair_back(c, at, r, who, Color.WHITE, 0.0, true)
	_head(c, at, r, who, mood, Color.WHITE, 0.0)


## Only the clothes, on nobody, centred in rect (for choosing clothes).
static func clothes_chip(c: CanvasItem, rect: Rect2, who: Dictionary, clothes: int) -> void:
	var female: bool = who["sex"] == "female"
	var main: Color = CLOTHES[clothes]
	var cut: int = CUT_FEMALE[clothes] if female else CUT_MALE[clothes]
	var broad: float = 12.0
	var tall: float = 40.0 if female else 33.0
	var u: float = minf(rect.size.y / tall, rect.size.x / 36.0)
	var foot: Vector2 = Vector2(rect.get_center().x, rect.get_center().y + tall * u / 2.0)
	var top: float = tall - 2.0
	var edge: Color = main.darkened(0.32)
	var sleeve: Color = CREAM if cut == VEST else main.darkened(0.07)
	var body: PackedVector2Array
	var waist: float = 19.0 if female else 8.0
	var hip: float = 13.0 if female else 2.5
	for side: float in [-1.0, 1.0]:
		var low: Vector2 = Vector2(side * (broad + 3.2), top - (11.0 if female else 18.0))
		_limb(c, [_at(foot, u, Vector2(side * (broad - 2.0), top - 4.0)), _at(foot, u, low)], 5.8 * u, sleeve, sleeve.darkened(0.30), maxf(0.7, u * 0.5))
	if female:
		body = _path(foot, u, [
			Vector2(-broad * 0.50, top + 0.6), Vector2(-broad * 0.94, top - 2.2), Vector2(-broad * 0.90, top - 8.0), Vector2(-broad * 0.68, waist),
			Vector2(-broad * 1.05, 9.0), Vector2(-broad * 1.3, 1.4), Vector2(-broad * 0.5, 0.4), Vector2(broad * 0.5, 0.4), Vector2(broad * 1.3, 1.4),
			Vector2(broad * 1.05, 9.0), Vector2(broad * 0.68, waist), Vector2(broad * 0.90, top - 8.0), Vector2(broad * 0.94, top - 2.2), Vector2(broad * 0.50, top + 0.6),
		], 4)
	else:
		body = _path(foot, u, [
			Vector2(-broad * 0.46, top + 0.7), Vector2(-broad * 0.96, top - 2.6), Vector2(-broad * 0.94, top - 9.0), Vector2(-broad * 0.9, 4.0), Vector2(-broad * 0.88, 1.0),
			Vector2(broad * 0.88, 1.0), Vector2(broad * 0.9, 4.0), Vector2(broad * 0.94, top - 9.0), Vector2(broad * 0.96, top - 2.6), Vector2(broad * 0.46, top + 0.7),
		], 4)
	_shape(c, body, main, edge, maxf(0.8, u * 0.55))
	_clothes_detail(c, foot, u, body, broad, top, waist, hip, cut, main, CREAM, main.darkened(0.35), female, not female, 0.0)


# --- Heads -------------------------------------------------------------------

static func _head(c: CanvasItem, at: Vector2, r: float, who: Dictionary, mood: String, light: Color, facing: float) -> void:
	var skin: Color = _lit(skin_color(who), light)
	var edge: Color = skin.darkened(0.28)
	var line: float = maxf(0.7, r * 0.045)
	var age: int = int(who["age"])
	var style: int = int(who["look"]["hair"])
	var fine: bool = r >= FACE_RADIUS
	if fine and style != 4 and style != 2:
		for side: float in [-1.0, 1.0]:
			var ear: Vector2 = at + Vector2(side * 0.99 - facing * 0.12, 0.14) * r
			c.draw_circle(ear, r * 0.19 + line * 0.6, edge, true, -1.0, true)
			c.draw_circle(ear, r * 0.19, skin.darkened(0.05), true, -1.0, true)
	# A soft jaw: a little narrower below in grown people, round in children.
	var jaw: float = 0.80 if age >= 14 else 0.90
	if who["sex"] == "male" and age >= 16:
		jaw = 0.88
	var face_key: int = roundi(jaw * 100.0) * 2 + int(fine)
	if not _faces.has(face_key):
		_faces[face_key] = _smooth([
			Vector2(0, -1.04), Vector2(0.74, -0.74), Vector2(1.0, 0.0), Vector2(jaw, 0.62), Vector2(0.36, 1.01),
			Vector2(-0.36, 1.01), Vector2(-jaw, 0.62), Vector2(-1.0, 0.0), Vector2(-0.74, -0.74),
		], 5 if fine else 2)
	var face_shape: PackedVector2Array = Transform2D(0.0, Vector2(r, r), 0.0, at) * (_faces[face_key] as PackedVector2Array)
	_shape(c, face_shape, skin, edge, line)
	if fine:
		_face(c, at + Vector2(facing * 0.16 * r, 0), r, who, mood, light)
	_hair_front(c, at, r, who, light, facing, fine)
	if fine and age >= 68:
		_glasses(c, at + Vector2(facing * 0.16 * r, 0), r, light)


static func _face(c: CanvasItem, at: Vector2, r: float, who: Dictionary, mood: String, light: Color) -> void:
	var age: int = int(who["age"])
	var female: bool = who["sex"] == "female"
	var young: float = 1.0 - smoothstep(4.0, 16.0, float(age))
	var skin: Color = skin_color(who)
	var dark_skin: bool = skin.get_luminance() < 0.42
	var ink: Color = _lit(Color("#2C201C"), light)
	var line: float = maxf(0.8, r * 0.062)
	var eye_y: float = lerpf(0.10, 0.20, young) * r
	var eye_x: float = 0.37 * r
	var eye_r: float = maxf(0.8, r * lerpf(0.092, 0.115, young))
	var brow: Color = _lit(hair_color(who).darkened(0.30), light)
	for side: float in [-1.0, 1.0]:
		var eye: Vector2 = at + Vector2(side * eye_x, eye_y)
		var blush: Color = Color(BLUSH, BLUSH.a * (1.35 if young > 0.4 or mood == "happy" else 0.8))
		for ring: int in 3:
			# Fading toward the edge, so a cheek glows rather than wears a spot.
			c.draw_circle(at + Vector2(side * 0.60, 0.42) * r, r * (0.21 - 0.05 * float(ring)), _lit(Color(blush, blush.a * 0.42), light), true, -1.0, true)
		if mood == "asleep":
			c.draw_arc(eye, r * 0.13, 0.15, PI - 0.15, 8, ink, line, true)
		else:
			c.draw_colored_polygon(_oval(eye, Vector2(eye_r, eye_r * 1.30), 14), ink)
			if r >= 13.0:
				c.draw_circle(eye + Vector2(0.30, -0.45) * eye_r, eye_r * 0.34, Color(1, 1, 1, 0.92), true, -1.0, true)
			if female and age >= 12 and r >= 11.0:
				c.draw_line(eye + Vector2(side * 0.6, -0.9) * eye_r, eye + Vector2(side * 1.6, -1.35) * eye_r, ink, line * 0.7, true)
		if r >= 9.0:
			var tilt: float = -0.07 if mood == "low" else 0.02
			var thick: float = line * (0.8 if female or age < 14 else 1.2)
			var arch: PackedVector2Array = PackedVector2Array()
			for step: int in 9:
				var along: float = float(step) / 8.0
				arch.append(eye + Vector2(side * lerpf(-0.15, 0.19, along), -0.315 - 0.075 * sin(PI * lerpf(0.12, 0.92, along)) + tilt * (1.0 - along)) * r)
			c.draw_polyline(arch, brow, thick, true)
		if age >= 50 and r >= 13.0:
			# Laughter lines.
			var crease: Color = _lit(Color(skin.darkened(0.35), 0.75), light)
			c.draw_line(eye + Vector2(side * 0.22, 0.02) * r, eye + Vector2(side * 0.33, -0.03) * r, crease, line * 0.55, true)
			c.draw_line(eye + Vector2(side * 0.21, 0.09) * r, eye + Vector2(side * 0.32, 0.12) * r, crease, line * 0.55, true)
			if age >= 60:
				c.draw_arc(at + Vector2(side * 0.12, 0.52) * r, r * 0.34, -0.5 if side > 0.0 else PI - 0.35, 0.35 if side > 0.0 else PI + 0.5, 6, crease, line * 0.55, true)
	if r >= 10.0:
		c.draw_arc(at + Vector2(0, 0.30) * r, r * 0.085, 0.2, PI - 0.2, 8, _lit(Color(skin.darkened(0.38), 0.9), light), line * 0.8, true)
	var mouth: Vector2 = at + Vector2(0, 0.56) * r
	var lips: Color = ink
	if female and age >= 16:
		lips = _lit(Color("#8E2F2C") if not dark_skin else Color("#5E1F20"), light)
	match mood:
		"low":
			c.draw_arc(mouth + Vector2(0, 0.20) * r, r * 0.20, PI + 0.5, TAU - 0.5, 8, lips, line, true)
		"asleep":
			c.draw_circle(mouth, r * 0.06, lips, true, -1.0, true)
		"fine":
			c.draw_arc(mouth - Vector2(0, 0.16) * r, r * 0.24, 0.65, PI - 0.65, 10, lips, line, true)
		_:
			if r >= 13.0:
				var smile: PackedVector2Array = PackedVector2Array()
				for step: int in 11:
					var angle: float = 0.18 + (PI - 0.36) * float(step) / 10.0
					smile.append(mouth + Vector2(cos(angle) * 0.27, -0.09 + sin(angle) * 0.24) * r)
				c.draw_colored_polygon(smile, _lit(Color("#7A2A26"), light))
				c.draw_line(smile[1].lerp(smile[9], 0.06) + Vector2(0, 0.012) * r, smile[9].lerp(smile[1], 0.06) + Vector2(0, 0.012) * r, _lit(Color("#FFF8EC"), light), r * 0.075, true)
				smile.append(smile[0])
				c.draw_polyline(smile, lips, line * 0.7, true)
			else:
				c.draw_arc(mouth - Vector2(0, 0.12) * r, r * 0.27, 0.3, PI - 0.3, 10, lips, line, true)


static func _glasses(c: CanvasItem, at: Vector2, r: float, light: Color) -> void:
	var rim: Color = _lit(Color("#6B4B35"), light)
	var line: float = maxf(0.8, r * 0.05)
	for side: float in [-1.0, 1.0]:
		var lens: Vector2 = at + Vector2(side * 0.37, 0.12) * r
		c.draw_circle(lens, r * 0.24, Color(1, 1, 1, 0.16), true, -1.0, true)
		c.draw_arc(lens, r * 0.24, 0.0, TAU, 20, rim, line, true)
		c.draw_line(lens + Vector2(side * 0.24, -0.03) * r, at + Vector2(side * 0.96, 0.03) * r, rim, line, true)
	c.draw_arc(at + Vector2(0, 0.13) * r, r * 0.13, PI + 0.3, TAU - 0.3, 6, rim, line, true)


# --- Hair --------------------------------------------------------------------
# Styles, in order: 0 side parting, 1 cropped, 2 soft waves to the shoulder,
# 3 swept back, 4 bob, 5 curls, 6 ponytail, 7 pinned up.

static func _hair_tones(who: Dictionary, light: Color) -> Array[Color]:
	var base: Color = _lit(hair_color(who), light)
	var strand: Color = base.lightened(0.17) if base.get_luminance() < 0.25 else base.darkened(0.20)
	return [base, base.darkened(0.34), strand]


static func _smoothed(points: Array[Vector2], fine: bool) -> PackedVector2Array:
	return _smooth(points, 5 if fine else 2)


## The outline of the hair behind the head for styles that have any.
static func _back_outline(style: int, side: float) -> Array[Vector2]:
	match style:
		2:
			return [
				Vector2(0, -1.18), Vector2(0.86, -0.90), Vector2(1.20, -0.20), Vector2(1.18, 0.45), Vector2(1.40, 0.95), Vector2(1.12, 1.46), Vector2(0.62, 1.38),
				Vector2(-0.62, 1.38), Vector2(-1.12, 1.46), Vector2(-1.40, 0.95), Vector2(-1.18, 0.45), Vector2(-1.20, -0.20), Vector2(-0.86, -0.90),
			]
		4:
			return [
				Vector2(0, -1.18), Vector2(0.86, -0.90), Vector2(1.20, -0.15), Vector2(1.28, 0.55), Vector2(1.10, 1.00), Vector2(0.60, 0.98),
				Vector2(-0.60, 0.98), Vector2(-1.10, 1.00), Vector2(-1.28, 0.55), Vector2(-1.20, -0.15), Vector2(-0.86, -0.90),
			]
	# The ponytail swings out to one side so it shows from the front.
	return [
		Vector2(side * 0.60, -0.92), Vector2(side * 1.10, -1.02), Vector2(side * 1.52, -0.62), Vector2(side * 1.62, 0.10),
		Vector2(side * 1.42, 0.88), Vector2(side * 1.24, 0.42), Vector2(side * 1.08, -0.10), Vector2(side * 0.80, -0.40),
	]


## Hair that falls behind the head and shoulders.
static func _hair_back(c: CanvasItem, at: Vector2, r: float, who: Dictionary, light: Color, facing: float, fine: bool) -> void:
	var style: int = int(who["look"]["hair"])
	if style != 2 and style != 4 and style != 6 and style != 7:
		return
	var tones: Array[Color] = _hair_tones(who, light)
	var line: float = maxf(0.7, r * 0.05)
	var from: Vector2 = at - Vector2(facing * 0.10 * r, 0)
	if style == 7:
		var bun: Vector2 = from + Vector2(0, -1.22) * r
		if fine:
			c.draw_circle(bun, r * 0.46 + line, tones[1], true, -1.0, true)
		c.draw_circle(bun, r * 0.46, tones[0], true, -1.0, fine)
		if fine:
			c.draw_arc(bun, r * 0.28, PI * 0.9, PI * 2.1, 12, tones[2], line, true)
		return
	var side: float = -1.0 if facing > 0.3 else 1.0
	var key: int = style * 4 + (2 if side < 0.0 else 0) + int(fine)
	if not _backs.has(key):
		_backs[key] = _smoothed(_back_outline(style, side), fine)
	var points: PackedVector2Array = Transform2D(0.0, Vector2(r, r), 0.0, from) * (_backs[key] as PackedVector2Array)
	if fine:
		_shape(c, points, tones[0].darkened(0.14), tones[1], line)
	else:
		c.draw_colored_polygon(points, tones[0].darkened(0.14))


## The outline of the hair on the head, and the strands drawn on it.
static func _front_outline(style: int) -> Array:
	var cap: Array[Vector2] = []
	var strands: Array[PackedVector2Array] = []
	match style:
		0:
			cap = [
				Vector2(-1.05, 0.06), Vector2(-1.12, -0.42), Vector2(-0.86, -0.98), Vector2(-0.30, -1.24), Vector2(0.40, -1.24), Vector2(0.92, -0.90), Vector2(1.12, -0.36), Vector2(1.04, 0.06),
				Vector2(0.92, -0.22), Vector2(0.74, -0.46), Vector2(0.20, -0.50), Vector2(-0.42, -0.74), Vector2(-0.74, -0.46), Vector2(-0.92, -0.20),
			]
			strands = [_strand([Vector2(-0.42, -0.76), Vector2(-0.44, -1.18)]), _strand([Vector2(-0.30, -0.92), Vector2(0.30, -0.88), Vector2(0.82, -0.56)]), _strand([Vector2(-0.24, -1.07), Vector2(0.40, -1.03), Vector2(0.92, -0.62)])]
		1:
			cap = [
				Vector2(-1.00, -0.12), Vector2(-1.05, -0.52), Vector2(-0.80, -0.96), Vector2(-0.34, -1.17), Vector2(0.34, -1.17), Vector2(0.80, -0.96), Vector2(1.05, -0.52), Vector2(1.00, -0.12),
				Vector2(0.88, -0.38), Vector2(0.60, -0.62), Vector2(0.0, -0.68), Vector2(-0.60, -0.62), Vector2(-0.88, -0.38),
			]
			strands = [_strand([Vector2(-0.44, -0.80), Vector2(-0.36, -1.00)]), _strand([Vector2(-0.06, -0.84), Vector2(-0.02, -1.04)]), _strand([Vector2(0.34, -0.80), Vector2(0.36, -1.00)])]
		2:
			cap = [
				Vector2(-1.04, 0.62), Vector2(-1.22, 0.10), Vector2(-1.16, -0.52), Vector2(-0.80, -1.06), Vector2(-0.10, -1.26), Vector2(0.66, -1.12), Vector2(1.14, -0.56), Vector2(1.22, 0.10), Vector2(1.06, 0.62),
				Vector2(0.98, 0.16), Vector2(0.84, -0.30), Vector2(0.34, -0.60), Vector2(-0.34, -0.82), Vector2(-0.66, -0.52), Vector2(-0.92, -0.10),
			]
			strands = [_strand([Vector2(-0.30, -0.92), Vector2(0.38, -0.80), Vector2(0.92, -0.36), Vector2(1.08, 0.24)]), _strand([Vector2(-0.44, -0.92), Vector2(-0.88, -0.56), Vector2(-1.06, 0.10)])]
		3:
			cap = [
				Vector2(-1.03, 0.10), Vector2(-1.12, -0.40), Vector2(-0.96, -1.00), Vector2(-0.46, -1.36), Vector2(0.28, -1.46), Vector2(0.86, -1.18), Vector2(1.12, -0.58), Vector2(1.03, 0.10),
				Vector2(0.92, -0.26), Vector2(0.76, -0.62), Vector2(0.26, -0.78), Vector2(-0.30, -0.70), Vector2(-0.76, -0.58), Vector2(-0.92, -0.26),
			]
			strands = [_strand([Vector2(-0.62, -0.72), Vector2(-0.34, -1.06), Vector2(0.30, -1.24)]), _strand([Vector2(-0.16, -0.80), Vector2(0.18, -1.00), Vector2(0.72, -1.02)]), _strand([Vector2(0.30, -0.84), Vector2(0.64, -0.84), Vector2(0.92, -0.62)])]
		4:
			cap = [
				Vector2(-0.98, 0.70), Vector2(-1.20, 0.30), Vector2(-1.18, -0.42), Vector2(-0.84, -1.02), Vector2(0.0, -1.26), Vector2(0.84, -1.02), Vector2(1.18, -0.42), Vector2(1.20, 0.30), Vector2(0.98, 0.70),
				Vector2(0.92, 0.20), Vector2(0.84, -0.22), Vector2(0.44, -0.34), Vector2(0.0, -0.36), Vector2(-0.44, -0.34), Vector2(-0.84, -0.22), Vector2(-0.92, 0.20),
			]
			strands = [_strand([Vector2(-0.34, -0.42), Vector2(-0.22, -0.90)]), _strand([Vector2(0.02, -0.44), Vector2(0.02, -0.94)]), _strand([Vector2(0.38, -0.42), Vector2(0.26, -0.90)]), _strand([Vector2(0.98, -0.36), Vector2(1.06, 0.30)]), _strand([Vector2(-0.98, -0.36), Vector2(-1.06, 0.30)])]
		6:
			cap = [
				Vector2(-1.03, 0.06), Vector2(-1.11, -0.44), Vector2(-0.80, -1.00), Vector2(-0.10, -1.22), Vector2(0.66, -1.08), Vector2(1.10, -0.48), Vector2(1.03, 0.06),
				Vector2(0.92, -0.24), Vector2(0.66, -0.50), Vector2(0.24, -0.46), Vector2(-0.20, -0.42), Vector2(-0.64, -0.50), Vector2(-0.92, -0.24),
			]
			strands = [_strand([Vector2(-0.66, -0.60), Vector2(-0.10, -0.98), Vector2(0.62, -0.92)]), _strand([Vector2(0.10, -0.54), Vector2(0.48, -0.68), Vector2(0.86, -0.72)])]
		7:
			cap = [
				Vector2(-1.03, 0.16), Vector2(-1.12, -0.40), Vector2(-0.82, -0.98), Vector2(-0.14, -1.22), Vector2(0.60, -1.10), Vector2(1.10, -0.46), Vector2(1.03, 0.16),
				Vector2(0.90, -0.22), Vector2(0.62, -0.58), Vector2(0.0, -0.78), Vector2(-0.62, -0.58), Vector2(-0.90, -0.22),
			]
			strands = [_strand([Vector2(-0.70, -0.60), Vector2(-0.34, -0.92), Vector2(-0.08, -1.12)]), _strand([Vector2(0.70, -0.60), Vector2(0.34, -0.92), Vector2(0.08, -1.12)])]
	return [cap, strands]


## Hair that lies on the head, over the forehead and temples.
static func _hair_front(c: CanvasItem, at: Vector2, r: float, who: Dictionary, light: Color, facing: float, fine: bool) -> void:
	var style: int = int(who["look"]["hair"])
	var tones: Array[Color] = _hair_tones(who, light)
	var line: float = maxf(0.7, r * 0.05)
	if style == 5:
		_curls(c, at, r, tones, line, fine)
		return
	var key: int = style * 2 + int(fine)
	if not _caps.has(key):
		var made: Array = _front_outline(style)
		_caps[key] = [_smoothed(made[0], fine), made[1]]
	var place: Transform2D = Transform2D(0.0, Vector2(r, r), 0.0, at)
	var cap: PackedVector2Array = place * (_caps[key][0] as PackedVector2Array)
	if not fine:
		c.draw_colored_polygon(cap, tones[0])
		return
	_shape(c, cap, tones[0], tones[1], line)
	if r >= 9.0:
		for path: PackedVector2Array in _caps[key][1]:
			c.draw_polyline(place * path, Color(tones[2], 0.75), maxf(0.6, r * 0.04), true)
	if style == 6:
		var side: float = -1.0 if facing > 0.3 else 1.0
		var bow: Vector2 = at + Vector2(side * 0.92, -0.84) * r
		if who["sex"] == "female":
			for wing: float in [-1.0, 1.0]:
				c.draw_colored_polygon(PackedVector2Array([bow, bow + Vector2(wing * 0.30, -0.20) * r, bow + Vector2(wing * 0.30, 0.18) * r]), _lit(RIBBON, light))
		c.draw_circle(bow, r * 0.12, _lit(RIBBON, light), true, -1.0, true)


static func _strand(points: Array[Vector2]) -> PackedVector2Array:
	if points.size() < 3:
		return PackedVector2Array(points)
	var out: PackedVector2Array = PackedVector2Array()
	for index: int in points.size() - 1:
		var a: Vector2 = points[maxi(index - 1, 0)]
		var e: Vector2 = points[mini(index + 2, points.size() - 1)]
		for step: int in 5:
			out.append(points[index].cubic_interpolate(points[index + 1], a, e, float(step) / 5.0))
	out.append(points[points.size() - 1])
	return out


static func _curls(c: CanvasItem, at: Vector2, r: float, tones: Array[Color], line: float, fine: bool) -> void:
	var spots: Array[Vector3] = []
	for index: int in 9:
		var angle: float = PI * 0.98 + PI * 1.04 * float(index) / 8.0
		spots.append(Vector3(cos(angle) * 0.96, sin(angle) * 0.98 - 0.08, 0.31 if index % 2 == 0 else 0.35))
	for x: float in [-0.60, -0.20, 0.22, 0.62]:
		spots.append(Vector3(x, -0.68 - 0.08 * (1.0 - absf(x)), 0.27))
	if not fine:
		for index: int in range(0, 9, 2):
			c.draw_circle(at + Vector2(spots[index].x, spots[index].y) * r, r * 0.42, tones[0])
		return
	for spot: Vector3 in spots:
		c.draw_circle(at + Vector2(spot.x, spot.y) * r, spot.z * r + line, tones[1], true, -1.0, r >= 12.0)
	for spot: Vector3 in spots:
		c.draw_circle(at + Vector2(spot.x, spot.y) * r, spot.z * r, tones[0], true, -1.0, r >= 12.0)
	c.draw_circle(at + Vector2(0, -0.86) * r, r * 0.32, tones[0], true, -1.0, r >= 12.0)
	if r >= 9.0:
		for spot: Vector3 in spots:
			c.draw_arc(at + Vector2(spot.x, spot.y) * r, spot.z * r * 0.58, PI * 1.05, PI * 1.85, 8, Color(tones[2], 0.8), maxf(0.6, r * 0.045), true)
