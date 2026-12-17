extends "res://tests/test_case.gd"
## Provenance and layer rules (D-019, D-020, D-022, D-035).

const DataValidator := preload("res://sim/io/data_validator.gd")

const REGISTER: Dictionary = {
	"all": {"S-PRIMARY": true, "S-WIKI": true},
	"tertiary": {"S-WIKI": true},
	"findings": {"F-001": true},
}
const PRIMARY: Dictionary = {"source_id": "S-PRIMARY", "finding_id": "F-001"}


func _historical(provenance: Variant, extra: Dictionary = {}) -> Array[String]:
	var record: Dictionary = {"id": "bd_test"}
	if provenance != null:
		record["provenance"] = provenance
	record.merge(extra)
	return DataValidator.validate_document(
		{"layer": "historical", "records": [record]}, "historical", "test", REGISTER
	)


func test_repository_data_is_valid() -> void:
	var errors: Array[String] = DataValidator.validate_repository()
	check_eq(errors, [] as Array[String], "all files under data/ pass validation")


func test_source_register_is_readable() -> void:
	var text: String = "## Primary sources\n| S-ONE | x |\n## Tertiary sources (leads only)\n| S-TWO | y |\n"
	var register: Dictionary = DataValidator.read_source_register(text)
	check(register["all"].has("S-ONE") and register["all"].has("S-TWO"), "both IDs read")
	check(register["tertiary"].has("S-TWO") and not register["tertiary"].has("S-ONE"), "tertiary section recognized")


func test_valid_historical_record_passes() -> void:
	var errors: Array[String] = _historical({"status": "verified", "sources": [PRIMARY]})
	check_eq(errors.size(), 0, "a sourced, verified record is accepted")


func test_historical_record_needs_provenance() -> void:
	check(_historical(null).size() > 0, "no provenance is rejected")
	check(_historical({"status": "verified", "sources": []}).size() > 0, "no sources is rejected")


func test_historical_record_rejects_unregistered_source() -> void:
	check(_historical({"status": "verified", "sources": [{"source_id": "S-MADE-UP", "finding_id": "F-001"}]}).size() > 0, "unknown source is rejected")


func test_historical_record_rejects_tertiary_only() -> void:
	check(_historical({"status": "probable", "sources": [{"source_id": "S-WIKI", "finding_id": "F-001"}]}).size() > 0, "tertiary-only is rejected")
	var both: Array = [{"source_id": "S-WIKI"}, PRIMARY]
	check_eq(_historical({"status": "probable", "sources": both}).size(), 0, "tertiary plus primary is accepted")


func test_hypothesis_needs_reasoning() -> void:
	var sources: Array = [PRIMARY]
	check(_historical({"status": "hypothesis", "sources": sources}).size() > 0, "hypothesis without reasoning is rejected")
	check_eq(_historical({"status": "hypothesis", "sources": sources, "reasoning": "on both maps"}).size(), 0, "with reasoning is accepted")


func test_finding_ids_are_readable() -> void:
	var text: String = "| F-001 | probable | x |\n| F-070 | verified | y |\n| Q-001 | not a finding |\nF-002 in prose\n"
	var ids: Dictionary = DataValidator.read_finding_ids(text)
	check(ids.has("F-001") and ids.has("F-070"), "table rows are read")
	check(not ids.has("F-002") and ids.size() == 2, "only table rows count")


func test_historical_record_needs_a_logged_finding() -> void:
	check(_historical({"status": "verified", "sources": [{"source_id": "S-PRIMARY"}]}).size() > 0, "no finding is rejected")
	var unknown: Array = [{"source_id": "S-PRIMARY", "finding_id": "F-999"}]
	check(_historical({"status": "verified", "sources": unknown}).size() > 0, "a finding not in the log is rejected")


