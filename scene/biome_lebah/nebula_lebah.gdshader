shader_type canvas_item;

// Sempadan nebula bergumpal seperti awan. Imej latar segi empat dipotong
// dengan topeng bunyi supaya tepi biome lekuk, bukan lurus macam petak.

// Jejari kawasan pejal (1.0 = tepi imej). 0.45 = radius biome 430px.
uniform float jejari_pejal : hint_range(0.0, 1.0) = 0.45;
// Lebar jalur peralihan sampai alfa jadi sifar.
uniform float lebar_tepi : hint_range(0.05, 1.5) = 0.5;
// Saiz gumpalan awan. Kecil = gumpalan besar, besar = gumpalan kecil.
uniform float skala_bunyi : hint_range(0.5, 12.0) = 2.6;
// Kuat lekuk tepi (0 = bulatan licin).
uniform float kekuatan_bunyi : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float bunyi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += bunyi(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 warna = texture(TEXTURE, UV);
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	float n = fbm(UV * skala_bunyi);
	float tepi = r + (n - 0.5) * kekuatan_bunyi;
	float alfa = 1.0 - smoothstep(jejari_pejal, jejari_pejal + lebar_tepi, tepi);
	COLOR = vec4(warna.rgb, warna.a * alfa);
}
