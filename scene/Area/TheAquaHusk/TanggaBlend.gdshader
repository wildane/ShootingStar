shader_type canvas_item;

// Blend trapdoor bumbung dan tangga cage bawah TheAquaHusk dengan lantai/bumbung
// di belakang: alpha feather di tepi, ambient occlusion/bayang lembut keliling
// siluet, dan campuran multiply/overlay yang mengambil warna background.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float alpha_feather_min : hint_range(0.0, 1.0) = 0.20;
uniform float alpha_feather_max : hint_range(0.0, 1.0) = 0.72;
uniform float bayang_ao : hint_range(0.0, 1.0) = 0.55;
uniform float multiply_strength : hint_range(0.0, 1.0) = 0.38;
uniform float overlay_strength : hint_range(0.0, 1.0) = 0.24;
uniform float shadow_radius_texel : hint_range(1.0, 64.0) = 24.0;
uniform vec2 shadow_offset_uv = vec2(0.0, 9.0);


float sampul(vec2 uv) {
	vec2 u = clamp(uv, vec2(0.0), vec2(1.0));
	return smoothstep(alpha_feather_min, alpha_feather_max, texture(TEXTURE, u).a);
}


float sampul_kabur(vec2 uv) {
	vec2 d = TEXTURE_PIXEL_SIZE * shadow_radius_texel;
	vec2 serong = d * 0.70710678;
	float s = 0.0;
	s += sampul(uv + vec2(d.x, 0.0));
	s += sampul(uv + vec2(-d.x, 0.0));
	s += sampul(uv + vec2(0.0, d.y));
	s += sampul(uv + vec2(0.0, -d.y));
	s += sampul(uv + vec2(serong.x, serong.y));
	s += sampul(uv + vec2(-serong.x, serong.y));
	s += sampul(uv + vec2(serong.x, -serong.y));
	s += sampul(uv + vec2(-serong.x, -serong.y));
	return s / 8.0;
}


void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Asset baharu ada latar alpha rendah (~42/255); smoothstep memotong latar
	// itu dan memberi alpha feather lembut di tepi siluet. Asset cage yang
	// lut sinar juga melalui feather yang sama.
	float a = smoothstep(alpha_feather_min, alpha_feather_max, tex.a);
	vec2 ofset = shadow_offset_uv * TEXTURE_PIXEL_SIZE;
	float kabur_tepi = sampul_kabur(UV);
	float kabur_bayang = sampul_kabur(UV - ofset);
	// Bayang lembut di luar siluet + AO di tepi dalam supaya tidak nampak
	// seperti sticker yang terapung di atas lantai.
	float bayang = smoothstep(0.02, 0.72, kabur_bayang) * (1.0 - a) * bayang_ao;
	float ao = clamp((1.0 - kabur_tepi) * a * bayang_ao, 0.0, 0.65);
	vec3 bg = texture(screen_texture, SCREEN_UV).rgb;
	vec3 warna = tex.rgb;
	vec3 multiply = warna * bg * 1.35;
	vec3 overlay = mix(
		2.0 * warna * bg,
		1.0 - 2.0 * (1.0 - warna) * (1.0 - bg),
		step(vec3(0.5), bg));
	vec3 campur = mix(warna, multiply, multiply_strength);
	campur = mix(campur, overlay, overlay_strength);
	campur *= 1.0 - ao;
	float alpha = clamp(max(a, bayang), 0.0, 1.0);
	vec3 warna_akhir = mix(vec3(0.0), campur, clamp(a / max(alpha, 0.001), 0.0, 1.0));
	COLOR = vec4(warna_akhir, alpha);
}
