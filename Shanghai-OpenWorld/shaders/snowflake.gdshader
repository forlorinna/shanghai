shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled;

void vertex() {
	mat4 context = MODELVIEW_MATRIX;
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(scale,0.0,0.0,0.0),vec4(0.0,scale,0.0,0.0),
		vec4(0.0,0.0,scale,0.0),context[3]);
}

void fragment() {
	vec2 polar = UV-.5;
	float range = length(polar);
	float branches = .84+.15*cos(6.0*atan(polar.y,polar.x));
	ALBEDO = vec3(.83,.91,.98);
	ALPHA = (1.0-smoothstep(.14,.47,range/branches))*.74*smoothstep(.15,.8,length(VERTEX));
}