func test_field_provenance_follows_the_same_rules() -> void:
	var good: Dictionary = {"status": "verified", "sources": [PRIMARY]}
	var field_ok: Dictionary = {"stories": 2, "field_provenance": {"stories": {"status": "probable", "sources": [PRIMARY]}}}
	check_eq(_historical(good, field_ok).size(), 0, "a sourced field is accepted")
	var no_reason: Dictionary = {"stories": 2, "field_provenance": {"stories": {"status": "hypothesis", "sources": [PRIMARY]}}}
	check(_historical(good, no_reason).size() > 0, "a field hypothesis without reasoning is rejected")
	var placeholder: Dictionary = {"stories": 2, "field_provenance": {"stories": {"status": "placeholder", "sources": [PRIMARY]}}}
	check(_historical(good, placeholder).size() > 0, "a placeholder field is rejected")
	var unsourced: Dictionary = {"stories": 2, "field_provenance": {"stories": {"status": "probable", "sources": []}}}
	check(_historical(good, unsourced).size() > 0, "an unsourced field is rejected")
	var missing: Dictionary = {"field_provenance": {"stories": {"status": "probable", "sources": [PRIMARY]}}}
	check(_historical(good, missing).size() > 0, "provenance for a field the record lacks is rejected")


func test_validity_dates_must_be_readable() -> void:
	var good: Dictionary = {"status": "verified", "sources": [PRIMARY]}
	var open_ended: Dictionary = {"valid": {"from": "1950-01-01", "from_precision": "before_start", "to": null, "to_precision": "unknown"}}
	check_eq(_historical(good, open_ended).size(), 0, "an open-ended interval is accepted")
	var bounded: Dictionary = {"valid": {"from": "1951-03-01", "from_precision": "between_sources", "from_bounds": {"after": "a", "by": "b"}, "to": null}}
	check_eq(_historical(good, bounded).size(), 0, "a start between two named sources is accepted")
	var unbounded: Dictionary = {"valid": {"from": "1951-03-01", "from_precision": "between_sources", "to": null}}
	check(_historical(good, unbounded).size() > 0, "a start between sources must name them")
	check(_historical(good, {"valid": {"from": "spring 1950", "to": null}}).size() > 0, "a date that is not YYYY-MM-DD is rejected")
	check(_historical(good, {"valid": {"from": "1950-01-01", "from_precision": "roughly", "to": null}}).size() > 0, "an unknown precision is rejected")
	check(_historical(good, {"valid": {"from": "1952-01-01", "to": "1951-01-01"}}).size() > 0, "an end before the start is rejected")


func test_fictional_and_placeholder_cannot_be_historical() -> void:
	var sources: Array = [PRIMARY]
	check(_historical({"status": "fictional", "sources": sources}).size() > 0, "fictional status rejected in historical")
	check(_historical({"status": "placeholder", "sources": sources}).size() > 0, "placeholder status rejected in historical")


func test_fixture_must_be_marked_fictional() -> void:
	var record: Dictionary = {"id": "fx_1", "name": "Fixture Street", "provenance": {"status": "placeholder"}}
	var good: Dictionary = {"layer": "dev_fixture", "fictional": true, "notice": "Fictional.", "records": [record]}
	check_eq(DataValidator.validate_document(good, "dev_fixture", "test", REGISTER).size(), 0, "a marked fixture is accepted")
	var unmarked: Dictionary = {"layer": "dev_fixture", "records": [record]}
	check(DataValidator.validate_document(unmarked, "dev_fixture", "test", REGISTER).size() > 0, "an unmarked fixture is rejected")


func test_fixture_must_not_use_real_place_names() -> void:
	var record: Dictionary = {"id": "fx_1", "name": "Linden Street", "provenance": {"status": "placeholder"}}
	var doc: Dictionary = {"layer": "dev_fixture", "fictional": true, "notice": "Fictional.", "records": [record]}
	check(DataValidator.validate_document(doc, "dev_fixture", "test", REGISTER).size() > 0, "a real place name in the fixture is rejected")


func test_tuning_values_must_be_labeled() -> void:
	var unlabeled: Dictionary = {"layer": "tuning", "records": [{"id": "x", "value": 1}]}
	check(DataValidator.validate_document(unlabeled, "tuning", "test", REGISTER).size() > 0, "an unlabeled value is rejected")
	var tuned: Dictionary = {"layer": "tuning", "records": [{"id": "x", "value": 1, "label": "gameplay_tuned"}]}
	check_eq(DataValidator.validate_document(tuned, "tuning", "test", REGISTER).size(), 0, "a labeled value is accepted")
	var unsourced: Dictionary = {"layer": "tuning", "records": [{"id": "x", "value": 1, "label": "sourced"}]}
	check(DataValidator.validate_document(unsourced, "tuning", "test", REGISTER).size() > 0, "sourced without a source is rejected")
