shader_type spatial;
// Scanned rock with veins of light running through it.
uniform sampler2D col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 vein : source_color = vec3(0.24, 0.88, 1.0);
uniform float power = 1.6;
varying vec3 mp;
void vertex() { mp = VERTEX; }
void fragment() {
	ALBEDO = texture(col, UV).rgb * tint;
	NORMAL_MAP = texture(nrm, UV).rgb; NORMAL_MAP_DEPTH = 1.3; ROUGHNESS = 0.88;
	float n = texture(noise_tex, UV * 1.6).r; float k = smoothstep(0.022, 0.0, abs(n - 0.5)) * smoothstep(0.45, 0.65, texture(noise_tex, UV * 0.7 + 0.3).g);
	EMISSION = vein * k * power * (0.75 + 0.25 * sin(TIME * 2.5 + n * 20.0));
}
