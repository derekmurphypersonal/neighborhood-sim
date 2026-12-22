extends RefCounted
## Three quite different families, for the story's playthrough and tests:
## the ready-made one, one person alone without a job, and an older pair.
## All invented.

const Family := preload("res://sim/family.gd")


static func all(world: Dictionary) -> Dictionary:
	return {
		"couple with children": Family.default_family(world),
		"one person, no job": {"family_name": "Vessel", "members": [_member("Nora", "self", "female", 27, "job_none", ["outgoing"])]},
		"an older pair": {"family_name": "Tarrow", "members": [
			_member("Edgar", "self", "male", 71, "job_retired", ["homebody"]), _member("Winnie", "spouse", "female", 69, "job_home", ["prickly"])]},
	}


static func _member(given_name: String, role: String, sex: String, age: int, job_id: String, traits: Array) -> Dictionary:
	return {"given_name": given_name, "role": role, "sex": sex, "age": age, "job_id": job_id, "traits": traits,
		"look": {"skin": 2, "hair": 1, "hair_color": 6 if age > 60 else 2, "clothes": 4}}
