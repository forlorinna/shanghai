shader_type spatial;
render_mode cull_disabled;
global uniform float night;
global uniform float bund_lighting;
global uniform float pudong_lighting;
global uniform bool diagnostic_plain;
global uniform float wetness;
global uniform float water_detail;
global uniform vec3 city_sky_tint;
global uniform sampler2D river_reflection : filter_linear, repeat_disable;
global uniform bool river_reflect_on;
global uniform vec3 river_eye;
global uniform vec3 river_right;
global uniform vec3 river_up;
global uniform vec3 river_back;
global uniform vec2 river_projection;
varying vec3 world;
varying float bank_distance;

float hash(vec2 p) {
	p = fract(p * vec2(.1031,.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x+p.y)*p.x);
}
vec2 component(vec2 p, vec2 direction, float frequency, float speed) {
	float crest = dot(p, direction) * frequency + TIME * speed;
	return direction * cos(crest);
}
float reflection_ray(vec2 v, vec2 light, float spread, vec2 cam) {
	vec2 ray = light - cam;
	float t = dot(world.xz - cam, ray) / max(1.0, dot(ray,ray));
	// Avoid an overflowing exponential outside the segment and a NaN from infinity times zero.
	if (t <= .015 || t >= 1.04) { return 0.0; }
	float cross_axis = length((cam + ray*t) - world.xz);
	return exp(-cross_axis/(spread + t*19.0)) * smoothstep(.015,.15,t) * (1.0-smoothstep(.74,1.04,t))
		* (.28 + .72*pow(abs(v.x), 1.6));
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bank_distance = UV.x;
}
void fragment() {
	float dist = distance(world, CAMERA_POSITION_WORLD);
	float near_level = 1.0 - smoothstep(22.0, 280.0, dist);
	vec2 p = world.xz;
	// The local wind field changes crest spacing as it moves down the channel.
	vec2 advected = p - vec2(.17,.46)*TIME;
	float shear = sin(dot(p,vec2(.019,.027)) + TIME*.14);
	float eddy = sin(dot(p,vec2(-.033,.018)) + TIME*.21 + shear);
	vec2 deformed = advected + vec2(eddy,shear)*5.6;
	vec2 waves = component(deformed, vec2(.91,.39), .21, 1.14) * (.020+.010*shear);
	waves += component(deformed*.90, vec2(-.31,.95), .47, 1.72) * (.019+.008*eddy);
	waves += component(deformed, vec2(.53,-.84), 1.38, 2.3) * (.045*near_level);
	float detail_cutoff = 1.0-smoothstep(.08,.84,length(fwidth(p)));
	waves += component(deformed, vec2(-.87,-.49), 3.84, 3.75) * near_level * .036 * water_detail * detail_cutoff;
	float shore = exp(-bank_distance / 8.5) * (1.0-smoothstep(200.0,650.0,dist));
	waves += component(p, vec2(.80,.60), 1.81, 1.8) * shore*.035;
	if (wetness > .12 && near_level > .05) {
		vec2 field = p * 1.66;
		vec2 local = fract(field) - .5;
		float seed = hash(floor(field));
		float birth = fract(TIME * (1.8 + seed*.7) + seed);
		float radius = length(local);
		float ring = exp(-abs(radius - birth * .60) * 53.0);
		waves += normalize(local + vec2(.002)) * ring * (1.0-birth) * wetness * near_level * .115;
	}
	waves *= 1.0-smoothstep(140.0,900.0,dist)*.92;
	vec3 wave_normal = normalize(vec3(waves.x, 1.0, waves.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wave_normal);
	float grazing = pow(1.0 - clamp(dot(normalize(CAMERA_POSITION_WORLD-world),wave_normal),0.0,1.0), 4.2);
	float current = sin(dot(p,vec2(.0048,-.0071))+.85*shear+TIME*.027)*.5+.5;
	vec3 brown_green = mix(vec3(.094,.126,.104),vec3(.154,.173,.120),.16+.64*current);
	vec3 silt = mix(brown_green,vec3(.021,.032,.032),night);
	ALBEDO = mix(silt,silt*.72+city_sky_tint*.26,grazing);
	SPECULAR = .61;
	METALLIC = 0.0;
	ROUGHNESS = .20 + wetness*.12 + (1.0-water_detail*.7)*.14 + .024*eddy;
	vec2 flicker = component(p, vec2(.19,.98), 1.48, 2.28) + waves*2.5;
	vec3 banks = vec3(.72,.30,.10) * reflection_ray(flicker,vec2(-1240,-360),22.0, CAMERA_POSITION_WORLD.xz);
	banks += vec3(.64,.25,.09) * reflection_ray(flicker,vec2(-1270,-552),24.0, CAMERA_POSITION_WORLD.xz);
	banks *= bund_lighting * vec3(1.0,.84,.67);
	vec3 east = vec3(.75,.12,.15) * reflection_ray(flicker,vec2(-265,-661),13.0, CAMERA_POSITION_WORLD.xz);
	east += vec3(.68,.35,.095) * reflection_ray(flicker,vec2(-261,-61),24.0, CAMERA_POSITION_WORLD.xz);
	east += vec3(.14,.43,.68) * reflection_ray(flicker,vec2(312.62,49.97),20.0, CAMERA_POSITION_WORLD.xz);
	east += vec3(.24,.45,.51) * reflection_ray(flicker,vec2(479.77,-64.21),13.0, CAMERA_POSITION_WORLD.xz);
	EMISSION = (banks+east*pudong_lighting)*night*water_detail*(.32+.62*grazing);
	if (river_reflect_on) {
		vec3 from_mirror = world - river_eye;
		float depth = -dot(from_mirror,river_back);
		if (depth > .25) {
			vec2 image = vec2(dot(from_mirror,river_right),-dot(from_mirror,river_up)) / (depth*river_projection)*.5+.5;
			image += vec2(waves.x*.078,waves.y*.18) * (0.52+wetness*.26);
			vec2 edges = min(image,1.0-image);
			float frame = smoothstep(.0,.075,min(edges.x,edges.y));
			vec3 reflect_city = texture(river_reflection,image).rgb;
			float clarity = frame*clamp(.025+grazing*.69,.0,1.0)*water_detail;
			EMISSION = mix(EMISSION,reflect_city*(.40+night*.52),clarity);
			ALBEDO *= 1.0-clarity*.63;
			SPECULAR *= 1.0-clarity*.64;
		}
	}
	EMISSION += vec3(.018,.023,.020) * shore * (0.27 + .22 * sin(bank_distance * 3.4 - TIME * 1.8));
	if (diagnostic_plain) {
		ALBEDO = vec3(.13,.17,.13);
		NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0));
		ROUGHNESS = .72;
		EMISSION = vec3(0.0);
	}
}
