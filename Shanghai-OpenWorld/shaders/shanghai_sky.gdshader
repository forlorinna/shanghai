shader_type sky;
uniform sampler2D sky_hdr : filter_linear_mipmap, repeat_enable;
uniform sampler2D night_hdr : filter_linear_mipmap, repeat_enable;
uniform sampler2D capture_hdr : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color = vec3(.29,.54,.78);
uniform vec3 horizon : source_color = vec3(.72,.83,.92);
uniform vec3 dusk_tint : source_color = vec3(1.0,.70,.44);
uniform vec3 sun_vector = vec3(0.0,.86,.50);
uniform float sun_strength = .8;
uniform float coverage = .12;
uniform float daylight = 1.0;

void sky() {
	vec3 dir = EYEDIR;
	float height = max(0.0,dir.y);
	vec3 base = mix(horizon,zenith,pow(height,.66));
	vec3 cloud_hdr = textureLod(sky_hdr,vec2(SKY_COORDS.x+.17,clamp(SKY_COORDS.y,.02,.96)),0.85).rgb;
	float cloud_shape = dot(cloud_hdr,vec3(.2126,.7152,.0722));
	float layer = 1.0-exp(-.36*max(.0,cloud_shape));
	layer = smoothstep(.18,.66,layer);
	float cloud_cover = layer*smoothstep(.03,.30,height);
	cloud_cover = mix(cloud_cover, .46+cloud_cover*.38, smoothstep(.37,.89,coverage));
	vec3 cloud_tint = mix(vec3(.070,.084,.123),vec3(.78,.82,.87),daylight);
	vec3 colored = mix(base,cloud_tint,cloud_cover*.72);
	// Bound the photographic luminance contribution. The simulated sun remains the sole bright disc.
	vec3 captured = textureLod(capture_hdr,vec2(SKY_COORDS.x,clamp(SKY_COORDS.y,.02,.49)),2.6).rgb;
	vec3 diffuse_capture = clamp(captured/(vec3(.85)+captured),vec3(.02),vec3(.78));
	float capture_strength = mix(.10,.28,daylight) * smoothstep(.012,.37,height);
	colored = mix(colored,diffuse_capture,capture_strength);
	vec3 horizontal_sun = normalize(vec3(sun_vector.x,0.0,sun_vector.z) + vec3(0.00001,0,0));
	float sunset_glow = smoothstep(-.13,-.006,sun_vector.y)*(1.0-smoothstep(.025,.32,sun_vector.y));
	float rim = max(0.0,dot(dir,horizontal_sun));
	colored += vec3(.29,.113,.042)*pow(rim,7.0)*exp(-abs(dir.y)*8.0)*sunset_glow*(1.0-coverage*.72);
	vec3 skyline = textureLod(night_hdr,vec2(SKY_COORDS.x-.12,SKY_COORDS.y),2.4).rgb;
	if (AT_CUBEMAP_PASS) {
		colored = mix(colored,clamp(skyline*.83,vec3(0.0),vec3(1.25)),(1.0-daylight)*.44);
	}
	float alignment = max(0.0,dot(sun_vector,dir));
	if (dir.y >= -.014) {
		colored += dusk_tint * sun_strength * (pow(alignment,62.0)*.34+pow(alignment,34400.0)*2.8)
			* (1.0-coverage*.74);
	}
	COLOR = colored;
}
