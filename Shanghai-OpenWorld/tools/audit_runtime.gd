extends SceneTree

const GameScene = preload("res://game/main.tscn")
const TEST_BUILDINGS := ["news17","bank24","citigroup","taiping"]
const SKY_CASES := [[6.1,0,"dawn"],[12.,0,"day"],[12.,2,"overcast"],[17.25,0,"sunset"],[23.,0,"night"]]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else "user://v7-audit"
	DirAccess.make_dir_recursive_absolute(output)
	var game = GameScene.instantiate()
	root.add_child(game)
	game.settings.reality_world = true
	game.settings.auto = false
	game.apply_settings()
	game.begin("free")
	var report := FileAccess.open(output.path_join("building_audit.csv"),FileAccess.WRITE)
	report.store_csv_line(PackedStringArray(["asset_id","tile","source","lod","found_materials","renderer"]))
	var bindings := FileAccess.open(output.path_join("material_bindings.csv"),FileAccess.WRITE)
	bindings.store_csv_line(PackedStringArray(["owner","material","texture","scene_node","surface"]))
	var runtime := FileAccess.open(output.path_join("runtime_asset_audit.csv"),FileAccess.WRITE)
	runtime.store_csv_line(PackedStringArray(["label","tile","kind","quantity"]))
	for id in TEST_BUILDINGS:
		var candidates: Array = game.world.reality_index.buildings.values()
		var spec: Dictionary = candidates.filter(func(row): return row.key==id)[0]
		game.world.warm(Vector3(spec.center[0],0,spec.center[1]))
		var tile: Node3D = game.world.loaded.get(spec.tile)
		var near: Node3D = tile.get_node_or_null(id+"_near") if tile else null
		var far: Node3D = game.world.city_skyline.get_node_or_null(id+"_far")
		_check(near != null and far != null,id+" loads both authored variants")
		if near == null or far == null:
			continue
		for model: Node3D in [near,far]:
			var count := 0
			for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				var trace: Dictionary = game.world._trace_surface(node,id,node.global_position,model.get_meta("detail"),model.get_meta("source_mesh"),"reference_rebuild",spec.tile)
				count += trace.surfaces.size()
				_check(not trace.unbound_material,id+" "+str(node.name)+" has actual materials")
				_write(bindings,id,trace)
			report.store_csv_line(PackedStringArray([id,spec.tile,model.get_meta("source_mesh"),model.get_meta("detail"),str(count),
				str(RenderingServer.get_current_rendering_method())]))
	for key in ["-5_-2","-5_-3","-1_-1"]:
		var chunk: Node3D = game.world.loaded[key]
		for label in ["roads","SliceDrive","footways","SlicePaved","BundPromenade"]:
			var node := chunk.get_node_or_null(label) as MeshInstance3D
			if node:
				_write(bindings,label,game.world._trace_surface(node,label,node.global_position,"tile",game.world.chunk_path(key),"infrastructure",key))
		for label in ["RealityStreetLamps","RealityShrubs","RealityPlantContainers"]:
			var node := chunk.get_node_or_null(label) as MultiMeshInstance3D
			if node and node.multimesh.instance_count>0:
				runtime.store_csv_line(PackedStringArray([label,key,"authored_asset_instance",str(node.multimesh.instance_count)]))
	for mode in SKY_CASES:
		game.climate.apply_controls(game,{"hour":mode[0],"weather":mode[1],"clock_locked":true,"weather_locked":true})
		_check(game.climate.sky_capture==mode[2],"HDRI transition applies "+mode[2])
		var hdr: Texture2D = game.climate.sky.get_shader_parameter("capture_hdr")
		bindings.store_csv_line(PackedStringArray(["sky/"+mode[2],"shanghai_sky.gdshader",hdr.resource_path,"WorldEnvironment","0"]))
	game.ui.open("photo")
	game.photography.set_cinema(game,true)
	_check(game.photography.frame_size(1920)==Vector2i(1920,803) and game.quality==5,"Cinema sets 2.39:1 and authored LOD preset")
	game.ui.open("pause")
	_check(not game.photography.cinema and game.quality==int(game.settings.quality),"Cinema exits to saved quality")
	FileAccess.open(output.path_join("render_capabilities.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"renderer_observed":str(RenderingServer.get_current_rendering_method()),"adapter":RenderingServer.get_video_adapter_name(),
		"engine":Engine.get_version_info(),"android_export_default":"mobile",
		"android_compatibility_fallback":true,"desktop_ssr_ssao_only":true,"cinema_aspect":2.39,
		"android_physical_device_tested":false
	},"  "))
	print("RESULT ",failures," failure(s)")
	quit(failures)

func _write(bindings: FileAccess,label: String,trace: Dictionary) -> void:
	for surface: Dictionary in trace.surfaces:
		for tex: String in surface.textures:
			bindings.store_csv_line(PackedStringArray([label,surface.material,tex,trace.node,str(surface.surface)]))

func _check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1
