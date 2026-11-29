shader_type spatial;
render_mode cull_disabled;
global uniform float night;
global uniform float bund_lighting;
global uniform float pudong_lighting;
global uniform bool diagnostic_plain;
global uniform vec3 city_sky_tint;
global uniform float wetness;
varying vec3 river_point;
void vertex() {
	river_point = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD-river_point);
	float grazing = pow(1.0-clamp(eye.y,0.0,1.0), 4.0);
	float low_frequency = sin(dot(river_point.xz,vec2(.008,.012)) + TIME*.20);
	vec3 silt = mix(vec3(.125,.162,.127),vec3(.024,.034,.042),night);
	ALBEDO = mix(silt,silt*.77+city_sky_tint*.28,grazing)*(.97+low_frequency*.03);
	SPECULAR = .52;
	ROUGHNESS = .32 + wetness*.14;
	METALLIC = 0.0;
	vec2 position = river_point.xz;
	float shear = sin(dot(position,vec2(.018,.015))+TIME*.17);
	float eddy = sin(dot(position,vec2(-.031,.021))+TIME*.26+shear);
	vec2 warped = position+vec2(eddy,shear)*21.0;
	vec2 broad_waves = vec2(sin(dot(warped,vec2(.033,.018))+TIME*.38),
		cos(dot(warped,vec2(-.024,.038))+TIME*.46));
	broad_waves *= .67 + eddy*.28;
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(vec3(broad_waves.x*.014,1.0,broad_waves.y*.012)));
	ROUGHNESS += .018*shear;
	ALBEDO *= .99+eddy*.024;
	float along = exp(-pow((position.y+405.0)/450.0,2.0));
	float west = exp(-abs(position.x+1150.0)*.0038);
	float east = exp(-abs(position.x+525.0)*.0043);
	EMISSION = vec3(.118,.047,.013)*along*(west*bund_lighting+east*pudong_lighting*.55)*(.44+grazing*.56)*(.68+.32*eddy);
	if (diagnostic_plain) {
		ALBEDO = vec3(.13,.17,.13);
		NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0));
		ROUGHNESS = .72;
		EMISSION = vec3(0.0);
	}
}
