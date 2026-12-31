extends RefCounted
## Validation of authored data (D-019, D-020, D-022, D-035).
##
## Every data file is a JSON object: {"layer": <layer>, "records": [...]}.
## The layer must match the directory the file is in. Rules per layer:
##
## historical  - each record has provenance with status verified, probable or
##               hypothesis; at least one registered source; not tertiary
##               sources alone; reasoning if hypothesis; at least one finding
##               logged in docs/research/FINDINGS.md, and every finding cited
##               is logged there. Field-level provenance (field_provenance,
##               one block per field) follows the same rules. A "valid"
##               interval has readable dates and precisions (P-038). A dated
##               real event (type "timeline_event") has a headline, a text, a
##               scope and a date; it is not shown before it happened, says so
##               when it is shown on another day, and what it does in play
##               ("effects") is a field-level hypothesis (P-060).
## fiction     - each record has provenance.status "fictional". A job
##               (type "job", P-048) also has a name, a note, a timetable, a
##               whole daily wage and an age range, and one is on offer at
##               every age. A story step or suggestion (P-052) has a title,
##               a why, a "now" wording of how, a rule and a target. An
##               everyday happening (P-057) has a title, a text and at least
##               two options, each with an outcome and known effects.
## tuning      - each record has a label, "sourced" (with source_id) or
##               "gameplay_tuned".
## dev_fixture - the file declares "fictional": true with a notice; each
##               record has provenance.status "placeholder"; no real place
##               names appear anywhere in the file.
##
## Returns human-readable error strings; an empty list means valid.

const DataFiles := preload("res://sim/io/data_files.gd")

const LAYERS: Array[String] = ["historical", "fiction", "tuning", "dev_fixture"]
const HISTORICAL_STATUSES: Array[String] = ["verified", "probable", "hypothesis"]
## How well a validity date is known (WORLD_DATA_MODEL §4).
const DATE_PRECISIONS: Array[String] = ["exact", "month", "year", "between_sources", "before_start", "unknown"]
## What a happening's option may do, and what a real event may do in play.
const HAPPENING_EFFECTS: Array[String] = ["money", "meals", "fun", "company", "rest", "regard_other", "regard_neighbor", "regard_friend", "regard_family", "regard_second", "hunger"]
const WEATHERS: Array[String] = ["any", "dry", "rain", "snow"]
const TIMELINE_EFFECTS: Array[String] = ["day_off", "stay_in", "lights_out", "dim_sky"]
## Real place names that must never appear in the fictional fixture.
const FIXTURE_FORBIDDEN_WORDS: Array[String] = ["linden", "malden"]


## Reads finding IDs from docs/research/FINDINGS.md (rows of its tables).
static func read_finding_ids(findings_md_text: String) -> Dictionary:
	var ids: Dictionary = {}
	var row: RegEx = RegEx.new()
	row.compile("^\\|\\s*(F-[0-9]+)\\s*\\|")
	for line: String in findings_md_text.split("\n"):
		var found: RegExMatch = row.search(line)
		if found != null:
			ids[found.get_string(1)] = true
	return ids


## Reads source IDs from docs/research/SOURCES.md.
## Returns {"all": {id: true}, "tertiary": {id: true}}.
static func read_source_register(sources_md_text: String) -> Dictionary:
	var all_ids: Dictionary = {}
	var tertiary_ids: Dictionary = {}
	var in_tertiary: bool = false
	var row: RegEx = RegEx.new()
	row.compile("^\\|\\s*(S-[A-Z0-9-]+)\\s*\\|")
	for line: String in sources_md_text.split("\n"):
		if line.begins_with("## "):
			in_tertiary = line.to_lower().contains("tertiary")
			continue
		var found: RegExMatch = row.search(line)
		if found != null:
			var source_id: String = found.get_string(1)
			all_ids[source_id] = true
			if in_tertiary:
				tertiary_ids[source_id] = true
	return {"all": all_ids, "tertiary": tertiary_ids}


