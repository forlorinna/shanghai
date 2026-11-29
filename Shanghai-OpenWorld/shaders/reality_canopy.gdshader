shader_type spatial;
render_mode cull_disabled;

uniform sampler2D canopy_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D canopy_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D canopy_arm : filter_linear_mipmap;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = dot(root.xz,vec2(.073,.041));
	float strength = clamp(VERTEX.y*.058,0.0,1.0);
	VERTEX.x += sin(TIME*1.7+phase+VERTEX.y*.31)*strength*.18;
	VERTEX.z += sin(TIME*1.26+phase*1.61)*strength*.087;
}

void fragment() {
	vec3 color = texture(canopy_color,UV).rgb;
	vec3 arm = texture(canopy_arm,UV).rgb;
	ALBEDO = color * vec3(.93,.98,.87);
	ROUGHNESS = clamp(arm.g,.62,.96);
	METALLIC = 0.0;
	AO = mix(1.0,arm.r,.30);
	NORMAL_MAP = texture(canopy_normal,UV).xyz;
	NORMAL_MAP_DEPTH = .28;
	BACKLIGHT = ALBEDO*.16;
}
