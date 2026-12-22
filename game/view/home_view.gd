extends Control
## The home (or the store) seen from inside. The contract the main screen is
## written against; the drawing follows.

signal target_clicked(kind: String, id: String, at: Vector2)

const Simulation := preload("res://sim/simulation.gd")

var simulation: Simulation
var building_id: String = ""


func setup(sim: Simulation, building: String) -> void:
	simulation = sim
	building_id = building
	refresh()


func refresh() -> void:
	queue_redraw()


func point_at(_kind: String, _id: String) -> void:
	pass


func clear_pointer() -> void:
	pass
