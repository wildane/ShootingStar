shader_type canvas_item;

// ==========================================
// TOPENG SUMBER ASTRONOUT
// ==========================================
// Memotong piksel sprite asal yang diliputi lapisan peralatan (ganti_sumber)
// yang sedang dipakai. Bahagian yang tiada peralatan kekal daripada sprite
// asal. Transform setiap lapisan (dari ruang sprite asal ke UV tekstur
// lapisan) dihantar oleh PengurusVisualPeralatan.gd.
// Visual sahaja: tidak ubah logik gerak, lombong atau harvest.

uniform vec2 arah_flip = vec2(1.0, 1.0);
uniform int bilangan_topeng = 0;
uniform sampler2D topeng0 : filter_linear, repeat_disable;
uniform sampler2D topeng1 : filter_linear, repeat_disable;
uniform sampler2D topeng2 : filter_linear, repeat_disable;
uniform sampler2D topeng3 : filter_linear, repeat_disable;
uniform sampler2D topeng4 : filter_linear, repeat_disable;
uniform sampler2D topeng5 : filter_linear, repeat_disable;
uniform sampler2D topeng6 : filter_linear, repeat_disable;
uniform sampler2D topeng7 : filter_linear, repeat_disable;
uniform vec2 saiz_topeng[8];
uniform vec4 baris1[8];
uniform vec4 baris2[8];

float alfa_topeng(int i, vec2 uv) {
	if (i == 0) {
		return texture(topeng0, uv).a;
	}
	if (i == 1) {
		return texture(topeng1, uv).a;
	}
	if (i == 2) {
		return texture(topeng2, uv).a;
	}
	if (i == 3) {
		return texture(topeng3, uv).a;
	}
	if (i == 4) {
		return texture(topeng4, uv).a;
	}
	if (i == 5) {
		return texture(topeng5, uv).a;
	}
	if (i == 6) {
		return texture(topeng6, uv).a;
	}
	return texture(topeng7, uv).a;
}

bool diliputi(vec2 q, int i) {
	vec4 r1 = baris1[i];
	vec4 r2 = baris2[i];
	vec2 u = vec2(r1.x * q.x + r1.y * q.y + r1.z,
			r2.x * q.x + r2.y * q.y + r2.z);
	vec2 saiz = saiz_topeng[i];
	if (u.x < 0.0 || u.y < 0.0 || u.x >= saiz.x || u.y >= saiz.y) {
		return false;
	}
	return alfa_topeng(i, u / saiz) > 0.02;
}

void fragment() {
	vec2 q = VERTEX * arah_flip;
	for (int i = 0; i < 8; i++) {
		if (i >= bilangan_topeng) {
			break;
		}
		if (diliputi(q, i)) {
			discard;
		}
	}
	COLOR = texture(TEXTURE, UV) * COLOR;
}
