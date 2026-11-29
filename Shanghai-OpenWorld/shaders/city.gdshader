shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/snow_ground.gdshaderinc"
global uniform float night;
global uniform bool diagnostic_plain;
global uniform sampler2D city_night_atlas : source_color, filter_linear_mipmap, repeat_enable;
global uniform float wetness;
global uniform float surface_detail;
global uniform vec3 city_sky_tint;
global uniform vec4 metro_access_0;
global uniform vec4 metro_access_1;
global uniform vec4 metro_access_2;
global uniform vec4 metro_access_3;
global uniform vec4 metro_access_4;
global uniform vec4 metro_access_5;
global uniform vec4 metro_access_6;
uniform int surface_type = 0;
uniform bool photographic = false;
uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D material_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D heritage_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heritage_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heritage_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D brick_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_arm : filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec3 normal_world;
varying float finish;
varying vec2 elevation_uv;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
		mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}
float box_mask(vec2 p, vec2 lo, vec2 hi, float e) {
	vec2 v = min(p-lo, hi-p);
	return smoothstep(-e, e, min(v.x, v.y));
}
vec3 perturb(vec2 coord, vec3 n, vec2 map) {
	vec3 du = dFdx(world);
	vec3 dv = dFdy(world);
	vec2 tu = dFdx(coord);
	vec2 tv = dFdy(coord);
	float determinant = tu.x * tv.y - tu.y * tv.x;
	if (abs(determinant) < 1.e-9) { return n; }
	float sign_det = sign(determinant);
	vec3 tangent = du * tv.y - dv * tu.y;
	vec3 across = dv * tu.x - du * tv.x;
	tangent = normalize(tangent - n * dot(n, tangent)) * sign_det;
	across = normalize(across - n * dot(n, across)) * sign_det;
	return normalize(n + map.x * tangent + map.y * across);
}
vec3 mapped_normal(vec2 coord, vec3 n, float strength) {
	return perturb(coord,n,(texture(normal_tex,coord).rg*2.0-1.0)*strength);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	finish = UV2.x;
	elevation_uv = UV;
}

bool inside_metro_opening(vec4 portal) {
	vec2 offset = world.xz - portal.xy;
	float along = dot(offset,portal.zw);
	float across = dot(offset,vec2(portal.w,-portal.z));
	return along > .16 && along < 7.6 && abs(across) < 1.82;
}

