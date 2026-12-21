extends Node

## Status hunger dan thirsty pemain (0..100, mula 100).
## Logik yang sama digunakan oleh single player (komponen ini) dan server MP
## (server_vital.gd) supaya kadar dan kesan bila 0 tidak berbeza.
## Bila 0, kesan menggunakan HP sedia ada melalui HealthComponent/take_damage
## (SP) atau aliran kerosakan vital server (MP); tiada sistem HP kedua.

const MAKS: float = 100.0
## Hunger turun penuh dalam 25 minit, Thirsty dalam 20 minit.
const KADAR_HUNGER: float = 100.0 / (25.0 * 60.0)
const KADAR_THIRSTY: float = 100.0 / (20.0 * 60.0)
## Bila 0: 1 HP lesap setiap 20 s (lapar) / 12 s (dahaga).
const SELANG_KEROSAKAN_LAPAR: float = 20.0
const SELANG_KEROSAKAN_DAHAGA: float = 12.0
## Flag utama: Hunger/Thirsty kosong menolak HP ikut kadar sedia ada.
const DAMAGE_BILA_KOSONG: bool = true
## Pemulihan makanan/minuman beransur: 3 mata bar sesaat. Satu ikan masak
## (+50 hunger) pulih ~17 saat; satu botol air (+45 thirsty) pulih ~15 saat.
const KADAR_PULIH_HUNGER: float = 3.0
const KADAR_PULIH_THIRSTY: float = 3.0
## Auto makan/minum bila bar jatuh ke ambang ini atau bawah.
const AMBANG_AUTO: float = 30.0
## Item yang boleh dimakan/diminum melalui butang Use. Id sama untuk SP & MP.
const ITEM_MAKANAN: Dictionary = {
	"item_0034": {"nama": "Cooked Fish", "hunger": 50.0, "thirsty": 0.0},
	"item_0010": {"nama": "Bottle of Water", "hunger": 0.0, "thirsty": 45.0},
}

@export var max_hunger: float = 100.0
@export var max_thirsty: float = 100.0
var hunger: float = 100.0
var thirsty: float = 100.0
## Multiplayer: nilai rasmi dari server; komponen klien tidak menolak/mencederakan.
var rangkaian: bool = false
var _baki_lapar: float = 0.0
var _baki_dahaga: float = 0.0
## Baki pemulihan beransur yang belum diserap ke bar (SP) / dihantar server (MP).
var _pulih_hunger: float = 0.0
var _pulih_thirsty: float = 0.0

## Kesan item makanan/minuman ikut id item. Kosong = bukan makanan/minuman.
static func kesan_makanan(id_item: String) -> Dictionary:
	return ITEM_MAKANAN.get(id_item, {})

static func boleh_dimakan(id_item: String) -> bool:
	return ITEM_MAKANAN.has(id_item)

## Pilih item auto untuk hunger/thirsty yang sudah <= AMBANG_AUTO dan belum
## ada pemulihan tergilir. Logik sama untuk SP dan server MP.
static func pilihan_auto(hunger_semasa: float, thirsty_semasa: float,
		pulih_hunger_semasa: float, pulih_thirsty_semasa: float,
		ada_item: Callable) -> Array:
	var hasil: Array = []
	if pulih_hunger_semasa <= 0.0001 and hunger_semasa <= AMBANG_AUTO:
		for id in ITEM_MAKANAN:
			if float(ITEM_MAKANAN[id].get("hunger", 0.0)) > 0.0 and bool(ada_item.call(id)):
				hasil.append(str(id))
				break
	if pulih_thirsty_semasa <= 0.0001 and thirsty_semasa <= AMBANG_AUTO:
		for id in ITEM_MAKANAN:
			if float(ITEM_MAKANAN[id].get("thirsty", 0.0)) > 0.0 and bool(ada_item.call(id)):
				hasil.append(str(id))
				break
	return hasil

## Kesan satu item pada giliran pemulihan (SP dan server MP).
static func tambah_pemulihan_status(pulih_hunger_semasa: float,
		pulih_thirsty_semasa: float, id_item: String) -> Dictionary:
	var kesan: Dictionary = kesan_makanan(id_item)
	return {
		"pulih_hunger": maxf(0.0, pulih_hunger_semasa) + maxf(float(kesan.get("hunger", 0.0)), 0.0),
		"pulih_thirsty": maxf(0.0, pulih_thirsty_semasa) + maxf(float(kesan.get("thirsty", 0.0)), 0.0),
	}

