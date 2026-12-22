shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Curtain of warding light between areas. `open` burns it away from the bottom up.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D rune_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(1.0, 0.24, 0.95, 1.0);
uniform float open = 0.0;
void fragment() {
	float up = 1.0 - UV.y;
	float n = texture(noise_tex, vec2(UV.x * 1.6 + TIME * 0.02, up * 0.5 - TIME * 0.10)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 5.0 - TIME * 0.03, up * 0.35 - TIME * 0.28)).g;
	float veil = smoothstep(0.35, 0.8, n * 0.55 + n2 * 0.45) * (0.35 + 0.65 * pow(1.0 - up, 1.5));
	float line = smoothstep(0.035, 0.0, abs(n - 0.5)) * 0.5;
	float top = smoothstep(1.0, 0.7, up);
	float edge = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
	float band = up > 0.36 && up < 0.52 ? texture(rune_tex, vec2(UV.x * 2.0 + TIME * 0.015, (0.52 - up) / 0.16)).r : 0.0;
	float gone = smoothstep(open * 1.4 - 0.3, open * 1.4, up + n * 0.25) ;
	float a = (veil * 0.8 + line + band * 1.3) * top * edge * (open > 0.0 ? gone : 1.0);
	ALBEDO = mix(color.rgb, vec3(1.0), band * 0.35) * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
