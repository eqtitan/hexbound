shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.05;
uniform float cut = 0.38;
uniform bool grass = false;
uniform vec3 back : source_color = vec3(0.35, 0.15, 0.5);
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = grass ? (1.0 - UV.y) : clamp(VERTEX.y * 0.12, 0.0, 1.0);
	VERTEX.x += (sin(TIME * 1.4 + w.x * 0.6 + w.z * 0.5) + 0.4 * sin(TIME * 3.7 + w.x * 3.0)) * sway * f;
}
void fragment() {
	vec4 t = texture(leaf, UV);
	ALBEDO = t.rgb * tint * (grass ? mix(2.2, 0.35, UV.y) : 0.4 + 1.7 * COLOR.r);
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = cut;
	// Blades and needles are lit mostly like the soft mass they form, not as flat cards.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, grass ? 1.0 : 0.55));
	ROUGHNESS = 0.75; SPECULAR = 0.25;
	// Moonlight glowing through thin leaves. (BACKLIGHT turns black under directional light in the Mobile renderer.)
	EMISSION = t.rgb * back * 0.35;
}
