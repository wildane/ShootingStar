extends "res://server/server_lebah.gd"

## Modul kapal server (Part 5): kapal untuk Spaceship dan Mining Ship.
## Server simpan pemilikan, posisi, putaran, HP, tenaga, penunggang, upgrade dan
## inventori kapal. Klien pemandu kira gerakan dan collision sendiri (logik
## singleplayer) lalu hantar posisi; server terus terima dan sebarkan. Lombong,
## drop, HP, tembakan dan inventori kekal diproses di server.

const FAIL_KAPAL := "user://kapal_server.json"
const JARAK_KAPAL := 0.05
const JARAK_DEKAT_KAPAL := 56.0
const JARAK_SCRAP_KAPAL := 28.0
const MASA_SCRAP_KAPAL := 0.9
## Part 14: kapal rosak despawn 10 minit selepas musnah (sama dengan beg).
const MASA_DESPAWN_KAPAL_ROSAK := 600.0
const JARAK_BINA_KAPAL := 140.0
const KAPASITI_KAPAL := 40
const KELAJUAN_KAPAL := 120.0
const PUTARAN_KAPAL := 12.0
const TENAGA_MAKS_KAPAL := 100.0
const HP_MAKS_KAPAL := 50.0
const NAMA_KAPAL_LALAI := "Ship"
const NAMA_KAPAL_MAKS := 16
const TENAGA_GERAK := 2.5
const TENAGA_TEMBAK := 2.8
const TENAGA_PULIH := 6.0
const JEDA_PULIH := 0.6
const JARAK_TEMBAK := 220.0
const SELA_TEMBAK := 1.0
const KELAJUAN_MENARA := 12.0
const TOLERANSI_LARAS := 6.0
const JARAK_LOMBONG := 64.0
const SELA_LOMBONG := 0.5
const JIDAR_MOB := 10.0
const JEJARI_AOE_MOB := 56.0
const HUJUNG_GERUDI := Vector2(0.0, -15.0)
const KEROSAKAN_LOMBONG := 1
const KEROSAKAN_MOB := 3
const KECEPATAN_PELURU := 600.0
const JARAK_MAKS_PELURU := 460.0
const DAMAGE_PELURU := 1.0
const JARAK_HIT_PELURU := 8.0
const SELANG_SIMPAN_KAPAL := 2.0
## Tembus objek lombong (sama dengan MiningShipActual): bila Mining Tool
## hidup, layer objek lombong dibuka dari mask kapal dan kapal hanya boleh
## masuk TEMBUS_MENDALAM px ke dalam batu.
const LAYER_LOMBONG := 8
## Multiplayer: kapal pejal terhadap semua jenis pemain (layer 1) juga,
## bukan hanya dinding/objek seperti singleplayer (154).
const MASK_KAPAL_MP := 154 | 1
const JEJARI_GERAK_KAPAL := 16.0
const TEMBUS_MENDALAM := 8.0
const JIDAR_KELUAR := 0.5
const TOLAK_KELUAR_MAKS := 32.0
const KUMPULAN_MOB := ["enemy", "Raider", "Lebah"]
const UpgradeLombongRef := preload("res://scene/level_3/build_system/Spaceship/UpgradeLombong.gd")
const UpgradeKapalKecilRef := preload("res://scene/level_3/build_system/Spaceship/UpgradeKapalKecil.gd")
const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")

## Badan fizik kapal server. Bentuk dan kumpulan sama seperti kapal singleplayer
## supaya mob (Lebah, Husk/Raider, Piranha, Pufferfish, Boss, GalaxyFish)
## memilih kapal sebagai sasaran dan mencederakan HP kapal, bukan HP pemain.
class KapalBadan extends CharacterBody2D:
	var modul: Node = null
	var id_kapal: int = 0

	## Kapal sedang dipandu? Musuh guna ini untuk tahu kapal ialah sasaran.
	func dipandu() -> bool:
		if modul == null or not is_instance_valid(modul):
			return false
		return bool(modul.call("_kapal_sedang_dipandu", id_kapal))

	## RID badan fizik kapal. Musuh kecualikan RID ini semasa semak penglihatan.
	func rid_badan() -> RID:
		return get_rid()

	## Serangan mob kena badan kapal: tolak HP kapal di server.
	func take_damage(jumlah: float) -> void:
		if modul == null or not is_instance_valid(modul):
			return
		modul.call("_kapal_serang_oleh_mob", id_kapal, jumlah)

