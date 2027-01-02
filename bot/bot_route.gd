class_name BotRoute
extends Node3D
## The route the playthrough bot follows through a level: its RoutePoint children, in order.
## It should pass every Whorl and ability pickup and end at the goal. Run it with `.agents/playthrough`.

## Abilities Dac brings from other levels, for Whorls a first visit can't reach. Abilities picked up
## in this level are collected along the route instead.
@export var abilities: PackedStringArray = []


func points() -> Array[RoutePoint]:
	var found: Array[RoutePoint] = []
	for child: Node in get_children():
		if child is RoutePoint:
			found.append(child)
	return found
