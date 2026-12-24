extends RefCounted
## Ways on foot for someone who may be sent anywhere (P-049): the main
## character walks to any point the player clicks, so unlike everyone else
## (Area.route) they may start or end in a back yard. Static functions over an
## Area; nothing is stored and nothing is random. Whole inches in and out.
##
## A long walk goes by the street: out to the curb, along it, round the corner
## where the streets change, and in again. Each leg then steps round any
## building in its way.

const Area := preload("res://sim/world/area.gd")

## How far from a wall a person stands or passes.
const CLEARANCE: int = 24
## Walks no longer than this go straight there, across the grass.
const SHORT_WALK: int = 1000


## The point a person sent to a point ends at: inside the area, and beside a
## building rather than in it.
static func clear_point(area: Area, x: int, y: int) -> Array:
	var at: Vector2 = clamp_to_area(area, Vector2(x, y))
	var boxes: Array[Rect2] = _boxes(area)
	if _is_clear(at, boxes):
		return _whole(at)
	# The nearest spot on the outside of any building that is itself clear.
	var best: Vector2 = at
	var best_distance: float = -1.0
	for box: Rect2 in boxes:
		var out: Rect2 = box.grow(float(CLEARANCE))
		for spot: Vector2 in [
			Vector2(out.position.x, clampf(at.y, out.position.y, out.end.y)), Vector2(out.end.x, clampf(at.y, out.position.y, out.end.y)),
			Vector2(clampf(at.x, out.position.x, out.end.x), out.position.y), Vector2(clampf(at.x, out.position.x, out.end.x), out.end.y),
			out.position, out.end, Vector2(out.position.x, out.end.y), Vector2(out.end.x, out.position.y),
		]:
			var distance: float = spot.distance_to(at)
			if (best_distance < 0.0 or distance < best_distance) and _is_clear(spot, boxes) and clamp_to_area(area, spot).distance_to(spot) < 1.0:
				best = spot
				best_distance = distance
	if best_distance < 0.0:
		# Hemmed in on every side: the street is always clear.
		best = _curb(area, at)
	return _whole(best)


## One small step from a point, for someone steered by hand (P-063): the whole
## of it, or as much as slides along a wall in the way. A step never goes into
## a building or off the area. Fractions in and out: the caller keeps them.
static func step(area: Area, from: Vector2, by: Vector2) -> Vector2:
	var boxes: Array[Rect2] = _boxes(area)
	for part: Vector2 in [by, Vector2(by.x, 0.0), Vector2(0.0, by.y)]:
		var to: Vector2 = clamp_to_area(area, from + part)
		if part != Vector2.ZERO and _is_clear(to, boxes):
			return to
	return from


static func can_stand(area: Area, x: int, y: int) -> bool:
	var at: Vector2 = Vector2(x, y)
	return _is_clear(at, _boxes(area)) and clamp_to_area(area, at).distance_to(at) < 2.0


## A point moved to the nearest place inside the area: its boundary where the
## area has one, otherwise the ground its lots and streets cover.
static func clamp_to_area(area: Area, at: Vector2) -> Vector2:
	var outline: PackedVector2Array = PackedVector2Array()
	for point: Array in area.area_record.get("boundary", []):
		outline.append(Vector2(point[0], point[1]) * float(Area.INCHES_PER_FOOT))
	if outline.size() < 3:
		var ground: Rect2 = _ground(area)
		return at.clamp(ground.position, ground.end)
	if Geometry2D.is_point_in_polygon(at, outline):
		return at
	var best: Vector2 = outline[0]
	for index: int in outline.size():
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, outline[index], outline[(index + 1) % outline.size()])
		if near.distance_to(at) < best.distance_to(at):
			best = near
	return best


## Waypoints for a walk; the arguments are those of Area.route().
static func route(area: Area, from_building: String, to_building: String, to_point: Array, from_point: Array = []) -> Array:
	var start: Vector2 = _point(area.door_of(from_building) if from_building != "" else from_point)
	var goal: Vector2 = _point(area.door_of(to_building) if to_building != "" else to_point)
	var stops: Array[Vector2] = [start]
	if start.distance_to(goal) > float(SHORT_WALK):
		var out: Vector2 = _point(area.front_of(from_building)) if from_building != "" else _curb(area, start)
		var back: Vector2 = _point(area.front_of(to_building)) if to_building != "" else _curb(area, goal)
		stops.append(out)
		for corner: Array in area.corner_between(_whole(out), _whole(back)):
			stops.append(_point(corner))
		stops.append(back)
	stops.append(goal)
	var boxes: Array[Rect2] = _boxes(area)
	var path: Array = []
	for index: int in stops.size() - 1:
		if stops[index].distance_to(stops[index + 1]) < 1.0:
			continue
		for point: Vector2 in _round_buildings(stops[index], stops[index + 1], boxes):
			path.append(_whole(point))
	if path.is_empty():
		path.append(_whole(goal))
	return path


