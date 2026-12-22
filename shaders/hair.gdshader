shader_type spatial;
render_mode cull_disabled;
uniform sampler2D strands : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 drag = vec3(0.0);
uniform float tip_glow = 0.35;
void vertex() {
	float f = UV.y * UV.y; // roots sit still, tips swing
	float w = sin(TIME * 2.3 + VERTEX.y * 6.0 + VERTEX.x * 8.0);
	VERTEX += (drag * 0.35 + vec3(w * 0.6, 0.0, w) * 0.018) * f;
}
void fragment() {
	vec4 s = texture(strands, UV);
	vec3 n = normalize(NORMAL);
	ALBEDO = COLOR.rgb * tint * (0.35 + 1.5 * s.r);
	ALPHA = s.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.36 + 0.3 * (1.0 - s.r);
	SPECULAR = 0.55;
	// The dyed tips keep a little of their own light.
	EMISSION = COLOR.rgb * tint * smoothstep(0.55, 1.0, UV.y) * tip_glow * s.r;
}