void fragment() {
	if (world.y > -.4 && world.y < .45 && normal_world.y > .65 &&
		(inside_metro_opening(metro_access_0) || inside_metro_opening(metro_access_1) ||
		 inside_metro_opening(metro_access_2) || inside_metro_opening(metro_access_3) ||
		 inside_metro_opening(metro_access_4) || inside_metro_opening(metro_access_5) ||
		 inside_metro_opening(metro_access_6))) {
		discard;
	}
	float dist = distance(CAMERA_POSITION_WORLD, world);
	vec2 coords = world.xz / 2.7;
	vec3 n = normalize(normal_world);
	bool vertical = abs(n.y) < 0.40;
	if (vertical) {
		coords = vec2(dot(world.xz, normalize(vec2(n.z, -n.x))), world.y) / 2.6;
	}
	if (surface_type == 5) { coords = world.xz / 1.4; }
	if (surface_type == 6) { coords = world.xz / 3.8; }
	float close_detail = 1.0 - smoothstep(45.0, 210.0, dist);
	vec3 tex_color = texture(color_tex, coords).rgb;
	vec3 rma = texture(material_tex, coords).rgb;
	if (photographic) {
		rma = vec3(rma.g, rma.r, rma.b);
	}
	float broad = noise(world.xz * 0.075);
	ALBEDO = COLOR.rgb * mix(vec3(0.62), tex_color * 1.28, 0.62);
	ROUGHNESS = mix(0.68, 0.98, rma.r);
	AO = mix(0.72, 1.0, rma.g);
	SPECULAR = 0.31;
	if (close_detail > 0.004 && !vertical && surface_type != 3 && surface_type != 7) {
		vec3 normal_sample = mapped_normal(coords, n, 0.28 * close_detail * surface_detail);
		NORMAL = normalize(mat3(VIEW_MATRIX) * normal_sample);
	}
	if (surface_type == 0 && vertical) {
		bool heritage = finish >= 4.5;
		bool glazing = finish < 2.0 || finish == 4.0;
		vec2 facade_map = coords;
		vec2 face_normal = (texture(normal_tex,facade_map).rg*2.0-1.0);
		if (photographic && heritage) {
			bool masonry = finish < 7.0;
			facade_map = coords*.86;
			tex_color = masonry ? texture(heritage_albedo,facade_map).rgb : texture(brick_albedo,facade_map).rgb;
			vec3 channels = masonry ? texture(heritage_arm,facade_map).rgb : texture(brick_arm,facade_map).rgb;
			rma = vec3(channels.g,channels.r,channels.b);
			face_normal = (masonry ? texture(heritage_normal,facade_map).rg : texture(brick_normal,facade_map).rg)*2.0-1.0;
		}
		float streaks = noise(vec2(coords.x*7.6,coords.y*.51));
		float moisture = wetness * (.48 + streaks*.52);
		float u = elevation_uv.x;
		float floor_h = mix(3.25, 4.1, float(heritage));
		float bay = heritage ? 2.65 : (glazing ? 1.56 : 2.95);
		vec2 grid = vec2(u / bay, (world.y - 0.18) / floor_h);
		vec2 f = fract(grid);
		float antialias = min(0.115, max(fwidth(grid.x), fwidth(grid.y)) * 0.58 + 0.005);
		float activity = hash(floor(grid) + vec2(finish * 13.1, floor(elevation_uv.y)));
		vec2 low = glazing ? vec2(.055, .13) : vec2(.21, .25);
		vec2 high = glazing ? vec2(.945, .91) : vec2(.79, .81);
		if (world.y < 4.3) {
			low = vec2(.085, .03);
			high = vec2(.925, .89);
		}
		float surround = box_mask(f, low - vec2(.033, .035), high + vec2(.033, .035), antialias);
		float aperture = box_mask(f, low, high, antialias);
		if (heritage) {
			float arch = smoothstep(-antialias, antialias, .80 - f.y - pow((f.x - .5) * 1.32, 2.0) * 1.8);
			aperture *= mix(1.0, arch, step(.57, f.y));
		}
		float pane = aperture * (1.0 - 0.86 * box_mask(f, vec2(.485,.0), vec2(.515,1.0), antialias) * float(!glazing));
		float visible_grid = 1.0 - smoothstep(220.0, 620.0, dist);
		vec3 glass = mix(vec3(.044,.070,.088), vec3(.17,.22,.245), activity);
		glass *= mix(.77, 1.0, smoothstep(.02, .45, f.y));
		vec3 wall = COLOR.rgb * (.29+tex_color*.83) * mix(1.0,.65,moisture);
		wall *= (0.81 + .19 * smoothstep(0.0, 5.0, world.y));
		wall *= 0.93 + hash(vec2(floor(u / bay * .47), floor(grid.y))) * .14;
		float masonry_joint = 1.0 - smoothstep(.0, .026 + antialias, min(f.y, 1.0 - f.y));
		wall *= 1.0 - masonry_joint * .13;
		wall *= 0.90 + 0.1 * noise(vec2(u*.037, world.y*.028));
		ALBEDO = mix(wall, mix(wall * (heritage ? .68 : .45), glass, pane), surround * visible_grid);
		float exterior = pane * visible_grid;
		ROUGHNESS = mix(clamp(.48+rma.r*.46-moisture*.25,.24,1.0), .22+activity*.15-moisture*.05, exterior);
		METALLIC = mix(0.0, 0.24, exterior);
		SPECULAR = mix(.26+moisture*.18, .53, exterior);
		float fresnel = pow(1.0-abs(dot(n,normalize(CAMERA_POSITION_WORLD-world))),5.0);
		CLEARCOAT = exterior * (.54+.35*fresnel);
		CLEARCOAT_ROUGHNESS = .21+activity*.19;
		AO = mix(.65,1.0,rma.g) * (1.0-surround*(1.0-exterior)*.18);
		if (close_detail > .006) {
			vec2 bump = face_normal*close_detail*surface_detail*mix(.5,.035,exterior);
			NORMAL = normalize(mat3(VIEW_MATRIX)*perturb(facade_map,n,bump));
		}
		float inside = smoothstep(.69, .77, activity) * exterior;
		vec3 light_color = mix(vec3(.96,.54,.24), vec3(.59,.73,.88), smoothstep(.73,.98,activity));
		float blinds = smoothstep(.07, .18, fract(f.y * (6.0 + activity * 4.0)));
		EMISSION = light_color * inside * night * (0.29 + 0.25 * blinds)* (1.0-smoothstep(100.0,310.0,dist));
		if (world.y < 5.0 && heritage) {
			EMISSION += COLOR.rgb * vec3(.57,.25,.065) * night * (1.0 - exterior)
				* smoothstep(0.68,.98,noise(vec2(u*.19, world.y*.07)));
		}
	}
	if (surface_type == 1 || surface_type == 5) {
		float seal = noise(world.xz * .23 + 41.0);
		float repair = smoothstep(.62, .66, seal * .73 + broad * .27);
		float spill = smoothstep(.55,.81,noise(world.xz * .19) * .75 + broad * .30 + (rma.b-.5)*.13);
		float puddle = spill * smoothstep(.35,.91,wetness);
		float film = wetness * (0.75 + 0.25 * seal);
		ALBEDO = mix(vec3(dot(tex_color,vec3(.2126,.7152,.0722))),tex_color,surface_type == 1 ? .42 : .78) * mix(vec3(.86), COLOR.rgb*1.36, .48) * mix(1.08, 0.71, film) * (1.0 - repair * .16);
		if (photographic) {
			float road_value = surface_type == 1 ? .55 : .83;
			// The capture's red aggregate dominates at metre scale. Keep its luminance and grain.
			vec3 neutral = vec3(dot(tex_color,vec3(.2126,.7152,.0722)));
			vec3 calibrated = mix(neutral,tex_color,surface_type == 1 ? .16 : .86);
			ALBEDO = calibrated * road_value * mix(1.0, .58, film) * (1.0 - repair * .11);
		}
		ROUGHNESS = mix(0.73 + 0.22*rma.r, .31 - .19*puddle, film);
		SPECULAR = mix(.28, .71, film);
		if (wetness > .32 && dist < 80.0) {
			vec2 cell = world.xz*1.45;
			vec2 f = fract(cell) - vec2(.28,.4);
			float hit = hash(floor(cell));
			float ring = sin(length(f)*36.0 - TIME*(9.0 + hit*6.0));
			NORMAL = normalize(NORMAL + vec3(f.x,f.y,.0) * ring * puddle * .14 * close_detail);
		}
	}
	if (surface_type == 6) {
		ALBEDO = tex_color * (0.51 + broad * .27);
		ROUGHNESS = .91;
	}
	if (surface_type == 7) {
		float chip = smoothstep(.27,.59, texture(material_tex, world.xz*1.85).b);
		ALBEDO = COLOR.rgb * mix(.47,.94, chip) * (1.0 - wetness*.21);
		ROUGHNESS = .70 - wetness*.25;
	}
	if (surface_type == 10) {
		vec2 cells = vec2(elevation_uv.x / 2.7, world.y / 3.55);
		float footprint = max(fwidth(cells.x),fwidth(cells.y));
		float grid = box_mask(fract(cells),vec2(.19,.24),vec2(.81,.88),min(.16,footprint*.32))*(1.0-smoothstep(.08,.40,footprint));
		float row = hash(floor(cells) + elevation_uv.y);
		ALBEDO = COLOR.rgb * mix(.60,.81,float(finish>=5.0));
		ALBEDO = mix(ALBEDO,vec3(.10,.13,.16)+row*.033,grid*.49*float(vertical));
		vec3 atlas = texture(city_night_atlas,(cells+vec2(elevation_uv.y*7.0,elevation_uv.y*9.0))/32.0).rgb;
		EMISSION = atlas * night * .82 * float(vertical);
		ROUGHNESS = .68;
	}
	if (surface_type == 3) {
		ALBEDO = COLOR.rgb * .38;
		EMISSION = COLOR.rgb * night * 1.12;
	}
	if (diagnostic_plain) {
		ALBEDO = COLOR.rgb;
		NORMAL = normalize(mat3(VIEW_MATRIX)*n);
		METALLIC = .0;
		ROUGHNESS = .82;
		AO = 1.0;
		EMISSION = vec3(0.0);
	}
	if (!diagnostic_plain && snow_amount > .003 && surface_type != 3 && surface_type != 7 && n.y > .50 && world.y > -.3) {
		float clearance = surface_type == 1 ? -.36 : (surface_type == 5 || surface_type == 6 ? .16 : .02);
		float layer = ground_snow(world.xz,n.y,clearance);
		vec3 occlusion_roughness = texture(snow_arm,world.xz/2.9).rgb;
		vec3 ice = texture(snow_color,world.xz/2.9).rgb;
		vec2 crystal = texture(snow_normal,world.xz/2.9).rg*2.0-1.0;
		ALBEDO = mix(ALBEDO,ice*(surface_type == 1 ? .57 : .91),layer);
		NORMAL = normalize(NORMAL+vec3(crystal,0.0)*layer*close_detail*.26);
		ROUGHNESS = mix(ROUGHNESS,occlusion_roughness.g,layer);
		AO = mix(AO,occlusion_roughness.r,layer*.43);
	}

}
