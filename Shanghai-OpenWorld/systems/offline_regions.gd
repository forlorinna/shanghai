extends Node
## Signed optional map regions. The base city never depends on installed packs.

signal import_finished(result: Dictionary)

const KEY_PATH := "res://assets/licenses/offline-region-public-key.pem.txt"
const ROOT := "user://offline_regions"
const MAGIC := "SHRGN001"
const MAX_PACK := 1073741824
const BLOCK := 1048576

var mounted: Dictionary
var mounted_revisions: Dictionary
var incompatible_revisions: Dictionary
var base_build := 0
var worker := Thread.new()
var public_key_text := ""

func _ready() -> void:
	public_key_text = FileAccess.get_file_as_string(KEY_PATH)
	var identity = JSON.parse_string(FileAccess.get_file_as_string("res://assets/build_identity.json")) if FileAccess.file_exists("res://assets/build_identity.json") else {}
	if identity is Dictionary:
		base_build = int(identity.get("build_code",0))

func _exit_tree() -> void:
	if worker.is_started():
		worker.wait_to_finish()

func busy() -> bool:
	return worker.is_started()

func install_from(path: String) -> bool:
	return not busy() and worker.start(_install_worker.bind(path)) == OK

func _install_worker(path: String) -> void:
	var result := install_file(path, ROOT, public_key_text, base_build)
	_finish.call_deferred(result)

func _finish(result: Dictionary) -> void:
	worker.wait_to_finish()
	import_finished.emit(result)

func rollback(region: String) -> bool:
	if busy() or not _matches(region,"^[a-z0-9][a-z0-9_-]{0,39}$"):
		return false
	var records := _candidates(ROOT,public_key_text)
	for record: Dictionary in records:
		if record.region == region:
			return DirAccess.rename_absolute(record.file,record.file + ".disabled") == OK
	return false

func mount_installed(game_tiles: Array) -> void:
	mounted.clear()
	mounted_revisions.clear()
	incompatible_revisions.clear()
	var chosen := {}
	for record: Dictionary in _candidates(ROOT,public_key_text):
		if chosen.has(record.region):
			continue
		if base_build >= 24 and int(record.get("base_build",0)) != base_build:
			incompatible_revisions[record.region] = int(record.revision)
			continue
		var valid := true
		for tile: String in record.tiles:
			if tile not in game_tiles or mounted.has(tile):
				valid = false
				break
		if not valid or not ProjectSettings.load_resource_pack(record.file,false,record.offset):
			continue
		chosen[record.region] = true
		mounted_revisions[record.region] = record.revision
		for tile: String in record.tiles:
			var scene := _tile_scene(record.region,tile)
			if ResourceLoader.exists(scene, "PackedScene"):
				mounted[tile] = scene

static func _tile_scene(region: String, tile: String) -> String:
	return "res://hd_regions/%s/tiles/%s.scn" % [region,tile]

static func _matches(value: String, pattern: String) -> bool:
	var regex := RegEx.create_from_string(pattern)
	return regex.search(value) != null

static func _header(file: FileAccess, key_text: String) -> Dictionary:
	if file == null or file.get_length() < 32:
		return {}
	if file.get_buffer(8).get_string_from_ascii() != MAGIC:
		return {}
	var length := file.get_32()
	var signature_length := file.get_32()
	if length < 16 or length > 32768 or signature_length < 128 or signature_length > 512:
		return {}
	var encoded := file.get_buffer(length)
	var signature := file.get_buffer(signature_length)
	if encoded.size() != length or signature.size() != signature_length:
		return {}
	var key := CryptoKey.new()
	if key.load_from_string(key_text,true) != OK:
		return {}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(encoded)
	if not Crypto.new().verify(HashingContext.HASH_SHA256,digest.finish(),signature,key):
		return {}
	var body = JSON.parse_string(encoded.get_string_from_utf8())
	if not body is Dictionary or body.get("schema") != 1 or body.get("content_api") != "shanghai-v92":
		return {}
	if not body.get("region") is String or not _matches(body.region,"^[a-z0-9][a-z0-9_-]{0,39}$"):
		return {}
	if not _integer(body.get("revision"),1,2147483647) or not _integer(body.get("bytes"),100,MAX_PACK):
		return {}
	if body.has("base_build") and not _integer(body.base_build,24,2147483647):
		return {}
	if not body.get("sha256") is String or not _matches(body.sha256,"^[0-9a-f]{64}$"):
		return {}
	if file.get_length() - file.get_position() != int(body.bytes):
		return {}
	var tiles = body.get("tiles")
	if not tiles is Array or tiles.is_empty() or tiles.size()>64:
		return {}
	var unique := {}
	for tile in tiles:
		if not tile is String or not _matches(tile,"^-?[0-9]{1,3}_-?[0-9]{1,3}$") or unique.has(tile):
			return {}
		unique[tile] = true
	body.offset = file.get_position()
	return body

static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is float or value is int) and value >= minimum and value <= maximum and value == floor(value)

