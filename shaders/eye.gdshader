shader_type spatial;
// A living eye: the iris slides with the gaze, sits behind a wet cornea and is shaded by the lids.
uniform sampler2D eye_tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec2 gaze = vec2(0.0);
uniform float energy = 0.22;
void fragment() {
	vec2 uv = UV + gaze;
	vec3 c = texture(eye_tex, clamp(uv, 0.01, 0.99)).rgb;
	float iris = smoothstep(0.21, 0.19, distance(uv, vec2(0.5)));
	float lid = smoothstep(0.02, 0.36, UV.y);
	ALBEDO = c * mix(0.35, 1.0, lid);
	ROUGHNESS = 0.07;
	SPECULAR = 0.7;
	EMISSION = c * iris * energy * lid;
}
