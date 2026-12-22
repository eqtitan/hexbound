shader_type spatial;
render_mode cull_disabled;
// Embroidered or tattooed runes that breathe with light.
uniform sampler2D rune_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(1.0, 0.24, 0.95);
uniform vec3 base : source_color = vec3(0.03, 0.01, 0.05);
uniform float energy = 2.2;
uniform vec3 drag = vec3(0.0);
uniform bool cutout = false;
uniform float wind = 1.0;
uniform vec2 repeat = vec2(1.0);
void vertex() {
	float f = COLOR.a * COLOR.a * (cutout ? 0.0 : 1.0);
	float w = sin(TIME * 1.9 + VERTEX.y * 4.0 + VERTEX.x * 5.0) * 0.6 + sin(TIME * 3.3 + VERTEX.x * 9.0 - VERTEX.y * 3.0) * 0.4;
	float flap = length(drag) * sin(TIME * 9.0 + VERTEX.y * 7.0 + VERTEX.x * 6.0) * 0.10;
	VERTEX += (drag + vec3(w * 0.35, 0.0, w) * 0.055 * wind + vec3(flap * 0.4, flap, flap)) * f;
}
void fragment() {
	float r = texture(rune_tex, vec2(UV.x * 0.25, UV.y) * repeat).r;
	float pulse = 0.65 + 0.35 * sin(TIME * 2.2 - UV.x * 1.3);
	ALBEDO = base;
	METALLIC = 0.0;
	ROUGHNESS = 0.6;
	EMISSION = color * r * energy * pulse;
	if (cutout) { ALPHA = r; ALPHA_SCISSOR_THRESHOLD = 0.35; }
}
