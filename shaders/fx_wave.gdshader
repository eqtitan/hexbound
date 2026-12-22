shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Rolling wall of energy: UV.x runs around, UV.y from top (0) to bottom (1).
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(0.24, 0.88, 1.0, 1.0);
uniform float energy = 1.4;
uniform float speed = 1.0;
void fragment() {
	float v = UV.y * 2.0; // the side of a cylinder only uses the top half of the texture
	float n = texture(noise_tex, vec2(UV.x * 4.0 + TIME * 0.12 * speed, v * 0.7 + TIME * 0.55 * speed)).r * 0.6 + texture(noise_tex, vec2(UV.x * 9.0 - TIME * 0.2, v * 1.5 + TIME * 0.9 * speed)).g * 0.4;
	float a = smoothstep(1.0 - v * 1.05, 1.25 - v * 0.75, n + 0.28) * v + pow(v, 9.0) * 0.8;
	ALBEDO = mix(color.rgb, vec3(1.0), pow(clamp(a, 0.0, 1.0), 4.0) * 0.5) * energy;
	ALPHA = clamp(a, 0.0, 1.0) * color.a * 0.62 * smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.86, v);
}
