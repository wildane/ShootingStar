extends RefCounted

## Definisi data bagi setiap item equipment: slot, tekstur setiap keadaan
## (idle, jalan, terapung, lombong, harvest), offset pemetaan dan tekstur aksi.
## Pengurus visual membaca jadual ini sahaja; tiada semakan keras nama set.
## Tambah set baharu = tambah entri dalam _bina() atau panggil daftar().

const ID_AURORA_SLOT: Dictionary = {
	"body": "item_0038",
	"head": "item_0039",
	"leg": "item_0040",
	"hand": "item_0041",
	"backpack": "item_0042",
}
const BIT_AURORA: Dictionary = {
	"body": 1, "head": 2, "leg": 4, "hand": 8, "backpack": 16,
}
const KEADAAN: Array = ["idle", "jalan", "terapung", "lombong", "harvest"]
const SLOTS: Array = ["body", "head", "leg", "hand", "backpack"]

const T_BAHU_KIRI: Texture2D = preload("res://assets/aurora/aurora_shoulder_left.png")
const T_BAHU_KANAN: Texture2D = preload("res://assets/aurora/aurora_shoulder_right.png")
const T_HELMET: Texture2D = preload("res://assets/aurora/aurora_helmet.png")
const T_KASUT_KIRI: Texture2D = preload("res://assets/aurora/aurora_shoe_left.png")
const T_KASUT_KANAN: Texture2D = preload("res://assets/aurora/aurora_shoe_right.png")
const T_BACKPACK: Texture2D = preload("res://assets/aurora/aurora_backpack.png")
const T_GLOVE: Texture2D = preload("res://assets/aurora/aurora_glove.png")
## Tekstur bahagian asal (dipotong ikut bahagian, setiap frame dan state).
## Setiap helai disimpan sebagai jalur mendatar n frame, dicrop kepada bbox
## union bahagian itu. Vector4 = x0, y0, lebar, lebar tinggi (kanvas asal).
## Lebar/tinggi 0 = bahagian itu tiada piksel dalam state tersebut.
const DIR_BAHAGIAN: String = "res://assets/astronout/bahagian/"
const BAHAGIAN_ASAL: Dictionary = {
	"idle": {"fw": 400, "fh": 330, "n": 4, "parts": {
		"kepala": Vector4(82, 10, 242, 248),
		"badan": Vector4(20, 83, 359, 132),
		"kaki": Vector4(70, 199, 263, 85),
		"belakang": Vector4(52, 0, 276, 91),
	}},
	"jalan": {"fw": 400, "fh": 330, "n": 4, "parts": {
		"kepala": Vector4(82, 10, 246, 249),
		"badan": Vector4(20, 80, 360, 135),
		"kaki": Vector4(70, 199, 263, 85),
		"belakang": Vector4(52, 0, 278, 95),
	}},
	"terapung_idle": {"fw": 400, "fh": 450, "n": 4, "parts": {
		"kepala": Vector4(21, 66, 298, 265),
		"badan": Vector4(19, 142, 362, 122),
		"kaki": Vector4(24, 44, 354, 138),
		"belakang": Vector4(68, 240, 281, 131),
	}},
	"terapung_move": {"fw": 400, "fh": 450, "n": 4, "parts": {
		"kepala": Vector4(76, 45, 243, 261),
		"badan": Vector4(20, 118, 361, 119),
		"kaki": Vector4(0, 0, 0, 0),
		"belakang": Vector4(72, 215, 274, 235),
	}},
	"lombong": {"fw": 160, "fh": 192, "n": 6, "parts": {
		"kepala": Vector4(50, 37, 62, 90),
		"badan": Vector4(35, 5, 96, 114),
		"kaki": Vector4(0, 0, 0, 0),
		"belakang": Vector4(48, 102, 72, 25),
	}},
	"harvest_base": {"fw": 400, "fh": 620, "n": 12, "parts": {
		"kepala": Vector4(79, 153, 247, 254),
		"badan": Vector4(20, 196, 356, 239),
		"kaki": Vector4(20, 335, 317, 100),
		"belakang": Vector4(49, 139, 282, 175),
	}},
	"harvest_angkasa": {"fw": 400, "fh": 620, "n": 12, "parts": {
		"kepala": Vector4(79, 152, 249, 255),
		"badan": Vector4(20, 196, 356, 239),
		"kaki": Vector4(0, 0, 0, 0),
		"belakang": Vector4(49, 104, 282, 135),
	}},
}
## Helai api jetpack sahaja (4 frame 400x450) untuk backpack Aurora.
## Diambil daripada helai api astronaut asal; aset asal tidak diubah.
const T_API_TERBANG: Texture2D = preload("res://assets/astronout/walk/aurora_api_float_move.png")
const T_API_TERAPUNG: Texture2D = preload("res://assets/astronout/walk/aurora_api_float_idle.png")
## Jadual animasi setiap bahagian Aurora ikut frame dan state astronaut asal.
## offset = anjakan dalam piksel kanvas sumber; sudut = darjah; visible = ada
## piksel pada frame itu. Frame yang tiada bahagian dibiarkan kosong/0 supaya
## bahagian itu diam.
const _Z: Vector2 = Vector2.ZERO
const ANIMASI_BAHAGIAN: Dictionary = {
	"idle": {  # 4 frame
		"kepala": {"offset": [_Z, Vector2(0, 1), _Z, _Z], "sudut": [0.0, 1.2, 0.0, -1.8]},
		"badan": {"offset": [_Z, Vector2(0, 1), _Z, Vector2(0, -2)], "sudut": [0.0, 0.2, 0.0, -0.2]},
		"belakang": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, -0.1, 0.0, 0.1]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.1, 0.0, 0.1]},
	},
	"jalan": {  # 4 frame; kasut kiri/kanan bergilir seperti frame asal
		"kepala": {"offset": [_Z, Vector2(-1.6, -1.3), _Z, Vector2(-1.3, -0.2)], "sudut": [0.0, 4.3, 0.0, 0.4]},
		"badan": {"offset": [_Z, Vector2(-2.7, 8.2), _Z, Vector2(-5.0, -2.2)], "sudut": [0.0, -0.8, 0.0, -1.1]},
		"belakang": {"offset": [_Z, Vector2(-2.6, 1.5), _Z, Vector2(3.6, -1.1)], "sudut": [0.0, -1.2, 0.0, 0.8]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, Vector2(-0.4, 0.2)], "sudut": [0.0, 0.0, 0.0, 1.1], "visible": [0, 1, 0, 1]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0], "visible": [1, 0, 1, 0]},
	},
	"terapung_idle": {  # 4 frame; terapung naik-turun kecil
		"kepala": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 1.8, 0.0, -3.2]},
		"badan": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, -0.9, 0.0, -1.5]},
		"belakang": {"offset": [_Z, Vector2(0.7, -2.5), _Z, Vector2(-1.0, 1.0)], "sudut": [0.0, -1.1, 0.0, -0.5]},
		"kaki_kiri": {"offset": [_Z, Vector2(0, 2), _Z, Vector2(0, -1)], "sudut": [0.0, 1.5, 0.0, -0.9]},
		"kaki_kanan": {"offset": [_Z, Vector2(0, 2), _Z, Vector2(0, -1)], "sudut": [0.0, 2.3, 0.0, -3.2]},
	},
	"terapung_move": {  # 4 frame; bahu/backpack diam, api sahaja bergerak, tiada kaki
		"kepala": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0]},
		"badan": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0]},
		"belakang": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0], "visible": [0, 0, 0, 0]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0], "visible": [0, 0, 0, 0]},
	},
	"lombong": {  # 6 frame
		"kepala": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
		"badan": {"offset": [_Z, Vector2(-0.5, -0.2), Vector2(0.9, -0.2), Vector2(-0.3, -0.1), Vector2(0.9, -0.2), Vector2(-0.5, -0.2)], "sudut": [0.0, -0.2, -0.3, -0.2, -0.3, -0.2]},
		"belakang": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
	},
	"harvest_base": {  # 12 frame
		"kepala": {"offset": [_Z, _Z, _Z, _Z, Vector2(3.9, -2.9), Vector2(-2.7, 3.3), Vector2(3.9, 3.1), Vector2(-2.7, -2.7), Vector2(2.9, -2.0), Vector2(-2.9, 2.0), Vector2(2.0, 2.0), Vector2(-1.9, -2.0)], "sudut": [0.0, -0.6, 0.0, 0.0, -0.5, -1.0, -0.5, -1.0, -0.3, -0.9, 0.0, -0.3]},
		"badan": {"offset": [_Z, Vector2(-6.2, 6.5), Vector2(-17.0, 14.2), Vector2(-18.7, 16.3), Vector2(-8.6, 7.2), Vector2(-12.2, 11.8), Vector2(-8.5, 13.1), Vector2(-12.3, 5.9), Vector2(-9.6, 7.5), Vector2(-9.9, 12.2), Vector2(-9.6, 13.3), Vector2(-8.3, 8.9)], "sudut": [0.0, -2.1, -4.3, -5.6, -3.3, -3.1, -3.3, -3.2, -3.2, -3.5, -3.6, -3.6]},
		"belakang": {"offset": [_Z, Vector2(-2.4, 0.9), Vector2(-2.4, 0.9), Vector2(11.4, 9.0), Vector2(15.2, 6.0), Vector2(7.2, 12.0), Vector2(15.2, 12.0), Vector2(7.2, 6.0), Vector2(15.3, 7.2), Vector2(9.3, 11.2), Vector2(13.4, 11.0), Vector2(9.4, 7.0)], "sudut": [0.0, -0.6, -0.6, 6.3, 6.3, 6.3, 6.3, 6.3, 6.6, 6.6, 6.3, 6.3]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z, Vector2(4.0, -3.0), Vector2(-4.0, 3.0), Vector2(4.0, 3.0), Vector2(-4.0, -3.0), Vector2(3.0, -2.0), Vector2(-3.0, 2.0), Vector2(2.0, 2.0), Vector2(-2.0, -2.0)], "sudut": [0.0, 0.0, 0.0, 0.0, 0.4, 0.4, 0.4, 0.4, -0.5, -0.5, 0.0, 0.0]},
	},
	"harvest_angkasa": {  # 12 frame
		"kepala": {"offset": [_Z, _Z, _Z, _Z, Vector2(3.9, -2.9), Vector2(-2.7, 3.3), Vector2(3.9, 3.1), Vector2(-2.7, -2.7), Vector2(2.9, -2.0), Vector2(-2.9, 2.0), Vector2(2.0, 2.0), Vector2(-1.9, -2.0)], "sudut": [0.0, -0.6, 0.0, 0.0, -0.5, -1.0, -0.5, -1.0, -0.3, -0.9, 0.0, -0.3]},
		"badan": {"offset": [_Z, Vector2(-9.6, 7.4), Vector2(-14.7, 11.1), Vector2(-25.8, 20.8), Vector2(-28.0, 19.6), Vector2(-26.4, 21.6), Vector2(-28.0, 25.5), Vector2(-26.5, 15.7), Vector2(-28.2, 20.3), Vector2(-25.7, 22.5), Vector2(-27.5, 24.1), Vector2(-25.1, 18.9)], "sudut": [0.0, -2.5, -3.6, -6.6, -6.9, -6.2, -6.9, -6.3, -6.9, -6.6, -6.9, -6.7]},
		"belakang": {"offset": [_Z, Vector2(-2.3, 0.9), Vector2(-2.3, 0.9), Vector2(-2.3, 0.9), Vector2(2.3, -2.6), Vector2(-5.7, 3.4), Vector2(2.3, 3.4), Vector2(-5.7, -2.6), Vector2(1.2, -1.2), Vector2(-4.8, 2.8), Vector2(-0.3, 2.9), Vector2(-4.3, -1.1)], "sudut": [0.0, -0.7, -0.7, -0.7, -0.6, -0.6, -0.6, -0.6, -0.5, -0.5, -0.7, -0.7]},
		"kaki_kiri": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
		"kaki_kanan": {"offset": [_Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z, _Z], "sudut": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
	},
}
const T_LOMBONG_ALAT: Texture2D = preload("res://assets/astronout/mining/td_sheet_atas_alat.png")
const T_HARVEST_BASE_ALAT: Texture2D = preload("res://assets/astronout/harvest/pickaxe_swing_base_alat.png")
const T_HARVEST_ANGKASA_ALAT: Texture2D = preload("res://assets/astronout/harvest/pickaxe_swing_space_alat.png")