const KOS_KAPAL := {
	"kapal_kecil": [
		{"id": "item_0009", "nama": "Steel", "diperlukan": 25,
			"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
			"scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		{"id": "item_0003", "nama": "Raw Silica", "diperlukan": 10,
			"ikon_path": "res://scene/Item/0003RawSilica/Image_495.png",
			"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
	],
	"kapal_lombong": [
		{"id": "item_0009", "nama": "Steel", "diperlukan": 20,
			"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
			"scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		{"id": "item_0003", "nama": "Raw Silica", "diperlukan": 12,
			"ikon_path": "res://scene/Item/0003RawSilica/Image_495.png",
			"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
		{"id": "item_0002", "nama": "Meteorite Ice", "diperlukan": 4,
			"ikon_path": "res://scene/Item/0002MeteoriteIce/Image_393.png",
			"scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn"},
	],
}

var _kapal: Dictionary = {}
## Klien kapal yang sudah diberi amaran "Only one ship..." untuk cubaan
## masuk kilang semasa. Dikeluarkan bila kapal keluar dari kilang.
var _ralat_kilang_aktif: Dictionary = {}
var _kapal_nod: Dictionary = {}
var _kapal_id_seterusnya := 1
var _masa_kapal := 0.0
var _masa_simpan_kapal := 0.0
var _kapal_kotor := false

# ----------------------------------------------------------
# SIMPAN / MUAT
# ----------------------------------------------------------
func _nama_kapal_sah(nilai: String) -> String:
	var teks := ""
	for c in nilai.strip_edges():
		if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
			continue
		if c == " " or c == "\t":
			if teks != "" and not teks.ends_with(" "):
				teks += " "
			continue
		teks += c
	teks = teks.strip_edges()
	if teks.length() > NAMA_KAPAL_MAKS:
		teks = teks.substr(0, NAMA_KAPAL_MAKS).strip_edges()
	if teks == "":
		return NAMA_KAPAL_LALAI
	return teks

func _kapal_norm(d: Dictionary, id: int) -> Dictionary:
	var jenis := str(d.get("jenis", "kapal_kecil"))
	if not KOS_KAPAL.has(jenis):
		jenis = "kapal_kecil"
	var hp_maks := float(d.get("hp_maks", HP_MAKS_KAPAL))
	var tenaga_maks := float(d.get("tenaga_maks", TENAGA_MAKS_KAPAL))
	var simpanan: Array = []
	var mentah = d.get("simpanan", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_simpan := str(e.get("id", ""))
			if ItemDibuangRef.dibuang(id_simpan):
				_kapal_kotor = true
				continue
			var banyak := int(e.get("kuantiti", 0))
			if banyak <= 0:
				continue
			var ikon_simpan := _laluan_ikon_item(e)
			if str(e.get("ikon_path", "")) == "" and ikon_simpan != "":
				_kapal_kotor = true
			var entri_simpan := {
				"id": str(e.get("id", "")),
				"nama": EquipAurora.nama_kanonik(id_simpan, str(e.get("nama", "Item"))),
				"ikon_path": ikon_simpan,
				"scene_path": str(e.get("scene_path", "")),
				"kuantiti": banyak,
			}
			DurabilityRef.siapkan(entri_simpan, e)
			if DurabilityRef.ada(id_simpan) and DurabilityRef.uid(entri_simpan) == "":
				DurabilityRef.pastikan_uid(entri_simpan)
				_kapal_kotor = true
			if StatusPemainRef.adalah_makanan_bertimer(str(e.get("id", ""))):
				StatusPemainRef.muat_tamat_berhenti(entri_simpan, e)
			if (not boleh_stack_item(str(e.get("id", ""))) or DurabilityRef.ada(str(e.get("id", "")))) and banyak > 1:
				for i_banyak in banyak:
					var satu_k: Dictionary = entri_simpan.duplicate(true)
					satu_k["kuantiti"] = 1
					if DurabilityRef.ada(id_simpan):
						if i_banyak == 0:
							DurabilityRef.pastikan_uid(satu_k)
						else:
							satu_k["uid"] = DurabilityRef.uid_baru()
						satu_k["durability"] = DurabilityRef.nilai(entri_simpan)
						simpanan.append(satu_k)
			else:
				simpanan.append(entri_simpan)
	var upgrade: Dictionary = {}
	var mentah_up = d.get("upgrade", {})
	if typeof(mentah_up) == TYPE_DICTIONARY:
		if jenis == "kapal_kecil":
			# Small Spaceship guna 4 cabang upgrade sendiri (5 level).
			for k in mentah_up.keys():
				if UpgradeKapalKecilRef.ID.has(str(k)):
					upgrade[str(k)] = UpgradeKapalKecilRef.hadkan_level(str(k), int(mentah_up[k]))
		else:
			for k in mentah_up.keys():
				# Sama seperti singleplayer: ikut had id (Reinforced Drill sekali).
				upgrade[str(k)] = UpgradeLombongRef.hadkan_level(str(k), int(mentah_up[k]))
	if jenis == "kapal_kecil":
		# Stat terbitan upgrade ialah autoritatif di server (sama formula SP).
		hp_maks = UpgradeKapalKecilRef.hp_maks(int(upgrade.get("hp", 0)))
		tenaga_maks = UpgradeKapalKecilRef.tenaga_maks(int(upgrade.get("tenaga", 0)))
	var pemilik := ""
	var mentah_pemilik = d.get("pemilik", "")
	if typeof(mentah_pemilik) == TYPE_STRING:
		pemilik = mentah_pemilik
	DurabilityRef.pastikan_uid_senarai(simpanan)
	return {
		"id": id,
		"jenis": jenis,
		"nama": _nama_kapal_sah(str(d.get("nama", NAMA_KAPAL_LALAI))),
		"pemilik": pemilik,
		"x": float(d.get("x", 0.0)),
		"y": float(d.get("y", 0.0)),
		"rot": float(d.get("rot", 0.0)),
		"hp": clampf(float(d.get("hp", hp_maks)), 0.0, hp_maks),
		"hp_maks": hp_maks,
		"tenaga": clampf(float(d.get("tenaga", tenaga_maks)), 0.0, tenaga_maks),
		"tenaga_maks": tenaga_maks,
		"rosak": bool(d.get("rosak", false)),
		"rosak_masa": (clampf(float(d.get("rosak_masa", MASA_DESPAWN_KAPAL_ROSAK)), 0.0, MASA_DESPAWN_KAPAL_ROSAK) if bool(d.get("rosak", false)) else 0.0),
		"railgun_aktif": bool(d.get("railgun_aktif", false)),
		"alat_aktif": bool(d.get("alat_aktif", false)),
		"penunggang": int(d.get("penunggang", 0)),
		"simpanan": simpanan,
		"upgrade": upgrade,
		"input": Vector2.ZERO,
		"bergerak": false,
		"vx": 0.0,
		"vy": 0.0,
		"rv": 0.0,
		"input_masa": 0.0,
		"masa_tembak": 0.0,
		"masa_lombong": 0.0,
		"masa_rehat": 0.0,
		"menara": [0.0, 0.0],
		"alat_menyentuh": false,
		"hasil_terkumpul": 0.0,
		"warna": "",
		"warna_alur": "",
		"scrap": bool(d.get("scrap", false)),
		"scrap_masa": float(d.get("scrap_masa", 0.0)),
		"scrap_email": str(d.get("scrap_email", "")),
		"scrap_id": int(d.get("scrap_id", 0)),
	}

func _muat_kapal() -> void:
	_kapal.clear()
	_kapal_nod.clear()
	_kapal_id_seterusnya = 1
	var ada_penunggang_basi := false
	var ada_scrap_terbuang := false
	var ada_upgrade_dibersihkan := false
	if not FileAccess.file_exists(FAIL_KAPAL):
		return
	var f := FileAccess.open(FAIL_KAPAL, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var senarai = data.get("kapal", {})
	if typeof(senarai) != TYPE_DICTIONARY:
		return
	for kunci in senarai.keys():
		var d = senarai[kunci]
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var id := int(d.get("id", int(str(kunci))))
		if id <= 0:
			continue
		var kapal := _kapal_norm(d, id)
		# Data lama dengan level Reinforced Drill > 1 dibersihkan kepada Level 1.
		var mentah_up = d.get("upgrade", {})
		if typeof(mentah_up) == TYPE_DICTIONARY:
			var up_bersih: Dictionary = kapal.get("upgrade", {})
			for k_up in mentah_up.keys():
				if int(mentah_up[k_up]) != int(up_bersih.get(str(k_up), 0)):
					ada_upgrade_dibersihkan = true
		# Kapal yang sudah mula/menamatkan scrap tidak boleh hidup balik selepas
		# server restart; buang dari fail terus.
		if bool(kapal.get("scrap", false)):
			ada_scrap_terbuang = true
			continue
		# Server baru bermula tanpa klien: penunggang tersimpan ialah ID sesi
		# lama yang tidak sah, jadi kosongkan sebelum kapal boleh dinaiki.
		if int(kapal.get("penunggang", 0)) != 0:
			_kapal_reset_penunggang(kapal)
			ada_penunggang_basi = true
		_kapal[id] = kapal
		_kapal_id_seterusnya = maxi(_kapal_id_seterusnya, id + 1)
		_kapal_nod_buat(id, Vector2(float(kapal["x"]), float(kapal["y"])))
	_kapal_id_seterusnya = maxi(_kapal_id_seterusnya, int(data.get("id_seterusnya", 1)))
	if ada_penunggang_basi or ada_scrap_terbuang or ada_upgrade_dibersihkan or _kapal_kotor:
		_kapal_kotor = true
		_simpan_kapal()
	print("[Server] %d kapal dimuatkan" % _kapal.size())

func _simpan_kapal() -> void:
	_kapal_kotor = false
	var senarai := {}
	for id in _kapal.keys():
		var k: Dictionary = _kapal[id]
		senarai[str(id)] = {
			"id": int(id),
			"jenis": str(k["jenis"]),
			"nama": str(k.get("nama", NAMA_KAPAL_LALAI)),
			"pemilik": str(k["pemilik"]),
			"x": float(k["x"]),
			"y": float(k["y"]),
			"rot": float(k["rot"]),
			"hp": float(k["hp"]),
			"hp_maks": float(k["hp_maks"]),
			"tenaga": float(k["tenaga"]),
			"tenaga_maks": float(k["tenaga_maks"]),
			"rosak": bool(k["rosak"]),
			"rosak_masa": float(k.get("rosak_masa", 0.0)),
			"railgun_aktif": bool(k["railgun_aktif"]),
			"alat_aktif": bool(k["alat_aktif"]),
			"penunggang": int(k["penunggang"]),
			"simpanan": k["simpanan"],
			"upgrade": k["upgrade"],
			"scrap": bool(k.get("scrap", false)),
			"scrap_masa": float(k.get("scrap_masa", 0.0)),
			"scrap_email": str(k.get("scrap_email", "")),
			"scrap_id": int(k.get("scrap_id", 0)),
		}
	var f := FileAccess.open(FAIL_KAPAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"id_seterusnya": _kapal_id_seterusnya, "kapal": senarai}))
	f.close()

func _kapal_nod_buat(id: int, pos: Vector2) -> CharacterBody2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var nod := KapalBadan.new()
	nod.name = "KapalServer_%d" % id
	nod.modul = self
	nod.id_kapal = id
	nod.collision_layer = 2
	nod.collision_mask = MASK_KAPAL_MP
	nod.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	nod.add_to_group("Spaceship")
	var bentuk := CollisionShape2D.new()
	# Nama ini diperlukan oleh Lebah._jejari_sasaran(): ia cari anak bernama
	# "CollisionShape2D" untuk jejari badan sasaran (sama seperti kapal SP).
	bentuk.name = "CollisionShape2D"
	var bulatan := CircleShape2D.new()
	bulatan.radius = 16.0
	bentuk.shape = bulatan
	nod.add_child(bentuk)
	nod.position = pos
	_dunia.add_child(nod)
	_kapal_nod[id] = nod
	return nod

# ----------------------------------------------------------
# HANTAR SNAPSHOT
# ----------------------------------------------------------
## Berat kapal = inventori kapal + inventori pemain pemilik (logik kongsi SP).
func _kapal_berat(k: Dictionary) -> float:
	var inv_pemain: Array = _konteks_inventori_email(str(k.get("pemilik", "")))
	var simpanan: Array = k.get("simpanan", []) if typeof(k.get("simpanan", [])) == TYPE_ARRAY else []
	return StatusPemainRef.berat_kapal(simpanan, inv_pemain)

func _kapal_data(k: Dictionary) -> Dictionary:
	var peng := int(k.get("penunggang", 0))
	var hidup := bool(k.get("alat_aktif", false)) and not bool(k.get("rosak", false)) and peng > 0
	var berat: float = _kapal_berat(k)
	var had_berat: float = StatusPemainRef.HAD_BERAT_KAPAL
	return {
		"id": int(k["id"]),
		"jenis": str(k["jenis"]),
		"nama": str(k.get("nama", NAMA_KAPAL_LALAI)),
		"pemilik": str(k["pemilik"]),
		"x": float(k["x"]),
		"y": float(k["y"]),
		"rot": float(k["rot"]),
		"vx": float(k.get("vx", 0.0)),
		"vy": float(k.get("vy", 0.0)),
		"rv": float(k.get("rv", 0.0)),
		"hp": float(k["hp"]),
		"hp_maks": float(k["hp_maks"]),
		"tenaga": float(k["tenaga"]),
		"tenaga_maks": float(k["tenaga_maks"]),
		"rosak": bool(k["rosak"]),
		"baki_rosak": float(k.get("rosak_masa", 0.0)),
		"railgun_aktif": bool(k["railgun_aktif"]),
		"alat_aktif": bool(k["alat_aktif"]),
		"alat_hidup": hidup,
		"alat_menyentuh": bool(k.get("alat_menyentuh", false)),
		"warna": str(k.get("warna", "")),
		"warna_alur": str(k.get("warna_alur", "")),
		"penunggang": str(peng) if peng > 0 else "",
		"menara": k.get("menara", [0.0, 0.0]),
		"simpanan": k["simpanan"],
		"upgrade": k["upgrade"],
		"berat": berat, "berat_had": had_berat,
		"speed_peratus": StatusPemainRef.peratus_kelajuan(berat, had_berat),
	}

func _hantar_kapal() -> void:
	var senarai: Array = []
	for id in _kapal.keys():
		senarai.append(_kapal_data(_kapal[id]))
	var data := {"type": "kapal", "kapal": senarai}
	_hantar_snapshot_semua(data)

func _hantar_kapal_kepada(id: int, penuh: bool = false) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var senarai: Array = []
	for kid in _kapal.keys():
		senarai.append(_kapal_data(_kapal[kid]))
	_hantar_snapshot_kepada(id, {"type": "kapal", "kapal": senarai}, penuh)

# ----------------------------------------------------------
# INVENTORI KAPAL
# ----------------------------------------------------------
func _kapal_entri_simpanan(k: Dictionary, id_item: String) -> Variant:
	for e in k["simpanan"]:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return e
	return null

func _kapal_simpan_tambah(k: Dictionary, item: Dictionary, jumlah: int) -> int:
	if jumlah <= 0:
		return 0
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return 0
	var nama_item := EquipAurora.nama_kanonik(id_item, str(item.get("nama", "Item")))
	if not boleh_stack_item(id_item):
		var masuk := 0
		for i in jumlah:
			if (k["simpanan"] as Array).size() >= KAPASITI_KAPAL:
				break
			var satu_s := {
				"id": id_item,
				"nama": nama_item,
				"ikon_path": _laluan_ikon_item(item),
				"scene_path": str(item.get("scene_path", "")),
				"kuantiti": 1,
			}
			DurabilityRef.siapkan(satu_s, item)
			if DurabilityRef.ada(id_item) and DurabilityRef.uid(satu_s) == "":
				DurabilityRef.pastikan_uid(satu_s)
			(k["simpanan"] as Array).append(satu_s)
			masuk += 1
		if masuk > 0:
			DurabilityRef.pastikan_uid_senarai(k["simpanan"])
			_kapal_kotor = true
		return masuk
	var entri = _kapal_entri_simpanan(k, id_item)
	if entri == null:
		if (k["simpanan"] as Array).size() >= KAPASITI_KAPAL:
			return 0
		entri = {
			"id": id_item,
			"nama": nama_item,
			"ikon_path": _laluan_ikon_item(item),
			"scene_path": str(item.get("scene_path", "")),
			"kuantiti": 0,
		}
		DurabilityRef.siapkan(entri, item)
		if DurabilityRef.ada(id_item) and DurabilityRef.uid(entri) == "":
			DurabilityRef.pastikan_uid(entri)
		(k["simpanan"] as Array).append(entri)
	entri["kuantiti"] = int(entri.get("kuantiti", 0)) + jumlah
	StatusPemainRef.tambah_tamat(entri, jumlah, item.get("masa_tamat", []), -1.0, true)
	DurabilityRef.pastikan_uid_senarai(k["simpanan"])
	_kapal_kotor = true
	return jumlah

## Satu ketukan sah gerudi: pilih drop, kumpul pecahan Harvest Module (sama
## seperti singleplayer MiningShipActual._beri_hasil), simpan dalam inventori
## kapal, kemudian siar popup "+jumlah <nama>" kepada klien. Tiada drop = tiada
## mesej. Pulangkan bilangan item yang benar-benar masuk.
func _kapal_beri_drop(k: Dictionary, drop: Variant, pos: Vector2, id_objek: int = 0,
		dari_mayat: bool = false) -> int:
	if typeof(drop) != TYPE_DICTIONARY or (drop as Dictionary).is_empty():
		return 0
	var jumlah := 1
	var level_harvest := clampi(int((k["upgrade"] as Dictionary).get("harvest_module", 0)), 0, UpgradeLombongRef.LEVEL_MAKS)
	var kadar := UpgradeLombongRef.pengganda_harvest(level_harvest)
	if kadar > 1.0001:
		k["hasil_terkumpul"] = float(k.get("hasil_terkumpul", 0.0)) + kadar
		jumlah = int(floor(float(k["hasil_terkumpul"]) + 0.0001))
		k["hasil_terkumpul"] = maxf(0.0, float(k["hasil_terkumpul"]) - float(jumlah))
	if jumlah <= 0:
		_kapal_kotor = true
		return 0
	var banyak := _kapal_simpan_tambah(k, drop, jumlah)
	if banyak <= 0:
		return 0
	_kapal_kotor = true
	var kesan_drop := {
		"type": "drop", "item": drop, "jumlah": banyak,
		"id": id_objek, "x": pos.x, "y": pos.y,
		"kapal": int(k["id"]), "dari_lombong": true,
	}
	if dari_mayat:
		kesan_drop["dari_mayat"] = true
	_siar_kesan(kesan_drop)
	return banyak

func _kapal_simpan_tolak(k: Dictionary, id_item: String, jumlah: int, dura: int = -1) -> int:
	if jumlah <= 0:
		return 0
	var diambil_total := 0
	var baki := jumlah
	var simpanan_k: Array = k["simpanan"]
	for i in range(simpanan_k.size() - 1, -1, -1):
		if baki <= 0:
			break
		var entri_k = simpanan_k[i]
		if typeof(entri_k) != TYPE_DICTIONARY or str(entri_k.get("id", "")) != id_item:
			continue
		if dura >= 0 and DurabilityRef.ada(id_item) and DurabilityRef.nilai(entri_k) != dura:
			continue
		var ada := int(entri_k.get("kuantiti", 0))
		var ambil := mini(ada, baki)
		if ambil <= 0:
			continue
		entri_k["kuantiti"] = ada - ambil
		StatusPemainRef.potong_tamat(entri_k, ambil)
		baki -= ambil
		diambil_total += ambil
		if int(entri_k.get("kuantiti", 0)) <= 0:
			simpanan_k.remove_at(i)
	if diambil_total > 0:
		_kapal_kotor = true
	return diambil_total

func _inventori_tolak_id(email: String, id_item: String, jumlah: int, dura: int = -1) -> bool:
	if jumlah <= 0:
		return true
	if _inventori_bilangan(email, id_item) < jumlah:
		return false
	var senarai: Array = _konteks_inventori_email(email)
	var baki := jumlah
	for i in range(senarai.size() - 1, -1, -1):
		if baki <= 0:
			break
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		if dura >= 0 and DurabilityRef.ada(id_item) and DurabilityRef.nilai(e) != dura:
			continue
		var ada := int(e.get("kuantiti", 0))
		var ambil := mini(ada, baki)
		e["kuantiti"] = ada - ambil
		StatusPemainRef.potong_tamat(e, ambil)
		baki -= ambil
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()
	return true

func _kapal_pindah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if not _kapal.has(kid):
		_hantar_inventori(id)
		return
	var k: Dictionary = _kapal[kid]
	var rosak := bool(k.get("rosak", false))
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	var arah := str(data.get("arah", ""))
	var indeks_pindah := int(data.get("indeks", -1))
	if int(k.get("penunggang", 0)) != id:
		# Part 14: kapal rosak tiada penunggang; pemain dekat boleh ambil
		# barang dari kapal rosak melalui panel inventori (arah ke_beg).
		# Butang Ship Inventory juga membuka panel kapal sihat berdekatan,
		# jadi pemain berdekatan (<= JARAK_DEKAT_KAPAL) boleh pindah barang.
		var dalam_kapal := bool(_klien[id].get("dalam_kapal", false))
		var boleh_akses := false
		if not dalam_kapal:
			var boleh_rosak := rosak and arah == "ke_beg"
			var boleh_dekat := not rosak
			if boleh_rosak or boleh_dekat:
				var pos_k := Vector2(float(k["x"]), float(k["y"]))
				var pos_p: Vector2 = _klien[id].get("pos", Vector2.ZERO)
				var had := JARAK_BEG if rosak else JARAK_DEKAT_KAPAL
				boleh_akses = pos_p.distance_to(pos_k) <= had
		if not boleh_akses:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
	if id_item == "" or jumlah <= 0 or not (arah == "ke_kapal" or arah == "ke_beg"):
		_hantar_inventori(id)
		_hantar_kapal_kepada(id)
		return
	# Kapal rosak hanya boleh mengeluarkan barang, bukan menerima simpanan.
	if rosak and arah == "ke_kapal":
		_hantar_inventori(id)
		_hantar_kapal_kepada(id)
		return
	if arah == "ke_kapal":
		# Had berat kapal: 500 termasuk inventori pemain pemilik.
		jumlah = StatusPemainRef.kuantiti_ikut_baki_berat(
			_kapal_berat(k), StatusPemainRef.HAD_BERAT_KAPAL, id_item, jumlah)
		if jumlah <= 0:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		var senarai: Array = _konteks_inventori_email(email)
		DurabilityRef.pastikan_uid_senarai(senarai)
		var dura_kirim: int = int(data.get("durability", -1))
		var uid_kirim: String = str(data.get("uid", ""))
		var idx_src: int = -1
		if uid_kirim != "":
			idx_src = DurabilityRef.cari_indeks_uid(senarai, uid_kirim)
			if idx_src >= 0 and str((senarai as Array)[idx_src].get("id", "")) != id_item:
				idx_src = -1
		else:
			idx_src = _cari_indeks_entri_ikut_id(senarai, id_item, indeks_pindah)
			if idx_src >= 0 and DurabilityRef.ada(id_item) and dura_kirim >= 0 \
					and DurabilityRef.nilai(senarai[idx_src]) != dura_kirim:
				idx_src = -1
		var jumpa = null
		if idx_src >= 0:
			jumpa = senarai[idx_src]
			if int(jumpa.get("kuantiti", 0)) < jumlah:
				_hantar_inventori(id)
				_hantar_kapal_kepada(id)
				return
		elif uid_kirim == "":
			for e in senarai:
				if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_kirim >= 0 \
						and DurabilityRef.nilai(e) != dura_kirim:
					continue
				jumpa = e
				break
			if jumpa == null or _inventori_bilangan(email, id_item) < jumlah:
				_hantar_inventori(id)
				_hantar_kapal_kepada(id)
				return
		if jumpa == null:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		if not boleh_stack_item(id_item):
			if (k["simpanan"] as Array).size() + jumlah > KAPASITI_KAPAL:
				_hantar_inventori(id)
				_hantar_kapal_kepada(id)
				return
		elif _kapal_entri_simpanan(k, id_item) == null and (k["simpanan"] as Array).size() >= KAPASITI_KAPAL:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		var masa_ke_kapal: Array = StatusPemainRef.salin_tamat(jumpa, jumlah)
		# Durability dan uid salinan yang dipindah ikut sumber server, bukan
		# nilai klien yang mungkin basi (contoh 100 selepas snapshot lama).
		var dura_ke_kapal: int = DurabilityRef.nilai(jumpa)
		if DurabilityRef.ada(id_item):
			dura_kirim = dura_ke_kapal
		var item_kapal: Dictionary = jumpa.duplicate(true)
		if DurabilityRef.ada(id_item):
			DurabilityRef.set_nilai(item_kapal, dura_ke_kapal)
			DurabilityRef.siapkan(item_kapal, jumpa)
			DurabilityRef.pastikan_uid(item_kapal)
		var ok_tolak: bool = false
		if idx_src >= 0:
			ok_tolak = InventoriSusunRef.tolak_entri_kuantiti(senarai, idx_src, jumlah) == jumlah
			if ok_tolak:
				_inventori_klien[email] = senarai
				_inventori_kotor = true
				_simpan_inventori()
		else:
			ok_tolak = _inventori_tolak_id(email, id_item, jumlah, dura_kirim)
		if not ok_tolak:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		item_kapal["masa_tamat"] = masa_ke_kapal
		_kapal_simpan_tambah(k, item_kapal, jumlah)
	else:
		# Had berat pemain: 100.
		var berat_p: float = StatusPemainRef.berat_senarai(
			_konteks_inventori_email(email))
		jumlah = StatusPemainRef.kuantiti_ikut_baki_berat(
			berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id_item, jumlah)
		if jumlah <= 0:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		var senarai_k: Array = k["simpanan"]
		DurabilityRef.pastikan_uid_senarai(senarai_k)
		var dura_ambil: int = int(data.get("durability", -1))
		var uid_ambil: String = str(data.get("uid", ""))
		var idx_k: int = -1
		if uid_ambil != "":
			idx_k = DurabilityRef.cari_indeks_uid(senarai_k, uid_ambil)
			if idx_k >= 0 and str((senarai_k as Array)[idx_k].get("id", "")) != id_item:
				idx_k = -1
		else:
			idx_k = _cari_indeks_entri_ikut_id(senarai_k, id_item, indeks_pindah)
			if idx_k >= 0 and DurabilityRef.ada(id_item) and dura_ambil >= 0 \
					and DurabilityRef.nilai(senarai_k[idx_k]) != dura_ambil:
				idx_k = -1
		var entri: Variant = null
		var ada_kapal := 0
		if idx_k >= 0:
			entri = senarai_k[idx_k]
			ada_kapal = int(entri.get("kuantiti", 0))
		elif uid_ambil == "":
			for e_k in senarai_k:
				if typeof(e_k) != TYPE_DICTIONARY or str(e_k.get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_ambil >= 0 \
						and DurabilityRef.nilai(e_k) != dura_ambil:
					continue
				if entri == null:
					entri = e_k
				ada_kapal += int(e_k.get("kuantiti", 0))
		if entri == null or ada_kapal < jumlah:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		if DurabilityRef.ada(id_item) and dura_ambil < 0:
			dura_ambil = DurabilityRef.nilai(entri)
		var salinan := DurabilityRef.salin_dura(entri, {
			"id": id_item,
			"nama": str(entri.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri),
			"scene_path": str(entri.get("scene_path", "")),
			"masa_tamat": StatusPemainRef.salin_tamat(entri, jumlah),
		})
		DurabilityRef.siapkan(salinan, entri)
		if DurabilityRef.ada(id_item) and DurabilityRef.uid(salinan) == "":
			DurabilityRef.pastikan_uid(salinan)
		if idx_k >= 0:
			if InventoriSusunRef.tolak_entri_kuantiti(senarai_k, idx_k, jumlah) < jumlah:
				_hantar_inventori(id)
				_hantar_kapal_kepada(id)
				return
			k["simpanan"] = senarai_k
			_kapal_kotor = true
		elif _kapal_simpan_tolak(k, id_item, jumlah, dura_ambil) < jumlah:
			_hantar_inventori(id)
			_hantar_kapal_kepada(id)
			return
		_inventori_tambah(email, salinan, jumlah)
	_hantar_inventori(id)
	_simpan_kapal()
	_hantar_kapal()

## Split separuh stack item dalam inventori kapal. Server semak akses yang
## sama dengan pindah barang dan had kapasiti kapal.
func _kapal_belah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if not _kapal.has(kid):
		_hantar_kapal_kepada(id)
		return
	var k: Dictionary = _kapal[kid]
	var rosak := bool(k.get("rosak", false))
	if int(k.get("penunggang", 0)) != id:
		var dalam_kapal := bool(_klien[id].get("dalam_kapal", false))
		var boleh_akses := false
		if not dalam_kapal:
			var pos_k := Vector2(float(k["x"]), float(k["y"]))
			var pos_p: Vector2 = _klien[id].get("pos", Vector2.ZERO)
			var had := JARAK_BEG if rosak else JARAK_DEKAT_KAPAL
			boleh_akses = pos_p.distance_to(pos_k) <= had
		if not boleh_akses:
			_hantar_kapal_kepada(id)
			return
	var id_item := str(data.get("id", ""))
	var indeks := int(data.get("indeks", -1))
	var jumlah := int(data.get("jumlah", -1))
	var senarai: Array = k.get("simpanan", [])
	var idx: int = _cari_indeks_entri_belah(senarai, id_item, indeks, jumlah)
	if idx >= 0 and InventoriSusunRef.boleh_belah(senarai[idx]) \
			and senarai.size() < KAPASITI_KAPAL:
		var hasil: Dictionary = InventoriSusunRef.belah_entri(senarai, idx)
		if not hasil.is_empty():
			k["simpanan"] = senarai
			_kapal[kid] = k
			_kapal_kotor = true
			_simpan_kapal()
	_hantar_kapal()

## Makanan/minuman hanya boleh di-Use dari inventori Player (grid bawah),
## bukan dari inventori kapal. Tolak permintaan dan hantar semula keadaan.
func _kapal_guna(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	_hantar_inventori(id)
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if _kapal.has(kid):
		_hantar_kapal_kepada(id)

# ----------------------------------------------------------
# MESEJ KLIEN
# ----------------------------------------------------------
## Cipta kapal baharu tanpa potong bahan (bahan sudah dibayar di kilang).
## Pulangkan id kapal, atau 0 bila jenis tidak sah.
func _kapal_cipta(jenis: String, pos: Vector2, pemilik: String) -> int:
	if not KOS_KAPAL.has(jenis):
		return 0
	var kid_baru := _kapal_id_seterusnya
	_kapal_id_seterusnya += 1
	var hp_maks := HP_MAKS_KAPAL
	var k := _kapal_norm({
		"jenis": jenis, "pemilik": pemilik, "x": pos.x, "y": pos.y,
		"hp": hp_maks, "hp_maks": hp_maks,
		"tenaga": TENAGA_MAKS_KAPAL, "tenaga_maks": TENAGA_MAKS_KAPAL,
	}, kid_baru)
	_kapal[kid_baru] = k
	_kapal_nod_buat(kid_baru, pos)
	_kapal_kotor = true
	_simpan_kapal()
	return kid_baru

func _kapal_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var jenis := str(data.get("jenis", ""))
	if not KOS_KAPAL.has(jenis):
		_hantar_inventori(id)
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(pos) > JARAK_BINA_KAPAL:
		_hantar_inventori(id)
		return
	# Kapal hanya boleh dibina di dalam kilang angkasa.
	if has_method("_kapal_dalam_kilang_server") and not bool(call("_kapal_dalam_kilang_server", pos)):
		_hantar_inventori(id)
		return
	for kid in _kapal.keys():
		var kk: Dictionary = _kapal[kid]
		if Vector2(float(kk["x"]), float(kk["y"])).distance_to(pos) < 40.0:
			_hantar_inventori(id)
			return
	var kos: Array = KOS_KAPAL[jenis]
	for item in kos:
		if _inventori_bilangan(email, str(item["id"])) < int(item["diperlukan"]):
			_hantar_inventori(id)
			return
	for item in kos:
		if not _inventori_tolak_id(email, str(item["id"]), int(item["diperlukan"])):
			_hantar_inventori(id)
			return
	var kid_baru := _kapal_cipta(jenis, pos, email)
	if kid_baru <= 0:
		_hantar_inventori(id)
		return
	_hantar_inventori(id)
	_hantar_kapal()
	_siar_kesan({"type": "kesan", "kesan": "kapal_bina", "id": kid_baru,
		"jenis": jenis, "x": pos.x, "y": pos.y})

## Klien sah = masih bersambung dan sudah join dengan email sah.
func _kapal_klien_sah(id: int) -> bool:
	return id > 0 and _klien.has(id) and _email_klien(id) != ""

## Id kapal stabil yang sedang menunggang klien ini (0 jika tiada/rosak).
func _kapal_id_penunggang_klien(id: int) -> int:
	for kid in _kapal.keys():
		var k: Dictionary = _kapal[kid]
		if int(k.get("penunggang", 0)) == id and not bool(k.get("rosak", false)) \
				and not bool(k.get("scrap", false)):
			return int(kid)
	return 0

## Kemas kini rekod lokasi email dengan status dalam kapal (dalam_kapal +
## kapal_id stabil) dan posisi kapal semasa. simpan_segera untuk naik/turun.
func _kapal_kemas_kini_rekod_klien(id: int, simpan_segera: bool = false) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "" or not SkripNetwork.email_sah(email):
		return
	var klien: Dictionary = _klien[id]
	if not bool(klien.get("pos_dihantar", false)):
		return
	var kid := _kapal_id_penunggang_klien(id)
	klien["dalam_kapal"] = kid > 0
	klien["kapal_id"] = kid
	if kid > 0:
		var k: Dictionary = _kapal[kid]
		var pos_k := Vector2(float(k["x"]), float(k["y"]))
		klien["pos"] = pos_k
		klien["pos_dihantar"] = true
		klien["lokasi"] = pos_k
	_lokasi_klien[email] = _rekod_lokasi_dari_klien(klien)
	_kotor = true
	if simpan_segera:
		_simpan_lokasi()

## Pulihkan penunggang daripada rekod lokasi pada join/relog/restart.
## Pulangkan id kapal jika berjaya; 0 jika kapal tiada/rosak/diduduki pemain lain.
func _kapal_pulihkan_penunggang(id: int, rekod: Dictionary) -> int:
	if not _klien.has(id):
		return 0
	var email := _email_klien(id)
	if email == "":
		return 0
	var dalam := bool(rekod.get("dalam_kapal", false))
	var kid := int(rekod.get("kapal_id", 0))
	if not dalam:
		# Klien grace mungkin masih memegang kapal dalam rekod sesi.
		if bool(_klien[id].get("dalam_kapal", false)) and int(_klien[id].get("kapal_id", 0)) > 0:
			dalam = true
			kid = int(_klien[id].get("kapal_id", 0))
		else:
			var kid_semasa := _kapal_id_penunggang_klien(id)
			if kid_semasa > 0:
				dalam = true
				kid = kid_semasa
	if not dalam or kid <= 0 or not _kapal.has(kid):
		return 0
	var k: Dictionary = _kapal[kid]
	if bool(k.get("rosak", false)) or bool(k.get("scrap", false)):
		return 0
	var peng_lama := int(k.get("penunggang", 0))
	if peng_lama != 0 and peng_lama != id:
		if _kapal_klien_sah(peng_lama):
			return 0
		_kapal_reset_penunggang(k)
	# Sama seperti _kapal_naik: penunggang sah, input/gerakan lama dikosongkan.
	k["penunggang"] = id
	k["input"] = Vector2.ZERO
	k["input_masa"] = 0.0
	k["bergerak"] = false
	k["vx"] = 0.0
	k["vy"] = 0.0
	k["rv"] = 0.0
	if str(k.get("jenis", "")) == "kapal_kecil":
		k["railgun_aktif"] = false
		k["masa_tembak"] = 0.0
	if has_method("_dron_off_untuk_kapal"):
		call("_dron_off_untuk_kapal", id)
	var pos_k := Vector2(float(k["x"]), float(k["y"]))
	_klien[id]["dalam_kapal"] = true
	_klien[id]["kapal_id"] = kid
	_klien[id]["pos"] = pos_k
	_klien[id]["pos_dihantar"] = true
	_klien[id]["lokasi"] = pos_k
	_kapal_kotor = true
	_simpan_kapal()
	_lokasi_klien[email] = _rekod_lokasi_dari_klien(_klien[id])
	_simpan_lokasi()
	return kid

## Kosongkan penunggang dan input/gerakan basi pada satu kapal (semua jenis).
func _kapal_reset_penunggang(k: Dictionary) -> void:
	k["penunggang"] = 0
	k["input"] = Vector2.ZERO
	k["input_masa"] = 0.0
	k["bergerak"] = false
	k["vx"] = 0.0
	k["vy"] = 0.0
	k["rv"] = 0.0
	k["alat_aktif"] = false
	k["alat_menyentuh"] = false
	k["masa_lombong"] = 0.0
	k["masa_rehat"] = 0.0
	k["railgun_aktif"] = false

## Bersihkan penunggang yang ID-nya bukan klien sah. Pulangkan true bila berubah.
func _kapal_bersih_penunggang_basi(k: Dictionary) -> bool:
	var peng := int(k.get("penunggang", 0))
	if peng <= 0 or _kapal_klien_sah(peng):
		return false
	_kapal_reset_penunggang(k)
	return true

func _kapal_naik(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var kid := int(data.get("id", data.get("kapal", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if _kapal_bersih_penunggang_basi(k):
		_kapal_kotor = true
		_simpan_kapal()
	if bool(k.get("rosak", false)) or int(k.get("penunggang", 0)) != 0:
		return
	if bool(_klien[id].get("dalam_kapal", false)):
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	if pos_pemain.distance_to(pos_kapal) > JARAK_DEKAT_KAPAL:
		return
	var jenis_kapal := str(k.get("jenis", ""))
	k["penunggang"] = id
	k["input"] = Vector2.ZERO
	k["input_masa"] = 0.0
	k["bergerak"] = false
	k["vx"] = 0.0
	k["vy"] = 0.0
	k["rv"] = 0.0
	_klien[id]["dalam_kapal"] = true
	_klien[id]["kapal_id"] = kid
	_klien[id]["id_lapisan_kawasan"] = 0
	_klien[id]["pos"] = pos_kapal
	_klien[id]["pos_dihantar"] = true
	# Kapal kecil: bila pemain naik, senjata kapal (rail gun) sentiasa OFF.
	# Dron pemain juga dipaksa OFF dan dikunci OFF sepanjang dalam kapal.
	if jenis_kapal == "kapal_kecil":
		k["railgun_aktif"] = false
		k["masa_tembak"] = 0.0
	if has_method("_dron_off_untuk_kapal"):
		call("_dron_off_untuk_kapal", id)
	_kapal_kotor = true
	_simpan_kapal()
	_kapal_kemas_kini_rekod_klien(id, true)
	_hantar_kapal()
	# Siar animasi teleport naik kapal kepada pemandu dan semua pemerhati.
	_siar_kesan({
		"type": "kesan", "kesan": "kapal_naik", "id": str(id),
		"kapal": kid, "jenis": jenis_kapal,
		"x": pos_pemain.x, "y": pos_pemain.y,
		"nx": pos_kapal.x, "ny": pos_kapal.y,
	})
	# Bunyi palka sama seperti singleplayer; pemandu sudah main sendiri.
	siar_bunyi("kapal_board", pos_kapal, -6.0, 1.0, false, id)
	if has_method("_hantar_world"):
		call("_hantar_world")

func _kapal_klien_keluar(id: int) -> void:
	var berubah := false
	# Semak semua kapal (semua jenis): buang penunggang basi id ini walaupun
	# kapal_id klien tidak sepadan atau klien sudah tiada dalam senarai.
	for kid in _kapal.keys():
		var k: Dictionary = _kapal[kid]
		if int(k.get("penunggang", 0)) == id:
			_kapal_reset_penunggang(k)
			berubah = true
	if _klien.has(id):
		_klien[id]["dalam_kapal"] = false
		_klien[id]["kapal_id"] = 0
	if has_method("_dron_off_untuk_kapal"):
		call("_dron_off_untuk_kapal", id)
	if berubah:
		_kapal_kotor = true
		_simpan_kapal()

## Keluarkan pemain dari kapal tanpa menukar posisi kapal atau posisi pemain
## (posisi respawn ditetapkan oleh pemanggil). Digunakan semasa respawn.
func _kapal_keluar_untuk_respawn(id: int) -> void:
	var berubah := false
	for kid in _kapal.keys():
		var k: Dictionary = _kapal[kid]
		if int(k.get("penunggang", 0)) == id:
			k["penunggang"] = 0
			k["input"] = Vector2.ZERO
			k["input_masa"] = 0.0
			k["bergerak"] = false
			k["vx"] = 0.0
			k["vy"] = 0.0
			k["rv"] = 0.0
			k["alat_aktif"] = false
			k["alat_menyentuh"] = false
			k["masa_lombong"] = 0.0
			k["railgun_aktif"] = false
			berubah = true
	if _klien.has(id):
		_klien[id]["dalam_kapal"] = false
		_klien[id]["kapal_id"] = 0
		_kapal_kemas_kini_rekod_klien(id, true)
	if has_method("_dron_off_untuk_kapal"):
		call("_dron_off_untuk_kapal", id)
	if berubah:
		_kapal_kotor = true
		_simpan_kapal()

## Benar bila klien ini sedang menunggang kapal yang sah (penunggang == id).
func _kapal_klien_sedang_memandu(id: int) -> bool:
	for kid in _kapal.keys():
		var k: Dictionary = _kapal[kid]
		if int(k.get("penunggang", 0)) == id and not bool(k.get("rosak", false)):
			return true
	return false

## Benar bila klien sedang berada dalam mana-mana kapal (semua jenis kapal).
## Guna penunggang kapal sebagai rujukan utama; bendera dalam_kapal klien
## hanya tambahan supaya keadaan sementara semasa naik/turun tetap dilindungi.
func _kapal_klien_dalam_kapal(id: int) -> bool:
	if _klien.has(id) and bool(_klien[id].get("dalam_kapal", false)):
		return true
	for kid in _kapal.keys():
		if int(_kapal[kid].get("penunggang", 0)) == id:
			return true
	return false

## Mesej tindakan bina/rancang yang mesti disekat semasa pemain dalam kapal.
func _mesej_bina_disekat_kapal(jenis: String) -> bool:
	if jenis == "build_tap" or jenis == "build_cancel_padam" \
			or jenis == "build_cancel_rancang" or jenis == "build_cancel_baiki" \
			or jenis == "bina_mula":
		return true
	return jenis.ends_with("_plan") or jenis.ends_with("_plan_hapus") \
		or jenis.ends_with("_bina") or jenis.ends_with("_repair") \
		or jenis.ends_with("_demolish")

func _kapal_keluar(id: int, _data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var kid := int(_klien[id].get("kapal_id", 0))
	var berjaya := false
	var pos_kapal := Vector2.ZERO
	var pos_keluar := Vector2.ZERO
	var jenis_kapal := ""
	if _kapal.has(kid):
		var k: Dictionary = _kapal[kid]
		if int(k.get("penunggang", 0)) == id:
			pos_kapal = Vector2(float(k["x"]), float(k["y"]))
			jenis_kapal = str(k.get("jenis", ""))
			k["penunggang"] = 0
			k["input"] = Vector2.ZERO
			k["bergerak"] = false
			k["vx"] = 0.0
			k["vy"] = 0.0
			k["rv"] = 0.0
			k["alat_aktif"] = false
			k["alat_menyentuh"] = false
			k["masa_lombong"] = 0.0
			k["railgun_aktif"] = false
			pos_keluar = pos_kapal + Vector2(0.0, 26.0)
			_klien[id]["pos"] = pos_keluar
			_klien[id]["pos_dihantar"] = true
			_kapal_kotor = true
			_simpan_kapal()
			berjaya = true
	_klien[id]["dalam_kapal"] = false
	_klien[id]["kapal_id"] = 0
	if berjaya:
		_klien[id]["lokasi"] = pos_keluar
	if has_method("_dron_off_untuk_kapal"):
		call("_dron_off_untuk_kapal", id)
	_kapal_kemas_kini_rekod_klien(id, true)
	_hantar_kapal()
	if berjaya:
		# Siar animasi teleport keluar kapal kepada pemandu dan semua pemerhati.
		_siar_kesan({
			"type": "kesan", "kesan": "kapal_keluar", "id": str(id),
			"kapal": kid, "jenis": jenis_kapal,
			"x": pos_kapal.x, "y": pos_kapal.y,
			"nx": pos_keluar.x, "ny": pos_keluar.y,
		})
		# Bunyi palka sama seperti singleplayer; pemandu sudah main sendiri.
		siar_bunyi("kapal_unboard", pos_kapal, -6.0, 1.0, false, id)
	if has_method("_hantar_world"):
		call("_hantar_world")

## Kapal dilayan sebagai sasaran mob hanya bila ada penunggang dan belum rosak.
func _kapal_sedang_dipandu(id: int) -> bool:
	if not _kapal.has(id):
		return false
	var k: Dictionary = _kapal[id]
	return int(k.get("penunggang", 0)) > 0 and not bool(k.get("rosak", false))

## Serangan mob pada badan kapal server. HP kapal ditolak (pemain tidak
## cedera); bila HP habis kapal rosak dan penunggang diturunkan, sama seperti
## SpaceshipActual._rosakkan_kapal() dalam singleplayer.
func _kapal_serang_oleh_mob(id: int, jumlah: float) -> void:
	if not _kapal.has(id):
		return
	var k: Dictionary = _kapal[id]
	if bool(k.get("rosak", false)):
		return
	var dmg := maxf(0.0, jumlah)
	if dmg <= 0.0:
		return
	k["hp"] = maxf(0.0, float(k["hp"]) - dmg)
	_kapal_kotor = true
	if float(k["hp"]) <= 0.0:
		_kapal_rosakkan_oleh_mob(k)
	_simpan_kapal()
	_hantar_kapal()
	# Nombor damage sama seperti singleplayer: satu event bagi setiap HP turun,
	# disiarkan kepada semua klien (pemilik dan pemerhati).
	_siar_kesan({
		"type": "kesan", "kesan": "kapal_kerosakan",
		"id": str(int(k["id"])), "kapal": int(k["id"]),
		"x": float(k["x"]), "y": float(k["y"]),
		"damage": dmg, "hp": float(k["hp"]),
		"hp_maks": float(k.get("hp_maks", HP_MAKS_KAPAL)),
		"rosak": bool(k.get("rosak", false)),
	})

func _kapal_rosakkan_oleh_mob(k: Dictionary) -> void:
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	k["rosak"] = true
	k["rosak_masa"] = MASA_DESPAWN_KAPAL_ROSAK
	k["hp"] = 0.0
	# Sama seperti singleplayer: pecahan Harvest Module terkumpul dikosongkan.
	k["hasil_terkumpul"] = 0.0
	k["railgun_aktif"] = false
	k["alat_aktif"] = false
	k["alat_menyentuh"] = false
	k["masa_lombong"] = 0.0
	k["input"] = Vector2.ZERO
	k["input_masa"] = 0.0
	k["bergerak"] = false
	k["vx"] = 0.0
	k["vy"] = 0.0
	k["rv"] = 0.0
	var peng := int(k.get("penunggang", 0))
	k["penunggang"] = 0
	var pos_keluar := pos_kapal + Vector2(0.0, 26.0)
	if peng > 0 and _klien.has(peng):
		_klien[peng]["pos"] = pos_keluar
		_klien[peng]["pos_dihantar"] = true
		_klien[peng]["lokasi"] = pos_keluar
		_klien[peng]["dalam_kapal"] = false
		_klien[peng]["kapal_id"] = 0
		_kapal_kemas_kini_rekod_klien(peng, true)
		if has_method("_dron_off_untuk_kapal"):
			call("_dron_off_untuk_kapal", peng)
	# Bunyi kapal musnah sama seperti SpaceshipActual._rosakkan_kapal singleplayer.
	Sfx.mainkan_di("roboh_siap", pos_kapal, -4.0)
	if peng > 0:
		# Pemerhati nampak penunggang keluar dari kapal musnah seperti keluar biasa.
		_siar_kesan({
			"type": "kesan", "kesan": "kapal_keluar", "id": str(peng),
			"kapal": int(k["id"]), "jenis": str(k.get("jenis", "")),
			"x": pos_kapal.x, "y": pos_kapal.y,
			"nx": pos_keluar.x, "ny": pos_keluar.y,
		})
	if has_method("_hantar_world"):
		call("_hantar_world")

func _kapal_input(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var kid := int(data.get("id", data.get("kapal", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if int(k.get("penunggang", 0)) != id:
		return
	var arah := Vector2.ZERO
	var mentah = data.get("arah", [])
	if typeof(mentah) == TYPE_ARRAY and mentah.size() >= 2:
		arah = Vector2(float(mentah[0]), float(mentah[1]))
	elif typeof(mentah) == TYPE_DICTIONARY:
		arah = Vector2(float(mentah.get("x", 0.0)), float(mentah.get("y", 0.0)))
	if arah.length() > 1.0:
		arah = arah.normalized()
	k["input"] = arah
	k["input_masa"] = Time.get_ticks_msec() / 1000.0

## Klien pemandu hantar posisi/putaran kapal sendiri. Server terus terima
## untuk semua jenis kapal tanpa semakan gerakan (tiada had laju/teleport/
## collision); hanya pastikan klien ialah penunggang sah kapal itu.
func _kapal_pos(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var kid := int(data.get("id", data.get("kapal", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if int(k.get("penunggang", 0)) != id:
		return
	if bool(k.get("rosak", false)) or bool(k.get("scrap", false)):
		return
	# Berat > had kapal: tidak boleh bergerak (logik sama singleplayer).
	if StatusPemainRef.faktor_kelajuan(_kapal_berat(k), StatusPemainRef.HAD_BERAT_KAPAL) <= 0.0:
		k["bergerak"] = false
		k["vx"] = 0.0
		k["vy"] = 0.0
		k["rv"] = 0.0
		k["input"] = Vector2.ZERO
		return
	var pos := Vector2(float(data.get("x", k["x"])), float(data.get("y", k["y"])))
	# Sempadan TheAquaHusk: server tolak pergerakan kapal yang cuba masuk.
	if not SuluhanRef.server_kapal_boleh(self, pos):
		return
	# Server juga menghalang kapal kedua masuk kilang: tolak posisi baharu
	# bila kapal belum di dalam kilang itu dan sudah ada kapal lain di sana.
	if has_method("_factory_pusat_untuk_titik") and has_method("_factory_bil_kapal"):
		var pos_lama := Vector2(float(k["x"]), float(k["y"]))
		var pusat_lama: Vector2 = call("_factory_pusat_untuk_titik", pos_lama)
		var pusat_baru: Vector2 = call("_factory_pusat_untuk_titik", pos)
		if is_finite(pusat_baru.x) and is_finite(pusat_baru.y):
			var masuk_kilang: bool = not is_finite(pusat_lama.x) \
				or not is_finite(pusat_lama.y) \
				or pusat_lama.distance_to(pusat_baru) > 0.01
			if masuk_kilang and int(call("_factory_bil_kapal", pusat_baru)) >= 1:
				if not bool(_ralat_kilang_aktif.get(kid, false)):
					_ralat_kilang_aktif[kid] = true
					_hantar(id, {"type": "kesan", "kesan": "factory_ralat",
						"mesej": "Only one ship can be inside the Space Factory."})
				return
			_ralat_kilang_aktif.erase(kid)
		else:
			_ralat_kilang_aktif.erase(kid)
	k["x"] = pos.x
	k["y"] = pos.y
	k["rot"] = float(data.get("rot", k["rot"]))
	k["vx"] = float(data.get("vx", 0.0))
	k["vy"] = float(data.get("vy", 0.0))
	k["rv"] = float(data.get("rv", 0.0))
	k["bergerak"] = bool(data.get("bergerak", false))
	k["input_masa"] = Time.get_ticks_msec() / 1000.0
	k["input"] = Vector2.ZERO
	_klien[id]["pos"] = pos
	_klien[id]["pos_dihantar"] = true
	_klien[id]["dalam_kapal"] = true
	_klien[id]["kapal_id"] = kid
	# Simpan rekod lokasi secara berkala bila kapal bergerak jauh (2 px).
	var lokasi_lama: Vector2 = _klien[id].get("lokasi", pos)
	if pos.distance_to(lokasi_lama) >= JARAK_SIMPAN_LOKASI:
		_kapal_kemas_kini_rekod_klien(id)
	var nod = _kapal_nod.get(kid)
	if nod != null and is_instance_valid(nod) and nod is Node2D:
		(nod as Node2D).global_position = pos
	_kapal_kotor = true
	# Siarkan serta-merta supaya kapal bergerak lancar di semua klien lain.
	_hantar_kapal()

func _kapal_alat(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var kid := int(data.get("id", data.get("kapal", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if int(k.get("penunggang", 0)) != id or str(k.get("jenis", "")) != "kapal_lombong":
		return
	if bool(k.get("rosak", false)):
		return
	k["alat_aktif"] = bool(data.get("aktif", not bool(k.get("alat_aktif", false))))
	if not bool(k["alat_aktif"]):
		k["alat_menyentuh"] = false
		k["masa_lombong"] = 0.0
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_kapal()
	# Bunyi butang Mining Tool sama seperti singleplayer, didengar semua klien.
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	var bunyi := "railgun_on" if bool(k["alat_aktif"]) else "railgun_off"
	siar_bunyi(bunyi, pos_kapal, -6.0, 1.0, false, -1)

func _kapal_railgun(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var kid := int(data.get("id", data.get("kapal", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if int(k.get("penunggang", 0)) != id or str(k.get("jenis", "")) != "kapal_kecil":
		return
	if bool(k.get("rosak", false)):
		return
	k["railgun_aktif"] = bool(data.get("aktif", not bool(k.get("railgun_aktif", true))))
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_kapal()
	# Bunyi butang rail gun sama seperti singleplayer, didengar semua klien.
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	var bunyi := "railgun_on" if bool(k["railgun_aktif"]) else "railgun_off"
	siar_bunyi(bunyi, pos_kapal, -6.0, 1.0, false, -1)

## Hantar mesej upgrade (berjaya/gagal) kepada klien yang meminta sahaja.
func _kapal_upgrade_hantar(id: int, kid: int, up: String, level: int, berjaya: bool, mesej: String) -> void:
	if not _klien.has(id):
		return
	_hantar(id, {
		"type": "kesan",
		"kesan": "kapal_upgrade_siap" if berjaya else "kapal_upgrade_ralat",
		"kapal": kid, "upgrade": up, "level": level, "mesej": mesej,
	})

## Semakan kilang untuk upgrade: kapal mesti di dalam sesebuah kilang dan
## kilang itu hanya boleh mengandungi SATU kapal (semua jenis).
func _kapal_kilang_ralat(k: Dictionary) -> String:
	if not has_method("_factory_pusat_untuk_titik") or not has_method("_factory_bil_kapal"):
		return ""
	var pos := Vector2(float(k.get("x", 0.0)), float(k.get("y", 0.0)))
	var pusat: Vector2 = call("_factory_pusat_untuk_titik", pos)
	if not is_finite(pusat.x) or not is_finite(pusat.y):
		return "Upgrade is only available inside a Space Factory."
	if int(call("_factory_bil_kapal", pusat)) > 1:
		return "Only one ship can be inside the Space Factory."
	return ""

## Upgrade Small Spaceship (MP): semua pemain boleh upgrade kapal dalam kilang.
## Server sahkan kapal tidak rosak, had level, jarak pemain dan baki bahan.
## Bahan ditolak dari inventori pemain, level disimpan pada kapal dan snapshot
## disiarkan kepada semua klien.
func _kapal_upgrade_kecil(id: int, email: String, k: Dictionary, up: String) -> void:
	var kid := int(k.get("id", 0))
	if not UpgradeKapalKecilRef.ID.has(up):
		return
	var arus := UpgradeKapalKecilRef.hadkan_level(up, int((k["upgrade"] as Dictionary).get(up, 0)))
	(k["upgrade"] as Dictionary)[up] = arus
	if bool(k.get("rosak", false)):
		_kapal_upgrade_hantar(id, kid, up, arus, false, "Ship is damaged. Repair it before upgrading.")
		return
	if arus >= UpgradeKapalKecilRef.level_maks(up):
		_kapal_upgrade_hantar(id, kid, up, arus, false, "Maximum level reached.")
		return
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO) if _klien.has(id) else Vector2.ZERO
	if pos_pemain.distance_to(Vector2(float(k["x"]), float(k["y"]))) > JARAK_BINA_KAPAL:
		_kapal_upgrade_hantar(id, kid, up, arus, false, "Too far from the ship.")
		return
	# Upgrade hanya di Space Factory dan hanya bila kilang ada satu kapal.
	var ralat_kilang: String = _kapal_kilang_ralat(k)
	if ralat_kilang != "":
		_kapal_upgrade_hantar(id, kid, up, arus, false, ralat_kilang)
		return
	var kos: Array = UpgradeKapalKecilRef.kos_untuk_naik(up, arus)
	if kos.is_empty():
		return
	var kurang: Array[String] = []
	for item in kos:
		var perlu := int(item["diperlukan"])
		var ada := _inventori_bilangan(email, str(item["id"]))
		if ada < perlu:
			kurang.append("%d %s" % [perlu - ada, str(item.get("nama", item["id"]))])
	if not kurang.is_empty():
		_kapal_upgrade_hantar(id, kid, up, arus, false, "Not enough materials: need %s." % ", ".join(kurang))
		_hantar_inventori(id)
		return
	for item in kos:
		if not _inventori_tolak_id(email, str(item["id"]), int(item["diperlukan"])):
			_hantar_inventori(id)
			_kapal_upgrade_hantar(id, kid, up, arus, false, "Not enough materials.")
			return
	var baharu := arus + 1
	(k["upgrade"] as Dictionary)[up] = baharu
	var lvl_hp := int((k["upgrade"] as Dictionary).get("hp", 0))
	var lvl_tenaga := int((k["upgrade"] as Dictionary).get("tenaga", 0))
	k["hp_maks"] = UpgradeKapalKecilRef.hp_maks(lvl_hp)
	k["tenaga_maks"] = UpgradeKapalKecilRef.tenaga_maks(lvl_tenaga)
	if up == "hp":
		k["hp"] = float(k["hp_maks"])
	elif up == "tenaga":
		k["tenaga"] = float(k["tenaga_maks"])
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_inventori(id)
	_hantar_kapal()
	_kapal_upgrade_hantar(id, kid, up, baharu, true,
		"%s upgraded to Lv %d." % [UpgradeKapalKecilRef.nama(up), baharu])

## Damage setiap peluru rail gun kapal kecil ikut level upgrade Kerosakan.
func _kapal_kerosakan_peluru(k: Dictionary) -> float:
	if str(k.get("jenis", "")) == "kapal_kecil":
		var lvl := int((k["upgrade"] as Dictionary).get("kerosakan", 0))
		return UpgradeKapalKecilRef.kerosakan(lvl)
	return DAMAGE_PELURU

func _kapal_nama(id: int, data: Dictionary) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if bool(k.get("scrap", false)):
		return
	var nama := _nama_kapal_sah(str(data.get("nama", NAMA_KAPAL_LALAI)))
	if str(k.get("nama", NAMA_KAPAL_LALAI)) == nama:
		return
	k["nama"] = nama
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_kapal()

func _kapal_upgrade(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if bool(k.get("scrap", false)):
		return
	var up := str(data.get("upgrade", ""))
	if str(k.get("jenis", "")) == "kapal_kecil":
		_kapal_upgrade_kecil(id, email, k, up)
		return
	if str(k.get("jenis", "")) != "kapal_lombong":
		return
	if not ["gerudi", "efisien_tenaga", "reinforced_hull", "harvest_module", "power_drill"].has(up):
		return
	var arus := UpgradeLombongRef.hadkan_level(up, int((k["upgrade"] as Dictionary).get(up, 0)))
	(k["upgrade"] as Dictionary)[up] = arus
	if arus >= UpgradeLombongRef.level_maks(up):
		return
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO) if _klien.has(id) else Vector2.ZERO
	if pos_pemain.distance_to(Vector2(float(k["x"]), float(k["y"]))) > JARAK_BINA_KAPAL:
		return
	# Upgrade hanya di kilang angkasa dengan satu kapal sahaja.
	var ralat_kilang: String = _kapal_kilang_ralat(k)
	if ralat_kilang != "":
		_kapal_upgrade_hantar(id, kid, up, arus, false, ralat_kilang)
		return
	var kos: Array = UpgradeLombongRef.kos_untuk_naik(up, arus)
	if kos.is_empty():
		return
	for item in kos:
		if _inventori_bilangan(email, str(item["id"])) < int(item["diperlukan"]):
			_hantar_inventori(id)
			return
	for item in kos:
		if not _inventori_tolak_id(email, str(item["id"]), int(item["diperlukan"])):
			_hantar_inventori(id)
			return
	(k["upgrade"] as Dictionary)[up] = arus + 1
	if up == "reinforced_hull":
		k["hp_maks"] = HP_MAKS_KAPAL + UpgradeLombongRef.hp_maks(arus + 1) - 50.0
		k["hp"] = float(k["hp_maks"])
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_inventori(id)
	_hantar_kapal()

func _kapal_baiki(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var kid := int(data.get("kapal", data.get("kapal_id", 0)))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if bool(k.get("scrap", false)):
		return
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO) if _klien.has(id) else Vector2.ZERO
	if pos_pemain.distance_to(Vector2(float(k["x"]), float(k["y"]))) > JARAK_BINA_KAPAL:
		return
	# Repair hanya di kilang angkasa (sama seperti singleplayer).
	if has_method("_kapal_dalam_kilang_server") and not bool(call("_kapal_dalam_kilang_server", Vector2(float(k["x"]), float(k["y"])))):
		return
	var maks := float(k["hp_maks"])
	var hp_semasa := float(k["hp"])
	var rosak := bool(k.get("rosak", false))
	var nisbah := clampf((maks - hp_semasa) / maks, 0.0, 1.0) if maks > 0.0 else 0.0
	if rosak and hp_semasa <= 0.0:
		nisbah = 1.0
	if nisbah <= 0.0:
		return
	var kos: Array = []
	for item in KOS_KAPAL[str(k["jenis"])]:
		var perlu := roundi(float(item["diperlukan"]) * nisbah)
		if perlu > 0:
			kos.append({"id": str(item["id"]), "diperlukan": perlu})
	for item in kos:
		if _inventori_bilangan(email, str(item["id"])) < int(item["diperlukan"]):
			_hantar_inventori(id)
			return
	for item in kos:
		if not _inventori_tolak_id(email, str(item["id"]), int(item["diperlukan"])):
			_hantar_inventori(id)
			return
	k["hp"] = maks
	k["rosak"] = false
	k["rosak_masa"] = 0.0
	k["railgun_aktif"] = true
	k["alat_aktif"] = false
	k["alat_menyentuh"] = false
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_inventori(id)
	_hantar_kapal()

## Scrap kapal musnah (HP 0): semua pemain boleh buat di luar kilang,
## hanya bila dekat, tidak dalam kapal lain, dan kapal belum rosak/discrap.
## Server mainkan masa animasi yang sama dengan singleplayer sebelum buang
## kapal dan pulangkan 10% bahan binaan kepada pemain yang menekan Scrap.
func _kapal_scrap(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var kid := int(data.get("kapal", data.get("kapal_id", data.get("id", 0))))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	# Scrap hanya untuk kapal rosak (HP <= 0), bukan kapal sihat atau yang
	# sudah mula discrap (halang scrap kedua / ganjaran berganda).
	if bool(k.get("scrap", false)) or not bool(k.get("rosak", false)) \
			or float(k.get("hp", 0.0)) > 0.0:
		return
	if int(k.get("penunggang", 0)) != 0 or _kapal_klien_dalam_kapal(id):
		return
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	if pos_pemain.distance_to(pos_kapal) > JARAK_SCRAP_KAPAL:
		return
	if has_method("_kapal_dalam_kilang_server") and bool(call("_kapal_dalam_kilang_server", pos_kapal)):
		return
	var nod_sasaran: Node = null
	var nod_kapal = _kapal_nod.get(kid)
	if nod_kapal is Node and is_instance_valid(nod_kapal):
		nod_sasaran = nod_kapal as Node
	if SuluhanRef.server_tolak_aksi_gelap(self, id, "scrap", pos_kapal, nod_sasaran):
		return
	k["scrap"] = true
	k["scrap_masa"] = MASA_SCRAP_KAPAL
	k["scrap_email"] = email
	k["scrap_id"] = id
	_kapal_kotor = true
	_simpan_kapal()
	_siar_kesan({
		"type": "kesan", "kesan": "kapal_scrap", "kapal": kid,
		"jenis": str(k.get("jenis", "")), "x": pos_kapal.x, "y": pos_kapal.y,
	})

func _kapal_selesai_scrap(kid: int, k: Dictionary) -> void:
	if not _kapal.has(kid):
		return
	# Semak semula keadaan kapal: hanya kapal rosak yang benar-benar mula
	# discrap boleh diselesaikan, dan keadaan dikemas kini sekali sahaja.
	var semasa: Dictionary = _kapal[kid]
	if not bool(semasa.get("scrap", false)):
		return
	if not bool(semasa.get("rosak", false)) or float(semasa.get("hp", 0.0)) > 0.0:
		semasa["scrap"] = false
		semasa["scrap_masa"] = 0.0
		_kapal_kotor = true
		_simpan_kapal()
		return
	var email := str(semasa.get("scrap_email", ""))
	var actor := int(semasa.get("scrap_id", 0))
	var jenis := str(semasa.get("jenis", "kapal_kecil"))
	var pos_kapal := Vector2(float(semasa.get("x", 0.0)), float(semasa.get("y", 0.0)))
	# Part 14: barang yang belum diambil jatuh sebagai beg di tepi kapal,
	# tidak bertindih dengan badan kapal, pemain atau entiti lain.
	if typeof(semasa.get("simpanan", null)) == TYPE_ARRAY and not (semasa.get("simpanan", []) as Array).is_empty():
		# Beg kapal musnah mesti di coordinate tepat lokasi kapal.
		_beg_spawn(pos_kapal, semasa.get("simpanan", []))
	# Kosongkan dan buang kapal dahulu daripada state, nod dan fail. Ini
	# menghalang scrap kedua / ganjaran berganda walaupun ada permintaan
	# lewat atau server restart selepas ini.
	semasa["hp"] = 0.0
	semasa["penunggang"] = 0
	semasa["x"] = 0.0
	semasa["y"] = 0.0
	var nod = _kapal_nod.get(kid)
	_kapal_nod.erase(kid)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_kapal.erase(kid)
	for cid in _klien.keys():
		if int(_klien[cid].get("kapal_id", 0)) == kid:
			_klien[cid]["dalam_kapal"] = false
			_klien[cid]["kapal_id"] = 0
			_klien[cid]["lokasi"] = _klien[cid].get("pos", Vector2.ZERO)
			_kapal_kemas_kini_rekod_klien(int(cid))
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_kapal()
	_siar_kesan({
		"type": "kesan", "kesan": "kapal_hapus", "kapal": kid,
		"jenis": jenis, "x": pos_kapal.x, "y": pos_kapal.y,
	})
	if has_method("_hantar_world"):
		call("_hantar_world")
	# Ganjaran 10% bahan binaan asal (bug 26) diberikan sekali selepas
	# kapal benar-benar hilang.
	var pulangan: Array = []
	if email != "" and KOS_KAPAL.has(jenis):
		for item in KOS_KAPAL[jenis]:
			var asal := int(item.get("diperlukan", 0))
			var banyak := int(floor(float(asal * 10) / 100.0))
			if banyak <= 0:
				continue
			_inventori_tambah(email, {
				"id": str(item.get("id", "")),
				"nama": str(item.get("nama", "Item")),
				"ikon_path": _laluan_ikon_item(item),
				"scene_path": str(item.get("scene_path", "")),
			}, banyak)
			pulangan.append({
				"id": str(item.get("id", "")),
				"nama": str(item.get("nama", "Item")),
				"ikon_path": _laluan_ikon_item(item),
				"scene_path": str(item.get("scene_path", "")),
				"jumlah": banyak,
			})
		if _klien.has(actor) and _email_klien(actor) == email:
			_hantar_inventori(actor)
			if not pulangan.is_empty():
				# Popup hasil scrap hanya untuk pemain yang menekan Scrap,
				# sama seperti BahanBinaan.pulangkan_senarai singleplayer.
				_hantar(actor, {
					"type": "kesan", "kesan": "kapal_scrap_siap",
					"kapal": kid, "jenis": jenis,
					"x": pos_kapal.x, "y": pos_kapal.y,
					"items": pulangan,
				})

# ----------------------------------------------------------
# TEMBAKAN KAPAL (dipanggil daripada server_lebah._ship_shot)
# ----------------------------------------------------------
func _kapal_ship_shot(id_klien: int, data: Dictionary) -> void:
	if not _klien.has(id_klien):
		return
	var klien: Dictionary = _klien[id_klien]
	if not bool(klien.get("siap", false)):
		return
	var email := _email_klien(id_klien)
	if email == "":
		return
	var kid := int(klien.get("kapal_id", 0))
	if not _kapal.has(kid):
		return
	var k: Dictionary = _kapal[kid]
	if int(k.get("penunggang", 0)) != id_klien or str(k.get("jenis", "")) != "kapal_kecil":
		return
	if bool(k.get("rosak", false)) or not bool(k.get("railgun_aktif", true)):
		return
	if float(k.get("tenaga", 0.0)) < TENAGA_TEMBAK or float(k.get("masa_tembak", 0.0)) > 0.0:
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	var id_musuh := int(data.get("id", 0))
	var musuh := _cari_musuh_node(id_musuh)
	if musuh == null or not (musuh is Node2D):
		return
	var musuh2d := musuh as Node2D
	var pos_kapal := Vector2(float(k["x"]), float(k["y"]))
	if pos_kapal.distance_to(musuh2d.global_position) > JARAK_TEMBAK:
		return
	if not _kapal_los(k, musuh2d):
		return
	k["masa_tembak"] = SELA_TEMBAK
	k["tenaga"] = maxf(0.0, float(k["tenaga"]) - TENAGA_TEMBAK)
	k["masa_rehat"] = 0.0
	_kapal_tembak_peluru(k, musuh2d, id_klien)
	_kapal_kotor = true
	_hantar_kapal()

func _kapal_los(k: Dictionary, musuh: Node2D) -> bool:
	if _dunia == null or not is_instance_valid(_dunia):
		return false
	var pos := Vector2(float(k["x"]), float(k["y"]))
	var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(pos, musuh.global_position)
	q.collision_mask = 2 | 128 | 1
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kecuali: Array[RID] = []
	var nod = _kapal_nod.get(int(k["id"]))
	if nod != null and is_instance_valid(nod) and nod is CollisionObject2D:
		kecuali.append((nod as CollisionObject2D).get_rid())
	q.exclude = kecuali
	var hasil: Dictionary = space.intersect_ray(q)
	if hasil.is_empty():
		return true
	var collider = hasil.get("collider")
	if collider == musuh:
		return true
	if collider is Node and musuh.is_ancestor_of(collider):
		return true
	return false

func _kapal_tembak_peluru(k: Dictionary, musuh: Node2D, id_klien: int) -> void:
	var pos := Vector2(float(k["x"]), float(k["y"]))
	var rot := float(k["rot"])
	var menara: Array = k.get("menara", [0.0, 0.0])
	var indeks := 0
	var ada_tembak := false
	for i in 2:
		var sisi := -8.0 if i == 0 else 8.0
		var pusat := pos + Vector2(sisi, 0.0).rotated(rot)
		var sudut_menara := float(menara[i]) if i < menara.size() else 0.0
		# Arah muncung turret (menara) dalam ruang dunia, sama seperti SP.
		var arah: Vector2 = Vector2.UP.rotated(rot + sudut_menara)
		var ke: Vector2 = musuh.global_position - pusat
		if ke.length() < 0.001:
			continue
		# Sama seperti SP: hanya menara yang larasnya sudah menghala ke musuh
		# melepaskan peluru, dan peluru bergerak lurus ikut arah muncung.
		if absf(arah.angle_to(ke)) > deg_to_rad(TOLERANSI_LARAS):
			continue
		var mula: Vector2 = pusat + arah * 9.0
		var pid := _id_peluru_ship
		_id_peluru_ship += 1
		_ship_peluru.append({
			"pid": pid, "owner": str(id_klien), "musuh": int(musuh.get_meta("id_net", 0)),
			"index": indeks, "pos": mula, "mula": mula, "speed": KECEPATAN_PELURU,
			"max_range": JARAK_MAKS_PELURU, "jarak": 0.0,
			"damage": _kapal_kerosakan_peluru(k), "arah": arah, "rot": arah.angle(),
			"kapal": int(k["id"]),
		})
		_siar_kesan({
			"type": "kesan", "kesan": "ship_shot",
			"pid": pid, "owner": str(id_klien), "musuh": int(musuh.get_meta("id_net", 0)),
			"index": indeks, "dx": mula.x, "dy": mula.y,
			"mx": musuh.global_position.x, "my": musuh.global_position.y,
			"rot": arah.angle(),
		})
		indeks += 1
		ada_tembak = true
	if ada_tembak:
		siar_bunyi("kapal_tembak", pos, -9.0, 1.0, true, -1)

# ----------------------------------------------------------
# TICK KAPAL
# ----------------------------------------------------------
## Jejari badan kapal server (CollisionShape2D bulatan, lalai 16 px).
func _kapal_jejari_badan(kid: int) -> float:
	var nod = _kapal_nod.get(kid)
	if nod != null and is_instance_valid(nod):
		var bentuk := (nod as Node).get_node_or_null("CollisionShape2D") as CollisionShape2D
		if bentuk != null and bentuk.shape is CircleShape2D:
			var r: float = (bentuk.shape as CircleShape2D).radius
			if r > 0.0:
				return r
	return JEJARI_KAPAL_BEG

## Posisi beg di tepi kapal: keluar dari badan kapal dan tidak bertindih
## dengan pemain atau entiti lain. Menggunakan helper selamat yang sama
## seperti beg pemain, dengan jejari badan kapal dan RID kapal dikecualikan.
func _pos_drop_beg_kapal(kid: int, pos_kapal: Vector2) -> Vector2:
	var kecuali_rid: Array[RID] = []
	var nod = _kapal_nod.get(kid)
	if nod != null and is_instance_valid(nod) and nod is CollisionObject2D:
		kecuali_rid.append((nod as CollisionObject2D).get_rid())
	var jejari := _kapal_jejari_badan(kid)
	return _pos_drop_beg_selamat(pos_kapal, jejari, kecuali_rid, pos_kapal)

## Kapal rosak yang tidak discrap/ dibaiki despawn selepas 10 minit. Barang
## yang belum diambil jatuh sebagai beg (beg pula despawn 10 minit kemudian).
func _kapal_despawn_rosak(kid: int, k: Dictionary) -> void:
	if not _kapal.has(kid):
		return
	var semasa: Dictionary = _kapal[kid]
	var jenis := str(semasa.get("jenis", "kapal_kecil"))
	var pos_kapal := Vector2(float(semasa.get("x", 0.0)), float(semasa.get("y", 0.0)))
	if typeof(semasa.get("simpanan", null)) == TYPE_ARRAY and not (semasa.get("simpanan", []) as Array).is_empty():
		# Beg kapal musnah mesti di coordinate tepat lokasi kapal.
		_beg_spawn(pos_kapal, semasa.get("simpanan", []))
	semasa["hp"] = 0.0
	semasa["penunggang"] = 0
	semasa["x"] = 0.0
	semasa["y"] = 0.0
	var nod = _kapal_nod.get(kid)
	_kapal_nod.erase(kid)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_kapal.erase(kid)
	for cid in _klien.keys():
		if int(_klien[cid].get("kapal_id", 0)) == kid:
			_klien[cid]["dalam_kapal"] = false
			_klien[cid]["kapal_id"] = 0
			_klien[cid]["lokasi"] = _klien[cid].get("pos", Vector2.ZERO)
			_kapal_kemas_kini_rekod_klien(int(cid))
	_kapal_kotor = true
	_simpan_kapal()
	_hantar_kapal()
	_siar_kesan({
		"type": "kesan", "kesan": "kapal_hapus", "kapal": kid,
		"jenis": jenis, "x": pos_kapal.x, "y": pos_kapal.y,
	})
	if has_method("_hantar_world"):
		call("_hantar_world")

func _tick_kapal(delta: float) -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var kini := Time.get_ticks_msec() / 1000.0
	for id in _kapal.keys():
		var k: Dictionary = _kapal[id]
		if bool(k.get("scrap", false)):
			k["scrap_masa"] = float(k.get("scrap_masa", 0.0)) - delta
			if float(k["scrap_masa"]) <= 0.0:
				_kapal_selesai_scrap(int(id), k)
			continue
		if bool(k.get("rosak", false)):
			var baki_rosak := maxf(0.0, float(k.get("rosak_masa", 0.0)) - delta)
			k["rosak_masa"] = baki_rosak
			if baki_rosak <= 0.0:
				_kapal_despawn_rosak(int(id), k)
				continue
		var nod = _kapal_nod.get(id)
		if nod == null or not is_instance_valid(nod):
			nod = _kapal_nod_buat(int(id), Vector2(float(k["x"]), float(k["y"])))
		if _kapal_bersih_penunggang_basi(k):
			_kapal_kotor = true
			_simpan_kapal()
		var peng := int(k.get("penunggang", 0))
		var rosak := bool(k.get("rosak", false))
		var tembus := str(k["jenis"]) == "kapal_lombong" and bool(k.get("alat_aktif", false)) and not rosak and peng > 0
		if nod != null and is_instance_valid(nod) and nod is CharacterBody2D:
			var mask_sasaran := (MASK_KAPAL_MP & ~LAYER_LOMBONG) if tembus else MASK_KAPAL_MP
			if (nod as CharacterBody2D).collision_mask != mask_sasaran:
				(nod as CharacterBody2D).collision_mask = mask_sasaran
		# Server tidak mengira gerakan atau collision kapal: klien pemandu
		# hantar posisi/putaran melalui kapal_pos dan server terus terima.
		# Segerakkan badan fizik server ke posisi terkini untuk sasaran mob,
		# tembakan dan semakan perlanggaran pemain.
		if nod != null and is_instance_valid(nod) and nod is Node2D:
			var pos_srv := Vector2(float(k["x"]), float(k["y"]))
			if (nod as Node2D).global_position.distance_to(pos_srv) > 0.001:
				(nod as Node2D).global_position = pos_srv
		if nod != null and is_instance_valid(nod) and nod is CharacterBody2D:
			(nod as CharacterBody2D).velocity = Vector2.ZERO
		# Tenaga masih dipegang server. Klien hantar bendera bergerak; tolak
		# tenaga semasa bergerak dan pulihkan bila berhenti (sama SP).
		var bergerak := false
		var input_baru := kini - float(k.get("input_masa", 0.0)) <= 0.25
		if peng > 0 and not rosak and input_baru and bool(k.get("bergerak", false)) \
				and float(k.get("tenaga", 0.0)) > 0.0:
			var kos := TENAGA_GERAK
			if str(k["jenis"]) == "kapal_lombong":
				kos *= UpgradeLombongRef.faktor_tenaga(int((k["upgrade"] as Dictionary).get("efisien_tenaga", 0)))
			k["tenaga"] = maxf(0.0, float(k["tenaga"]) - kos * delta)
			k["masa_rehat"] = 0.0
			bergerak = true
		else:
			if not input_baru:
				k["bergerak"] = false
			if peng <= 0 or rosak:
				k["vx"] = 0.0
				k["vy"] = 0.0
				k["rv"] = 0.0
				k["bergerak"] = false
			k["masa_rehat"] = float(k.get("masa_rehat", 0.0)) + delta
			if float(k["masa_rehat"]) >= JEDA_PULIH:
				k["tenaga"] = minf(float(k["tenaga_maks"]), float(k["tenaga"]) + TENAGA_PULIH * delta)
		if peng > 0 and _klien.has(peng):
			var pos_peng := Vector2(float(k["x"]), float(k["y"]))
			_klien[peng]["pos"] = pos_peng
			_klien[peng]["pos_dihantar"] = true
			_klien[peng]["dalam_kapal"] = true
			_klien[peng]["kapal_id"] = int(id)
			var lokasi_peng: Vector2 = _klien[peng].get("lokasi", pos_peng)
			if pos_peng.distance_to(lokasi_peng) >= JARAK_SIMPAN_LOKASI:
				_kapal_kemas_kini_rekod_klien(peng)
		k["masa_tembak"] = maxf(0.0, float(k.get("masa_tembak", 0.0)) - delta)
		if str(k["jenis"]) == "kapal_kecil":
			_tick_railgun_kapal(k, delta, peng)
		else:
			_tick_lombong_kapal(k, delta, peng)
		if bergerak:
			_kapal_kotor = true
	_masa_simpan_kapal += delta
	if _kapal_kotor and _masa_simpan_kapal >= SELANG_SIMPAN_KAPAL:
		_masa_simpan_kapal = 0.0
		_simpan_kapal()

## Had tembus objek lombong untuk Mining Ship (sama dengan singleplayer):
## alat hidup -> kapal boleh masuk TEMBUS_MENDALAM px ke dalam batu; alat
## mati -> kapal ditolak keluar supaya tidak tersangkut dalam collision lama.
func _kapal_kawal_tembus(k: Dictionary, nod, tembus: bool) -> void:
	if str(k.get("jenis", "")) != "kapal_lombong":
		return
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var pos := Vector2(float(k["x"]), float(k["y"]))
	var berubah := false
	for _ulang in 2:
		var ditolak := false
		for g in ["Meteorit", "BatuLombong"]:
			for calon in _dunia.get_tree().get_nodes_in_group(g):
				if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
					continue
				if (calon as Node).is_queued_for_deletion():
					continue
				if not ("hp" in calon):
					continue
				var objek := calon as Node2D
				if pos.distance_to(objek.global_position) > JARAK_LOMBONG + 48.0:
					continue
				if tembus:
					var tolak := BentukLombongRef.tolak_bulatan(
						objek, pos, JEJARI_GERAK_KAPAL - TEMBUS_MENDALAM)
					if tolak == Vector2.ZERO:
						continue
					pos += tolak
					ditolak = true
				else:
					var tolak2 := BentukLombongRef.tolak_bulatan(
						objek, pos, JEJARI_GERAK_KAPAL + JIDAR_KELUAR)
					if tolak2 == Vector2.ZERO:
						continue
					pos += tolak2.limit_length(TOLAK_KELUAR_MAKS)
					ditolak = true
		if not ditolak:
			break
	if pos.distance_to(Vector2(float(k["x"]), float(k["y"]))) > 0.001:
		k["x"] = pos.x
		k["y"] = pos.y
		berubah = true
	if berubah and nod != null and is_instance_valid(nod) and nod is Node2D:
		(nod as Node2D).global_position = pos

func _tick_railgun_kapal(k: Dictionary, delta: float, peng: int) -> void:
	if bool(k.get("rosak", false)) or not bool(k.get("railgun_aktif", true)) or peng <= 0:
		return
	if float(k.get("tenaga", 0.0)) <= 0.0:
		return
	var pos := Vector2(float(k["x"]), float(k["y"]))
	var rot := float(k["rot"])
	var terdekat: Node2D = null
	var jarak_terdekat := JARAK_TEMBAK
	for nod in _dunia.find_children("*", "", true, false):
		if not _nod_musuh_hidup(nod) or not (nod is Node2D):
			continue
		if not JenisMob.boleh_tembak_auto(nod):
			continue
		var calon := nod as Node2D
		var jarak := pos.distance_to(calon.global_position)
		if jarak <= 0.01 or jarak >= jarak_terdekat:
			continue
		if _kapal_los(k, calon):
			jarak_terdekat = jarak
			terdekat = calon
	var menara: Array = k.get("menara", [0.0, 0.0])
	for i in 2:
		var sisi := -8.0 if i == 0 else 8.0
		var pusat := pos + Vector2(sisi, 0.0).rotated(rot)
		var sasaran_arah := Vector2.UP.rotated(rot)
		if terdekat != null:
			sasaran_arah = terdekat.global_position - pusat
		if sasaran_arah.length() < 0.001:
			continue
		var sudut := sasaran_arah.angle() + PI * 0.5 - rot
		menara[i] = lerp_angle(float(menara[i]), sudut, clampf(KELAJUAN_MENARA * delta, 0.0, 1.0))
	k["menara"] = menara
	if terdekat == null or float(k.get("masa_tembak", 0.0)) > 0.0:
		return
	if float(k.get("tenaga", 0.0)) < TENAGA_TEMBAK:
		return
	var ada_laras := false
	for i in 2:
		var sisi := -8.0 if i == 0 else 8.0
		var pusat := pos + Vector2(sisi, 0.0).rotated(rot)
		var arah_laras := Vector2.UP.rotated(rot + float(menara[i]))
		var ke := terdekat.global_position - pusat
		if ke.length() < 0.001:
			continue
		if absf(arah_laras.angle_to(ke)) <= deg_to_rad(TOLERANSI_LARAS):
			ada_laras = true
			break
	if not ada_laras:
		return
	k["masa_tembak"] = SELA_TEMBAK
	k["tenaga"] = maxf(0.0, float(k["tenaga"]) - TENAGA_TEMBAK)
	k["masa_rehat"] = 0.0
	_kapal_tembak_peluru(k, terdekat, peng)
	_kapal_kotor = true

func _kapal_hujung_gerudi(k: Dictionary) -> Vector2:
	return Vector2(float(k["x"]), float(k["y"])) + HUJUNG_GERUDI.rotated(float(k["rot"]))

func _kapal_mob_hidup(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod) or nod.is_queued_for_deletion():
		return false
	if nod.is_in_group("Mayat"):
		return false
	var kumpul := false
	for g in KUMPULAN_MOB:
		if nod.is_in_group(g):
			kumpul = true
			break
	if not kumpul:
		return false
	if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
		return false
	if nod.has_method("take_damage"):
		if "hp" in nod and int(nod.get("hp")) <= 0:
			return false
		return true
	var hc: Node = nod.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		if "hp" in hc and int(hc.get("hp")) <= 0:
			return false
		return true
	return false

func _kapal_cari_lombong(k: Dictionary):
	var hujung := _kapal_hujung_gerudi(k)
	var pos := Vector2(float(k["x"]), float(k["y"]))
	var terdekat = null
	var jarak_terdekat := INF
	var ada_gerudi := int((k["upgrade"] as Dictionary).get("gerudi", 0)) > 0
	var kumpulan: Array = ["Meteorit", "BatuLombong"]
	if ada_gerudi:
		kumpulan.append("Mayat")
		for g in KUMPULAN_MOB:
			kumpulan.append(g)
	var sudah := {}
	for g in kumpulan:
		for calon in get_tree().get_nodes_in_group(g):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			if (calon as Node).is_queued_for_deletion() or sudah.has(calon):
				continue
			sudah[calon] = true
			if calon.is_in_group("Mayat"):
				if not ada_gerudi or not calon.has_method("baki_harvest") or int(calon.call("baki_harvest")) <= 0:
					continue
			elif calon.is_in_group("enemy") or calon.is_in_group("Raider") or calon.is_in_group("Lebah"):
				if not ada_gerudi or not _kapal_mob_hidup(calon):
					continue
			elif not ("hp" in calon):
				continue
			var objek := calon as Node2D
			var kawasan_lombong := SuluhanRef.server_kawasan(self)
			if kawasan_lombong != null and (SuluhanRef.dalam_kawasan_di(kawasan_lombong, pos) \
					or SuluhanRef.dalam_kawasan_di(kawasan_lombong, objek.global_position)):
				continue
			if pos.distance_to(objek.global_position) > JARAK_LOMBONG + 48.0:
				continue
			# Syarat arah hadap yang sama seperti klien (SP/MP/bot).
			if not BentukLombongRef.mengadap_lombong_dari(pos, float(k.get("rot", 0.0)), objek, hujung):
				continue
			var jarak := BentukLombongRef.jarak_bertanda(objek, hujung)
			var jidar_sentuh: float = BentukLombongRef.jidar_sentuh_gerudi(objek)
			if calon.is_in_group("enemy") or calon.is_in_group("Raider") or calon.is_in_group("Lebah"):
				jarak -= JIDAR_MOB
			if jarak > jidar_sentuh or jarak >= jarak_terdekat:
				continue
			jarak_terdekat = jarak
			terdekat = objek
	return terdekat

func _tick_lombong_kapal(k: Dictionary, delta: float, peng: int) -> void:
	var dulu_menyentuh: bool = bool(k.get("alat_menyentuh", false))
	if bool(k.get("rosak", false)) or not bool(k.get("alat_aktif", false)) or peng <= 0:
		k["alat_menyentuh"] = false
		k["masa_lombong"] = 0.0
		if dulu_menyentuh:
			_hantar_kapal()
		return
	var kawasan_tick := SuluhanRef.server_kawasan(self)
	if kawasan_tick != null and SuluhanRef.dalam_kawasan_di(kawasan_tick, Vector2(float(k["x"]), float(k["y"]))):
		k["alat_menyentuh"] = false
		k["masa_lombong"] = 0.0
		if dulu_menyentuh:
			_hantar_kapal()
		var kini_pop := Time.get_ticks_msec()
		if kini_pop - int(k.get("_popup_gelap_ms", -100000)) >= 1000:
			k["_popup_gelap_ms"] = kini_pop
			SuluhanRef.server_tolak(self, peng, "lombong")
		return
	var sasaran = _kapal_cari_lombong(k)
	if sasaran == null:
		k["alat_menyentuh"] = false
		k["masa_lombong"] = 0.0
		# Sasaran hilang/keluar julat: maklumkan segera kepada klien supaya
		# animasi dan gelung bunyi gerudi berhenti tanpa menunggu snapshot.
		if dulu_menyentuh:
			_hantar_kapal()
		return
	k["alat_menyentuh"] = true
	if not dulu_menyentuh:
		_hantar_kapal()
	k["masa_lombong"] = float(k.get("masa_lombong", 0.0)) + delta
	var email_peng := _email_klien(peng)
	var sela_lombong_eff: float = maxf(0.05, SELA_LOMBONG / maxf(_skill_darab_email(email_peng, "ship_mining_speed"), 0.2))
	while float(k["masa_lombong"]) >= sela_lombong_eff and is_instance_valid(sasaran):
		k["masa_lombong"] = float(k["masa_lombong"]) - sela_lombong_eff
		_kapal_ketuk_lombong(k, sasaran, peng)
		if not is_instance_valid(sasaran):
			break
		if _kapal_cari_lombong(k) != sasaran:
			break

func _kapal_hp_mob(mob: Node) -> Vector2i:
	if mob == null or not is_instance_valid(mob):
		return Vector2i(0, 0)
	var sumber: Node = mob
	if not ("hp" in mob) and mob.get_node_or_null("HealthComponent") != null:
		sumber = mob.get_node("HealthComponent")
	var hp := 0
	var hp_maks := 0
	if "hp" in sumber:
		# Overkill tidak boleh menghantar HP negatif ke klien; bar HP tunjuk 0
		# sama seperti paparan singleplayer.
		hp = maxi(0, int(sumber.get("hp")))
	if "max_hp" in sumber:
		hp_maks = int(sumber.get("max_hp"))
	return Vector2i(hp, hp_maks)

func _kapal_ketuk_lombong(k: Dictionary, sasaran: Node2D, peng: int) -> void:
	var kawasan_ketuk := SuluhanRef.server_kawasan(self)
	if kawasan_ketuk != null and (SuluhanRef.dalam_kawasan_di(kawasan_ketuk, Vector2(float(k["x"]), float(k["y"]))) \
			or SuluhanRef.dalam_kawasan_di(kawasan_ketuk, sasaran.global_position)):
		k["masa_lombong"] = 0.0
		SuluhanRef.server_tolak(self, peng, "lombong")
		return
	if sasaran.is_in_group("Mayat"):
		if int((k["upgrade"] as Dictionary).get("gerudi", 0)) <= 0:
			return
		if not _ialah_mayat_server(sasaran) or not sasaran.has_method("harvest_server"):
			return
		# Sama seperti harvest pemain di server: guna harvest_server() supaya
		# baki_harvest berkurang dan mayat dibuang (queue_free) bila baki 0.
		# harvest_untuk_kapal()/harvest() keluar awal dalam mod_server, jadi
		# tidak boleh dipanggil di server.
		var baki_sebelum := 0
		if sasaran.has_method("baki_harvest"):
			baki_sebelum = int(sasaran.call("baki_harvest"))
		if baki_sebelum <= 0:
			return
		var id_mayat := _pastikan_id_mayat(sasaran)
		var sela := 1.0
		if sasaran.get("sela_harvest") != null:
			sela = maxf(float(sasaran.get("sela_harvest")), 0.1)
		var pos_mayat := sasaran.global_position
		var email_k0 := _email_klien(peng)
		var drop_mayat = call("_pilih_drop_server", sasaran, _skill_nilai_email(email_k0, "prospecting_rare"), randf())
		# Bunyi "lombong"/"pecah" dimainkan klien melalui kesan mayat_harvest.
		_dengan_bunyi_senyap(["lombong", "pecah"], func(): sasaran.call("harvest_server"))
		var baki_baru := baki_sebelum - 1
		if is_instance_valid(sasaran) and sasaran.has_method("baki_harvest"):
			baki_baru = int(sasaran.call("baki_harvest"))
		_kapal_beri_drop(k, drop_mayat, pos_mayat, id_mayat, true)
		_skill_catat_klien(peng, "harvest", 1)
		_kapal_kotor = true
		_siar_kesan({
			"type": "kesan", "kesan": "mayat_harvest",
			"id": id_mayat, "baki": baki_baru,
			"x": pos_mayat.x, "y": pos_mayat.y,
			"oleh": peng, "sela_harvest": sela,
			"kapal": int(k["id"]),
		})
		return
	if sasaran.is_in_group("enemy") or sasaran.is_in_group("Raider") or sasaran.is_in_group("Lebah"):
		if int((k["upgrade"] as Dictionary).get("gerudi", 0)) <= 0:
			return
		var lvl := UpgradeLombongRef.hadkan_level("gerudi", int((k["upgrade"] as Dictionary).get("gerudi", 0)))
		var lvl_power := UpgradeLombongRef.hadkan_level("power_drill", int((k["upgrade"] as Dictionary).get("power_drill", 0)))
		# Formula sama dengan SP (3 hingga 23). Jangan potong di bawah maksimum
		# formula supaya Power Drill Lv10 tidak berbeza antara SP dan MP.
		var damage: float = float(UpgradeLombongRef.damage_gerudi(lvl, lvl_power))
		damage = clampf(damage, 1.0, 23.0)
		var pusat := _kapal_hujung_gerudi(k)
		var terkena: Array = []
		for g in KUMPULAN_MOB:
			for calon in get_tree().get_nodes_in_group(g):
				if not (calon is Node2D) or not _kapal_mob_hidup(calon):
					continue
				if terkena.has(calon):
					continue
				if pusat.distance_to((calon as Node2D).global_position) <= JEJARI_AOE_MOB:
					terkena.append(calon)
		if terkena.is_empty():
			terkena.append(sasaran)
		for mob in terkena:
			if not is_instance_valid(mob) or not _kapal_mob_hidup(mob):
				continue
			var id_musuh := int(mob.get_meta("id_net", 0))
			if id_musuh <= 0:
				if not mob.has_meta("id_net"):
					mob.set_meta("id_net", _id_musuh)
					_id_musuh += 1
				id_musuh = int(mob.get_meta("id_net", 0))
			_lombong_musuh(peng, id_musuh, float(damage), true)
			var pos_mob := (mob as Node2D).global_position
			var hp_mob := _kapal_hp_mob(mob)
			_siar_kesan({"type": "kesan", "kesan": "kapal_lombong_mob",
				"musuh": id_musuh, "x": pos_mob.x, "y": pos_mob.y,
				"damage": float(damage), "hp": hp_mob.x, "max_hp": hp_mob.y,
				"kapal": int(k["id"])})
		return
	var hp_sebelum := int(sasaran.get("hp"))
	if hp_sebelum <= 0:
		return
	_skill_catat_klien(peng, "ship_mine", 1)
	var email_k1 := _email_klien(peng)
	var drop = call("_pilih_drop_server", sasaran, _skill_nilai_email(email_k1, "prospecting_rare"), randf())
	var baki := hp_sebelum - KEROSAKAN_LOMBONG
	sasaran.set("hp", maxi(baki, 0))
	if sasaran.has_method("_kemas_kini_keretakan"):
		sasaran.call("_kemas_kini_keretakan")
	if sasaran.has_method("_kilat"):
		sasaran.call("_kilat")
	_kapal_beri_drop(k, drop, sasaran.global_position, int(sasaran.get_meta("id_net", 0)))
	_kapal_kotor = true
	_siar_kesan({"type": "kesan", "kesan": "lombong", "id": int(sasaran.get_meta("id_net", 0))})
	_siar_kesan({"type": "kesan", "kesan": "kapal_lombong", "x": sasaran.global_position.x,
		"y": sasaran.global_position.y, "kapal": int(k["id"])})
	if baki > 0:
		if sasaran.has_method("gegar_dari_kapal"):
			sasaran.call("gegar_dari_kapal")
		return
	if sasaran.has_method("destroy"):
		sasaran.call("destroy")
	elif sasaran.has_method("hancur"):
		sasaran.call("hancur")
	k["masa_lombong"] = 0.0
	k["alat_menyentuh"] = false
	_hantar_kapal()
