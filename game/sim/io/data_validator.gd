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
##               interval has readable dates and precisions (P-038).
## fiction     - each record has provenance.status "fictional". A job
##               (type "job", P-048) also has a name, a note, a timetable, a
##               whole daily wage and an age range, and one is on offer at
##               every age. A story step or suggestion (P-052) has a title,
##               a why, a "now" wording of how, a rule and a target.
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
			"fiction":
				errors.append_array(_require_status(record, where, "fictional"))
				if record.get("type", "") == "job":
					errors.append_array(_validate_job(record, where))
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