## Pemetaan kanvas 1616x1584 ke bingkai sprite asas (offset Aurora asal).
const PEMETAAN_AURORA: Dictionary = {
	"kanvas_kiri": 90.0, "kanvas_atas": 190.0,
	"kanvas_lebar": 1438.0, "kanvas_tinggi": 1292.0,
	"angkasa_w": 400.0, "angkasa_h": 450.0,
	"angkasa_konten_x": 20.0, "angkasa_konten_y": 44.0,
	"angkasa_konten_w": 361.0, "angkasa_konten_h": 326.0,
	"base_w": 400.0, "base_h": 330.0, "base_anjak_y": 120.5,
}

const TITIK_LOMBONG: Array = [
	Vector2(118.5, 64.5), Vector2(117.5, 65.5), Vector2(120.5, 63.5),
	Vector2(118.0, 63.0), Vector2(120.5, 63.5), Vector2(117.5, 65.5),
]

static var _registry: Dictionary = {}
static var _dibina: bool = false
static var _cache_bahagian: Dictionary = {}

static func lapisan_badan(tekstur: Texture2D, ganti_sumber: bool = true,
		offset: Vector2 = Vector2.ZERO, pemetaan: Dictionary = {}) -> Dictionary:
	return {
		"peranan": "badan",
		"tekstur": tekstur,
		"ganti_sumber": ganti_sumber,
		"offset": offset,
		"pemetaan": pemetaan,
	}