## The points from a to b (b included) that pass no building: straight there
## when nothing is in the way, otherwise the shortest way round by the
## buildings' corners.
static func _round_buildings(a: Vector2, b: Vector2, boxes: Array[Rect2]) -> Array[Vector2]:
	if _passes(a, b, boxes):
		return [b]
	var nodes: Array[Vector2] = [a, b]
	for box: Rect2 in boxes:
		var out: Rect2 = box.grow(float(CLEARANCE))
		for corner: Vector2 in [out.position, out.end, Vector2(out.position.x, out.end.y), Vector2(out.end.x, out.position.y)]:
			if _is_clear(corner, boxes):
				nodes.append(corner)
	var cost: Dictionary = {0: 0.0}
	var came_from: Dictionary = {}
	var closed: Dictionary = {}
	while true:
		var current: int = -1
		var least: float = 0.0
		for index: int in cost:
			var guess: float = float(cost[index]) + nodes[index].distance_to(b)
			if not closed.has(index) and (current < 0 or guess < least):
				current = index
				least = guess
		if current < 0:
			return [b]  # shut in: walk straight, as everyone else does
		if current == 1:
			break
		closed[current] = true
		for next: int in nodes.size():
			if closed.has(next):
				continue
			var total: float = float(cost[current]) + nodes[current].distance_to(nodes[next])
			if (not cost.has(next) or total < float(cost[next])) and _passes(nodes[current], nodes[next], boxes):
				cost[next] = total
				came_from[next] = current
	var way: Array[Vector2] = []
	var step: int = 1
	while step != 0:
		way.push_front(nodes[step])
		step = came_from[step]
	return way


## True if the straight line from a to b goes through no building.
static func _passes(a: Vector2, b: Vector2, boxes: Array[Rect2]) -> bool:
	var around: Rect2 = Rect2(a, Vector2.ZERO).expand(b)
	for box: Rect2 in boxes:
		# A little smaller than the walls, so a door or a wall may be touched.
		var core: Rect2 = box.grow(-2.0)
		if core.intersects(around, true) and _line_meets(a, b, core):
			return false
	return true


static func _line_meets(a: Vector2, b: Vector2, box: Rect2) -> bool:
	if box.has_point(a) or box.has_point(b):
		return true
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for index: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[index], corners[(index + 1) % 4]) != null:
			return true
	return false


static func _is_clear(at: Vector2, boxes: Array[Rect2]) -> bool:
	for box: Rect2 in boxes:
		if box.grow(float(CLEARANCE) - 1.0).has_point(at):
			return false
	return true


## The point on the near curb of the nearest street; a point in the street
## is its own.
static func _curb(area: Area, at: Vector2) -> Vector2:
	var nearest: Dictionary = area._nearest_street_point(at)
	var on_street: Vector2 = nearest["point"]
	var half: float = float(nearest["width"]) / 2.0
	if at.distance_to(on_street) <= half + float(Area.INCHES_PER_FOOT):
		return at
	return on_street + (at - on_street).normalized() * half


## Every building's outline as a rectangle along the axes (P-035).
static func _boxes(area: Area) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for building_id: String in area.sorted_building_ids():
		boxes.append(_around(area.buildings[building_id]["footprint"]))
	return boxes


static func _around(points: Array) -> Rect2:
	var box: Rect2 = Rect2(_point(points[0]), Vector2.ZERO)
	for point: Array in points:
		box = box.expand(_point(point))
	return box


static func _ground(area: Area) -> Rect2:
	var points: Array = []
	for lot: Dictionary in area.lots.values():
		points.append_array(lot["boundary"])
	for street: Dictionary in area.streets.values():
		points.append_array(street["centerline"])
	return _around(points)


static func _point(of: Array) -> Vector2:
	return Vector2(int(of[0]), int(of[1]))


static func _whole(at: Vector2) -> Array:
	return [roundi(at.x), roundi(at.y)]
