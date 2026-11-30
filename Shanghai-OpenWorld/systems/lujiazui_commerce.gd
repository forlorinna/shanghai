extends RefCounted

# Public-facing exterior arrival points in local metres. The addresses and
# separate footprints are documented, while the precise thresholds are unverified.
const PLACES := {
	"ifc_mall": {
		"short_zh":"国金中心商场",
		"short_en":"Shanghai IFC Mall",
		"address_zh":"世纪大道8号",
		"address_en":"8 Century Avenue",
		"arrival":Vector3(85.70, .08, -204.30),
		"facade":Vector3(80.38, 5.0, -204.30),
		"osm_way":"526005642",
	},
	"super_brand_mall": {
		"short_zh":"正大广场",
		"short_en":"Super Brand Mall",
		"address_zh":"陆家嘴西路168号",
		"address_en":"168 West Lujiazui Road",
		"arrival":Vector3(-187.50, .08, -324.00),
		"facade":Vector3(-195.05, 5.0, -324.00),
		"osm_way":"40779113",
	},
}

static func arrival(key: String) -> Vector3:
	return PLACES[key].arrival

static func short_label(game, key: String) -> String:
	var site: Dictionary = PLACES[key]
	return game.bi(site.short_zh, site.short_en)

static func map_label(game, key: String) -> String:
	var site: Dictionary = PLACES[key]
	return game.bi("%s · %s" % [site.short_zh,site.address_zh],
		"%s · %s" % [site.short_en,site.address_en])
