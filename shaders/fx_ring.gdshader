shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Magic circle drawn on the ground.
uniform sampler2D tex : repeat_disable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(1.0, 0.24, 0.95, 1.0);
uniform float energy = 2.0;
uniform float reveal = 1.0;
void fragment() {
	vec2 q = UV - 0.5; float r = length(q) * 2.0;
	float t = texture(tex, UV).r;
	float e = smoothstep(reveal + 0.02, reveal - 0.05, r);
	float front = smoothstep(0.12, 0.0, abs(r - reveal)) * step(reveal, 0.999);
	ALBEDO = color.rgb * energy * (t * e + front * 0.6 * step(r, 1.0));
	ALPHA = color.a * clamp(t * e + front * step(r, 1.0), 0.0, 1.0);
}
