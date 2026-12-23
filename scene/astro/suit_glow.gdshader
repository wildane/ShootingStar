shader_type canvas_item;
render_mode blend_add, unshaded;

// ==========================================
// GLOW DAN WARNA SUIT ANGKASA
// ==========================================
// Sprite ini menyalin tekstur sprite pemain yang sedang kelihatan. Bahagian
// luar siluet bercahaya dan bahagian dalam diberi warna suit supaya pemain
// yang memakai Space Suit jelas kelihatan dalam permainan.

uniform vec4 warna_suit : source_color = vec4(1.0, 0.80, 0.30, 1.0);
uniform float lebar_glow : hint_range(0.0, 400.0) = 60.0;
uniform float keamatan : hint_range(0.0, 4.0) = 1.0;

float tegas(float alfa) {
	return step(0.35, alfa);
}

void fragment() {
	float asal = tegas(texture(TEXTURE, UV).a);
	float jumlah = 0.0;
	vec2 px = TEXTURE_PIXEL_SIZE * lebar_glow;
	for (int i = 0; i < 8; i++) {
		float sudut = float(i) * 0.785398;
		vec2 arah = vec2(cos(sudut), sin(sudut));
		vec2 u1 = UV + arah * px * 0.35;
		vec2 u2 = UV + arah * px * 0.65;
		vec2 u3 = UV + arah * px;
		if (u1.x >= 0.0 && u1.x <= 1.0 && u1.y >= 0.0 && u1.y <= 1.0) {
			jumlah += tegas(texture(TEXTURE, u1).a) * 0.5;
		}
		if (u2.x >= 0.0 && u2.x <= 1.0 && u2.y >= 0.0 && u2.y <= 1.0) {
			jumlah += tegas(texture(TEXTURE, u2).a) * 0.3;
		}
		if (u3.x >= 0.0 && u3.x <= 1.0 && u3.y >= 0.0 && u3.y <= 1.0) {
			jumlah += tegas(texture(TEXTURE, u3).a) * 0.2;
		}
	}
	float luar = clamp(jumlah / 8.0 - asal, 0.0, 1.0);
	float dalam = asal * 0.22;
	COLOR = vec4(warna_suit.rgb, (luar + dalam) * warna_suit.a * keamatan);
}
