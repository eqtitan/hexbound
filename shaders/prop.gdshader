shader_type spatial;
// Scanned rock and wood. Moss or snow settles on whatever faces up, so props sit in their region.
uniform sampler2D col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cap_col : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 cap_tint : source_color = vec3(1.0);
uniform float cap = 0.6;
uniform bool triplanar = false;
uniform float tri_scale = 0.4;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec2 uv = UV;
	if (triplanar) {
		vec3 a = abs(wn);
		uv = (a.y > a.x && a.y > a.z ? wp.xz : (a.x > a.z ? wp.zy : wp.xy)) * tri_scale;
	}
	vec3 c = texture(col, uv).rgb * tint;
	vec3 o = texture(orm, uv).rgb;
	vec3 k = texture(cap_col, wp.xz * 0.45).rgb * cap_tint;
	float m = smoothstep(0.62 - 0.35 * cap, 0.95 - 0.35 * cap, wn.y + (c.g - 0.3) * 0.6) * step(0.01, cap);
	ALBEDO = mix(c, k, m);
	NORMAL_MAP = texture(nrm, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	AO = mix(o.r, 1.0, 0.3);
	ROUGHNESS = mix(o.g, 0.85, m);
	SPECULAR = 0.45;
}
