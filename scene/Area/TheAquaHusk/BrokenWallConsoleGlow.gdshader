shader_type canvas_item;
render_mode blend_add, unshaded;

// Glow cyan Broken Wall Console (top view): menyala hanya bila konsol disuluh.
// Cahaya terpancar mendatar ke kiri/kanan dari celah skrin sepanjang dinding
// (bukan kon ke atas), dengan halo lembut dekat panel.
uniform float keamatan : hint_range(0.0, 1.0) = 0.0;
uniform vec4 warna : source_color = vec4(0.16, 0.90, 1.0, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ax = abs(p.x);
	float ay = abs(p.y);
	// Panel (16x6) dalam segi empat glow 64x18: separuh lebar 0.25, tinggi 0.33.
	float luar = max(ax - 0.20, 0.0);
	// Suar mendatar kiri/kanan dari celah skrin; melebar sedikit bila jauh.
	float suar = exp(-luar * 2.7) * (1.0 - smoothstep(0.80, 1.0, ax));
	float lebar = mix(0.20, 0.50, smoothstep(0.18, 1.0, ax));
	float jalur = exp(-pow(ay / max(lebar, 0.01), 2.0) * 2.1);
	// Halo lembut sekeliling panel, cepat pudar ke atas/bawah.
	float halo = exp(-(luar * luar * 15.0 + pow(max(ay - 0.24, 0.0), 2.0) * 28.0));
	float a = clamp((suar * jalur * 0.95 + halo * 0.46) * keamatan, 0.0, 1.0);
	COLOR = vec4(warna.rgb * 3.6, a);
}
