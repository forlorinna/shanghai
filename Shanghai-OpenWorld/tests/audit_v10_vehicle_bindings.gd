extends SceneTree
## Inspect instantiated driveable cars and identify shared exterior meshes.
const Game = preload("res://game/main.tscn")
const Vehicle = preload("res://assets/vehicles/vehicle.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	var sources := {}
	for index in Vehicle.TYPES.size():
		var car := Vehicle.new()
		car.create(game,index,Color.WHITE)
		root.add_child(car)
		var imported := car.shell.get_node_or_null("ImportedBody")
		var source: String = imported.scene_file_path if imported else ""
		if not source.is_empty():
			sources[source] = int(sources.get(source,0))+1
		print("VEHICLE ",JSON.stringify({"id":Vehicle.TYPES[index],"source":source,
			"fallback":imported==null, "dimensions_as_configured_m":[car.size.z,car.size.x,car.size.y],
			"wheel_nodes":car.wheels.size(),"headlight_materials":car.model_headlights.size(),
			"brake_materials":car.model_brakelights.size()}))
		car.free()
	print("UNIQUE_IMPORTED_BODIES ",sources.size(), " configured ",Vehicle.TYPES.size())
	game.free()
	quit()
