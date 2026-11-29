shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float night;
global uniform vec3 city_sky_tint;
uniform vec4 bounds = vec4(-1713.28,-1224.43,1618.09,1224.43);
uniform vec2 north_channel = vec2(-670.61,623.69);
uniform vec2 south_channel = vec2(153.95,662.94);
uniform vec2 west_channel = vec2(-1068.70,-999.41);
varying vec2 map_pos;

void vertex() {
	map_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
float span(vec2 limits, float at, float margin) {
	return smoothstep(limits.x-margin,limits.x+margin,at) *
		(1.0-smoothstep(limits.y-margin,limits.y+margin,at));
}
void fragment() {
	vec2 extension = max(max(bounds.xy-map_pos,map_pos-bounds.zw),vec2(0.0));
	float edge = length(extension);
	float blend = smoothstep(1.0,900.0,edge);
	float river = 0.0;
	if (map_pos.y < bounds.y) {
		river = span(north_channel,map_pos.x+extension.y*.26,5.0+extension.y*.18);
	}
	if (map_pos.y > bounds.w) {
		river = max(river,span(south_channel,map_pos.x-extension.y*.31,5.0+extension.y*.18));
	}
	if (map_pos.x < bounds.x) {
		river = max(river,span(west_channel,map_pos.y+extension.x*.15,3.0+extension.x*.21));
	}
	vec3 land = mix(vec3(.21,.23,.19),vec3(.027,.037,.040),night);
	vec3 water = mix(vec3(.117,.154,.147),vec3(.013,.020,.028),night);
	ALBEDO = mix(mix(land,water,river),city_sky_tint*mix(.79,.18,night),blend);
	ALPHA = 1.0-smoothstep(70.0,1600.0,edge);
}
