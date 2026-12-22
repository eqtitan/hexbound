shader_type spatial;
uniform vec3 color : source_color = vec3(0.24, 0.88, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float energy = 1.0;
varying vec3 mp;
void vertex() { mp = VERTEX; }
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float n = texture(noise_tex, mp.xy * 0.9 + mp.z).r;
	ALBEDO = color * 0.25; ROUGHNESS = 0.12; SPECULAR = 0.8;
	EMISSION = color * energy * (0.18 + 1.1 * f + 0.9 * smoothstep(0.55, 0.8, n));
}
