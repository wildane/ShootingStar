extends RefCounted

## Data pilihan player creation (SP New Game) dan cara pasang pada pemain.
## Setiap style kepala terdiri daripada dua lapisan grayscale (kulit + rambut)
## yang ditint dengan warna pilihan. Save lama tanpa `gaya_rambut` kekal guna
## visual satu gambar yang lama.

const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const NAMA_MAKS: int = 16
## Nombor style lalai bagi setiap jender.
const GAYA_LELAKI: int = 87
const GAYA_PEREMPUAN: int = 86
## Semua style kepala berlapis yang tersedia (36 lelaki, 43 perempuan).
const SENARAI_LELAKI: Array[int] = [
	1, 2, 3, 4, 12, 15, 16, 18, 21, 30, 31, 32, 35, 44, 46, 48, 49, 50,
	51, 54, 55, 56, 57, 61, 64, 65, 74, 81, 83, 84, 87, 91, 93, 95, 96, 100,
]
const SENARAI_PEREMPUAN: Array[int] = [
	6, 7, 8, 11, 13, 14, 17, 22, 23, 24, 25, 26, 27, 28, 33, 34, 41, 42,
	43, 45, 52, 53, 58, 62, 63, 66, 67, 71, 72, 73, 76, 77, 79, 80, 82,
	85, 86, 88, 89, 90, 92, 94, 97,
]
const LALUAN_LAPISAN: String = "res://assets/aurora/cutout/kepala_variasi/lapisan/%s/kepala_%d_%s.png"

## PNG satu gambar lama (kekal untuk save lama tanpa `gaya_rambut`).
const TEKSTUR_LELAKI: Texture2D = preload("res://assets/aurora/cutout/kepala_variasi/kepala_87.png")
const TEKSTUR_PEREMPUAN: Texture2D = preload("res://assets/aurora/cutout/kepala_variasi/kepala_86.png")

const WARNA_KULIT: Array[Color] = [
	Color(0.97, 0.84, 0.72),
	Color(0.90, 0.72, 0.57),
	Color(0.78, 0.59, 0.44),
	Color(0.62, 0.43, 0.30),
	Color(0.44, 0.29, 0.20),
	Color(0.16, 0.11, 0.09),
]
const NAMA_KULIT: Array[String] = ["Light", "Fair", "Tan", "Brown", "Deep", "Black"]

## 24 warna rambut (3 baris x 8 bulatan). Enam indeks pertama dikekalkan
## untuk keserasian profil/simpanan lama. Semua jenis warna asas dahulu,
## kemudian variasi tone gelap/cerah.
const WARNA_RAMBUT: Array[Color] = [
	Color(0.24, 0.52, 1.0),
	Color(1.0, 0.36, 0.62),
	Color(0.46, 0.27, 0.16),
	Color(0.91, 0.76, 0.36),
	Color(0.12, 0.14, 0.20),
	Color(0.86, 0.28, 0.22),
	Color(0.25, 0.65, 0.35),
	Color(0.60, 0.64, 0.68),
	Color(0.94, 0.54, 0.18),
	Color(0.56, 0.36, 0.85),
	Color(0.18, 0.72, 0.68),
	Color(0.95, 0.96, 0.97),
	Color(0.95, 0.83, 0.24),
	Color(0.12, 0.37, 0.23),
	Color(0.14, 0.23, 0.48),
	Color(0.48, 0.12, 0.20),
	Color(1.0, 0.50, 0.42),
	Color(0.72, 0.63, 0.95),
	Color(0.48, 0.48, 0.18),
	Color(0.56, 0.88, 0.75),
	Color(0.66, 0.29, 0.16),
	Color(0.29, 0.31, 0.34),
	Color(0.96, 0.72, 0.56),
	Color(0.76, 0.23, 0.60),
]
const NAMA_RAMBUT: Array[String] = [
	"Blue", "Pink", "Brown", "Blonde", "Black", "Red",
	"Green", "Grey", "Orange", "Purple", "Teal", "White",
	"Yellow", "Dark Green", "Navy", "Burgundy", "Coral", "Lavender",
	"Olive", "Mint", "Auburn", "Charcoal", "Peach", "Magenta",
]

