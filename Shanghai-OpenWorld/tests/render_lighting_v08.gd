extends SceneTree

const LAB = preload("res://tests/lighting_lab.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if args.size() else "res://builds/v0.8/lighting"
	var lab := LAB.instantiate()
	root.add_child(lab)
	DirAccess.make_dir_recursive_absolute(output)
	var results := []
	for mode in ["noon","sun","ambient","exposure","dawn","morning","afternoon","golden","reported","twilight","evening","night","late","midnight"]:
		lab.calibrated(mode)
		for frame in 9:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		assert(img.save_png(output.path_join(mode+".png")) == OK)
		var sample: Dictionary = lab.values(img)
		sample["mode"] = mode
		sample["solar_elevation"] = lab.climate.solar_elevation
		sample["sun_energy"] = lab.climate.sun.light_energy
		sample["night_factor"] = lab.climate.night
		sample["ambient_energy"] = lab.climate.environment.ambient_light_energy
		sample["renderer"] = str(RenderingServer.get_current_rendering_method())
		results.append(sample)
		print("LAB ",JSON.stringify(sample))
	FileAccess.open(output.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	quit()
