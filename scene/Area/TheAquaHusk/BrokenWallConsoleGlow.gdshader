shader_type canvas_item;
render_mode blend_add, unshaded;

// Glow cyan Broken Wall Console (top view): menyala hanya bila konsol disuluh.
// Panel 16x6 duduk rata pada muka dinding; cahaya hanya keluar sedikit dari
// hujung kiri/kanan skrin (~5 px) dan tepi atas/bawah (~2 px), tanpa halo besar
// supaya konsol tidak nampak terapung.
uniform float keamatan : hint_range(0.0, 1.0) = 0.0;
uniform vec4 warna : source_color = vec4(0.16, 0.90, 1.0, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ax = abs(p.x);
	float ay = abs(p.y);
	// Panel (16x6) dalam segi empat glow 26x10: separuh lebar 8/13 = 0.615,
	// tinggi 3/5 = 0.60. 1 unit p = 13 px mendatar, 5 px menegak.
	float luar_x = max(ax - 0.615, 0.0);
	// Suar nipis dari hujung skrin; pudar cepat dalam lingkungan ~5 px.
	float suar = exp(-luar_x * 8.5) * (1.0 - smoothstep(0.86, 1.0, ax));
	// Jalur nipis setebal panel, melebar sedikit ke hujung.
	float lebar = mix(0.58, 0.86, smoothstep(0.55, 1.0, ax));
	float jalur = exp(-pow(ay / max(lebar, 0.01), 2.0) * 3.4);
	// Sedikit lebihan cahaya tepi sahaja; tiada halo besar di luar panel.
	float halo = exp(-(pow(max(ax - 0.615, 0.0) * 10.0, 2.0)
		+ pow(max(ay - 0.60, 0.0) * 14.0, 2.0)));
	float a = clamp((suar * jalur * 0.9 + halo * 0.12) * keamatan, 0.0, 1.0);
	COLOR = vec4(warna.rgb * 2.2, a);
}
