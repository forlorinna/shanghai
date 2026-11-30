extends SceneTree

const Game = preload("res://game/main.tscn")
const Atlas = preload("res://ui/atlas.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(passes: bool, description: String) -> void:
	print("PASS " if passes else "FAIL ", description)
	if not passes:
		failures += 1

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.traffic = false
	game.settings.auto = false
	game.begin("free")
	await physics_frame
	var yanan: RefCounted = game.world.yanan
	var positions: Array[Dictionary] = yanan.points()
	_check(positions.size() == 5, "ordinary city loaded five sourced surface reference points")
	for marker: Dictionary in positions:
		_check(game.world.in_bounds(marker.position), marker.id + " lies within map bounds")
		_check(not marker.open_in_game, marker.id + " is reported as reference-only")
	var east: Array = yanan.source.routes.eastbound
	var west: Array = yanan.source.routes.westbound
	_check(east.front().osm_way == "178583153" and east.back().osm_way == "51296826", "eastbound terminates at the actual Yincheng Middle exit")
	_check(west.front().osm_way == "1123874564" and west.back().osm_way == "178583150", "westbound starts at the active Pudong Ave ramp")
	_check(yanan.search("江底隧道").size() == 5 and yanan.search("Rongcheng").size() == 1, "road reference search works in both languages")
	var atlas := Atlas.new()
	atlas.game = game
	root.add_child(atlas)
	var original: Vector3 = game.focus()
	atlas.select_road_point("pudong_entry")
	_check(atlas.selected == yanan.point("pudong_entry").position, "map selects exact public-coordinate marker")
	_check(game.focus() == original, "selecting a marker does not move the player")
	# Near the legacy location, ordinary interact may not trigger scripted entry.
	game.teleport(game.world.gate(1))
	_check(game.legacy_tunnel_index() == 1, "old assisted option is discoverable separately")
	game.interact()
	_check(not game.in_tunnel, "ordinary interact never triggers the legacy portal")
	_check(game.start_legacy_tunnel_transfer() and game.in_tunnel, "explicit legacy action retains assisted crossing")
	print("YANAN_R24_DISCOVERY_RESULT ", failures)
	quit(failures)