const META_NAMA: String = "nama_pemain"
const META_WARNA_KULIT: String = "warna_kulit"
const META_WARNA_RAMBUT: String = "warna_rambut"
const META_GAYA_RAMBUT: String = "gaya_rambut"

static var _cache_lapisan: Dictionary = {}

static func lalai() -> Dictionary:
	return {
		"nama_pemain": "",
		"jantina": "lelaki",
		"warna_kulit": 0,
		"warna_rambut": warna_rambut_lalai("lelaki"),
		"gaya_rambut": GAYA_LELAKI,
	}

static func senarai_gaya(jantina: String) -> Array[int]:
	return SENARAI_PEREMPUAN if str(jantina).to_lower() == "perempuan" else SENARAI_LELAKI

## Semua 79 style berlapis (lelaki + perempuan) dalam satu urutan untuk
## anak panah kiri/kanan skrin penciptaan pemain.
static func senarai_semua_gaya() -> Array[int]:
	var hasil: Array[int] = []
	hasil.append_array(SENARAI_LELAKI)
	hasil.append_array(SENARAI_PEREMPUAN)
	return hasil

## Indeks (0..78) sesuatu style dalam senarai semua gaya; -1 jika tidak sah.
static func indeks_gaya(gaya) -> int:
	var n: int = gaya_lapisan(gaya)
	if n == 0:
		return -1
	return senarai_semua_gaya().find(n)

## Style sebelum (-1) atau selepas (+1) dalam senarai 79 gaya, wrap around.
static func gaya_langkah(gaya, langkah: int) -> int:
	var senarai: Array[int] = senarai_semua_gaya()
	if senarai.is_empty():
		return 0
	var i: int = senarai.find(gaya_lapisan(gaya))
	if i < 0:
		i = 0
	var n: int = senarai.size()
	return senarai[((i + langkah) % n + n) % n]

## Style sebelum (-1) atau selepas (+1) dalam senarai jantina sahaja,
## wrap around ke hujung senarai jantina yang sama.
static func gaya_langkah_jantina(gaya, langkah: int, jantina: String) -> int:
	var senarai: Array[int] = senarai_gaya(jantina)
	if senarai.is_empty():
		return 0
	var i: int = senarai.find(gaya_lapisan(gaya))
	if i < 0:
		i = 0
	var n: int = senarai.size()
	return senarai[((i + langkah) % n + n) % n]

static func gaya_untuk(jantina: String) -> int:
	return GAYA_PEREMPUAN if str(jantina).to_lower() == "perempuan" else GAYA_LELAKI

## Tukar nilai gaya (int, float JSON, string nombor atau string lama
## "short"/"ponytail") kepada nombor. 0 jika tidak dikenali.
static func gaya_ke_int(nilai) -> int:
	if typeof(nilai) == TYPE_INT:
		return int(nilai)
	if typeof(nilai) == TYPE_FLOAT:
		return int(round(float(nilai)))
	var teks: String = str(nilai).strip_edges()
	if teks.is_valid_int():
		return teks.to_int()
	match teks.to_lower():
		"short":
			return GAYA_LELAKI
		"ponytail":
			return GAYA_PEREMPUAN
	return 0

## Nombor style jika nilai ialah style berlapis yang sah; 0 jika bukan.
static func gaya_lapisan(nilai) -> int:
	if typeof(nilai) != TYPE_INT and typeof(nilai) != TYPE_FLOAT:
		if typeof(nilai) != TYPE_STRING:
			return 0
		var teks: String = str(nilai).strip_edges()
		if not teks.is_valid_int():
			return 0
	var n: int = gaya_ke_int(nilai)
	if n in SENARAI_LELAKI or n in SENARAI_PEREMPUAN:
		return n
	return 0