static func validate_repository() -> Array[String]:
	var register: Dictionary = read_source_register(
		DataFiles.read_text(DataFiles.repo_root().path_join("docs/research/SOURCES.md"))
	)
	register["findings"] = read_finding_ids(
		DataFiles.read_text(DataFiles.repo_root().path_join("docs/research/FINDINGS.md"))
	)
	var errors: Array[String] = []
	if register["all"].is_empty():
		errors.append("No source IDs could be read from docs/research/SOURCES.md.")
	if register["findings"].is_empty():
		errors.append("No finding IDs could be read from docs/research/FINDINGS.md.")
	for layer: String in LAYERS:
		var layer_dir: String = DataFiles.data_root().path_join(layer)
		for path: String in DataFiles.list_files(layer_dir, "json"):
			var document: Variant = DataFiles.read_json(path)
			var label: String = path.trim_prefix(DataFiles.repo_root() + "/")
			errors.append_array(validate_document(document, layer, label, register))
	return errors


static func validate_document(
	document: Variant, layer: String, label: String, register: Dictionary
) -> Array[String]:
	var errors: Array[String] = []
	if typeof(document) != TYPE_DICTIONARY:
		return [label + ": not a valid JSON object."]
	var doc: Dictionary = document
	if doc.get("layer", "") != layer:
		errors.append("%s: \"layer\" must be \"%s\" to match its directory." % [label, layer])
	if typeof(doc.get("records")) != TYPE_ARRAY:
		errors.append(label + ": missing \"records\" array.")
		return errors
	if layer == "dev_fixture":
		errors.append_array(_validate_fixture_header(doc, label))
	var seen_ids: Dictionary = {}
	var records: Array = doc["records"]
	for index: int in records.size():
		if typeof(records[index]) != TYPE_DICTIONARY:
			errors.append("%s: record %d is not an object." % [label, index])
			continue
		var record: Dictionary = records[index]
		var record_id: String = str(record.get("id", ""))
		var where: String = "%s: record %s" % [label, record_id if record_id != "" else "#%d" % index]
		if record_id == "":
			errors.append(where + " has no id.")
		elif seen_ids.has(record_id):
			errors.append(where + " duplicates an id.")
		seen_ids[record_id] = true
		match layer:
			"historical":
				errors.append_array(_validate_historical(record, where, register))
				if record.get("type", "") == "timeline_event":
					errors.append_array(_validate_timeline_event(record, where))
			"fiction":
				errors.append_array(_require_status(record, where, "fictional"))
				if record.get("type", "") == "job":
					errors.append_array(_validate_job(record, where))
				if ["happening", "favor", "request"].has(record.get("type", "")):
					errors.append_array(_validate_happening(record, where))
				match record.get("type", ""):
					"incident": errors.append_array(_validate_incident(record, where))
					"arc": errors.append_array(_validate_arc(record, where))
					"pastime": errors.append_array(_validate_pastime(record, where))
					"room_notes":
						if str(record.get("kind", "")) == "" or typeof(record.get("lines")) != TYPE_ARRAY or (record["lines"] as Array).is_empty():
							errors.append(where + " needs a kind of room and its lines.")
				if record.get("type", "") == "thing" and (str(record.get("name", "")) == "" or int(record.get("price_cents", 0)) <= 0 or typeof(record.get("effects")) != TYPE_DICTIONARY):
					errors.append(where + " needs a name, a price in cents and effects.")
				if record.get("type", "") == "street_event" and (["name", "today", "joined", "look"].any(func(field: String) -> bool: return str(record.get(field, "")) == "") \
						or typeof(record.get("on")) != TYPE_DICTIONARY or int(record.get("from", 0)) >= int(record.get("until", 0))):
					errors.append(where + " needs a name, words, a look, a day and hours.")
				if ["interest", "worry", "hope"].has(record.get("type", "")):
					errors.append_array(_validate_inner(record, where))
				if ["step", "suggestion", "free_time"].has(record.get("type", "")):
					errors.append_array(_validate_story_step(record, where))
			"dev_fixture":
				errors.append_array(_require_status(record, where, "placeholder"))
			"tuning":
				errors.append_array(_validate_tuning(record, where, register))
	if layer == "fiction":
		errors.append_array(_validate_job_ages(records, label))
	return errors


