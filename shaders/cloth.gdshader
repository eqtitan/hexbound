shader_type spatial;
// Capes, coats and robes: woven cloth with a velvet edge glow. Vertex alpha says how freely a point swings.
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.1, 0.03, 0.18);
uniform vec3 sheen : source_color = vec3(0.6, 0.2, 0.9);
uniform vec3 drag = vec3(0.0);
uniform float wind = 1.0;
uniform float uv_scale = 1.0;
varying float free_amount;
void vertex() {
	float f = COLOR.a * COLOR.a;
	free_amount = COLOR.a;
	float w = sin(TIME * 1.9 + VERTEX.y * 4.0 + VERTEX.x * 5.0) * 0.6 + sin(TIME * 3.3 + VERTEX.x * 9.0 - VERTEX.y * 3.0) * 0.4;
	float flap = length(drag) * sin(TIME * 9.0 + VERTEX.y * 7.0 + VERTEX.x * 6.0) * 0.10;
	VERTEX += (drag + vec3(w * 0.35, 0.0, w) * 0.055 * wind + vec3(flap * 0.4, flap, flap)) * f;
	UV *= uv_scale;
}
void fragment() {
	vec3 a = texture(albedo_tex, UV * 3.0).rgb;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint * a * 1.6 + sheen * fres * 0.5;
	NORMAL_MAP = texture(normal_tex, UV * 3.0).rgb;
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = 0.78;
	SPECULAR = 0.35;
	EMISSION = sheen * (fres * 0.35 + 0.012);
}