## Style sah untuk jender (kosong = mana-mana jender). 0 jika tidak sah.
static func gaya_sah(nilai, jantina: String = "") -> int:
	var n: int = gaya_ke_int(nilai)
	if n == 0:
		return 0
	if jantina == "":
		return n if (n in SENARAI_LELAKI or n in SENARAI_PEREMPUAN) else 0
	if n in senarai_gaya(jantina):
		return n
	return 0

static func jantina_untuk_gaya(gaya) -> String:
	var n: int = gaya_ke_int(gaya)
	if n in SENARAI_PEREMPUAN:
		return "perempuan"
	return "lelaki"

static func warna_rambut_lalai(jantina: String) -> int:
	return 1 if str(jantina).to_lower() == "perempuan" else 0

static func warna_kulit_ke(indeks: int) -> Color:
	return WARNA_KULIT[clampi(indeks, 0, WARNA_KULIT.size() - 1)] as Color

static func warna_rambut_ke(indeks: int) -> Color:
	return WARNA_RAMBUT[clampi(indeks, 0, WARNA_RAMBUT.size() - 1)] as Color

## Muat dua lapisan (kulit + rambut) untuk satu style berlapis.
## Pulangkan {} jika style tidak sah.
static func lapisan_gaya(gaya: int) -> Dictionary:
	var n: int = gaya_lapisan(gaya)
	if n == 0:
		return {}
	if _cache_lapisan.has(n):
		return _cache_lapisan[n] as Dictionary
	var jantina: String = jantina_untuk_gaya(n)
	var kulit_path: String = LALUAN_LAPISAN % [jantina, n, "kulit"]
	var rambut_path: String = LALUAN_LAPISAN % [jantina, n, "rambut"]
	var hasil: Dictionary = {
		"gaya": n,
		"jantina": jantina,
		"kulit_path": kulit_path,
		"rambut_path": rambut_path,
		"kulit": load(kulit_path) as Texture2D,
		"rambut": load(rambut_path) as Texture2D,
	}
	_cache_lapisan[n] = hasil
	return hasil

## PNG satu gambar lama untuk keserasian save/profil lama.
static func tekstur_untuk(jantina: String, gaya = "") -> Texture2D:
	var g: String = str(gaya).to_lower()
	if g == "ponytail" or str(jantina).to_lower() == "perempuan":
		return TEKSTUR_PEREMPUAN
	return TEKSTUR_LELAKI

static func normalisasi(data: Dictionary) -> Dictionary:
	var jantina: String = "lelaki"
	if data.has("jantina"):
		jantina = "perempuan" if str(data.get("jantina", "")).to_lower() == "perempuan" else "lelaki"
	elif data.has(META_GAYA_RAMBUT):
		jantina = jantina_untuk_gaya(data.get(META_GAYA_RAMBUT, ""))
	var nama: String = str(data.get("nama_pemain", data.get("nama", ""))).strip_edges()
	if nama.length() > NAMA_MAKS:
		nama = nama.substr(0, NAMA_MAKS)
	var kulit: int = clampi(int(data.get(META_WARNA_KULIT, 0)), 0, WARNA_KULIT.size() - 1)
	var rambut_lalai: int = warna_rambut_lalai(jantina)
	var rambut: int = clampi(int(data.get(META_WARNA_RAMBUT, rambut_lalai)), 0, WARNA_RAMBUT.size() - 1)
	var gaya: int = 0
	if data.has(META_GAYA_RAMBUT):
		gaya = gaya_sah(data.get(META_GAYA_RAMBUT, 0), jantina)
	if gaya == 0:
		gaya = gaya_untuk(jantina)
	return {
		"nama_pemain": nama,
		"jantina": jantina,
		"warna_kulit": kulit,
		"warna_rambut": rambut,
		"gaya_rambut": gaya,
	}

