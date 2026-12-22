shader_type spatial;
render_mode cull_disabled;
// Printed or knitted cloth, such as a shawl or a scarf. Vertex alpha says how freely a point swings.
uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sheen : source_color = vec3(0.9, 0.5, 0.2);
uniform vec2 uv_scale = vec2(1.0);
void vertex() {
	float f = COLOR.a * COLOR.a;
	float w = sin(TIME * 1.9 + VERTEX.y * 4.0 + VERTEX.x * 5.0) * 0.6 + sin(TIME * 3.3 + VERTEX.x * 9.0 - VERTEX.y * 3.0) * 0.4;
	VERTEX += vec3(w * 0.35, 0.0, w) * 0.05 * f;
	UV *= uv_scale;
}
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = texture(pattern, UV).rgb + sheen * fres * 0.25;
	NORMAL_MAP = texture(normal_tex, UV * 2.0).rgb;
	NORMAL_MAP_DEPTH = 0.4;
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
	EMISSION = sheen * fres * 0.12;
}
