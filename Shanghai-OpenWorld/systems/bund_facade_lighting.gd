extends Node3D

const ZONES := [
	["peace",Vector3(25,0,0),63.0],["customs",Vector3(17,0,0),58.0],["hsbc",Vector3(25,0,0),53.0],
	["bank23",Vector3(12.0,0,0),57.0],["bund18",Vector3(25.0,0,0),45.0],
	["news17",Vector3(26.5,0,0),57.0],["bank24",Vector3(33.0,0,0),43.0],
]
var lamps: Array[SpotLight3D] = []
var lamps_for: Array[Array] = []
var current_count := 0

func configure(game) -> void:
	for row in ZONES:
		var target: Vector3 = game.place(row[0],false)+row[1]
		if row[0] in ["bank23","bund18","news17","bank24"]:
			var candidates: Array = game.world.reality_index.get("buildings",{}).values()
			var index := candidates.find_custom(func(spec): return spec.key==row[0])
			if index<0:
				continue
			var origin: Array = candidates[index].center
			target = Vector3(origin[0],0,origin[1])+row[1]
		for slot in 2:
			var lamp := SpotLight3D.new()
			lamp.name = row[0]+str(slot)
			add_child(lamp)
			var offset := (float(slot)-.5)*16.0
			var start := target+Vector3(10.0,1.2,offset)
			var focus := target+Vector3(-1.0,17.0+slot*4.,offset*.68)
			lamp.look_at_from_position(start,focus,Vector3.UP)
			var tone: String = {"bank23":"#ffd092","bund18":"#ffba6a","news17":"#ffd6a0","bank24":"#ffc987"}.get(row[0],"#ffad53")
			lamp.light_color = Color(tone)
			lamp.spot_range = float(row[2])
			lamp.spot_angle = 35.0
			lamp.spot_attenuation = .7
			lamp.light_specular = .18
			lamp.hide()
			lamps.append(lamp)
			lamps_for.append([start,target])

func update_lamps(eye: Vector3, intensity: float, quality: int, interior: bool) -> void:
	var bank := []
	for lamp in lamps:
		lamp.hide()
	current_count = 0
	if intensity <= .012 or interior or DisplayServer.get_name()=="headless":
		return
	for index in lamps.size():
		var score := eye.distance_squared_to(lamps[index].position)
		if score < 225.0*225.0:
			bank.append([score,index])
	bank.sort_custom(func(a,b): return a[0]<b[0])
	var budget: int = [2,3,4,5,6,6][quality]
	for rank in mini(budget,bank.size()):
		var lamp: SpotLight3D = lamps[bank[rank][1]]
		lamp.light_energy = intensity*18.0
		lamp.show()
		current_count += 1