static func lapisan_tangan(nama_node: String, aksi: String, tekstur: Texture2D,
		skala: float, sel: Vector2, titik_tangan, tengah: Vector2,
		ibu: String = "") -> Dictionary:
	return {
		"peranan": "tangan",
		"nama_node": nama_node,
		"aksi": aksi,
		"tekstur": tekstur,
		"skala": skala,
		"sel": sel,
		"titik_tangan": titik_tangan,
		"tengah": tengah,
		"ibu": ibu,
	}

static func keadaan_sama(lapisan: Array) -> Dictionary:
	return {
		"idle": lapisan, "jalan": lapisan, "terapung": lapisan,
		"lombong": lapisan, "harvest": lapisan,
	}

static func _pastikan() -> void:
	if _dibina:
		return
	_dibina = true
	_bina()

static func _bina() -> void:
	var aksi_aurora: Dictionary = {
		"lombong_base": T_LOMBONG_ALAT,
		"lombong_angkasa": T_LOMBONG_ALAT,
		"harvest_base": T_HARVEST_BASE_ALAT,
		"harvest_angkasa": T_HARVEST_ANGKASA_ALAT,
	}
	var spesifikasi: Array = [
		{
			"id": "item_0038", "slot": "body", "nama": "Basic EVA Suit",
			"pemetaan": PEMETAAN_AURORA,
			"keadaan": keadaan_sama([
				lapisan_badan(T_BAHU_KIRI, true, Vector2.ZERO, {}),
				lapisan_badan(T_BAHU_KANAN, true, Vector2.ZERO, {}),
			]),
			"aksi": aksi_aurora,
		},
		{
			"id": "item_0039", "slot": "head", "nama": "Basic EVA Helmet",
			"pemetaan": PEMETAAN_AURORA,
			"keadaan": keadaan_sama([
				lapisan_badan(T_HELMET, true, Vector2.ZERO, {}),
			]),
			"aksi": aksi_aurora,
		},
		{
			"id": "item_0040", "slot": "leg", "nama": "Basic EVA Shoes",
			"pemetaan": PEMETAAN_AURORA,
			"keadaan": keadaan_sama([
				lapisan_badan(T_KASUT_KIRI, true, Vector2.ZERO, {}),
				lapisan_badan(T_KASUT_KANAN, true, Vector2.ZERO, {}),
			]),
			"aksi": aksi_aurora,
		},
		{
			"id": "item_0041", "slot": "hand", "nama": "Basic EVA Glove",
			"pemetaan": PEMETAAN_AURORA,
			"keadaan": {
				"idle": [], "jalan": [], "terapung": [],
				"lombong": [lapisan_tangan("AuroraGloveLombong", "lombong", T_GLOVE,
					0.25, Vector2(160.0, 192.0), TITIK_LOMBONG, Vector2(35.0, 138.5),
					"SpriteLombong")],
				"harvest": [lapisan_tangan("AuroraGloveHarvest", "harvest", T_GLOVE,
					1.12, Vector2(400.0, 620.0), [
						Vector2(72.0, 395.0), Vector2(72.5, 345.0), Vector2(73.1, 355.0),
						Vector2(67.8, 398.0), Vector2(71.8, 395.0), Vector2(63.8, 401.0),
						Vector2(71.8, 401.0), Vector2(63.8, 395.0), Vector2(70.8, 396.0),
						Vector2(64.8, 400.0), Vector2(69.8, 400.0), Vector2(65.8, 396.0),
					],
					Vector2(35.0, 138.5), "SpriteAlat")],
			},
		},
		{
			"id": "item_0042", "slot": "backpack", "nama": "Basic EVA Jetpack",
			"pemetaan": PEMETAAN_AURORA,
			"keadaan": keadaan_sama([
				lapisan_badan(T_BACKPACK, true, Vector2.ZERO, {}),
			]),
			"aksi": aksi_aurora,
		},
	]
	for spec in spesifikasi:
		_registry[str(spec.get("id", ""))] = spec

