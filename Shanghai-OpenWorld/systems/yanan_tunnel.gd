extends RefCounted
## Surface points for finding the public road joins. The directed geometry is
## reference-only until the physical ramps are integrated with the city tiles.

const DATA := "res://maps/yanan_public_routes.json"
var source: Dictionary = {}
var _points: Array[Dictionary] = []

func discover() -> void:
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if typeof(loaded) != TYPE_DICTIONARY or loaded.get("schema") != 1:
		push_warning("Yan'an Tunnel public portal references unavailable")
		return
	source = loaded
	_points.clear()
	for record: Dictionary in source.route_points:
		var entry := record.duplicate()
		var xz: Array = record.local_xz
		entry.position = Vector3(xz[0], .08, xz[1])
		entry.open_in_game = false
		_points.append(entry)

func points() -> Array[Dictionary]:
	return _points

func point(id: String) -> Dictionary:
	for entry in _points:
		if entry.id == id:
			return entry
	return {}

func search(query: String) -> Array[Dictionary]:
	var term := query.strip_edges().to_lower()
	if term in ["", "过江隧道", "江底隧道", "延安东路隧道", "river tunnel", "yanan tunnel"]:
		return _points
	var matches: Array[Dictionary] = []
	for entry in _points:
		if term in (entry.zh + " " + entry.en).to_lower():
			matches.append(entry)
	return matches