## Langkah status yang sama untuk SP dan server MP.
## Pulang {hunger, thirsty, baki_lapar, baki_dahaga, kerosakan} dengan
## "kerosakan" = bilangan HP yang perlu ditolak melalui sistem HP sedia ada.
static func langkah(hunger_semasa: float, thirsty_semasa: float,
		baki_lapar: float, baki_dahaga: float, delta: float,
		pulih_hunger_semasa: float = 0.0, pulih_thirsty_semasa: float = 0.0) -> Dictionary:
	var h: float = clampf(hunger_semasa, 0.0, MAKS)
	var t: float = clampf(thirsty_semasa, 0.0, MAKS)
	var bl: float = maxf(baki_lapar, 0.0)
	var bd: float = maxf(baki_dahaga, 0.0)
	var ph: float = maxf(pulih_hunger_semasa, 0.0)
	var pt: float = maxf(pulih_thirsty_semasa, 0.0)
	var dt: float = maxf(delta, 0.0)
	if dt > 0.0:
		h = maxf(0.0, h - KADAR_HUNGER * dt)
		t = maxf(0.0, t - KADAR_THIRSTY * dt)
		# Pemulihan beransur dari makanan/minuman yang dimakan.
		if ph > 0.0:
			if h >= MAKS:
				ph = 0.0
			else:
				var beri_h: float = minf(minf(ph, KADAR_PULIH_HUNGER * dt), MAKS - h)
				h += beri_h
				ph -= beri_h
				if ph < 0.0001 or h >= MAKS - 0.0001:
					ph = 0.0
		if pt > 0.0:
			if t >= MAKS:
				pt = 0.0
			else:
				var beri_t: float = minf(minf(pt, KADAR_PULIH_THIRSTY * dt), MAKS - t)
				t += beri_t
				pt -= beri_t
				if pt < 0.0001 or t >= MAKS - 0.0001:
					pt = 0.0
		if h <= 0.0:
			bl += dt
		else:
			bl = 0.0
		if t <= 0.0:
			bd += dt
		else:
			bd = 0.0
	# Timer tick asal dikira sentiasa: SP/MP guna bilangan tick untuk popup
	# visual "HP -1 due to ..." walaupun flag damage dimatikan.
	var tik_lapar: int = 0
	var tik_dahaga: int = 0
	while bl >= SELANG_KEROSAKAN_LAPAR:
		bl -= SELANG_KEROSAKAN_LAPAR
		tik_lapar += 1
	while bd >= SELANG_KEROSAKAN_DAHAGA:
		bd -= SELANG_KEROSAKAN_DAHAGA
		tik_dahaga += 1
	var rosak: int = (tik_lapar + tik_dahaga) if DAMAGE_BILA_KOSONG else 0
	return {
		"hunger": h, "thirsty": t,
		"baki_lapar": bl, "baki_dahaga": bd,
		"pulih_hunger": ph, "pulih_thirsty": pt,
		"kerosakan": rosak,
		"tik_lapar": tik_lapar, "tik_dahaga": tik_dahaga,
	}

func _process(delta: float) -> void:
	if rangkaian:
		return
	_langkah_tempatan(delta)

## Satu langkah SP. Pulang bilangan HP yang ditolak (untuk ujian).
func _langkah_tempatan(delta: float) -> int:
	var hc: Node = get_parent().get_node_or_null("HealthComponent") if get_parent() != null else null
	if hc != null and (bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0):
		return 0
	var hasil: Dictionary = langkah(hunger, thirsty, _baki_lapar, _baki_dahaga, delta,
		_pulih_hunger, _pulih_thirsty)
	hunger = clampf(float(hasil["hunger"]), 0.0, max_hunger)
	thirsty = clampf(float(hasil["thirsty"]), 0.0, max_thirsty)
	_baki_lapar = float(hasil["baki_lapar"])
	_baki_dahaga = float(hasil["baki_dahaga"])
	_pulih_hunger = float(hasil.get("pulih_hunger", _pulih_hunger))
	_pulih_thirsty = float(hasil.get("pulih_thirsty", _pulih_thirsty))
	_auto_makan_minum()
	var rosak: int = int(hasil["kerosakan"])
	var tik_lapar: int = int(hasil.get("tik_lapar", 0))
	var tik_dahaga: int = int(hasil.get("tik_dahaga", 0))
	if rosak > 0 and hc != null:
		for _i in rosak:
			if bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0:
				break
			hc.call("take_damage", 1.0)
	# Popup visual setiap tick timer; HP tidak ditolak bila flag false.
	for _i in tik_lapar:
		_papar_popup_status("HP -1 due to hunger")
	for _i in tik_dahaga:
		_papar_popup_status("HP -1 due to thirsty")
	return rosak