static func daftar(id_item: String, spec: Dictionary) -> void:
	_pastikan()
	if id_item == "" or typeof(spec) != TYPE_DICTIONARY:
		return
	var s: Dictionary = spec.duplicate(false)
	s["id"] = id_item
	_registry[id_item] = s

static func definisi(id_item: String) -> Dictionary:
	_pastikan()
	return _registry.get(str(id_item), {})

static func semua_id() -> Array:
	_pastikan()
	return _registry.keys()

static func slot_untuk_id(id_item: String) -> String:
	return str(definisi(id_item).get("slot", ""))

static func id_aurora_untuk_slot(slot: String) -> String:
	return str(ID_AURORA_SLOT.get(str(slot), ""))

static func bit_aurora(id_item: String) -> int:
	for slot in ID_AURORA_SLOT.keys():
		if str(ID_AURORA_SLOT[slot]) == str(id_item):
			return int(BIT_AURORA.get(slot, 0))
	return 0

## Muat tekstur bahagian asal (lazy). Kosong jika bahagian tiada piksel.
static func tekstur_bahagian(family: String, part: String) -> Texture2D:
	var kunci: String = "%s_%s" % [family, part]
	if _cache_bahagian.has(kunci):
		return _cache_bahagian[kunci]
	var fam: Dictionary = BAHAGIAN_ASAL.get(family, {})
	var parts: Dictionary = fam.get("parts", {})
	var v: Vector4 = parts.get(part, Vector4.ZERO)
	if v.z <= 0.0 or v.w <= 0.0:
		_cache_bahagian[kunci] = null
		return null
	var path: String = DIR_BAHAGIAN + ("asal_%s_%s.png" % [family, part])
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache_bahagian[kunci] = tex
	return tex

## Geometri bahagian asal: {fw, fh, n, x0, y0, w, h}. Kosong jika tiada.
static func geometri_bahagian(family: String, part: String) -> Dictionary:
	var fam: Dictionary = BAHAGIAN_ASAL.get(family, {})
	if fam.is_empty():
		return {}
	var parts: Dictionary = fam.get("parts", {})
	var v: Vector4 = parts.get(part, Vector4.ZERO)
	return {
		"fw": float(fam.get("fw", 0)), "fh": float(fam.get("fh", 0)),
		"n": int(fam.get("n", 1)),
		"x0": v.x, "y0": v.y, "w": v.z, "h": v.w,
	}
