shader_type canvas_item;

// Warna semula kulit dan rambut kepala cut-out tanpa mengubah geometri.
// Mod 0 (auto): warna asal PNG menentukan kawasan kulit/rambut (kepala satu
// gambar lama). Mod 1 (kulit) dan 2 (rambut): lapisan grayscale berlapis
// ditint terus dengan warna pilihan pemain.
uniform int mod_lapisan : hint_range(0, 2) = 0;
uniform vec4 warna_kulit : source_color = vec4(0.97, 0.84, 0.72, 1.0);
uniform vec4 warna_rambut : source_color = vec4(0.24, 0.52, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float r = c.r;
	float g = c.g;
	float b = c.b;
	bool kulit = false;
	bool rambut = false;
	if (mod_lapisan == 1) {
		kulit = true;
	} else if (mod_lapisan == 2) {
		rambut = true;
	} else {
		kulit = (r > g + 0.035) && (g > b + 0.015) && ((r - b) > 0.10);
		bool rambut_biru = (b - r) > 0.13;
		bool rambut_pink = ((r - g) > 0.13) && ((b - g) > 0.015);
		rambut = rambut_biru || rambut_pink;
	}
	if (kulit || rambut) {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 sasaran = kulit ? warna_kulit.rgb : warna_rambut.rgb;
		bool lapisan_rambut = rambut && mod_lapisan == 2;
		float asas = kulit ? 0.82 : (lapisan_rambut ? 0.58 : 0.50);
		float skala = lapisan_rambut
			? clamp(lum / asas, 0.38, 1.12)
			: clamp(lum / asas, 0.45, 1.35);
		vec3 w = sasaran * skala;
		float sorot = lapisan_rambut
			? smoothstep(0.72, 0.97, lum) * 0.10
			: smoothstep(0.68, 0.95, lum) * (kulit ? 0.06 : 0.18);
		w = mix(w, vec3(1.0), sorot);
		c.rgb = clamp(w, vec3(0.0), vec3(1.0));
	}
	COLOR = c;
}