static func _safe_pack(file: FileAccess, record: Dictionary) -> bool:
	var base: int = record.offset
	var ending := file.get_length()
	file.seek(base)
	if file.get_buffer(4).get_string_from_ascii() != "GDPC":
		return false
	var format := file.get_32()
	var major := file.get_32()
	var minor := file.get_32()
	if format not in [3,4] or major != 4 or minor > Engine.get_version_info().minor:
		return false
	file.get_32()
	var flags := file.get_32()
	if flags & ~2:
		return false
	var data_start := file.get_64()
	var directory := file.get_64()
	if directory < 40 or directory > ending-base-4 or data_start < 40 or data_start >= ending-base:
		return false
	file.seek(base+directory)
	var count := file.get_32()
	if count < record.tiles.size() or count > 65536:
		return false
	var prefix: String = "hd_regions/%s/" % record.region
	var paths := {}
	var safe_path := RegEx.create_from_string("^[a-zA-Z0-9_./-]+$")
	for entry in count:
		if file.get_position() > ending-40:
			return false
		var length := file.get_32()
		if length < 4 or length>512 or length>ending-file.get_position()-36:
			return false
		var path_bytes := file.get_buffer(length)
		while not path_bytes.is_empty() and path_bytes[-1]==0:
			path_bytes.resize(path_bytes.size()-1)
		var path := path_bytes.get_string_from_utf8().trim_prefix("res://")
		if not path.begins_with(prefix) or path.contains("..") or path.contains("//") or paths.has(path):
			return false
		if safe_path.search(path) == null:
			return false
		var extension := path.get_extension()
		if extension not in ["scn","res","ctex","mesh","jpg","png","webp","remap"]:
			return false
		var offset := file.get_64()
		var length_bytes := file.get_64()
		file.get_buffer(16)
		if file.get_32()!=0 or offset < 0 or length_bytes < 0 or offset > ending-base-data_start:
			return false
		if length_bytes > ending-base-data_start-offset:
			return false
		paths[path] = true
	for tile: String in record.tiles:
		if not paths.has(_tile_scene(record.region,tile).trim_prefix("res://")):
			return false
	return true

static func _candidates(folder: String, key_text: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(folder):
		return records
	for name: String in DirAccess.get_files_at(folder):
		if not name.ends_with(".shpak"):
			continue
		var path := folder.path_join(name)
		var file := FileAccess.open(path,FileAccess.READ)
		var header := _header(file,key_text)
		if header.is_empty() or not _safe_pack(file,header):
			continue
		# The import transaction validates the payload before publishing it. If
		# the installed file later changes, revalidate before mounting.
		var seal := FileAccess.get_file_as_string(path + ".seal")
		if seal != _stamp(path,header) and not _verify_digest(file,header):
			continue
		header.file = path
		records.append(header)
	records.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.region < b.region if a.region != b.region else a.revision > b.revision)
	return records

static func _stamp(path: String, header: Dictionary) -> String:
	return "%s:%s" % [header.sha256,FileAccess.get_modified_time(path)]

static func _verify_digest(file: FileAccess, record: Dictionary) -> bool:
	file.seek(record.offset)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	var remaining := int(record.bytes)
	while remaining > 0:
		var chunk := file.get_buffer(mini(BLOCK,remaining))
		if chunk.is_empty():
			return false
		context.update(chunk)
		remaining -= chunk.size()
	return context.finish().hex_encode() == record.sha256

static func install_file(source: String, folder: String, key_text: String, required_build := 0) -> Dictionary:
	var input := FileAccess.open(source, FileAccess.READ)
	var record := _header(input,key_text)
	if record.is_empty() or not _safe_pack(input,record):
		return {"error":"invalid"}
	if required_build >= 24 and int(record.get("base_build",0)) != required_build:
		return {"error":"wrong_build"}
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return {"error":"storage"}
	var free := DirAccess.open(folder)
	if free.get_space_left() > 0 and free.get_space_left() < input.get_length():
		return {"error":"storage"}
	var target := folder.path_join("%s-%s-%s.shpak" % [record.region,int(record.revision),record.sha256])
	var pending := target+".part"
	var output := FileAccess.open(pending,FileAccess.WRITE)
	if output == null:
		return {"error":"storage"}
	input.seek(0)
	if not output.store_buffer(input.get_buffer(record.offset)):
		output.close()
		DirAccess.remove_absolute(pending)
		return {"error":"storage"}
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var unread := int(record.bytes)
	while unread > 0:
		var part := input.get_buffer(mini(BLOCK,unread))
		if part.is_empty() or not output.store_buffer(part):
			output.close()
			DirAccess.remove_absolute(pending)
			return {"error":"storage"}
		hash.update(part)
		unread -= part.size()
	output.close()
	if hash.finish().hex_encode() != record.sha256:
		DirAccess.remove_absolute(pending)
		return {"error":"digest"}
	if DirAccess.rename_absolute(pending,target)!=OK:
		DirAccess.remove_absolute(pending)
		return {"error":"storage"}
	var seal := FileAccess.open(target+".seal",FileAccess.WRITE)
	if seal != null:
		seal.store_string(_stamp(target,record))
	return {"region":record.region,"revision":int(record.revision)}
