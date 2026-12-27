extends RefCounted

## Data pilihan player creation (SP New Game) dan cara pasang pada pemain.
## Dipisahkan daripada logik game supaya HUD, inventory dan MP tidak berubah.

const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const NAMA_MAKS: int = 16
const GAYA_LELAKI: String = "short"
const GAYA_PEREMPUAN: String = "ponytail"

## Satu style untuk setiap jender: lelaki = rambut biru (kepala_87_v3),
## perempuan = rambut pink (kepala_86_v3).
const TEKSTUR_LELAKI: Texture2D = preload("res://assets/aurora/cutout/kepala_variasi/kepala_87.png")
const TEKSTUR_PEREMPUAN: Texture2D = preload("res://assets/aurora/cutout/kepala_variasi/kepala_86.png")

const WARNA_KULIT: Array[Color] = [
	Color(0.97, 0.84, 0.72),
	Color(0.90, 0.72, 0.57),
	Color(0.78, 0.59, 0.44),
	Color(0.62, 0.43, 0.30),
	Color(0.44, 0.29, 0.20),
]
const NAMA_KULIT: Array[String] = ["Light", "Fair", "Tan", "Brown", "Deep"]

const WARNA_RAMBUT: Array[Color] = [
	Color(0.24, 0.52, 1.0),
	Color(1.0, 0.36, 0.62),
	Color(0.46, 0.27, 0.16),
	Color(0.91, 0.76, 0.36),
	Color(0.12, 0.14, 0.20),
	Color(0.86, 0.28, 0.22),
]
const NAMA_RAMBUT: Array[String] = ["Blue", "Pink", "Brown", "Blonde", "Black", "Red"]

const META_NAMA: String = "nama_pemain"
const META_WARNA_KULIT: String = "warna_kulit"
const META_WARNA_RAMBUT: String = "warna_rambut"
const META_GAYA_RAMBUT: String = "gaya_rambut"

static func lalai() -> Dictionary:
	return {
		"nama_pemain": "",
		"jantina": "lelaki",
		"warna_kulit": 0,
		"warna_rambut": warna_rambut_lalai("lelaki"),
		"gaya_rambut": GAYA_LELAKI,
	}

static func gaya_untuk(jantina: String) -> String:
	return GAYA_PEREMPUAN if str(jantina).to_lower() == "perempuan" else GAYA_LELAKI

static func jantina_untuk_gaya(gaya: String) -> String:
	return "perempuan" if str(gaya).to_lower() == GAYA_PEREMPUAN else "lelaki"

static func warna_rambut_lalai(jantina: String) -> int:
	return 1 if str(jantina).to_lower() == "perempuan" else 0

static func warna_kulit_ke(indeks: int) -> Color:
	return WARNA_KULIT[clampi(indeks, 0, WARNA_KULIT.size() - 1)] as Color

static func warna_rambut_ke(indeks: int) -> Color:
	return WARNA_RAMBUT[clampi(indeks, 0, WARNA_RAMBUT.size() - 1)] as Color

static func tekstur_untuk(jantina: String, gaya: String = "") -> Texture2D:
	if str(gaya).to_lower() == GAYA_PEREMPUAN or str(jantina).to_lower() == "perempuan":
		return TEKSTUR_PEREMPUAN
	return TEKSTUR_LELAKI

static func normalisasi(data: Dictionary) -> Dictionary:
	var jantina: String = "lelaki"
	if data.has("jantina"):
		jantina = "perempuan" if str(data.get("jantina", "")).to_lower() == "perempuan" else "lelaki"
	elif data.has("gaya_rambut"):
		jantina = jantina_untuk_gaya(str(data.get("gaya_rambut", "")))
	var nama: String = str(data.get("nama_pemain", data.get("nama", ""))).strip_edges()
	if nama.length() > NAMA_MAKS:
		nama = nama.substr(0, NAMA_MAKS)
	var kulit: int = clampi(int(data.get("warna_kulit", 0)), 0, WARNA_KULIT.size() - 1)
	var rambut_lalai: int = warna_rambut_lalai(jantina)
	var rambut: int = clampi(int(data.get("warna_rambut", rambut_lalai)), 0, WARNA_RAMBUT.size() - 1)
	return {
		"nama_pemain": nama,
		"jantina": jantina,
		"warna_kulit": kulit,
		"warna_rambut": rambut,
		"gaya_rambut": gaya_untuk(jantina),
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
		var gaya_mentah: String = str(data.get(META_GAYA_RAMBUT, "")).to_lower()
		var jantina: String = EquipAuroraRef.jantina(pemain)
		var gaya: String = GAYA_PEREMPUAN if (gaya_mentah == GAYA_PEREMPUAN or (gaya_mentah == "" and jantina == "perempuan")) else GAYA_LELAKI
		pemain.set_meta(META_GAYA_RAMBUT, gaya)
		EquipAuroraRef.set_kepala(pemain, 86 if gaya == GAYA_PEREMPUAN else 87)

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
		hasil[META_GAYA_RAMBUT] = str(pemain.get_meta(META_GAYA_RAMBUT))
	return hasil

## Profil lengkap untuk paparan/ujian; nilai hilang guna lalai.
static func profil_dari_pemain(pemain: Node) -> Dictionary:
	var data: Dictionary = lalai()
	if pemain != null and is_instance_valid(pemain):
		for k in baca_meta(pemain).keys():
			data[k] = baca_meta(pemain)[k]
	return normalisasi(data)
