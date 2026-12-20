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
## Flag utama: bila false, Hunger/Thirsty kosong tidak menolak HP.
## Food dan water belum ada dalam game; tukar ke true bila makanan/minuman siap.
const DAMAGE_BILA_KOSONG: bool = false

@export var max_hunger: float = 100.0
@export var max_thirsty: float = 100.0
var hunger: float = 100.0
var thirsty: float = 100.0
## Multiplayer: nilai rasmi dari server; komponen klien tidak menolak/mencederakan.
var rangkaian: bool = false
var _baki_lapar: float = 0.0
var _baki_dahaga: float = 0.0

## Langkah status yang sama untuk SP dan server MP.
## Pulang {hunger, thirsty, baki_lapar, baki_dahaga, kerosakan} dengan
## "kerosakan" = bilangan HP yang perlu ditolak melalui sistem HP sedia ada.
static func langkah(hunger_semasa: float, thirsty_semasa: float,
		baki_lapar: float, baki_dahaga: float, delta: float) -> Dictionary:
	var h: float = clampf(hunger_semasa, 0.0, MAKS)
	var t: float = clampf(thirsty_semasa, 0.0, MAKS)
	var bl: float = maxf(baki_lapar, 0.0)
	var bd: float = maxf(baki_dahaga, 0.0)
	var dt: float = maxf(delta, 0.0)
	if dt > 0.0:
		h = maxf(0.0, h - KADAR_HUNGER * dt)
		t = maxf(0.0, t - KADAR_THIRSTY * dt)
		if h <= 0.0:
			bl += dt
		else:
			bl = 0.0
		if t <= 0.0:
			bd += dt
		else:
			bd = 0.0
	var rosak: int = 0
	if DAMAGE_BILA_KOSONG:
		while bl >= SELANG_KEROSAKAN_LAPAR:
			bl -= SELANG_KEROSAKAN_LAPAR
			rosak += 1
		while bd >= SELANG_KEROSAKAN_DAHAGA:
			bd -= SELANG_KEROSAKAN_DAHAGA
			rosak += 1
	return {
		"hunger": h, "thirsty": t,
		"baki_lapar": bl, "baki_dahaga": bd,
		"kerosakan": rosak,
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
	var hasil: Dictionary = langkah(hunger, thirsty, _baki_lapar, _baki_dahaga, delta)
	hunger = clampf(float(hasil["hunger"]), 0.0, max_hunger)
	thirsty = clampf(float(hasil["thirsty"]), 0.0, max_thirsty)
	_baki_lapar = float(hasil["baki_lapar"])
	_baki_dahaga = float(hasil["baki_dahaga"])
	var rosak: int = int(hasil["kerosakan"])
	if rosak > 0 and hc != null:
		for _i in rosak:
			if bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0:
				break
			hc.call("take_damage", 1.0)
	return rosak

## Terima nilai rasmi hunger/thirsty dari server (multiplayer).
func pakai_nilai_server(h: float, t: float) -> void:
	hunger = clampf(h, 0.0, max_hunger)
	thirsty = clampf(t, 0.0, max_thirsty)

func pakai_data_save(data: Dictionary) -> void:
	if data.has("hunger"):
		hunger = clampf(float(data["hunger"]), 0.0, max_hunger)
	if data.has("thirsty"):
		thirsty = clampf(float(data["thirsty"]), 0.0, max_thirsty)

func data_simpan() -> Dictionary:
	return {"hunger": hunger, "thirsty": thirsty}
