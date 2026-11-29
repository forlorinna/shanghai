extends RefCounted

const SCANS := "res://assets/textures/v07/"
const SURFACE = preload("res://shaders/landmarks.gdshader")
const PROFILE := {
	"aurora": [Color("#9caeb3"),.18,1.75,4.2,.46,.12,65.0],
	"citigroup": [Color("#6f8899"),.25,1.79,3.92,.31,.065,72.0],
	"taiping": [Color("#75938f"),.28,1.55,4.21,.28,.075,37.0],
	"news17": [Color("#4e5350"),.37,1.25,3.5,.28,.056,21.0],
	"bank24": [Color("#484c51"),.34,1.40,3.7,.31,.052,26.0],
	"ifc_south": [Color("#7596a6"), .19, 1.8, 4.24, .40, .10, 41.0],
	"ifc_north": [Color("#8d9b9f"), .22, 1.8, 4.58, .39, .10, 53.0],
	"ifc_mall": [Color("#819b9d"), .22, 3.2, 4.36, .51, .09, 13.0],
	"super_brand_mall": [Color("#8b9a9b"), .26, 3.2, 3.40, .35, .13, 79.0],
	"pearl": [Color("#8e657c"), .31, 2.4, 2.85, .32, .14, 17.0],
	"shanghai": [Color("#809eae"), .24, 1.55, 4.21, .30, .058, 29.0],
	"jinmao": [Color("#8b9692"), .26, 1.44, 3.40, .32, .10, 12.0],
	"swfc": [Color("#5a8398"), .19, 1.72, 4.16, .58, .18, 44.0],
	"office": [Color("#67818c"), .24, 1.61, 3.35, .34, .13, 6.0],
}

static func scan(mat: ShaderMaterial, family: String, targets := ["color_tex", "normal_tex", "arm_tex"]) -> void:
	for i in targets.size():
		var channel: String = ["albedo","normal","arm"][i]
		var refreshed := "res://assets/textures/v08/" + family + "_" + channel
		var path := refreshed if ResourceLoader.exists(refreshed+".jpg") else SCANS + family + "_" + channel
		var reality := "res://assets/textures/reality/" + family + "_" + channel
		if ResourceLoader.exists(reality+".jpg"):
			path = reality
		var scans := "res://assets/runtime/textures/v7_" + family + "_" + channel
		if ResourceLoader.exists(scans+".jpg"):
			path = scans
		var texture := load(path+".jpg") if ResourceLoader.exists(path+".jpg") else load(path+".png")
		mat.set_shader_parameter(targets[i],texture)

static func make(family: String, kind: int, tone: Color, roughness: float, metallic: float, meters: float, vertex_color := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("finish",tone)
	mat.set_shader_parameter("material_kind",kind)
	mat.set_shader_parameter("rough",roughness)
	mat.set_shader_parameter("metal",metallic)
	mat.set_shader_parameter("scale_m",meters)
	mat.set_shader_parameter("use_vertex_color",vertex_color)
	scan(mat,family)
	return mat

static func glazing(mat: ShaderMaterial, key: String, dark: bool) -> void:
	var profile: Array = PROFILE.get(key,PROFILE.office)
	mat.set_shader_parameter("modeled_glazing",key in ["shanghai","swfc","jinmao","asia_bund1","shanghai_club_bund2"])
	var tone: Color = profile[0]
	mat.set_shader_parameter("finish",tone.darkened(.26) if dark else tone)
	mat.set_shader_parameter("rough",profile[1]+(.095 if dark else 0.0))
	mat.set_shader_parameter("panel_width",profile[2])
	mat.set_shader_parameter("story_height",profile[3])
	mat.set_shader_parameter("room_depth",profile[4])
	mat.set_shader_parameter("glass_variation",profile[5])
	mat.set_shader_parameter("pane_seed",profile[6])
