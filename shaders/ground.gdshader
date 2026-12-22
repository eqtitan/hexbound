shader_type spatial;
// Forest floor: leaf litter, moss and worn stone blended by noise, with wet patches that catch the moon.
uniform sampler2D a_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D a_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D b_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D b_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D c_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D c_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wet = 1.0;
uniform float brightness = 1.0;
uniform vec3 stone_a = vec3(0.0, 0.0, 0.0); // x, z, radius of a paved circle
uniform vec3 stone_b = vec3(0.0, 0.0, 0.0);
varying vec3 wp;
float paved(vec3 s, float n) { return s.z > 0.0 ? 1.0 - smoothstep(s.z - 1.6, s.z + 0.4, distance(wp.xz, s.xy) + (n - 0.5) * 5.0) : 0.0; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz * 0.36;
	float n = texture(noise_tex, wp.xz * 0.031).r;
	float n2 = texture(noise_tex, wp.xz * 0.19 + 0.37).g;
	float m = smoothstep(0.42, 0.62, n * 0.75 + n2 * 0.25);
	float st = max(paved(stone_a, n2), paved(stone_b, n2));
	float slope = smoothstep(0.25, 0.6, wp.y * 0.25);
	m = max(m, slope * 0.8);
	vec3 col = mix(texture(a_col, uv).rgb, texture(b_col, uv * 0.8).rgb, m);
	vec3 nr = mix(texture(a_nrm, uv).rgb, texture(b_nrm, uv * 0.8).rgb, m);
	vec2 uc = wp.xz * 0.25;
	col = mix(col, texture(c_col, uc).rgb * 0.9, st);
	nr = mix(nr, texture(c_nrm, uc).rgb, st);
	float puddle = wet * smoothstep(0.60, 0.74, texture(noise_tex, wp.xz * 0.055 + 0.6).b) * (1.0 - slope);
	ALBEDO = col * tint * brightness * (0.65 + 0.7 * n) * (1.0 - 0.45 * slope) * mix(1.0, 0.35, puddle);
	NORMAL_MAP = mix(nr, vec3(0.5, 0.5, 1.0), puddle * 0.92);
	NORMAL_MAP_DEPTH = mix(1.3, 0.5, slope);
	ROUGHNESS = mix(0.92 - 0.14 * wet * n2, 0.17, puddle);
	SPECULAR = mix(0.2, 0.7, puddle);
}
