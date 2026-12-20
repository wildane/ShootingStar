shader_type canvas_item;
uniform vec4 glow_color : source_color = vec4(0.2, 0.7, 1.0, 0.9);
uniform float glow_size : hint_range(0.0, 8.0) = 4.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a;
	float outline = 0.0;
	vec2 tex_size = vec2(textureSize(TEXTURE, 0));
	int r = int(ceil(glow_size));
	for (int x = -r; x <= r; x++) {
		for (int y = -r; y <= r; y++) {
			if (x == 0 && y == 0) continue;
			vec2 off = vec2(float(x), float(y)) * glow_size / tex_size;
			outline = max(outline, texture(TEXTURE, UV + off).a);
		}
	}
	outline *= (1.0 - a);
	COLOR = glow_color;
	COLOR.a = outline * glow_color.a;
}
