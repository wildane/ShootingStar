shader_type canvas_item;

// Warna semula kulit dan rambut kepala cut-out tanpa mengubah geometri.
// Warna asal PNG menentukan kawasan: kulit (kuning kemerahan), rambut biru
// (lelaki) atau rambut pink (perempuan). Garis luar gelap dikekalkan.
uniform vec4 warna_kulit : source_color = vec4(0.97, 0.84, 0.72, 1.0);
uniform vec4 warna_rambut : source_color = vec4(0.24, 0.52, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float r = c.r;
	float g = c.g;
	float b = c.b;
	bool kulit = (r > g + 0.035) && (g > b + 0.015) && ((r - b) > 0.10);
	bool rambut_biru = (b - r) > 0.13;
	bool rambut_pink = ((r - g) > 0.13) && ((b - g) > 0.015);
	if (kulit || rambut_biru || rambut_pink) {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 sasaran = kulit ? warna_kulit.rgb : warna_rambut.rgb;
		float asas = kulit ? 0.82 : 0.50;
		float skala = clamp(lum / asas, 0.45, 1.35);
		vec3 w = sasaran * skala;
		float sorot = smoothstep(0.68, 0.95, lum) * (kulit ? 0.06 : 0.18);
		w = mix(w, vec3(1.0), sorot);
		c.rgb = clamp(w, vec3(0.0), vec3(1.0));
	}
	COLOR = c;
}
