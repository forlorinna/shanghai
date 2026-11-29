shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,shadows_disabled;
global uniform float pudong_lighting;
uniform vec4 panel = vec4(-87.0,37.0,57.0,137.0);
uniform vec3 cool : source_color = vec3(.032,.085,.425);
uniform vec3 warm : source_color = vec3(.74,.31,.049);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	if (pudong_lighting < .005) { discard; }
	float y = (world.y-panel.y)/panel.w;
	float x = (world.z-panel.x)/panel.z;
	float tide = .5+.5*sin(y*20.0 - x*4.5 + TIME*.78 + 1.25*sin(x*4.0-TIME*.24));
	float glint = exp(-pow((fract(y+TIME*.068-.25*x)-.50)*10.0,2.0));
	float fade = smoothstep(.0,.09,y)*(1.0-smoothstep(.97,1.0,y));
	ALBEDO = mix(cool,warm,tide*.72+glint*.23)*pudong_lighting;
	ALPHA = clamp((.19+glint*.58)*pudong_lighting*fade,0.0,.85);
}
