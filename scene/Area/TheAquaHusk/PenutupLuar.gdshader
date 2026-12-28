shader_type canvas_item;

// Penutup pandangan luar TheAquaHusk untuk pemain tempatan di dalam kawasan:
// legap di luar silhouette kawasan, lutsinar di dalam supaya hanya dinding
// dalam dan isi kawasan kelihatan. Topeng guna alpha PNG bumbung/kawasan.
uniform sampler2D topeng : source_color, filter_linear, repeat_disable;
uniform vec4 warna_luar : source_color = vec4(0.015, 0.02, 0.035, 1.0);
uniform vec2 asal_tutup = vec2(-1728.0, -2112.0);
uniform vec2 ukuran_tutup = vec2(4010.0, 4640.0);
uniform vec4 kawasan_lokal = vec4(-128.0, -512.0, 810.0, 1440.0);
uniform float ambang_bawah : hint_range(0.0, 1.0) = 0.08;
uniform float ambang_atas : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 titik_lokal = asal_tutup + UV * ukuran_tutup;
	vec2 saiz_kawasan = max(kawasan_lokal.zw, vec2(1.0));
	vec2 uv_topeng = (titik_lokal - kawasan_lokal.xy) / saiz_kawasan;
	float dalam = 0.0;
	if (uv_topeng.x >= 0.0 && uv_topeng.x <= 1.0
			&& uv_topeng.y >= 0.0 && uv_topeng.y <= 1.0) {
		float a = texture(topeng, uv_topeng).a;
		dalam = smoothstep(ambang_bawah, ambang_atas, a);
	}
	COLOR = vec4(warna_luar.rgb, warna_luar.a * (1.0 - dalam));
}
