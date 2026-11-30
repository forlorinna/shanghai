extends SceneTree

const Game = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	var world = game.world
	var at := Vector3(-1860,75,-1088)
	var seam := Vector3(float(world.data.bounds[0]),75,-1088)
	var outside := Vector3(-1860,75,-900)
	var ok: bool = (
		world.in_bounds(at)
		and world.flight_boundary(at).is_equal_approx(at)
		and world.flight_boundary(seam).is_equal_approx(seam)
		and not world.flight_boundary(outside).is_equal_approx(outside)
	)
	print("TIANTONG_FLIGHT_BOUNDARY ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
