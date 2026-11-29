extends SceneTree
## Package baked Reality tiles and reuse their material dependencies in the base game.
## Arguments after -- are region, absolute PCK path, and one or more tile IDs.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var region_pattern := RegEx.create_from_string("^[a-z0-9][a-z0-9_-]{0,39}$")
	if args.size()<3 or args.size()>66 or region_pattern.search(args[0])==null or not args[1].is_absolute_path():
		push_error("Expected a region ID, absolute PCK path and 1–64 tile IDs")
		quit(2)
		return
	var filename_pattern := RegEx.create_from_string("^-?[0-9]{1,3}_-?[0-9]{1,3}$")
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/reality/index.json"))
	var selected := {}
	for tile in args.slice(2):
		if filename_pattern.search(tile)==null or tile not in index.tiles or selected.has(tile):
			push_error("Invalid, missing or duplicate Reality tile: " + tile)
			quit(2)
			return
		selected[tile] = "res://maps/reality/%s.scn" % tile
	var pack := PCKPacker.new()
	var pending := args[1] + ".part"
	var status := pack.pck_start(pending)
	for tile in selected:
		if status != OK:
			break
		status = pack.add_file("res://hd_regions/%s/tiles/%s.scn" % [args[0],tile],selected[tile])
	if status == OK:
		status = pack.flush()
	if status == OK:
		status = DirAccess.rename_absolute(pending,args[1])
	else:
		DirAccess.remove_absolute(pending)
	quit(0 if status == OK else 1)
