shader_type sky;
uniform vec3 top : source_color = vec3(0.02, 0.01, 0.06);
uniform vec3 horizon : source_color = vec3(0.3, 0.08, 0.42);
uniform vec3 moon_color : source_color = vec3(1.0, 0.75, 0.95);
uniform vec3 cloud_color : source_color = vec3(0.5, 0.2, 0.65);
uniform vec3 moon_dir = vec3(-0.35, 0.38, -0.85);
uniform float moon_size = 0.085;
uniform float cloudiness = 0.8;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(h, 0.42));
	c *= d.y < 0.0 ? exp(d.y * 5.0) : 1.0;
	vec3 md = normalize(moon_dir); float ang = acos(clamp(dot(d, md), -1.0, 1.0));
	vec2 suv = vec2(atan(d.x, -d.z), d.y) * vec2(60.0, 70.0); vec2 cell = floor(suv); float r = hash(cell);
	float star = smoothstep(0.965, 1.0, r) * smoothstep(0.22, 0.0, length(fract(suv) - 0.5 - 0.25 * (vec2(hash(cell + 3.0), hash(cell + 7.0)) - 0.5)));
	c += star * smoothstep(0.05, 0.4, d.y) * 1.6;
	vec2 cuv = d.xz / (h + 0.22) * 0.16;
	float neb = texture(noise_tex, cuv * 0.6 + 0.2).g;
	c += cloud_color * pow(neb, 3.0) * 0.22 * smoothstep(0.05, 0.5, d.y);
	float glow = exp(-ang * 5.5) * 0.55 + exp(-ang * 17.0) * 0.9;
	float edge = smoothstep(moon_size, moon_size * 0.975, ang);
	if (edge > 0.0) {
		vec3 rt = normalize(cross(vec3(0.0, 1.0, 0.0), md)); vec3 up = cross(md, rt); vec2 q = vec2(dot(d, rt), dot(d, up)) / sin(moon_size);
		float z = sqrt(max(0.0, 1.0 - dot(q, q)));
		float cr = texture(noise_tex, q * 0.28 + 0.4).r * 0.65 + texture(noise_tex, q * 0.9).g * 0.35;
		c = mix(c, moon_color * (0.55 + 1.25 * smoothstep(0.25, 0.75, cr)) * (0.45 + 0.55 * z) * 0.8, edge);
	}
	c += moon_color * glow * 0.6 * (1.0 - edge);
	float cl = texture(noise_tex, cuv).r * 0.6 + texture(noise_tex, cuv * 2.7 + vec2(0.0, 0.2)).g * 0.4;
	float cv = smoothstep(0.50, 0.78, cl) * cloudiness * smoothstep(0.0, 0.18, d.y);
	c = mix(c, mix(top * 1.4, cloud_color * 0.55, 0.45) + moon_color * exp(-ang * 4.0) * 1.1 * (1.0 - cv * 0.6), cv * 0.88);
	COLOR = c;
}
