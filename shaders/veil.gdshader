shader_type canvas_item;
// Behind menus: the game world seen through dark violet glass.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.055, 0.02, 0.13, 1.0);
uniform float dim = 0.62;
uniform float blur = 2.6;
void fragment() {
	vec3 c = vec3(0.0);
	vec2 px = SCREEN_PIXEL_SIZE * exp2(blur) * 0.7;
	c += textureLod(screen, SCREEN_UV + px * vec2(1.0, 0.4), blur).rgb;
	c += textureLod(screen, SCREEN_UV + px * vec2(-0.4, 1.0), blur).rgb;
	c += textureLod(screen, SCREEN_UV + px * vec2(-1.0, -0.4), blur).rgb;
	c += textureLod(screen, SCREEN_UV + px * vec2(0.4, -1.0), blur).rgb;
	float edge = smoothstep(0.35, 0.95, length((SCREEN_UV - 0.5) * vec2(1.25, 1.1)));
	COLOR = vec4(mix(c * 0.25, tint.rgb, clamp(dim + edge * 0.25, 0.0, 1.0)), COLOR.a);
}
