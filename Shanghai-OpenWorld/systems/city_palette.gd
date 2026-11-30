extends RefCounted

const NAMES_ZH := ["真实上海", "晴朗鲜明", "电影黄昏", "外滩暖金夜景", "雨后城市"]
const NAMES_EN := ["Real Shanghai", "Clear daylight", "Cinema dusk", "Golden Bund night", "After the rain"]

# Visual presets leave the simulation date, time, weather and traction intact.
const THEMES := [
	{},
	{"hour": 13.25, "weather": 0, "cloud": .08, "fog": .00011,
		"wetness": .0, "saturation": .96, "exposure": 1.02, "light": 1.0, "ambient": 1.01},
	{"hour": 17.42, "weather": 1, "cloud": .23, "fog": .00021,
		"wetness": .0, "saturation": .93, "exposure": .97, "light": 1.0, "ambient": 1.02,
		"sky_tint": "#d27456", "sky_mix": .16},
	{"hour": 20.25, "weather": 0, "cloud": .12, "fog": .00016,
		"wetness": .0, "saturation": .94, "exposure": 1.02, "light": 1.10, "ambient": .92,
		"bund": 1.14, "pudong": .92, "sky_tint": "#273655", "sky_mix": .20},
	{"hour": 16.80, "weather": 1, "cloud": .51, "fog": .00036,
		"wetness": .72, "saturation": .92, "exposure": .99, "light": .88, "ambient": 1.10,
		"sky_tint": "#617789", "sky_mix": .14},
]

# These sRGB finishes are calibrated art values, never claims of material measurements.
const JINMAO_FINISH := {
	"Glazing": ["#43555e", 2, 0.0, .26],
	"GlassDark": ["#303c47", 2, 0.0, .31],
	"Silver": ["#a8adb0", 1, .71, .37],
	"Steel": ["#74797d", 1, .66, .44],
	"JinMaoTrim": ["#a8adb0", 1, .72, .39],
	"JinMaoGranite": ["#a1978b", 0, 0.0, .74],
	"JinMaoCanopy": ["#868b8b", 1, .57, .42],
	"JinMaoGroundGlazing": ["#485960", 2, 0.0, .30],
	"PortalAluminum": ["#adafae", 1, .62, .41],
	"Plinth": ["#81786e", 0, 0.0, .79],
	"JinMaoPaving": ["#99938b", 0, 0.0, .83],
	"Roof": ["#737b80", 1, .53, .54],
}
