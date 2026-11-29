global uniform float snow_amount;
global uniform sampler2D snow_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D snow_arm : filter_linear_mipmap, repeat_enable;
global uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;

float ground_snow(vec2 at, float facing, float clearance) {
	float breakup = .50+.24*sin(dot(at,vec2(.67,.42)))+.13*cos(dot(at,vec2(1.13,-.83)))+
		.11*sin(at.x*2.57+sin(at.y*1.78));
	float holding = smoothstep(.53,.93,facing);
	return holding*smoothstep(breakup-clearance-.15,breakup-clearance+.18,snow_amount)*
		smoothstep(.001,.11,snow_amount);
}