## An invented occupation for the player's family (P-048).
static func _validate_job(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	for field: String in ["name", "note", "schedule_id"]:
		if typeof(record.get(field)) != TYPE_STRING or str(record[field]).strip_edges() == "":
			errors.append("%s needs a %s." % [where, field])
	for field: String in ["daily_wage_cents", "min_age", "max_age"]:
		var value: Variant = record.get(field)
		if not (value is int or value is float) or float(value) < 0.0 or float(value) != floorf(float(value)):
			errors.append("%s needs %s as a whole number, zero or more." % [where, field])
			return errors
	if float(record["min_age"]) > float(record["max_age"]):
		errors.append(where + " has min_age above max_age.")
	if typeof(record.get("choice")) != TYPE_BOOL:
		errors.append(where + " must say with \"choice\" whether it is chosen or comes from age.")
	return errors


## A step of the main character's story (P-052).
static func _validate_story_step(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	for field: String in ["title", "why", "target"]:
		if typeof(record.get(field)) != TYPE_STRING or str(record[field]).strip_edges() == "":
			errors.append("%s needs a %s." % [where, field])
	if typeof(record.get("how")) != TYPE_DICTIONARY or str(record["how"].get("now", "")) == "":
		errors.append(where + " needs how.now, what the player does.")
	if typeof(record.get("done")) != TYPE_DICTIONARY or str(record["done"].get("rule", "")) == "":
		errors.append(where + " needs a done.rule.")
	if typeof(record.get("suits")) != TYPE_ARRAY:
		errors.append(where + " needs a list of whom it suits.")
	if record.get("type", "") == "step" and not (int(record.get("day", 0)) >= 1 and int(record.get("day", 0)) <= 7):
		errors.append(where + " needs a day from 1 to 7.")
	return errors


## An everyday happening with a choice in it (P-057).
static func _validate_happening(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	for field: String in ["title", "text"]:
		if str(record.get(field, "")).strip_edges() == "":
			errors.append("%s needs a %s." % [where, field])
	var options: Variant = record.get("options")
	if typeof(options) != TYPE_ARRAY or (options as Array).size() < 2 or (options as Array).size() > 3:
		errors.append(where + " needs two or three options.")
		return errors
	for option: Dictionary in options:
		for field: String in ["id", "label", "after"]:
			if str(option.get(field, "")).strip_edges() == "":
				errors.append("%s has an option without %s." % [where, field])
		for effect: String in option.get("effects", {}):
			if not HAPPENING_EFFECTS.has(effect):
				errors.append("%s has an unknown effect \"%s\"." % [where, effect])
		var for_friends: bool = option.get("needs", "") == "friend"
		if not ["", "friend"].has(option.get("needs", "")) or (for_friends and option == options[-1]):
			errors.append(where + ": an option may need only a friend, and the last, which stands if nothing is chosen, needs nobody.")
		if not for_friends and (str(option).contains("{friend}") or option.get("effects", {}).has("regard_friend")):
			errors.append(where + " speaks of a friend in an option that does not need one.")
	return errors


## Whether a record's hours are from before until, within a day.
static func _hours_hold(record: Dictionary) -> bool:
	return int(record.get("from", -1)) >= 0 and int(record.get("from", 0)) < int(record.get("until", 0)) and int(record.get("until", 0)) <= 1440


## Something that goes on along the street or in the store (P-074). It is
## worded and answered as a happening is.
static func _validate_incident(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = _validate_happening(record, where)
	for field: String in ["look", "seen", "doing"]:
		if str(record.get(field, "")).strip_edges() == "":
			errors.append("%s needs %s." % [where, field])
	var who: Variant = record.get("who")
	if typeof(who) != TYPE_ARRAY or (who as Array).is_empty() or (who as Array).size() > 2 \
			or not (who as Array).all(func(role: Variant) -> bool: return ["child", "adult", "older", "anyone", "keeper"].has(role)):
		errors.append(where + " needs who it is about: one or two of child, adult, older, anyone, keeper.")
	elif (who as Array).size() == 1 and str(record).contains("{second}"):
		errors.append(where + " speaks of a second person it does not have.")
	if not ["front", "road", "store", "in_store"].has(record.get("where", "")) or not WEATHERS.has(record.get("weather", "")):
		errors.append(where + " needs a where and a weather it can have.")
	if not _hours_hold(record) or int(record.get("minutes", 0)) < 10:
		errors.append(where + " needs from before until, and at least ten minutes.")
	if typeof(record.get("alone")) != TYPE_DICTIONARY or str(record["alone"].get("text", "")) == "":
		errors.append(where + " needs alone.text: how it ends by itself.")
	for lead: Dictionary in record.get("leads", []):
		if str(lead.get("id", "")) == "" or not _days_hold(lead):
			errors.append(where + " has a lead without an id and days.")
	return errors


static func _days_hold(record: Dictionary) -> bool:
	var days: Variant = record.get("days")
	return typeof(days) == TYPE_ARRAY and (days as Array).size() == 2 and int(days[0]) >= 0 and int(days[0]) <= int(days[1])


## A little story in steps (P-074): each a happening, and every way on leads
## to a step that exists.
static func _validate_arc(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	var steps: Variant = record.get("steps")
	if typeof(steps) != TYPE_DICTIONARY or not (steps as Dictionary).has(record.get("first", "")):
		errors.append(where + " needs steps, and a first one among them.")
		return errors
	var led_to: Dictionary = {record["first"]: true}
	for step_name: String in steps:
		var here: String = "%s step %s" % [where, step_name]
		errors.append_array(_validate_happening(steps[step_name], here))
		if not record.get("two", false) and str(steps[step_name]).contains("{second}"):
			errors.append(here + " speaks of a second person the story does not have.")
		for option: Dictionary in steps[step_name].get("options", []):
			if not option.has("next"):
				continue
			led_to[option["next"]] = true
			if not (steps as Dictionary).has(option["next"]) or not _days_hold(option):
				errors.append("%s leads to a step that is not there, or does not say in how many days." % here)
	for step_name: String in steps:
		if not led_to.has(step_name):
			errors.append("%s has a step nothing leads to: %s." % [where, step_name])
	return errors


## Something to be at (P-074).
static func _validate_pastime(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	if str(record.get("doing", "")).strip_edges() == "" or not ["outdoors", "indoors", "play"].has(record.get("where", "")) or not WEATHERS.has(record.get("weather", "")):
		errors.append(where + " needs doing, a where and a weather.")
	if typeof(record.get("ages")) != TYPE_ARRAY or (record["ages"] as Array).size() != 2 or not _hours_hold(record):
		errors.append(where + " needs ages, and from before until.")
	if record.get("where", "") == "outdoors" and int(record.get("minutes", 0)) < 5:
		errors.append(where + " needs how long it takes.")
	return errors


## Something a resident cares about (P-065).
static func _validate_inner(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	var interest: bool = record["type"] == "interest"
	for field: String in ["told", "name"] if interest else ["told", "about", "end"]:
		if str(record.get(field, "")).strip_edges() == "":
			errors.append("%s needs a %s." % [where, field])
	var lines: Variant = record.get("lines" if interest else "steps")
	if typeof(lines) != TYPE_ARRAY or (lines as Array).size() != 2:
		errors.append(where + " needs two %s." % ("lines" if interest else "steps"))
	if typeof(record.get("ages")) != TYPE_ARRAY or (record["ages"] as Array).size() != 2:
		errors.append(where + " needs ages: the youngest and the oldest it suits.")
	if not ["", "works", "children"].has(record.get("needs", "?")):
		errors.append(where + " needs something unknown.")
	return errors


## A dated real event (P-060).
static func _validate_timeline_event(record: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	for field: String in ["headline", "text", "scope", "talk"]:
		if str(record.get(field, "")).strip_edges() == "":
			errors.append("%s needs a %s." % [where, field])
	var day: RegEx = RegEx.new()
	day.compile("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")
	var date: String = str(record.get("date", ""))
	var shown: String = str(record.get("shown_on", ""))
	if day.search(date) == null or day.search(shown) == null:
		errors.append(where + " needs date and shown_on as YYYY-MM-DD dates.")
		return errors
	var precision: String = str(record.get("date_precision", ""))
	if not ["exact", "month", "year"].has(precision):
		errors.append(where + " needs a date_precision of exact, month or year.")
	if shown < date and precision == "exact":
		errors.append(where + " is shown before it happened.")
	if shown != date and str(record.get("shown_note", "")).strip_edges() == "":
		errors.append(where + " is shown on another day without a shown_note saying so.")
	var effects: Array = record.get("effects", [])
	for effect: Dictionary in effects:
		var kind: String = str(effect.get("kind", ""))
		if not TIMELINE_EFFECTS.has(kind):
			errors.append("%s has an unknown effect \"%s\"." % [where, kind])
		elif kind != "day_off" and not (effect.has("from_minute") and effect.has("to_minute") and int(effect["from_minute"]) < int(effect["to_minute"])):
			errors.append("%s needs from_minute before to_minute for \"%s\"." % [where, kind])
	if not effects.is_empty():
		var said: Variant = (record.get("field_provenance", {}) as Dictionary).get("effects", {})
		if typeof(said) != TYPE_DICTIONARY or said.get("status", "") != "hypothesis":
			errors.append(where + " has effects on play that are not marked a hypothesis.")
	return errors


## A file of jobs must offer something at every age a person can have.
static func _validate_job_ages(records: Array, label: String) -> Array[String]:
	var jobs: Array = records.filter(func(r: Variant) -> bool: return typeof(r) == TYPE_DICTIONARY and r.get("type", "") == "job")
	if jobs.is_empty():
		return []
	for age: int in range(0, 96):
		if not jobs.any(func(job: Dictionary) -> bool: return age >= int(job.get("min_age", 0)) and age <= int(job.get("max_age", 0))):
			return ["%s: no job is offered at age %d." % [label, age]]
	return []


static func _validate_fixture_header(doc: Dictionary, label: String) -> Array[String]:
	var errors: Array[String] = []
	if doc.get("fictional") != true:
		errors.append(label + ": a fixture file must declare \"fictional\": true.")
	if str(doc.get("notice", "")).strip_edges() == "":
		errors.append(label + ": a fixture file must carry a \"notice\" saying it is fictional.")
	var text: String = JSON.stringify(doc.get("records", [])).to_lower()
	for word: String in FIXTURE_FORBIDDEN_WORDS:
		if text.contains(word):
			errors.append("%s: fixture records must not use the real place name \"%s\"." % [label, word])
	return errors


static func _require_status(record: Dictionary, where: String, status: String) -> Array[String]:
	var provenance: Variant = record.get("provenance")
	if typeof(provenance) != TYPE_DICTIONARY or provenance.get("status", "") != status:
		return ["%s must have provenance.status \"%s\"." % [where, status]]
	return []


static func _validate_historical(
	record: Dictionary, where: String, register: Dictionary
) -> Array[String]:
	var errors: Array[String] = _validate_provenance(record.get("provenance"), where, register)
	if record.has("valid"):
		errors.append_array(_validate_valid(record["valid"], where))
	var fields: Variant = record.get("field_provenance", {})
	if typeof(fields) != TYPE_DICTIONARY:
		errors.append(where + " has field_provenance that is not an object.")
		return errors
	for field: String in fields:
		if not record.has(field):
			errors.append("%s has field_provenance for \"%s\", which it does not have." % [where, field])
		errors.append_array(_validate_provenance(fields[field], "%s field %s" % [where, field], register))
	return errors


## A validity interval (WORLD_DATA_MODEL §4). Scenarios choose records by it
## (P-038), so its dates must be readable: "from" a YYYY-MM-DD date, "to" one
## or null, known precisions, and both sources named for a date known only to
## lie between them.
static func _validate_valid(valid: Variant, where: String) -> Array[String]:
	if typeof(valid) != TYPE_DICTIONARY:
		return [where + " has \"valid\" that is not an object."]
	var errors: Array[String] = []
	var date: RegEx = RegEx.new()
	date.compile("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")
	if date.search(str(valid.get("from", ""))) == null:
		errors.append(where + " needs valid.from as a YYYY-MM-DD date.")
	if valid.get("to") != null and date.search(str(valid["to"])) == null:
		errors.append(where + " needs valid.to as a YYYY-MM-DD date or null.")
	for end: String in ["from", "to"]:
		var precision: String = str(valid.get(end + "_precision", "unknown"))
		if not DATE_PRECISIONS.has(precision):
			errors.append("%s has unknown valid.%s_precision \"%s\"." % [where, end, precision])
		elif precision == "between_sources" and typeof(valid.get(end + "_bounds")) != TYPE_DICTIONARY:
			errors.append("%s dates its %s between sources without valid.%s_bounds." % [where, end, end])
	if valid.get("to") != null and str(valid["to"]) < str(valid.get("from", "")):
		errors.append(where + " ends before it begins.")
	return errors


## One provenance block, for a record or for one of its fields (D-019).
static func _validate_provenance(provenance: Variant, where: String, register: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if typeof(provenance) != TYPE_DICTIONARY:
		return [where + " has no provenance."]
	var status: String = str(provenance.get("status", ""))
	if not HISTORICAL_STATUSES.has(status):
		errors.append("%s has status \"%s\"; historical records must be verified, probable or hypothesis." % [where, status])
	if status == "hypothesis" and str(provenance.get("reasoning", "")).strip_edges() == "":
		errors.append(where + " is a hypothesis without reasoning.")
	var sources: Variant = provenance.get("sources")
	if typeof(sources) != TYPE_ARRAY or sources.is_empty():
		errors.append(where + " cites no sources.")
		return errors
	var has_non_tertiary: bool = false
	var has_finding: bool = false
	for source: Variant in sources:
		var source_id: String = ""
		var finding_id: String = ""
		if typeof(source) == TYPE_DICTIONARY:
			source_id = str(source.get("source_id", ""))
			finding_id = str(source.get("finding_id", ""))
		if not register["all"].has(source_id):
			errors.append("%s cites \"%s\", which is not in the source register." % [where, source_id])
		elif not register["tertiary"].has(source_id):
			has_non_tertiary = true
		if finding_id != "":
			if register.get("findings", {}).has(finding_id):
				has_finding = true
			else:
				errors.append("%s cites finding \"%s\", which is not logged in FINDINGS.md." % [where, finding_id])
	if not has_non_tertiary:
		errors.append(where + " relies only on tertiary or unregistered sources.")
	if not has_finding:
		errors.append(where + " cites no logged finding (log a finding before entering data from it).")
	return errors


static func _validate_tuning(record: Dictionary, where: String, register: Dictionary) -> Array[String]:
	var label: String = str(record.get("label", ""))
	if label == "gameplay_tuned":
		return []
	if label == "sourced":
		if register["all"].has(str(record.get("source_id", ""))):
			return []
		return [where + " is labeled sourced but has no registered source_id."]
	return [where + " must be labeled \"sourced\" or \"gameplay_tuned\"."]
