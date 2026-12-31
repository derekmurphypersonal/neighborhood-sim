extends Logger
## Hears the errors the engine reports while a test runs (D-127). A script
## error does not stop a test, so without this one could pass with half of what
## it tests having given up.

var heard: Array[String] = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_SCRIPT:
		heard.append("%s:%d in %s: %s" % [file, line, function, rationale if rationale != "" else code])


func take() -> Array[String]:
	var all: Array[String] = heard.duplicate()
	heard.clear()
	return all