## Pasang pilihan yang ada pada pemain. Medan yang tiada tidak disentuh,
## supaya save lama tanpa profil kekal guna visual lama.
static func pakai_ke_pemain(pemain: Node, data: Dictionary) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(data) != TYPE_DICTIONARY:
		return
	if data.has(META_NAMA) or data.has("nama"):
		var nama: String = str(data.get(META_NAMA, data.get("nama", ""))).strip_edges()
		if nama.length() > NAMA_MAKS:
			nama = nama.substr(0, NAMA_MAKS)
		if nama != "":
			pemain.set_meta(META_NAMA, nama)
	if data.has("jantina"):
		EquipAuroraRef.set_jantina(pemain, "perempuan" if str(data.get("jantina", "")).to_lower() == "perempuan" else "lelaki")
	if data.has(META_WARNA_KULIT):
		pemain.set_meta(META_WARNA_KULIT, clampi(int(data.get(META_WARNA_KULIT, 0)), 0, WARNA_KULIT.size() - 1))
	if data.has(META_WARNA_RAMBUT):
		pemain.set_meta(META_WARNA_RAMBUT, clampi(int(data.get(META_WARNA_RAMBUT, 0)), 0, WARNA_RAMBUT.size() - 1))
	if data.has(META_GAYA_RAMBUT):
		var mentah = data.get(META_GAYA_RAMBUT, "")
		var jantina: String = EquipAuroraRef.jantina(pemain)
		if typeof(mentah) == TYPE_STRING and not str(mentah).strip_edges().is_valid_int():
			# Profil lama dengan string "short"/"ponytail": kekal visual satu
			# gambar lama seperti sebelum style berlapis ditambah.
			var gaya_lama: String = str(mentah).strip_edges().to_lower()
			if gaya_lama == "":
				gaya_lama = "ponytail" if jantina == "perempuan" else "short"
			var gaya_bersih: String = "ponytail" if (gaya_lama == "ponytail" or gaya_lama == "perempuan") else "short"
			pemain.set_meta(META_GAYA_RAMBUT, gaya_bersih)
			EquipAuroraRef.set_kepala(pemain, 86 if gaya_bersih == "ponytail" else 87)
		else:
			var gaya: int = gaya_sah(mentah, jantina)
			if gaya == 0:
				gaya = gaya_untuk(jantina)
			pemain.set_meta(META_GAYA_RAMBUT, gaya)
			EquipAuroraRef.set_kepala(pemain, gaya if gaya >= 81 and gaya <= 90 else 0)

static func baca_meta(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {"jantina": EquipAuroraRef.jantina(pemain)}
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	if pemain.has_meta(META_NAMA):
		hasil[META_NAMA] = str(pemain.get_meta(META_NAMA))
	if pemain.has_meta(META_WARNA_KULIT):
		hasil[META_WARNA_KULIT] = int(pemain.get_meta(META_WARNA_KULIT))
	if pemain.has_meta(META_WARNA_RAMBUT):
		hasil[META_WARNA_RAMBUT] = int(pemain.get_meta(META_WARNA_RAMBUT))
	if pemain.has_meta(META_GAYA_RAMBUT):
		var mentah = pemain.get_meta(META_GAYA_RAMBUT)
		if typeof(mentah) == TYPE_INT or typeof(mentah) == TYPE_FLOAT:
			hasil[META_GAYA_RAMBUT] = gaya_ke_int(mentah)
		else:
			var teks: String = str(mentah).strip_edges()
			if teks.is_valid_int():
				hasil[META_GAYA_RAMBUT] = teks.to_int()
			else:
				hasil[META_GAYA_RAMBUT] = teks.to_lower()
	return hasil

## Profil lengkap untuk paparan/ujian; nilai hilang guna lalai.
static func profil_dari_pemain(pemain: Node) -> Dictionary:
	var data: Dictionary = lalai()
	if pemain != null and is_instance_valid(pemain):
		var meta: Dictionary = baca_meta(pemain)
		for k in meta.keys():
			data[k] = meta[k]
	return normalisasi(data)
