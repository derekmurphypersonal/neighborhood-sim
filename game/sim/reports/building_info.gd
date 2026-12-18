extends RefCounted
## What is known about a building, kept in separate parts so that documented
## facts are never mixed with invented content:
##
##   exterior     what the area data says about the outside of the building,
##                with its provenance. Only a record whose status is verified,
##                probable or hypothesis counts as documented; a placeholder
##                record documents nothing.
##   interior     the floor plan assigned to it, if any. Always fictional (D-032).
##   institution  the institution in it, if any, with that record's own status.
##   households   who lives there in this scenario. Always fictional.
##
## Reads the area and the state; changes nothing.
##
## For a documented building the exterior also carries the record's own
## readings, each with the status of that field (a field's own provenance
## where it has one, else the record's): the label as printed, the use, the
## stories as printed, construction, roof, porches and the measured main
## block. Beside them: every field-level provenance block (with its
## reasoning), the record's note, the parts of the outline not drawn, when
## the record is valid, and the area's statement of where its records were
## read from with the source's credit line.

const DOCUMENTED_STATUSES: Array[String] = ["verified", "probable", "hypothesis"]
## The readings shown for a documented building, in order. "porches" and
## "footprint" are summarised (sides; the main block's size in feet).
const RECORD_FIELDS: Array[String] = ["label", "mapped_use", "stories", "construction", "roof", "porches", "footprint"]


static func describe(sim: RefCounted, building_id: String) -> Dictionary:
	var area: RefCounted = sim.area
	var building: Dictionary = area.buildings[building_id]
	var provenance: Dictionary = building.get("provenance", {})
	var status: String = provenance.get("status", "")
	var info: Dictionary = {
		"building_id": building_id,
		"label": building["label"],
		"area_placeholder": area.placeholder,
		"area_notice": area.notice,
		"exterior": {
			"status": status,
			"documented": DOCUMENTED_STATUSES.has(status),
			"facts": [
				{"field": "building_type", "value": str(building["building_type"])},
				{"field": "stories", "value": str(building["stories"])},
			],
			"sources": (provenance.get("sources", []) as Array).duplicate(true),
			"reasoning": provenance.get("reasoning", ""),
			"readings": [],
			"field_notes": [],
			"note": str(provenance.get("note", "")),
			"read": str(provenance.get("read", "")),
			"details": (building.get("mapped_details", []) as Array).duplicate(),
			"valid": (building.get("valid", {}) as Dictionary).duplicate(true),
			"mapped_from": str(area.area_record.get("mapped_from_full", "")),
			"credit_line": str(area.area_record.get("credit_line", "")),
		},
		"interior": {},
		"institution": {},
		"households": [],
	}
	if info["exterior"]["documented"]:
		info["exterior"]["readings"] = _readings(building, status)
		var fields: Dictionary = building.get("field_provenance", {})
		var names: Array = fields.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return _field_order(a) < _field_order(b))
		for field: String in names:
			var block: Dictionary = fields[field]
			info["exterior"]["field_notes"].append({
				"field": field, "status": str(block.get("status", "")),
				"text": str(block.get("reasoning", block.get("note", ""))),
				"sources": (block.get("sources", []) as Array).duplicate(true),
			})
	if area.interiors.has(building_id):
		var interior: Dictionary = area.interiors[building_id]
		var rooms: Array = []
		var room_ids: Array = interior["rooms"].keys()
		room_ids.sort()
		for room_id: String in room_ids:
			rooms.append(interior["rooms"][room_id]["name"])
		info["interior"] = {"module_id": interior["module_id"], "name": interior["name"], "rooms": rooms, "fictional": true}
	if area.institutions.has(building_id):
		var institution: Dictionary = area.institutions[building_id]
		var institution_status: String = institution.get("provenance", {}).get("status", "")
		info["institution"] = {
			"name": institution["name"], "kind": institution["kind"], "hours": institution["hours"],
			"status": institution_status, "documented": DOCUMENTED_STATUSES.has(institution_status),
		}
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		if household["home_id"] == building_id:
			info["households"].append({
				"household_id": household_id, "name": household["name"],
				"member_ids": (household["member_ids"] as Array).duplicate(), "fictional": true,
			})
	return info


## The record's readings for the page, each {field, value, status}.
static func _readings(building: Dictionary, record_status: String) -> Array:
	var fields: Dictionary = building.get("field_provenance", {})
	var readings: Array = []
	for field: String in RECORD_FIELDS:
		var value: String = ""
		match field:
			"label":
				value = str(building["label"])
			"mapped_use":
				value = str(building.get("mapped_use", ""))
				if value == "":
					value = str(building["building_type"])
			"stories":
				value = str(building.get("stories_as_printed", ""))
				if value == "":
					value = str(building["stories"])
			"construction", "roof":
				var read: Variant = building.get(field)
				value = str(read) if read != null else "not read"
			"porches":
				var sides: Array = building.get("porches", [])
				value = ", ".join(PackedStringArray(sides)) if not sides.is_empty() else "none mapped"
			"footprint":
				var size: Vector2i = _size_in_feet(building["footprint"])
				value = "%d × %d ft" % [size.x, size.y]
		var block: Dictionary = fields.get(field, {})
		readings.append({"field": field, "value": value, "status": str(block.get("status", record_status))})
	return readings


## Width and depth of a footprint in whole feet (it is held in inches).
static func _size_in_feet(footprint: Array) -> Vector2i:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for point: Array in footprint:
		low = Vector2(minf(low.x, float(point[0])), minf(low.y, float(point[1])))
		high = Vector2(maxf(high.x, float(point[0])), maxf(high.y, float(point[1])))
	return Vector2i(roundi((high.x - low.x) / 12.0), roundi((high.y - low.y) / 12.0))


## Field-level notes in the order of the readings; "valid" (presence on the
## start date) first, as it concerns the whole building.
static func _field_order(field: String) -> int:
	if field == "valid":
		return -1
	var index: int = RECORD_FIELDS.find(field)
	return index if index >= 0 else RECORD_FIELDS.size()
