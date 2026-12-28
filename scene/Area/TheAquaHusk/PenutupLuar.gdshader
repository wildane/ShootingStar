shader_type canvas_item;

// Penutup pandangan luar TheAquaHusk untuk pemain tempatan di dalam kawasan:
// legap di luar siluet peta (floor_q80.webp), lutsinar hanya di bahagian dalam
// siluet yang sebenar. Potongan lutsinar di-inset beberapa piksel supaya cincin
// anti-alias/tepi siluet tidak membocorkan latar laut.
uniform sampler2D topeng : source_color, filter_linear, repeat_disable;
uniform vec4 warna_luar : source_color = vec4(0.015, 0.02, 0.035, 1.0);
uniform vec2 asal_tutup = vec2(-1728.0, -2112.0);
uniform vec2 ukuran_tutup = vec2(4010.0, 4640.0);
uniform vec4 kawasan_lokal = vec4(-128.0, -512.0, 810.0, 1440.0);
uniform vec2 saiz_topeng = vec2(810.0, 1440.0);
uniform float inset_px : hint_range(0.0, 16.0) = 3.0;
uniform float ambang : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 titik_lokal = asal_tutup + UV * ukuran_tutup;
	vec2 saiz_kawasan = max(kawasan_lokal.zw, vec2(1.0));
	vec2 uv_topeng = (titik_lokal - kawasan_lokal.xy) / saiz_kawasan;
	float a = 0.0;
	if (uv_topeng.x >= 0.0 && uv_topeng.x <= 1.0
			&& uv_topeng.y >= 0.0 && uv_topeng.y <= 1.0) {
		vec2 d = vec2(inset_px) / max(saiz_topeng, vec2(1.0));
		a = texture(topeng, uv_topeng).a;
		a = min(a, texture(topeng, uv_topeng + vec2(d.x, 0.0)).a);
		a = min(a, texture(topeng, uv_topeng - vec2(d.x, 0.0)).a);
		a = min(a, texture(topeng, uv_topeng + vec2(0.0, d.y)).a);
		a = min(a, texture(topeng, uv_topeng - vec2(0.0, d.y)).a);
		a = min(a, texture(topeng, uv_topeng + vec2(d.x, d.y)).a);
		a = min(a, texture(topeng, uv_topeng + vec2(d.x, -d.y)).a);
		a = min(a, texture(topeng, uv_topeng + vec2(-d.x, d.y)).a);
		a = min(a, texture(topeng, uv_topeng + vec2(-d.x, -d.y)).a);
	}
	// Hanya bahagian dalam siluet (termasuk semua jiran radius inset) lutsinar.
	if (a >= ambang) {
		discard;
	}
	COLOR = vec4(warna_luar.rgb, warna_luar.a);
}