func _papar_popup_status(teks: String) -> void:
	if not is_inside_tree():
		return
	var ibu := get_parent()
	if ibu == null or not is_instance_valid(ibu) or not (ibu is Node2D):
		return
	DropComponent.tunjuk_popup_terapung(null, teks, (ibu as Node2D).global_position, self)

## Respawn: penuhkan semula Hunger dan Thirsty (100/100) serta kosongkan timer.
func reset_penuh() -> void:
	hunger = max_hunger
	thirsty = max_thirsty
	_baki_lapar = 0.0
	_baki_dahaga = 0.0
	_pulih_hunger = 0.0
	_pulih_thirsty = 0.0

## Tambah pemulihan beransur ke dalam giliran (dipakai SP dan ujian).
func tambah_pemulihan(hunger_tambah: float, thirsty_tambah: float) -> void:
	_pulih_hunger = maxf(0.0, _pulih_hunger) + maxf(hunger_tambah, 0.0)
	_pulih_thirsty = maxf(0.0, _pulih_thirsty) + maxf(thirsty_tambah, 0.0)

## SP: auto makan/minum item yang ada dalam inventori bila bar <= 30.
## Pilihan item guna logik kongsi yang sama dengan server MP.
func _auto_makan_minum() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("bilangan_item"):
		return
	var pilihan: Array = pilihan_auto(hunger, thirsty, _pulih_hunger, _pulih_thirsty,
		func(id_item): return int(inv.call("bilangan_item", str(id_item))) > 0)
	for id_item in pilihan:
		guna_item(str(id_item))

## SP: guna satu item makanan/minuman dari inventori tempatan.
func guna_item(id_item: String) -> bool:
	if rangkaian:
		return false
	var kesan: Dictionary = kesan_makanan(id_item)
	if kesan.is_empty():
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("tolak_item") or not inv.has_method("bilangan_item"):
		return false
	if int(inv.call("bilangan_item", id_item)) <= 0:
		return false
	if not bool(inv.call("tolak_item", id_item, 1)):
		return false
	var baharu: Dictionary = tambah_pemulihan_status(_pulih_hunger, _pulih_thirsty, id_item)
	_pulih_hunger = float(baharu["pulih_hunger"])
	_pulih_thirsty = float(baharu["pulih_thirsty"])
	return true

## Terima nilai rasmi hunger/thirsty (dan pilihan pemulihan) dari server (MP).
func pakai_nilai_server(h: float, t: float,
		pulih_hunger_semasa: float = -1.0, pulih_thirsty_semasa: float = -1.0) -> void:
	hunger = clampf(h, 0.0, max_hunger)
	thirsty = clampf(t, 0.0, max_thirsty)
	if pulih_hunger_semasa >= 0.0:
		_pulih_hunger = pulih_hunger_semasa
	if pulih_thirsty_semasa >= 0.0:
		_pulih_thirsty = pulih_thirsty_semasa

func pakai_data_save(data: Dictionary) -> void:
	if data.has("hunger"):
		hunger = clampf(float(data["hunger"]), 0.0, max_hunger)
	if data.has("thirsty"):
		thirsty = clampf(float(data["thirsty"]), 0.0, max_thirsty)
	_pulih_hunger = maxf(float(data.get("pulih_hunger", 0.0)), 0.0)
	_pulih_thirsty = maxf(float(data.get("pulih_thirsty", 0.0)), 0.0)

func data_simpan() -> Dictionary:
	return {
		"hunger": hunger, "thirsty": thirsty,
		"pulih_hunger": _pulih_hunger, "pulih_thirsty": _pulih_thirsty,
	}
