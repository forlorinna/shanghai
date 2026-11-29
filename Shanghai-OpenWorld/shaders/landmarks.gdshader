shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/snow_ground.gdshaderinc"
global uniform float night;
global uniform float bund_lighting;
global uniform float pudong_lighting;
uniform float bund_wash = 0.0;
uniform bool clock_face = false;
global uniform bool diagnostic_plain;
global uniform sampler2D city_night_atlas : source_color, filter_linear_mipmap, repeat_enable;
global uniform float wetness;
global uniform float surface_detail;
global uniform vec3 city_sky_tint;
uniform vec4 finish : source_color = vec4(.65,.65,.65,1.0);
uniform int material_kind = 0;
uniform bool use_vertex_color = false;
uniform bool modeled_glazing = false;
uniform float metal = 0.0;
uniform float rough = .8;
uniform float scale_m = 2.0;
uniform float panel_width = 1.73;
uniform float story_height = 3.48;
uniform float room_depth = .36;
uniform float glass_variation = .12;
uniform float pane_seed = 1.0;
uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec3 nm;

float hash(vec2 p) {
	p = fract(p * vec2(.1031,.1030));
	p += dot(p,p.yx+33.33);
	return fract((p.x+p.y)*p.x);
}
float noise(vec2 at) {
	vec2 p = floor(at);
	vec2 t = fract(at);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash(p), hash(p+vec2(1,0)), t.x), mix(hash(p+vec2(0,1)),hash(p+1.0),t.x),t.y);
}
vec3 detail_basis(vec2 coord, vec3 n, vec2 bump) {
	vec3 du = dFdx(world);
	vec3 dv = dFdy(world);
	vec2 u = dFdx(coord);
	vec2 v = dFdy(coord);
	float determinant = u.x*v.y-u.y*v.x;
	if (abs(determinant) < 1.e-9) { return n; }
	float handed = sign(determinant);
	vec3 t = du*v.y-dv*u.y;
	vec3 b = dv*u.x-du*v.x;
	t = normalize(t - n*dot(n,t) + vec3(1e-7,0,0))*handed;
	b = normalize(b - n*dot(n,b) + vec3(0,0,1e-7))*handed;
	return normalize(n+t*bump.x+b*bump.y);
}
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1)).xyz;
	nm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 face = normalize(nm);
	bool horizontal = abs(face.y) > .65;
	vec2 plane = horizontal ? world.xz : vec2(dot(world.xz,normalize(vec2(face.z,-face.x)+vec2(.000001))),world.y);
	vec2 tiled = plane / scale_m;
	float distance_to_eye = length(world-CAMERA_POSITION_WORLD);
	float close_detail = (1.0-smoothstep(16.0,140.0,distance_to_eye))*surface_detail;
	vec3 tone = finish.rgb;
	if (use_vertex_color) { tone *= COLOR.rgb; }
	vec3 maps = texture(arm_tex,tiled).rgb;
	vec3 scan = texture(color_tex,tiled).rgb;
	float broad = noise(plane * .093);
	float streaks = noise(plane * vec2(2.8,.18));
	float moisture = wetness * mix(.54,1.0,streaks);
	vec2 micro = (texture(normal_tex,tiled).rg*2.0-1.0) * (.26+.46*close_detail);
	micro += (texture(normal_tex,tiled*4.32).rg*2.0-1.0) * close_detail * .085;
	METALLIC = material_kind == 1 ? mix(metal,maps.b,.10) : 0.0;
	ROUGHNESS = mix(mix(rough,maps.g,.48),max(.20,rough-.37),moisture);
	AO = mix(1.0,maps.r,.53);
	SPECULAR = mix(.30,.56,moisture);
	ALBEDO = tone * (.56+scan*.62) * mix(.89,1.09,broad) * mix(1.0,.66,moisture);
	NORMAL = normalize(mat3(VIEW_MATRIX) * detail_basis(tiled,face,micro));
	if (material_kind == 6 || horizontal && material_kind == 0) {
		float puddle = smoothstep(.52,.69,broad*0.78+maps.r*.29) * smoothstep(.32,.95,wetness);
		ROUGHNESS = mix(ROUGHNESS,.17,puddle*.84);
		SPECULAR = mix(SPECULAR,.69,puddle);
		NORMAL = normalize(mat3(VIEW_MATRIX)*detail_basis(tiled,face,micro*(1.0-.69*puddle)));
	}
	if (material_kind == 0 && !horizontal) {
		float streetlight = night * exp(-max(world.y,0.0)*.026);
		EMISSION = tone * vec3(.41,.19,.068) * streetlight * .20;
	}
	if (material_kind == 2 && modeled_glazing) {
		// Authored mullions live in the mesh. Projecting another grid with
		// interpolated normals on a curved skin produces stripes and moire.
		vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
		float facing = clamp(abs(dot(face,eye)),0.,1.);
		float fresnel = pow(1.-facing,5.);
		float exposure = noise(world.xz*.071+world.y*.075);
		float cleaned = smoothstep(.22,.83,exposure);
		ALBEDO = mix(tone*.68,tone*.92+city_sky_tint*.10,fresnel) * mix(.88,1.08,cleaned);
		NORMAL = normalize(mat3(VIEW_MATRIX)*face);
		ROUGHNESS = clamp(rough + .066*cleaned - .06*wetness,.13,.50);
		METALLIC = .0;
		SPECULAR = .48+.12*fresnel;
		CLEARCOAT = .39+.31*fresnel;
		CLEARCOAT_ROUGHNESS = ROUGHNESS*.68;
		AO = .96;
		float floor_band = smoothstep(.10,.25,fract(world.y/story_height));
		EMISSION = mix(vec3(.15,.09,.038),vec3(.06,.11,.16),exposure)
			* smoothstep(.66,.83,exposure) * floor_band * night * (1.-fresnel*.7);
	} else if (material_kind == 2) {
		vec2 grid = plane / vec2(panel_width,story_height);
		vec2 cell = floor(grid);
		vec2 f = fract(grid);
		float random = hash(cell+vec2(pane_seed));
		float border = min(min(f.x,1.0-f.x),min(f.y,1.0-f.y));
		float edge = .013 + max(fwidth(grid.x),fwidth(grid.y))*.55;
		float visible = 1.0-smoothstep(180.0,480.0,distance_to_eye);
		float stable = 1.0-smoothstep(.06,.34,max(fwidth(grid.x),fwidth(grid.y)));
		float frame = (1.0-smoothstep(.015,.039+edge,border))*visible;
		vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
		float facing = clamp(abs(dot(face,eye)),0.0,1.0);
		float fresnel = pow(1.0-facing,5.0);
		vec3 lateral = normalize(vec3(face.z,0,-face.x)+vec3(.000001));
		vec2 parallax = vec2(dot(eye,lateral),eye.y)*room_depth/max(facing,.18);
		vec2 room = clamp(f+parallax,vec2(.008),vec2(.992));
		float interior = smoothstep(.18,.29,room.x)*smoothstep(.07,.19,room.y)
			*(1.0-smoothstep(.81,.96,room.x))*(1.0-smoothstep(.78,.96,room.y));
		float mullion = 1.0-smoothstep(.034,.073,abs(room.x - .53));
		float soiling = (.40+maps.g*.60)*(.74+.26*streaks);
		vec3 interior_tone = vec3(.036,.048,.061) * (0.67+interior*.86);
		vec3 glass = mix(interior_tone+tone*.59,tone+city_sky_tint*.22,fresnel*.66+random*.28);
		ALBEDO = mix(glass*mix(.82,1.09,random),vec3(.105,.124,.13),frame*.91);
		ROUGHNESS = mix(clamp(rough+random*glass_variation+soiling*.052-moisture*.109,.10,.53),.59,frame);
		METALLIC = mix(.0,.61,frame);
		SPECULAR = mix(.53,.30,frame);
		CLEARCOAT = (1.0-frame)*(.57+.33*fresnel);
		CLEARCOAT_ROUGHNESS = ROUGHNESS*.64;
		AO = mix(.83,1.0,interior);
		vec2 sheen = micro * .06 + vec2(streaks-.5,broad-.5)*(.018+moisture*.068);
		NORMAL = normalize(mat3(VIEW_MATRIX)*detail_basis(tiled,face,sheen));
		EMISSION = mix(vec3(.56,.29,.091),vec3(.24,.38,.57),random)
			* step(.79,random) * night * visible * stable * (1.0-frame) * (1.0-fresnel*.66)
			* (.23+.77*interior) * (1.0-mullion*.42);
		EMISSION += texture(city_night_atlas,(grid+vec2(pane_seed*2.3,pane_seed*.73))/32.0).rgb
			* night * (1.0-visible*stable) * .67;
	}
	if (material_kind >= 3 && material_kind <= 5) {
		float pulse = material_kind == 4 ? (.72+.28*sin(TIME*.73 + world.y*.026)) : 1.0;
		EMISSION = tone * night * pulse * (material_kind == 4 ? .72 : .91)*clamp(pudong_lighting,.14,1.4);
		ALBEDO = mix(tone*.27,tone,night);
	}
	if (bund_wash > .0 && bund_lighting > .0) {
		float facade = smoothstep(.0,.68,face.x);
		float height_band = exp(-world.y*.020)*(.54+.46*pow(abs(sin(world.z*.165)),4.0));
		float far_fill = mix(.13,.31,smoothstep(95.0,460.0,distance_to_eye));
		float wash = (facade*height_band*far_fill + float(clock_face)*.67) * bund_lighting * bund_wash;
		EMISSION += ALBEDO*vec3(1.0,.37,.08)*wash;
	}
	if (diagnostic_plain) {
		ALBEDO = tone;
		NORMAL = normalize(mat3(VIEW_MATRIX)*face);
		ROUGHNESS = .82;
		METALLIC = .0;
		AO = 1.0;
		CLEARCOAT = .0;
		EMISSION = vec3(0.0);
	}
	if (!diagnostic_plain && snow_amount > .003 && material_kind != 2 && (material_kind<3 || material_kind>5) && face.y>.48) {
		float layer = ground_snow(world.xz,face.y,.08);
		ALBEDO = mix(ALBEDO,texture(snow_color,world.xz/2.9).rgb*.90,layer);
		ROUGHNESS = mix(ROUGHNESS,texture(snow_arm,world.xz/2.9).g,layer);
		METALLIC *= 1.0-layer;
	}

}
