shader_type canvas_item;

// Konsol dinding rosak TheAquaHusk (art top-view nipis): gelap + kabur dalam
// kawasan gelap, terang + tajam + skrin cyan bercahaya apabila disuluh kon
// Flashlight (parameter dikemas kini oleh BrokenWallConsole.gd melalui
// KegelapanAquaHusk.disuluh_flashlight).
uniform float kabur : hint_range(0.0, 1.0) = 1.0;
uniform float kecerahan : hint_range(0.0, 6.0) = 0.85;
uniform float saiz_kabur : hint_range(0.0, 8.0) = 3.0;
uniform vec4 warna_gelap : source_color = vec4(0.72, 0.82, 0.95, 1.0);

void fragment() {
	vec4 warna = texture(TEXTURE, UV);
	if (kabur > 0.001) {
		vec2 langkah = TEXTURE_PIXEL_SIZE * saiz_kabur * kabur * 3.0;
		warna = warna * 0.2;
		warna += texture(TEXTURE, UV + vec2(langkah.x, 0.0)) * 0.1;
		warna += texture(TEXTURE, UV + vec2(-langkah.x, 0.0)) * 0.1;
		warna += texture(TEXTURE, UV + vec2(0.0, langkah.y)) * 0.1;
		warna += texture(TEXTURE, UV + vec2(0.0, -langkah.y)) * 0.1;
		warna += texture(TEXTURE, UV + langkah) * 0.1;
		warna += texture(TEXTURE, UV - langkah) * 0.1;
		warna += texture(TEXTURE, UV + vec2(langkah.x, -langkah.y)) * 0.1;
		warna += texture(TEXTURE, UV + vec2(-langkah.x, langkah.y)) * 0.1;
	}
	warna.rgb *= kecerahan;
	warna.rgb = mix(warna.rgb, warna.rgb * warna_gelap.rgb, kabur * 0.25);
	// Bila disuluh, skrin cyan (saluran biru/hijau terang) menyala lebih kuat
	// daripada badan panel supaya konsol jelas kelihatan walaupun dalam gelap.
	if (kabur < 0.5) {
		float bahagian_skrin = smoothstep(0.45, 0.85, warna.b) * smoothstep(0.35, 0.8, warna.g);
		warna.rgb += warna.rgb * vec3(0.08, 0.22, 0.24) * bahagian_skrin;
	}
	COLOR = warna * COLOR;
}
