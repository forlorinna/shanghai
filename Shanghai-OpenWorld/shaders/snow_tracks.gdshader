shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float snow_amount;
void fragment() {
	vec2 p = abs(UV-.5);
	float tread = smoothstep(.22,.38,abs(fract(UV.y*8.0+UV.x*.40)-.5));
	float tire = (1.0-smoothstep(.36,.49,p.x))*(1.0-smoothstep(.35,.49,p.y))*(.69+.31*tread);
	float sole = 1.0-smoothstep(.66,.98,length((UV-.5)*vec2(2.8,2.3)));
	ALBEDO = vec3(.18,.21,.24);
	ROUGHNESS = .94;
	ALPHA = mix(tire,sole,step(.5,COLOR.g))*COLOR.a*smoothstep(.06,.26,snow_amount);
}
