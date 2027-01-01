extends "res://server/server_beg.gd"

const PlatformSpawnRef := preload("res://scene/level_3/PlatformSpawn.gd")
const PerisaiMagnetikRef := preload("res://scene/astro/PerisaiMagnetik.gd")

## Modul HP dan tenaga pemain/bot (nilai rasmi server, ikut email).
## Titik respawn sama dengan RespawnComponent dan platform spawn (SP/MP).
## Tempoh state mati di server sebelum respawn dibenarkan (saat).
const MASA_MATI_SEBELUM_RESPAWN: float = 1.5
const POS_RESPAWN := PlatformSpawnRef.POSISI_SPAWN
## Formula sama dengan single player:
## - EnergyComponent.guna_gerak/guna_tembakan/langkah_regenerasi.
## - HP Pill (+3) dan Protein Drink (+1) ialah item biasa yang di-Use manual
##   melalui inventori Player (laluan item_guna yang sama seperti makanan).
## - Serap serangan dengan Magnetic Shield dahulu sebelum HP dikurangkan.
## Semua klien (pemain dan bot) hanya minta; server yang ubah dan simpan.

func _vital_lalai() -> Dictionary:
	return {
		"hp": HP_MAKS_LALAI, "max_hp": HP_MAKS_LALAI,
		"tenaga": TENAGA_MAKS_LALAI, "max_energy": TENAGA_MAKS_LALAI,
		"hunger": 100.0, "thirsty": 100.0,
		"oxygen": 100.0, "baki_oxygen": 0.0,
		"baki_lapar": 0.0, "baki_dahaga": 0.0,
		"pulih_hunger": 0.0, "pulih_thirsty": 0.0,
		"progres_hp": 0.0,
		"masa": 0, "baki_rehat": 0.0,
		"gerak_tertunda": 0.0, "tembakan": 0, "mati": false, "masa_mati": 0,
	}

## Rekod vital untuk email (cipta baru jika tiada), sebagai rujukan kamus.
func _vital_email(email: String) -> Dictionary:
	if not _vital_klien.has(email) or typeof(_vital_klien[email]) != TYPE_DICTIONARY:
		var baru := _vital_lalai()
		baru["masa"] = Time.get_ticks_msec()
		_vital_klien[email] = baru
	var v: Dictionary = _vital_klien[email]
	var hp_maks_skill: int = maxi(1, HP_MAKS_LALAI + int(round(_skill_nilai_email(email, "toughness_hp"))))
	if not v.has("max_hp"):
		v["max_hp"] = hp_maks_skill
	elif int(v["max_hp"]) != hp_maks_skill:
		var beza_hp: int = hp_maks_skill - int(v["max_hp"])
		v["max_hp"] = hp_maks_skill
		if not bool(v.get("mati", false)):
			v["hp"] = clampi(int(v.get("hp", HP_MAKS_LALAI)) + maxi(beza_hp, 0), 0, hp_maks_skill)
	v["hp"] = clampi(int(v.get("hp", HP_MAKS_LALAI)), 0, maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1))
	v["max_hp"] = maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1)
	v["tenaga"] = clampf(float(v.get("tenaga", TENAGA_MAKS_LALAI)), 0.0, maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0))
	v["max_energy"] = maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0)
	v["hunger"] = clampf(float(v.get("hunger", 100.0)), 0.0, 100.0)
	v["thirsty"] = clampf(float(v.get("thirsty", 100.0)), 0.0, 100.0)
	v["oxygen"] = clampf(float(v.get("oxygen", 100.0)), 0.0, 100.0)
	v["baki_oxygen"] = maxf(float(v.get("baki_oxygen", 0.0)), 0.0)
	v["baki_lapar"] = maxf(float(v.get("baki_lapar", 0.0)), 0.0)
	v["baki_dahaga"] = maxf(float(v.get("baki_dahaga", 0.0)), 0.0)
	v["pulih_hunger"] = maxf(float(v.get("pulih_hunger", 0.0)), 0.0)
	v["pulih_thirsty"] = maxf(float(v.get("pulih_thirsty", 0.0)), 0.0)
	v["progres_hp"] = clampf(float(v.get("progres_hp", 0.0)), 0.0, StatusPemainRef.HUNGER_PER_HP)
	v["mati"] = int(v["hp"]) <= 0
	return v

## Faktor kelajuan jetpack untuk klien MP (logik sama SP). Hanya state
## angkasa di luar kapal yang terjejas; base/kapal kekal 1.0.
func _faktor_kelajuan_jetpack_klien(id: int, state_pemain: String = "") -> float:
	if not _klien.has(id):
		return 1.0
	var klien: Dictionary = _klien[id]
	if bool(klien.get("dalam_kapal", false)):
		return 1.0
	var state_gerak: String = state_pemain if state_pemain != "" else str(klien.get("state", "base"))
	return StatusPemainRef.faktor_kelajuan_jetpack_peta(state_gerak == "angkasa",
		klien.get("peralatan", {}), klien.get("peralatan_dura", {}))

func _faktor_kelajuan_jetpack_email(email: String) -> float:
	if email == "":
		return 1.0
	for id_k in _klien.keys():
		if _email_klien(int(id_k)) == email:
			return _faktor_kelajuan_jetpack_klien(int(id_k))
	return 1.0

func _vital_untuk(email: String) -> Dictionary:
	var v: Dictionary = _vital_email(email)
	var berat: float = StatusPemainRef.berat_senarai(_konteks_inventori_email(email),
		_skill_darab_email(email, "item_weight"))
	var had_berat: float = StatusPemainRef.HAD_BERAT_PEMAIN
	var faktor_jetpack: float = _faktor_kelajuan_jetpack_email(email)
	var speed_peratus: int = StatusPemainRef.kelajuan_berkesan(
		100.0, berat, had_berat, faktor_jetpack)
	return {
		"hp": int(v["hp"]), "max_hp": int(v["max_hp"]), "mati": bool(v["mati"]),
		"tenaga": float(v["tenaga"]), "max_energy": float(v["max_energy"]),
		"hunger": float(v["hunger"]), "thirsty": float(v["thirsty"]),
		"oxygen": float(v.get("oxygen", 100.0)),
		"baki_oxygen": float(v.get("baki_oxygen", 0.0)),
		"o2_supply": _o2_supply_email(email),
		"pulih_hunger": float(v.get("pulih_hunger", 0.0)),
		"pulih_thirsty": float(v.get("pulih_thirsty", 0.0)),
		"berat": berat, "berat_had": had_berat,
		"speed_peratus": speed_peratus,
		"masa": int(v.get("masa", 0)),
		"baki_mati": _baki_mati_vital(v),
	}

func _o2_supply_email(email: String) -> bool:
	for id_k in _klien.keys():
		if _email_klien(int(id_k)) == email:
			var klien: Dictionary = _klien[id_k]
			if bool(klien.get("siap", false)) and not bool(klien.get("putus", false)):
				return _klien_dalam_rangkaian_oksigen(klien)
	return false

func _klien_dalam_rangkaian_oksigen(klien: Dictionary) -> bool:
	if not bool(klien.get("pos_dihantar", false)):
		return false
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	return StatusPemainRef.dalam_rangkaian_oksigen(pos, _dunia)

func _baki_mati_vital(v: Dictionary) -> float:
	if not bool(v.get("mati", false)):
		return 0.0
	var mula := int(v.get("masa_mati", 0))
	if mula <= 0:
		return 0.0
	var lewat := float(Time.get_ticks_msec() - mula) / 1000.0
	return maxf(0.0, MASA_MATI_SEBELUM_RESPAWN - lewat)

func _hantar_vital(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
	# Gerak tertunda (kumpul 0.1 s di klien) dihantar serta-merta.
	if _klien.has(id):
		_klien[id]["vital_masa"] = int(v.get("masa", 0))

func _vital_kirim_bila_berubah(id: int, v: Dictionary) -> void:
	var baru := Time.get_ticks_msec()
	v["masa"] = baru
	_vital_kotor = true
	if not _klien.has(id) or not _klien[id].get("siap", false):
		return
	var klien: Dictionary = _klien[id]
	var lama := int(klien.get("vital_masa", 0))
	var tenaga_lama := float(klien.get("vital_tenaga", -999.0))
	var hp_lama := int(klien.get("vital_hp", -1))
	var hunger_lama := float(klien.get("vital_hunger", -999.0))
	var thirsty_lama := float(klien.get("vital_thirsty", -999.0))
	var oxygen_lama := float(klien.get("vital_oxygen", -999.0))
	var o2_lama := bool(klien.get("vital_o2_supply", false))
	var o2_baru := _klien_dalam_rangkaian_oksigen(klien)
	# Hunger/thirsty dihantar lebih kerap semasa berubah supaya bar klien ikut
	# pemulihan beransur yang dikira server (kadar tetap, bukan setiap tick).
	var perlu := baru - lama >= int(JARAK_VITAL * 1000.0) \
		or absf(float(v["tenaga"]) - tenaga_lama) >= 0.05 or int(v["hp"]) != hp_lama \
		or absf(float(v["hunger"]) - hunger_lama) >= 0.5 \
		or absf(float(v["thirsty"]) - thirsty_lama) >= 0.5 \
		or absf(float(v.get("oxygen", 100.0)) - oxygen_lama) >= 0.5 \
		or o2_baru != o2_lama
	if perlu:
		klien["vital_masa"] = baru
		klien["vital_tenaga"] = float(v["tenaga"])
		klien["vital_hp"] = int(v["hp"])
		klien["vital_hunger"] = float(v["hunger"])
		klien["vital_thirsty"] = float(v["thirsty"])
		klien["vital_oxygen"] = float(v.get("oxygen", 100.0))
		klien["vital_o2_supply"] = o2_baru
		_hantar(id, {"type": "vital", "vital": _vital_untuk(str(klien.get("email", "")))})

## Kadar cas tenaga untuk satu klien (sama dengan EnergyComponent._kira_kadar_cas).
## Asas PULIH_SESAAT; jika dekat Charging Station berkuasa (dalam radius_cas),
## guna kadar_cas stesen (5.0) — logik single player, tiada formula berasingan.
func _kadar_cas_untuk(id: int) -> float:
	var kadar := PULIH_SESAAT
	if not _klien.has(id):
		return kadar
	var pos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	for stesen in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(stesen):
			continue
		if not bool(stesen.get("has_power")):
			continue
		var radius: float = float(stesen.get("radius_cas")) if stesen.get("radius_cas") != null else 30.0
		if pos.distance_to(stesen.global_position) <= radius:
			var kadar_stesen: float = float(stesen.get("kadar_cas")) if stesen.get("kadar_cas") != null else 5.0
			if kadar_stesen > kadar:
				kadar = kadar_stesen
	return kadar

## Durability Magnetic Shield dalam slot Attachment pemilik email (0 jika tiada,
## dalam beg, atau durability 0). Snapshot "perisai" bawa nilai ini untuk glow
## pemain jauh; shield dalam beg tidak memberi kesan.
func _bilang_perisai(email: String) -> int:
	if email == "":
		return 0
	for id_k in _klien.keys():
		if _email_klien(int(id_k)) != email:
			continue
		var klien: Dictionary = _klien[int(id_k)]
		var tw = klien.get("tool_weapon", {})
		if typeof(tw) != TYPE_DICTIONARY \
				or str((tw as Dictionary).get(PerisaiMagnetikRef.SLOT, "")) != ID_MAGNETIC_SHIELD:
			return 0
		var peta = klien.get("tool_weapon_dura", {})
		if typeof(peta) != TYPE_DICTIONARY:
			return PerisaiMagnetikRef.DURA_MAKS
		return clampi(int((peta as Dictionary).get(PerisaiMagnetikRef.SLOT,
			PerisaiMagnetikRef.DURA_MAKS)), 0, PerisaiMagnetikRef.DURA_MAKS)
	return 0

## Pemain ini sedang berada dalam radius Charging Station berkuasa?
func _sedang_dicas(id: int) -> bool:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return false
	var email := _email_klien(id)
	if email == "" or bool(_vital_email(email).get("mati", false)):
		return false
	var pos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	for stesen in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(stesen):
			continue
		if not bool(stesen.get("has_power")):
			continue
		var radius: float = float(stesen.get("radius_cas")) if stesen.get("radius_cas") != null else 30.0
		if pos.distance_to(stesen.global_position) <= radius:
			var kadar_stesen: float = float(stesen.get("kadar_cas")) if stesen.get("kadar_cas") != null else 5.0
			if kadar_stesen > PULIH_SESAAT:
				return true
	return false

## MP: Oxygen menyusut di angkasa/asteroid (state base atau angkasa), tanpa
## perlindungan lengkap (Basic EVA Helmet + Basic EVA Suit) dan di luar
## tiga kawasan beroksigen: The Gate / Ant Island / Bee Biome.
func _oxygen_menyusut_klien(klien: Dictionary) -> bool:
	# Sebelum posisi pertama klien tiba, zon tidak dapat ditentukan (pos masih 0,0).
	if not bool(klien.get("pos_dihantar", false)):
		return false
	var peralatan = klien.get("peralatan", {})
	var ada_helm: bool = false
	var ada_badan: bool = false
	if typeof(peralatan) == TYPE_DICTIONARY:
		ada_helm = str((peralatan as Dictionary).get("head", "")) == StatusPemainRef.ID_HELMET_AURORA
		ada_badan = str((peralatan as Dictionary).get("body", "")) == StatusPemainRef.ID_BADAN_AURORA
	var topeng: int = int(klien.get("aurora", 0))
	if not ada_helm and (topeng & EquipAuroraRef.bit_slot("head")) != 0:
		ada_helm = true
	if not ada_badan and (topeng & EquipAuroraRef.bit_slot("body")) != 0:
		ada_badan = true
	if ada_helm and ada_badan:
		return false
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if StatusPemainRef.kawasan_beroksigen(pos, _dunia):
		return false
	return true

## MP: Oxygen diisi semula di mana-mana lokasi (termasuk asteroid dan
## angkasa) dengan Basic EVA Helmet + Basic EVA Suit yang kedua-duanya
## dipakai dan durability > 0. Zon selamat The Gate/Ant Island kekal
## seperti sebelum ini.
func _oxygen_mengisi_klien(klien: Dictionary) -> bool:
	if not bool(klien.get("pos_dihantar", false)):
		return false
	var peralatan = klien.get("peralatan", {})
	var peta: Dictionary = (peralatan as Dictionary).duplicate() \
		if typeof(peralatan) == TYPE_DICTIONARY else {}
	# Klien lama mungkin hanya menghantar topeng aurora; anggap durability 100.
	var topeng: int = int(klien.get("aurora", 0))
	if not peta.has("head") and (topeng & EquipAuroraRef.bit_slot("head")) != 0:
		peta["head"] = StatusPemainRef.ID_HELMET_AURORA
	if not peta.has("body") and (topeng & EquipAuroraRef.bit_slot("body")) != 0:
		peta["body"] = StatusPemainRef.ID_BADAN_AURORA
	if bool(klien.get("pos_dihantar", false)):
		var pos: Vector2 = klien.get("pos", Vector2.ZERO)
		if StatusPemainRef.dalam_rangkaian_oksigen(pos, _dunia):
			return true
	return StatusPemainRef.perlindungan_oxygen_peta(peta, klien.get("peralatan_dura", {}))

## Mod debug bot: vital penuh dan stabil, tiada lapar/dahaga/oksigen/tenaga terganggu.
func _debug_vital_kekalkan(v: Dictionary) -> void:
	var hp_maks := int(v.get("max_hp", 100))
	v["hp"] = hp_maks
	v["mati"] = false
	v["masa_mati"] = 0
	v["hunger"] = 100.0
	v["thirsty"] = 100.0
	v["oxygen"] = 100.0
	v["baki_oxygen"] = 0.0
	v["baki_lapar"] = 0.0
	v["baki_dahaga"] = 0.0
	v["pulih_hunger"] = 0.0
	v["pulih_thirsty"] = 0.0
	v["progres_hp"] = 0.0
	v["tenaga"] = float(v.get("max_energy", 100.0))
	v["baki_rehat"] = 0.0

func _tick_vital(delta: float) -> void:
	_masa_vital += delta
	if _masa_vital < 0.05:
		return
	var dt := _masa_vital
	_masa_vital = 0.0
	for id in _klien.keys():
		if not _klien.has(id):
			continue
		# Pemain offline (dalam grace putus): bekukan Hunger/Thirsty, tenaga,
		# cooldown dan auto makan/minum. Sambung semula guna nilai sama.
		if bool(_klien[id].get("putus", false)):
			continue
		var email := _email_klien(id)
		if email == "" or not _klien[id].get("siap", false):
			continue
		var v: Dictionary = _vital_email(email)
		if _klien_debug_bot(int(id)):
			_debug_vital_kekalkan(v)
			_vital_kirim_bila_berubah(id, v)
			continue
		_tick_suit_dura_klien(id, dt)
		_tick_helmet_dura_klien(id, dt)
		# Kumpul permintaan gerak tertunda (0.1 s di klien).
		var tertunda: float = float(v.get("gerak_tertunda", 0.0))
		if tertunda > 0.0:
			var k_gerak: Dictionary = _klien[id]
			var dalam_kapal_g: bool = bool(k_gerak.get("dalam_kapal", false))
			var di_angkasa_g: bool = str(k_gerak.get("state", "base")) == "angkasa" and not dalam_kapal_g
			var faktor_jet_g: float = _skill_darab_email(email, "jetpack_fuel") if di_angkasa_g else 1.0
			_vital_gerak(v, tertunda, faktor_jet_g)
			v["gerak_tertunda"] = 0.0
		# Regen tenaga: formula EnergyComponent single player.
		if not bool(v.get("mati", false)) and float(v["tenaga"]) < float(v["max_energy"]):
			var rehat: float = float(v.get("baki_rehat", 0.0))
			if rehat > 0.0:
				rehat = maxf(rehat - dt, 0.0)
				v["baki_rehat"] = rehat
			else:
				var kadar := _kadar_cas_untuk(id)
				v["tenaga"] = minf(float(v["max_energy"]), float(v["tenaga"]) + kadar * dt)
		# Hunger/Thirsty: logik sama seperti komponen SP (StatusPemain.gd).
		if not bool(v.get("mati", false)):
			var regen_aktif: bool = StatusPemainRef.regen_hp_aktif(
				int(v["hp"]), int(v["max_hp"]), float(v.get("hunger", 0.0)),
				float(v.get("progres_hp", 0.0)))
			var status: Dictionary = StatusPemainRef.langkah(
				float(v.get("hunger", 100.0)), float(v.get("thirsty", 100.0)),
				float(v.get("baki_lapar", 0.0)), float(v.get("baki_dahaga", 0.0)), dt,
				float(v.get("pulih_hunger", 0.0)), float(v.get("pulih_thirsty", 0.0)),
				regen_aktif, _skill_darab_email(email, "hunger_rate"),
				_skill_darab_email(email, "thirst_rate"))
			v["hunger"] = float(status["hunger"])
			v["thirsty"] = float(status["thirsty"])
			v["baki_lapar"] = float(status["baki_lapar"])
			v["baki_dahaga"] = float(status["baki_dahaga"])
			v["pulih_hunger"] = float(status.get("pulih_hunger", 0.0))
			v["pulih_thirsty"] = float(status.get("pulih_thirsty", 0.0))
			var mengisi_oxygen: bool = _oxygen_mengisi_klien(_klien[id])
			var menyusut_oxygen: bool = _oxygen_menyusut_klien(_klien[id]) \
				and not mengisi_oxygen
			var ox: Dictionary = StatusPemainRef.langkah_oxygen(
				float(v.get("oxygen", 100.0)), float(v.get("baki_oxygen", 0.0)), dt,
				menyusut_oxygen, mengisi_oxygen, _skill_darab_email(email, "oxygen_usage"))
			v["oxygen"] = float(ox["oxygen"])
			v["baki_oxygen"] = float(ox["baki_oxygen"])
			var amaran_nafas: Dictionary = StatusPemainRef.langkah_amaran_nafas(
				float(_klien[id].get("amaran_nafas_masa", -1.0)), menyusut_oxygen, dt)
			_klien[id]["amaran_nafas_masa"] = float(amaran_nafas["masa"])
			# Hunger -> HP: 30 Hunger ditukar jadi 1 HP dalam 5 saat; hanya
			# bermula bila Hunger cukup 30, berhenti bila Hunger 0 atau HP penuh.
			var regen: Dictionary = StatusPemainRef.langkah_regen_hp(
				int(v["hp"]), int(v["max_hp"]), float(v["hunger"]),
				float(v.get("progres_hp", 0.0)), dt)
			v["hunger"] = clampf(float(regen["hunger"]), 0.0, 100.0)
			v["progres_hp"] = float(regen["progres_hp"])
			if int(regen["hp"]) != int(v["hp"]):
				v["hp"] = int(regen["hp"])
				_vital_kotor = true
			var regen_skill: Dictionary = StatusPemainRef.langkah_regen_skill(
				int(v["hp"]), int(v["max_hp"]), float(v.get("progres_regen_skill", 0.0)),
				_skill_nilai_email(email, "toughness_regen"), dt)
			v["progres_regen_skill"] = float(regen_skill["progres"])
			if int(regen_skill["hp"]) != int(v["hp"]):
				v["hp"] = int(regen_skill["hp"])
				_vital_kotor = true
			_vital_auto_makan_minum(id, email, v)
			# Popup visual untuk pemain sendiri setiap tick timer (server yang
			# tentukan tick); HP sebenar hanya ditolak bila flag damage aktif.
			for _i in int(amaran_nafas.get("popup", 0)):
				_hantar(id, {"type": "kesan", "kesan": "status_popup", "id": str(id),
					"punca": "nafas", "teks": "Can't breathe"})
			for _i in int(status.get("tik_lapar", 0)):
				_hantar(id, {"type": "kesan", "kesan": "status_popup", "id": str(id),
					"punca": "hunger", "teks": "HP -1 due to hunger"})
			for _i in int(status.get("tik_dahaga", 0)):
				_hantar(id, {"type": "kesan", "kesan": "status_popup", "id": str(id),
					"punca": "thirsty", "teks": "HP -1 due to thirsty"})
			for _i in int(ox.get("tik_oxygen", 0)):
				_hantar(id, {"type": "kesan", "kesan": "status_popup", "id": str(id),
					"punca": "oxygen", "teks": "HP -1 due to oxygen"})
			var rosak: int = int(status["kerosakan"]) + int(ox.get("kerosakan", 0))
			for _i in rosak:
				if bool(v.get("mati", false)):
					break
				var hasil: Dictionary = _vital_terapkan_kerosakan(id, email, v, {"jumlah": 1.0})
				if not hasil.is_empty():
					_hantar_kesan_kerosakan(id, hasil)
		if _klien[id].get("siap", false):
			_vital_kirim_bila_berubah(id, v)

## Tolak tenaga gerak mengikut formula EnergyComponent.guna_gerak.
func _vital_gerak(v: Dictionary, delta: float, faktor: float = 1.0) -> void:
	if bool(v.get("mati", false)):
		return
	var d: float = clampf(delta, 0.0, 1.0)
	if float(v["tenaga"]) <= 0.0:
		return
	v["tenaga"] = maxf(0.0, float(v["tenaga"]) - KOS_GERAK_SESAAT * clampf(faktor, 0.0, 1.0) * d)
	v["baki_rehat"] = MASA_REHAT

func _vital_aksi(id: int, data: Dictionary, dari_mob: bool = false) -> Dictionary:
	var email := _email_klien(id)
	if email == "":
		return {}
	var v: Dictionary = _vital_email(email)
	var aksi := str(data.get("aksi", ""))
	match aksi:
		"gerak":
			# Kumpul di server (0.1 s) untuk jimat mesej; had 0.15 s setiap batch.
			var d: float = clampf(float(data.get("delta", 0.0)), 0.0, 0.15)
			v["gerak_tertunda"] = float(v.get("gerak_tertunda", 0.0)) + d
		"tembakan":
			# Server sahkan tenaga; pulang nilai rasmi.
			var kos: float = float(data.get("kos", KOS_TEMBAKAN))
			if kos <= 0.0 or kos > 100.0:
				kos = KOS_TEMBAKAN
			if not bool(v.get("mati", false)) and float(v["tenaga"]) >= kos:
				v["tenaga"] = float(v["tenaga"]) - kos
				v["baki_rehat"] = MASA_REHAT
				v["tembakan"] = int(v.get("tembakan", 0)) + 1
			_vital_kirim_bila_berubah(id, v)
		"kerosakan":
			var data_kerosakan: Dictionary = data.duplicate()
			# Hanya laluan server (proksi mob) boleh menandakan serangan mob.
			data_kerosakan["dari_mob"] = dari_mob
			var hasil: Dictionary = _vital_terapkan_kerosakan(id, email, v, data_kerosakan)
			if not hasil.is_empty():
				_hantar_kesan_kerosakan(id, hasil)
			return hasil
		"respawn":
			_vital_respawn(id, data)
	return {}

## Klien minta guna (makan/minum) satu item makanan/minuman. Server sahkan
## stok, tolak 1 item dan masukkan pemulihan beransur ke vital rasmi.
func _item_guna(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	if not StatusPemainRef.boleh_dimakan(id_item):
		return
	var v: Dictionary = _vital_email(email)
	if bool(v.get("mati", false)):
		return
	if not _vital_tolak_item(email, id_item, 1):
		_hantar_inventori(id)
		return
	_vital_beri_pemulihan(id, email, v, id_item)

## Makanan/minuman hanya boleh di-Use dari inventori Player (grid bawah),
## bukan dari BAG INVENTORY. Tolak permintaan dan hantar semula keadaan.
func _beg_guna(id: int, data: Dictionary) -> void:
	if _klien.has(id):
		_hantar_beg_kepada(id)

## Auto makan/minum (logik pilihan sama StatusPemain.pilihan_auto) bila hunger
## atau thirsty <= 30. Stok habis = tiada apa berlaku.
func _vital_auto_makan_minum(id: int, email: String, v: Dictionary) -> void:
	if bool(v.get("mati", false)):
		return
	var pilihan: Array = StatusPemainRef.pilihan_auto(
		float(v.get("hunger", 100.0)), float(v.get("thirsty", 100.0)),
		float(v.get("pulih_hunger", 0.0)), float(v.get("pulih_thirsty", 0.0)),
		func(id_item): return _indeks_item_vital(email, str(id_item)))
	for id_item in pilihan:
		if not _vital_tolak_item(email, str(id_item), 1):
			_hantar_inventori(id)
			continue
		_vital_beri_pemulihan(id, email, v, str(id_item))

## Tambah kesan pemulihan beransur satu item dan hantar vital/inventori baharu.
## HP Pill/Protein Drink pulihkan HP serta-merta melalui formula kongsi
## StatusPemain.hp_selepas_makan (sama seperti SP).
func _vital_beri_pemulihan(id: int, email: String, v: Dictionary, id_item: String) -> void:
	var baharu: Dictionary = StatusPemainRef.tambah_pemulihan_status(
		float(v.get("pulih_hunger", 0.0)), float(v.get("pulih_thirsty", 0.0)), id_item)
	v["pulih_hunger"] = float(baharu["pulih_hunger"])
	v["pulih_thirsty"] = float(baharu["pulih_thirsty"])
	var hp_lama: int = int(v.get("hp", 0))
	var hp_baru: int = StatusPemainRef.hp_selepas_makan(hp_lama, int(v.get("max_hp", HP_MAKS_LALAI)), id_item)
	if hp_baru != hp_lama:
		v["hp"] = hp_baru
	v["masa"] = Time.get_ticks_msec()
	_vital_kotor = true
	_hantar_inventori(id)
	_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
	if _klien.has(id):
		_klien[id]["vital_masa"] = int(v["masa"])
		_klien[id]["vital_tenaga"] = float(v["tenaga"])
		_klien[id]["vital_hp"] = int(v["hp"])
		_klien[id]["vital_hunger"] = float(v["hunger"])
		_klien[id]["vital_thirsty"] = float(v["thirsty"])

## Tolak stok item dari inventori rasmi (sama seperti _inventori_buang).
func _vital_tolak_item(email: String, id_item: String, jumlah: int) -> bool:
	if jumlah <= 0:
		return true
	var senarai: Array = _konteks_inventori_email(email)
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada < jumlah:
			return false
		e["kuantiti"] = ada - jumlah
		StatusPemainRef.potong_tamat(e, jumlah)
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		return true
	return false

## Kerosakan masuk: perisai magnetik menyerap satu serangan mob penuh, kemudian
## HP dikurangkan. Hanya serangan mob (`dari_mob`) menolak durability peralatan.
## Pulangkan hasil untuk kesan "kerosakan" klien pemilik.
func _vital_terapkan_kerosakan(id: int, email: String, v: Dictionary, data: Dictionary) -> Dictionary:
	if _klien_debug_bot(id):
		return {}
	var jumlah: float = clampf(float(data.get("jumlah", 0.0)), 0.0, 100.0)
	if jumlah <= 0.0 or bool(v.get("mati", false)):
		return {}
	var dari_mob: bool = bool(data.get("dari_mob", false))
	var perisai: bool = false
	var baki_perisai: int = 0
	var jumlah_hp: float = jumlah
	if dari_mob:
		# Perisai magnetik dalam slot Attachment: logik kongsi PerisaiMagnetik.
		# Setiap serangan yang disekat tolak 1 durability; baki masuk sebagai
		# serangan mob biasa (HP + durability suit/helmet/jetpack).
		if _klien.has(id):
			var klien_p: Dictionary = _klien[id]
			var tw_p = klien_p.get("tool_weapon", {})
			if typeof(tw_p) == TYPE_DICTIONARY \
					and str((tw_p as Dictionary).get(PerisaiMagnetikRef.SLOT, "")) == ID_MAGNETIC_SHIELD:
				var peta_p = klien_p.get("tool_weapon_dura", {})
				var dura_p: int = PerisaiMagnetikRef.DURA_MAKS
				if typeof(peta_p) == TYPE_DICTIONARY:
					dura_p = clampi(int((peta_p as Dictionary).get(PerisaiMagnetikRef.SLOT,
						PerisaiMagnetikRef.DURA_MAKS)), 0, PerisaiMagnetikRef.DURA_MAKS)
				else:
					peta_p = {}
				var hasil_p: Dictionary = PerisaiMagnetikRef.serap(jumlah, dura_p)
				if bool(hasil_p.get("perisai", false)):
					perisai = true
					baki_perisai = int(hasil_p.get("dura", 0))
					jumlah_hp = float(hasil_p.get("baki", 0.0))
					(peta_p as Dictionary)[PerisaiMagnetikRef.SLOT] = baki_perisai
					klien_p["tool_weapon_dura"] = peta_p
					klien_p["equip_rev"] = int(klien_p.get("equip_rev", 0)) + 1
					_klien[id] = klien_p
					_kotor = true
					if bool(klien_p.get("pos_dihantar", false)):
						_simpan_lokasi_klien(id)
					_hantar_equip_dura(id)
	if dari_mob and jumlah_hp > 0.0:
		# Space Suit: tolak 5 durability setiap 1 damage serangan mob (server autoritatif).
		if _klien.has(id):
			var per_suit = _klien[id].get("peralatan", {})
			if typeof(per_suit) == TYPE_DICTIONARY \
					and str((per_suit as Dictionary).get("body", "")) == DurabilityRef.ID_SUIT:
				var susut_suit: int = DurabilityRef.susut_kerosakan_suit(jumlah_hp)
				if susut_suit > 0:
					_dur_turun_aurora_klien(id, "body", susut_suit)
		# Space Helmet: tolak 5 durability setiap 1 damage serangan mob (server autoritatif).
		if _klien.has(id):
			var per_helm = _klien[id].get("peralatan", {})
			if typeof(per_helm) == TYPE_DICTIONARY \
					and str((per_helm as Dictionary).get("head", "")) == DurabilityRef.ID_HELMET:
				var susut_helm: int = DurabilityRef.susut_kerosakan_helmet(jumlah_hp)
				if susut_helm > 0:
					_dur_turun_aurora_klien(id, "head", susut_helm)
		# Basic EVA Jetpack: tolak 5 durability setiap 1 damage serangan mob (server autoritatif).
		if _klien.has(id):
			var per_jet = _klien[id].get("peralatan", {})
			if typeof(per_jet) == TYPE_DICTIONARY \
					and str((per_jet as Dictionary).get("backpack", "")) == DurabilityRef.ID_BACKPACK:
				var susut_jet: int = DurabilityRef.susut_kerosakan_jetpack(jumlah_hp)
				if susut_jet > 0:
					_dur_turun_aurora_klien(id, "backpack", susut_jet)
	var mati_sebelum := bool(v.get("mati", false))
	v["hp"] = maxi(int(v["hp"]) - int(jumlah_hp), 0)
	if jumlah_hp > 0.0:
		_skill_catat_klien(id, "damage_taken", 1)
		_hantar_vital(id)
	v["mati"] = int(v["hp"]) <= 0
	# Part 14: pemain mati menjatuhkan semua barang inventori ke beg di posisinya,
	# termasuk equipment yang sedang dipakai. Equipment dikosongkan serta-merta.
	if bool(v["mati"]) and not mati_sebelum:
		v["masa_mati"] = Time.get_ticks_msec()
		var lap_mati: int = 0
		if _klien.has(id):
			# Tangkap lapisan asal sebelum reset supaya beg ikut lapisan pemain.
			lap_mati = int(_klien[id].get("id_lapisan_kawasan", 0))
			_klien[id]["id_lapisan_kawasan"] = 0
		_tambah_equipment_pemain_untuk_drop(id, email)
		_beg_drop_inventori_pemain(id, email, lap_mati)
		_kosongkan_equipment_pemain_server(id)
		# Bunyi mati sekali sahaja, disiar server kepada semua klien MP.
		Sfx.mainkan("mati", -6.0)
		if has_method("_hantar_world"):
			call("_hantar_world")
		# Mati dalam kapal: lepaskan penunggang serta-merta guna logik exit
		# sedia ada (kawalan/railgun/drill/dron off) tanpa tunggu respawn.
		if has_method("_kapal_keluar_untuk_respawn"):
			call("_kapal_keluar_untuk_respawn", id)
		if has_method("_hantar_kapal"):
			call("_hantar_kapal")
	_vital_kirim_bila_berubah(id, v)
	return {
		"perisai": perisai, "baki_perisai": baki_perisai, "jumlah": jumlah_hp,
		"hp": int(v["hp"]), "mati": bool(v["mati"]), "pulih": "",
	}

## Siar kesan "kerosakan" kepada semua klien (kilat luka, nombor damage,
## popup/kilau perisai). Klien pemilik guna pemain tempatan;
## klien lain guna cermin pemain jauh yang sama.
func _hantar_kesan_kerosakan(id: int, hasil: Dictionary) -> void:
	if not _klien.has(id):
		return
	var mesej := {"type": "kesan", "kesan": "kerosakan", "id": str(id)}
	for k in hasil.keys():
		mesej[k] = hasil[k]
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(int(id_lain), mesej)

## Indeks item dalam susunan inventori (1 hingga akhir) untuk peraturan seri.
func _indeks_item_vital(email: String, id_item: String) -> int:
	var senarai: Array = _konteks_inventori_email(email)
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and int(e.get("kuantiti", 0)) > 0:
			return i
	return -1

## Klien minta respawn: HP penuh, mati false, dan pemain keluar dari kapal
## (single player: RespawnComponent ke titik respawn, di luar kapal).
## Pastikan item equipment yang sedang dipakai pemain ada dalam inventori
## sebelum mati drop, walaupun entri inventori asal tiada.
func _tambah_equipment_pemain_untuk_drop(id: int, email: String) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	# Semua equipment dipakai mesti masuk senarai jatuh; jangan langkau ikut id
	# jenis kerana dua salinan id sama boleh ada uid/durability/upgrade berbeza.
	var item_dipakai: Array = []
	var tambah := func(id_eq: String, data_eq: Dictionary) -> void:
		if id_eq.is_empty():
			return
		var salinan: Dictionary = data_eq.duplicate(true)
		if DurabilityRef.ada(id_eq):
			DurabilityRef.siapkan(salinan, data_eq)
			DurabilityRef.pastikan_uid(salinan)
		item_dipakai.append({"data": salinan})
	var peta_dura_a = klien.get("peralatan_dura", {})
	var peta_uid_a = klien.get("peralatan_uid", {})
	var bangun_aurora := func(slot_a: String, id_eq: String) -> void:
		if id_eq.is_empty():
			return
		var data_eq: Dictionary = EquipAuroraRef.data_item(slot_a)
		if data_eq.is_empty() or str(data_eq.get("id", "")) != id_eq:
			data_eq = {"id": id_eq, "nama": id_eq,
				"ikon_path": _laluan_ikon_item({"id": id_eq}), "scene_path": ""}
		var dura_a: int = int((peta_dura_a as Dictionary).get(slot_a, DurabilityRef.MAX)) if typeof(peta_dura_a) == TYPE_DICTIONARY else DurabilityRef.MAX
		DurabilityRef.set_nilai(data_eq, dura_a)
		if typeof(peta_uid_a) == TYPE_DICTIONARY:
			var u_ad: String = str((peta_uid_a as Dictionary).get(slot_a, ""))
			if u_ad != "":
				data_eq["uid"] = u_ad
		tambah.call(id_eq, data_eq)
	var peralatan = klien.get("peralatan", {})
	if typeof(peralatan) == TYPE_DICTIONARY and not (peralatan as Dictionary).is_empty():
		for slot in (peralatan as Dictionary).keys():
			bangun_aurora.call(str(slot), str((peralatan as Dictionary).get(slot, "")))
	else:
		var mask := int(klien.get("aurora", 0))
		if mask != 0:
			for slot in EquipAuroraRef.SLOTS:
				if (mask & EquipAuroraRef.bit_slot(str(slot))) == 0:
					continue
				bangun_aurora.call(str(slot), EquipAuroraRef.id_untuk_slot(str(slot)))
	var tw_drop = klien.get("tool_weapon", {})
	var peta_dura_tw = klien.get("tool_weapon_dura", {})
	if typeof(tw_drop) == TYPE_DICTIONARY and not (tw_drop as Dictionary).is_empty():
		for slot_tw in (tw_drop as Dictionary).keys():
			var id_tw := str((tw_drop as Dictionary).get(slot_tw, ""))
			if id_tw.is_empty():
				continue
			var peta_upg_twd = klien.get("tool_weapon_upgrade", {})
			var upg_twd = (peta_upg_twd as Dictionary).get(str(slot_tw), {}) if typeof(peta_upg_twd) == TYPE_DICTIONARY else {}
			var data_tw_drop: Dictionary = _data_tool_weapon_server(id_tw, upg_twd)
			var dura_tw: int = int((peta_dura_tw as Dictionary).get(str(slot_tw), DurabilityRef.MAX)) if typeof(peta_dura_tw) == TYPE_DICTIONARY else DurabilityRef.MAX
			DurabilityRef.set_nilai(data_tw_drop, dura_tw)
			var peta_uid_twd = klien.get("tool_weapon_uid", {})
			if typeof(peta_uid_twd) == TYPE_DICTIONARY:
				var u_twd: String = str((peta_uid_twd as Dictionary).get(str(slot_tw), ""))
				if u_twd != "":
					data_tw_drop["uid"] = u_twd
			tambah.call(id_tw, data_tw_drop)
	var legasi: bool = not bool(klien.get("equip_dipindah", true))
	var senarai: Array = _konteks_inventori_email(email)
	if DurabilityRef.gabung_item_jatuh(senarai, item_dipakai, legasi):
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()

## Slot sah: left_hand / right_hand untuk Gun, Pickaxe, Drill; drone untuk dron.
func _adalah_drone_tw(id_item: String) -> bool:
	return id_item == "drone_ringan" or id_item == "drone_sederhana" or id_item == "drone_berat"

func _adalah_alat_tangan_tw(id_item: String) -> bool:
	return id_item == "item_0043" or id_item == "item_0044" or id_item == "item_0045" or id_item == "item_0047"

func _slot_sah_tw(id_item: String, slot: String) -> bool:
	if _adalah_drone_tw(id_item):
		return slot == "drone"
	if _adalah_alat_tangan_tw(id_item):
		return slot == "left_hand" or slot == "right_hand"
	if id_item == ID_MAGNETIC_SHIELD:
		return slot == PerisaiMagnetikRef.SLOT
	return false

func _adalah_weapon_tw(id_item: String) -> bool:
	return _adalah_drone_tw(id_item) or id_item == "item_0043"

## Data item untuk slot Left Hand / Right Hand / Drone daripada id sahaja (relog MP).
func _data_tool_weapon_server(id_item: String, upgrade = null) -> Dictionary:
	var hasil_tw: Dictionary = _data_tool_weapon_asas(id_item)
	if typeof(upgrade) == TYPE_DICTIONARY:
		GunUpgradeRef.tampal_upgrade(hasil_tw, upgrade)
	DurabilityRef.siapkan(hasil_tw)
	return hasil_tw

func _data_tool_weapon_asas(id_item: String) -> Dictionary:
	if id_item == ID_MAGNETIC_SHIELD:
		return {
			"id": id_item,
			"nama": PerisaiMagnetikRef.NAMA,
			"ikon_path": PerisaiMagnetikRef.IKON_PATH,
			"scene_path": PerisaiMagnetikRef.SCENE_PATH,
		}
	if id_item.begins_with("drone_"):
		var nama_dron := {
			"drone_ringan": "Mk I Combat Drone",
			"drone_sederhana": "Mk II Combat Drone",
			"drone_berat": "Mk III Combat Drone",
		}
		return {
			"id": id_item,
			"nama": str(nama_dron.get(id_item, id_item)),
			"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
			"scene_path": "",
		}
	if id_item == "item_0043":
		return {
			"id": id_item,
			"nama": EquipAuroraRef.nama_paparan(id_item) if EquipAuroraRef.nama_paparan(id_item) != "" else "Basic EVA Blaster",
			"ikon_path": "res://scene/Item/0043Pistol/Image_pistol.png",
			"scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn",
		}
	if id_item == "item_0044":
		return {
			"id": id_item,
			"nama": "Steel Pickaxe",
			"ikon_path": "res://scene/Item/0044Pickaxe/Image_pickaxe.png",
			"scene_path": "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn",
		}
	if id_item == "item_0045":
		return {
			"id": id_item,
			"nama": "Steel Drill",
			"ikon_path": "res://scene/Item/0045Drill/Image_drill.png",
			"scene_path": "res://scene/Item/0045Drill/0045Drill.tscn",
		}
	if id_item == "item_0047":
		return {
			"id": id_item,
			"nama": "Flashlight",
			"ikon_path": "res://scene/Item/0047Flashlight/flashlight_256.png",
			"scene_path": "res://scene/Item/0047Flashlight/0047Flashlight.tscn",
		}
	return {
		"id": id_item,
		"nama": id_item,
		"ikon_path": _laluan_ikon_item({"id": id_item}),
		"scene_path": "",
	}

## Pindah 1 unit tool/Gun/dron antara inventori server dan satu slot tangan/dron.
## Semua laluan (termasuk tolak) dibalas equip_dura supaya slot optimistik klien
## kembali sepadan dengan keadaan server.
func _equip_aksi_tw(id: int, email: String, klien: Dictionary,
		id_item: String, slot: String, pakai: bool, dura_pilih: int = -1,
		uid_pilih: String = "") -> void:
	_equip_aksi_tw_teras(id, email, klien, id_item, slot, pakai, dura_pilih, uid_pilih)
	if _klien.has(id):
		_hantar_equip_dura(id)

func _equip_aksi_tw_teras(id: int, email: String, klien: Dictionary,
		id_item: String, slot: String, pakai: bool, dura_pilih: int = -1,
		uid_pilih: String = "") -> void:
	if slot != "left_hand" and slot != "right_hand" and slot != "drone" \
			and slot != PerisaiMagnetikRef.SLOT:
		return
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		tw = {}
	var peta: Dictionary = klien.get("tool_weapon_dura", {})
	if typeof(peta) != TYPE_DICTIONARY:
		peta = {}
	var peta_uid: Dictionary = klien.get("tool_weapon_uid", {})
	if typeof(peta_uid) != TYPE_DICTIONARY:
		peta_uid = {}
	var peta_upg: Dictionary = klien.get("tool_weapon_upgrade", {})
	if typeof(peta_upg) != TYPE_DICTIONARY:
		peta_upg = {}
	if pakai:
		if id_item == "" or _inventori_bilangan(email, id_item) <= 0:
			_hantar_inventori(id)
			return
		if not _slot_sah_tw(id_item, slot):
			_hantar_inventori(id)
			return
		var diambil: Dictionary = _inventori_ambil_satu(email, id_item, dura_pilih, uid_pilih)
		if diambil.is_empty():
			_hantar_inventori(id)
			return
		var lama: String = str(tw.get(slot, ""))
		var dura_lama: int = int(peta.get(slot, DurabilityRef.MAX))
		# Hanya salinan yang SAMA (uid sama) tidak perlu ditukar. Dua Gun id
		# sama tetapi uid/level berbeza mesti boleh bertukar walaupun durability
		# salinan baharu lebih rendah.
		var u_slot_lama: String = str(peta_uid.get(slot, ""))
		var u_item_baru: String = DurabilityRef.uid(diambil)
		var identiti_sama: bool = lama == id_item and lama != "" \
			and ((u_slot_lama != "" and u_item_baru != "" and u_slot_lama == u_item_baru) \
				or (u_slot_lama == "" and u_item_baru == "" and dura_lama == DurabilityRef.nilai(diambil)))
		if identiti_sama:
			_inventori_tambah(email, diambil, 1)
			_hantar_inventori(id)
			return
		# Alat bukan Gun kekalkan peraturan lama: jangan tukar kepada salinan
		# id sama yang durability-nya tidak lebih tinggi. Gun ikut identiti uid.
		if id_item != GunUpgradeRef.ID_GUN and lama == id_item and lama != "" \
				and dura_lama >= DurabilityRef.nilai(diambil):
			_inventori_tambah(email, diambil, 1)
			_hantar_inventori(id)
			return
		if lama != "":
			var upg_lama = peta_upg.get(slot, {})
			var data_l: Dictionary = _data_tool_weapon_server(lama, upg_lama)
			DurabilityRef.set_nilai(data_l, dura_lama)
			var u_lama: String = str(peta_uid.get(slot, ""))
			if u_lama != "":
				data_l["uid"] = u_lama
			else:
				DurabilityRef.pastikan_uid(data_l)
			_inventori_tambah(email, data_l, 1)
			(tw as Dictionary).erase(slot)
		(tw as Dictionary)[slot] = id_item
		peta[slot] = DurabilityRef.nilai(diambil)
		peta_uid[slot] = DurabilityRef.pastikan_uid(diambil)
		var upg_baru: Dictionary = GunUpgradeRef.data_upgrade(diambil)
		if upg_baru.is_empty():
			peta_upg.erase(slot)
		else:
			peta_upg[slot] = upg_baru
	else:
		var lama_off: String = str(tw.get(slot, ""))
		if lama_off == "":
			_hantar_inventori(id)
			return
		(tw as Dictionary).erase(slot)
		var upg_off = peta_upg.get(slot, {})
		var data_off: Dictionary = _data_tool_weapon_server(lama_off, upg_off)
		DurabilityRef.set_nilai(data_off, int(peta.get(slot, DurabilityRef.MAX)))
		var u_off: String = str(peta_uid.get(slot, ""))
		if u_off != "":
			data_off["uid"] = u_off
		else:
			DurabilityRef.pastikan_uid(data_off)
		_inventori_tambah(email, data_off, 1)
		peta.erase(slot)
		peta_uid.erase(slot)
		peta_upg.erase(slot)
	klien["tool_weapon_dura"] = peta
	klien["tool_weapon_uid"] = peta_uid
	klien["tool_weapon_upgrade"] = peta_upg
	if slot == "left_hand" or slot == "right_hand":
		# Pistol/Gun yang tiada lagi dalam mana-mana tangan disimpan.
		var masih_tangan: bool = str((tw as Dictionary).get("left_hand", "")) == "item_0043" \
			or str((tw as Dictionary).get("right_hand", "")) == "item_0043"
		if not masih_tangan:
			klien["senjata_aktif"] = ""
			if has_method("_reset_stat_gun"):
				call("_reset_stat_gun", id)
	if slot == "drone" and int(klien.get("drone", -1)) >= 0:
		klien["drone"] = -1
		if has_method("_hantar_drone_state"):
			call("_hantar_drone_state", id, -1)
	klien["tool_weapon"] = tw
	# Naikkan rev supaya mesej pos lama dalam perjalanan tidak menimpa
	# pertukaran equip ini di server.
	klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
	_klien[id] = klien
	_kotor = true
	if bool(klien.get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_hantar_inventori(id)

## Data MP lama menyimpan unit equipped dalam inventori; buang sekali sahaja
## supaya item equipped tidak kembali muncul dalam beg selepas relog.
func _migrasi_equip_lama_mp(email: String, rekod: Dictionary) -> void:
	if bool(rekod.get("equip_dipindah", false)):
		return
	rekod["equip_dipindah"] = true
	_kotor = true
	for id_buang in ItemDibuangRef.DIBUANG:
		_inventori_tolak_satu(email, str(id_buang))
	var peralatan: Dictionary = _normalis_peralatan_mp(rekod.get("peralatan", {}))
	for slot in peralatan.keys():
		var id_eq := str(peralatan.get(slot, ""))
		if id_eq != "":
			_inventori_tolak_satu(email, id_eq)

## Pindah 1 unit equipment antara inventori server dan slot equipment pemain.
## Klien menghantar niat; server yang tolak/tambah inventori dan simpan state.
func _equip_aksi(id: int, data: Dictionary) -> void:
	_equip_aksi_teras(id, data)
	if _klien.has(id):
		_hantar_equip_dura(id)

func _equip_aksi_teras(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var slot := str(data.get("slot", ""))
	var pakai := bool(data.get("pakai", false))
	var klien: Dictionary = _klien[id]
	var dura_pilih: int = int(data.get("durability", -1))
	var uid_pilih: String = str(data.get("uid", ""))
	if slot == "left_hand" or slot == "right_hand" or slot == "drone" \
			or slot == PerisaiMagnetikRef.SLOT:
		_equip_aksi_tw_teras(id, email, klien, id_item, slot, pakai, dura_pilih, uid_pilih)
		return
	if slot == "suit":
		_hantar_inventori(id)
		return
	var peralatan: Dictionary = klien.get("peralatan", {})
	if typeof(peralatan) != TYPE_DICTIONARY:
		peralatan = {}
	var peta_a: Dictionary = klien.get("peralatan_dura", {})
	if typeof(peta_a) != TYPE_DICTIONARY:
		peta_a = {}
	var peta_uid_a: Dictionary = klien.get("peralatan_uid", {})
	if typeof(peta_uid_a) != TYPE_DICTIONARY:
		peta_uid_a = {}
	if pakai:
		if id_item == "" or _inventori_bilangan(email, id_item) <= 0:
			_hantar_inventori(id)
			return
		var slot_aurora: String = EquipAuroraRef.slot_untuk_id(id_item)
		if slot_aurora == "" or slot_aurora != slot:
			_hantar_inventori(id)
			return
		var diambil_a: Dictionary = _inventori_ambil_satu(email, id_item, dura_pilih, uid_pilih)
		if diambil_a.is_empty():
			_hantar_inventori(id)
			return
		var lama: String = str(peralatan.get(slot_aurora, ""))
		if lama == id_item and lama != "" \
				and int(peta_a.get(slot_aurora, DurabilityRef.MAX)) >= DurabilityRef.nilai(diambil_a):
			_inventori_tambah(email, diambil_a, 1)
			_hantar_inventori(id)
			return
		if lama != "":
			var da_lama: Dictionary = EquipAuroraRef.data_item(slot_aurora)
			DurabilityRef.set_nilai(da_lama, int(peta_a.get(slot_aurora, DurabilityRef.MAX)))
			var u_la: String = str(peta_uid_a.get(slot_aurora, ""))
			if u_la != "":
				da_lama["uid"] = u_la
			else:
				DurabilityRef.pastikan_uid(da_lama)
			_inventori_tambah(email, da_lama, 1)
			peta_a.erase(slot_aurora)
			peta_uid_a.erase(slot_aurora)
		peralatan[slot_aurora] = id_item
		peta_a[slot_aurora] = DurabilityRef.nilai(diambil_a)
		peta_uid_a[slot_aurora] = DurabilityRef.pastikan_uid(diambil_a)
	else:
		var slot_aurora: String = EquipAuroraRef.slot_untuk_id(id_item)
		if slot_aurora == "" and slot in EquipAuroraRef.SLOTS:
			slot_aurora = slot
		if slot_aurora != "":
			var lama: String = str(peralatan.get(slot_aurora, ""))
			if lama == "":
				lama = EquipAuroraRef.id_untuk_slot(slot_aurora)
			peralatan.erase(slot_aurora)
			var da_off: Dictionary = EquipAuroraRef.data_item(slot_aurora)
			DurabilityRef.set_nilai(da_off, int(peta_a.get(slot_aurora, DurabilityRef.MAX)))
			var u_off_a: String = str(peta_uid_a.get(slot_aurora, ""))
			if u_off_a != "":
				da_off["uid"] = u_off_a
			else:
				DurabilityRef.pastikan_uid(da_off)
			_inventori_tambah(email, da_off, 1)
			peta_a.erase(slot_aurora)
			peta_uid_a.erase(slot_aurora)
	klien["aurora"] = EquipAuroraRef.mask_dari_items(peralatan)
	klien["peralatan"] = peralatan
	klien["peralatan_dura"] = peta_a
	klien["peralatan_uid"] = peta_uid_a
	klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
	_klien[id] = klien
	_kotor = true
	if bool(klien.get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_hantar_inventori(id)

## Ambil salinan id sama dalam inventori server (durability > 0 tertinggi)
## untuk auto-slot selepas item equipped rosak/musnah.
func _dur_ambil_calon_slot(email: String, id_item: String) -> Dictionary:
	if email == "" or id_item == "":
		return {}
	var senarai: Array = _konteks_inventori_email(email)
	DurabilityRef.pastikan_uid_senarai(senarai)
	var uid_pilih := ""
	var dura_pilih: int = -1
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) != id_item or int(e.get("kuantiti", 0)) <= 0:
			continue
		var dur: int = DurabilityRef.nilai(e)
		if DurabilityRef.ada(id_item) and dur <= 0:
			continue
		if dur > dura_pilih:
			dura_pilih = dur
			uid_pilih = DurabilityRef.uid(e)
	if uid_pilih == "":
		return {}
	return _inventori_ambil_satu(email, id_item, -1, uid_pilih)

func _dur_auto_slot_tw(email: String, klien: Dictionary, tw, peta, peta_uid,
		slot: String, id_item: String) -> bool:
	if typeof(tw) != TYPE_DICTIONARY or typeof(peta) != TYPE_DICTIONARY \
			or typeof(peta_uid) != TYPE_DICTIONARY:
		return false
	var diambil: Dictionary = _dur_ambil_calon_slot(email, id_item)
	if diambil.is_empty():
		return false
	(tw as Dictionary)[slot] = id_item
	(peta as Dictionary)[slot] = DurabilityRef.nilai(diambil)
	(peta_uid as Dictionary)[slot] = DurabilityRef.pastikan_uid(diambil)
	var peta_upg = klien.get("tool_weapon_upgrade", {})
	if typeof(peta_upg) != TYPE_DICTIONARY:
		peta_upg = {}
	var upg_auto: Dictionary = GunUpgradeRef.data_upgrade(diambil)
	if upg_auto.is_empty():
		(peta_upg as Dictionary).erase(slot)
	else:
		(peta_upg as Dictionary)[slot] = upg_auto
	klien["tool_weapon_upgrade"] = peta_upg
	klien["tool_weapon"] = tw
	klien["tool_weapon_dura"] = peta
	klien["tool_weapon_uid"] = peta_uid
	return true

func _dur_auto_slot_aurora(email: String, klien: Dictionary, peralatan, peta,
		peta_uid, slot: String, id_item: String) -> bool:
	if typeof(peralatan) != TYPE_DICTIONARY or typeof(peta) != TYPE_DICTIONARY \
			or typeof(peta_uid) != TYPE_DICTIONARY:
		return false
	var diambil: Dictionary = _dur_ambil_calon_slot(email, id_item)
	if diambil.is_empty():
		return false
	(peralatan as Dictionary)[slot] = id_item
	(peta as Dictionary)[slot] = DurabilityRef.nilai(diambil)
	(peta_uid as Dictionary)[slot] = DurabilityRef.pastikan_uid(diambil)
	klien["peralatan"] = peralatan
	klien["peralatan_dura"] = peta
	klien["peralatan_uid"] = peta_uid
	klien["aurora"] = EquipAuroraRef.mask_dari_items(peralatan)
	return true

## Turunkan durability alat/senjata yang dipakai pemain di server; auto-unequip
## dan pulangkan item apabila 0. Pulangkan durability baru (-1 jika tiada).
func _dur_turun_alat_klien(id: int, slot: String, n: int = 1) -> int:
	if not _klien.has(id) or n <= 0:
		return -1
	if _klien_debug_bot(id):
		var peta_d = _klien[id].get("tool_weapon_dura", {})
		return int((peta_d as Dictionary).get(slot, DurabilityRef.MAX)) if typeof(peta_d) == TYPE_DICTIONARY else -1
	var email_w := _email_klien(id)
	if email_w != "" and n < DurabilityRef.MAX:
		n = SkillRef.susut_berkesan(n, _skill_darab_email(email_w, "mechanic_wear"), randf())
		if n <= 0:
			return int((_klien[id].get("tool_weapon_dura", {}) as Dictionary).get(slot, DurabilityRef.MAX)) if typeof(_klien[id].get("tool_weapon_dura", {})) == TYPE_DICTIONARY else -1
	var klien: Dictionary = _klien[id]
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return -1
	var id_item := str((tw as Dictionary).get(slot, ""))
	if id_item == "" or not DurabilityRef.ada(id_item):
		return -1
	var peta: Dictionary = klien.get("tool_weapon_dura", {})
	if typeof(peta) != TYPE_DICTIONARY:
		peta = {}
	var peta_uid: Dictionary = klien.get("tool_weapon_uid", {})
	if typeof(peta_uid) != TYPE_DICTIONARY:
		peta_uid = {}
	var peta_upg: Dictionary = klien.get("tool_weapon_upgrade", {})
	if typeof(peta_upg) != TYPE_DICTIONARY:
		peta_upg = {}
	var upg_slot = peta_upg.get(slot, {})
	var maks_slot: int = GunUpgradeRef.maks_dura_untuk(id_item, upg_slot)
	var dur: int = clampi(int(peta.get(slot, DurabilityRef.MAX)) - n, 0, maks_slot)
	peta[slot] = dur
	klien["tool_weapon_dura"] = peta
	if dur <= 0:
		(tw as Dictionary).erase(slot)
		peta.erase(slot)
		klien["tool_weapon"] = tw
		var data_pulang: Dictionary = _data_tool_weapon_server(id_item, upg_slot)
		DurabilityRef.set_nilai(data_pulang, 0)
		var u_pulang: String = str(peta_uid.get(slot, ""))
		if u_pulang != "":
			data_pulang["uid"] = u_pulang
		else:
			DurabilityRef.pastikan_uid(data_pulang)
		peta_uid.erase(slot)
		klien["tool_weapon_uid"] = peta_uid
		peta_upg.erase(slot)
		klien["tool_weapon_upgrade"] = peta_upg
		var email := _email_klien(id)
		if email != "":
			_inventori_tambah(email, data_pulang, 1)
			_dur_auto_slot_tw(email, klien, tw, peta, peta_uid, slot, id_item)
			_hantar_inventori(id)
		if slot == "left_hand" or slot == "right_hand":
			var masih_tangan: bool = str((tw as Dictionary).get("left_hand", "")) == "item_0043" \
				or str((tw as Dictionary).get("right_hand", "")) == "item_0043"
			if not masih_tangan:
				klien["senjata_aktif"] = ""
				if has_method("_reset_stat_gun"):
					call("_reset_stat_gun", id)
		if slot == "drone" and int(klien.get("drone", -1)) >= 0:
			klien["drone"] = -1
			if has_method("_hantar_drone_state"):
				call("_hantar_drone_state", id, -1)
	klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
	_klien[id] = klien
	_kotor = true
	if bool(klien.get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_hantar_equip_dura(id)
	return dur

## Hantar snapshot durability + slot equipment rasmi server kepada pemilik.
func _hantar_equip_dura(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var peta_tw = klien.get("tool_weapon_dura", {})
	var peta_a = klien.get("peralatan_dura", {})
	var peta_uid_tw = klien.get("tool_weapon_uid", {})
	var peta_uid_a = klien.get("peralatan_uid", {})
	var tw = klien.get("tool_weapon", {})
	var peralatan = klien.get("peralatan", {})
	_hantar(id, {
		"type": "kesan",
		"kesan": "equip_dura",
		"equip_rev": int(klien.get("equip_rev", 0)),
		"equip_dura": {
			"tool_weapon": (peta_tw as Dictionary).duplicate(true) if typeof(peta_tw) == TYPE_DICTIONARY else {},
			"peralatan": (peta_a as Dictionary).duplicate(true) if typeof(peta_a) == TYPE_DICTIONARY else {},
		},
		"tool_weapon": (tw as Dictionary).duplicate(true) if typeof(tw) == TYPE_DICTIONARY else {},
		"peralatan": (peralatan as Dictionary).duplicate(true) if typeof(peralatan) == TYPE_DICTIONARY else {},
		"tool_weapon_uid": (peta_uid_tw as Dictionary).duplicate(true) if typeof(peta_uid_tw) == TYPE_DICTIONARY else {},
		"tool_weapon_upgrade": (klien.get("tool_weapon_upgrade", {}) as Dictionary).duplicate(true) if typeof(klien.get("tool_weapon_upgrade", {})) == TYPE_DICTIONARY else {},
		"peralatan_uid": (peta_uid_a as Dictionary).duplicate(true) if typeof(peta_uid_a) == TYPE_DICTIONARY else {},
		"aurora": int(klien.get("aurora", 0)),
		"senjata_aktif": str(klien.get("senjata_aktif", "")),
	})

## Space Suit dipakai: susut 2 durability setiap 60 s di server (MP).
func _tick_suit_dura_klien(id: int, delta: float) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var peralatan = klien.get("peralatan", {})
	var dipakai: bool = typeof(peralatan) == TYPE_DICTIONARY \
		and str((peralatan as Dictionary).get("body", "")) == DurabilityRef.ID_SUIT \
		and not _klien_dalam_rangkaian_oksigen(klien)
	var hasil: Dictionary = DurabilityRef.langkah_masa_suit(
		float(klien.get("masa_suit_dura", 0.0)), delta, dipakai)
	klien["masa_suit_dura"] = float(hasil["masa"])
	_klien[id] = klien
	var n: int = int(hasil["susut"])
	while n > 0:
		if not _klien.has(id):
			break
		var per_terkini = _klien[id].get("peralatan", {})
		if typeof(per_terkini) != TYPE_DICTIONARY \
				or str((per_terkini as Dictionary).get("body", "")) != DurabilityRef.ID_SUIT:
			break
		var ambil: int = mini(n, DurabilityRef.SUSUT_SUIT_DIPAKAI)
		_dur_turun_aurora_klien(id, "body", ambil)
		n -= ambil

## Space Helmet dipakai: susut 2 durability setiap 60 s di server (MP).
func _tick_helmet_dura_klien(id: int, delta: float) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var peralatan = klien.get("peralatan", {})
	var dipakai: bool = typeof(peralatan) == TYPE_DICTIONARY \
		and str((peralatan as Dictionary).get("head", "")) == DurabilityRef.ID_HELMET \
		and not _klien_dalam_rangkaian_oksigen(klien)
	var hasil: Dictionary = DurabilityRef.langkah_masa_helmet(
		float(klien.get("masa_helmet_dura", 0.0)), delta, dipakai)
	klien["masa_helmet_dura"] = float(hasil["masa"])
	_klien[id] = klien
	var n: int = int(hasil["susut"])
	while n > 0:
		if not _klien.has(id):
			break
		var per_terkini = _klien[id].get("peralatan", {})
		if typeof(per_terkini) != TYPE_DICTIONARY \
				or str((per_terkini as Dictionary).get("head", "")) != DurabilityRef.ID_HELMET:
			break
		var ambil: int = mini(n, DurabilityRef.SUSUT_HELMET_DIPAKAI)
		_dur_turun_aurora_klien(id, "head", ambil)
		n -= ambil

## Turunkan durability Aurora (backpack/helmet) di server; item rosak dikembalikan
## ke inventori dengan durability 0. Pulangkan nilai baharu (-1 jika tiada).
func _dur_turun_aurora_klien(id: int, slot: String, n: int = 1) -> int:
	if not _klien.has(id) or n <= 0:
		return -1
	if _klien_debug_bot(id):
		var peta_d = _klien[id].get("peralatan_dura", {})
		return int((peta_d as Dictionary).get(slot, DurabilityRef.MAX)) if typeof(peta_d) == TYPE_DICTIONARY else -1
	var email_w := _email_klien(id)
	if email_w != "" and n < DurabilityRef.MAX:
		n = SkillRef.susut_berkesan(n, _skill_darab_email(email_w, "mechanic_wear"), randf())
		if n <= 0:
			var peta_w = _klien[id].get("peralatan_dura", {})
			return int((peta_w as Dictionary).get(slot, DurabilityRef.MAX)) if typeof(peta_w) == TYPE_DICTIONARY else -1
	var klien: Dictionary = _klien[id]
	var peralatan = klien.get("peralatan", {})
	if typeof(peralatan) != TYPE_DICTIONARY:
		return -1
	var id_item := str((peralatan as Dictionary).get(slot, ""))
	if id_item == "" or not DurabilityRef.ada(id_item):
		return -1
	var peta: Dictionary = klien.get("peralatan_dura", {})
	if typeof(peta) != TYPE_DICTIONARY:
		peta = {}
	var peta_uid_a: Dictionary = klien.get("peralatan_uid", {})
	if typeof(peta_uid_a) != TYPE_DICTIONARY:
		peta_uid_a = {}
	var semasa: int = int(peta.get(slot, DurabilityRef.MAX))
	var salinan: Dictionary = {"id": id_item, "durability": semasa}
	var baru: int = DurabilityRef.kurangkan(salinan, n)
	if baru > 0:
		peta[slot] = baru
	else:
		peta.erase(slot)
		(peralatan as Dictionary).erase(slot)
		klien["peralatan"] = peralatan
		klien["aurora"] = EquipAuroraRef.mask_dari_items(peralatan)
		var data_pulang: Dictionary = EquipAuroraRef.data_item(slot)
		if data_pulang.is_empty() or str(data_pulang.get("id", "")) != id_item:
			data_pulang = {"id": id_item, "nama": id_item,
				"ikon_path": _laluan_ikon_item({"id": id_item}), "scene_path": ""}
		DurabilityRef.set_nilai(data_pulang, 0)
		var u_pulang_a: String = str(peta_uid_a.get(slot, ""))
		if u_pulang_a != "":
			data_pulang["uid"] = u_pulang_a
		else:
			DurabilityRef.pastikan_uid(data_pulang)
		peta_uid_a.erase(slot)
		klien["peralatan_uid"] = peta_uid_a
		var email := _email_klien(id)
		if email != "":
			_inventori_tambah(email, data_pulang, 1)
			_dur_auto_slot_aurora(email, klien, peralatan, peta, peta_uid_a, slot, id_item)
			_hantar_inventori(id)
	klien["peralatan_dura"] = peta
	klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
	_klien[id] = klien
	_kotor = true
	if bool(klien.get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_hantar_equip_dura(id)
	return baru

## Klien minta server kurangkan durability untuk aksi tempatan kongsi (jetpack,
## helmet, batu lombong biome). Server kekal autoriti nilai dan had.
func _dur_guna(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var jenis := str(data.get("jenis", ""))
	var slot := str(data.get("slot", ""))
	var n: int = clampi(int(data.get("n", 1)), 1, DurabilityRef.MAX)
	if jenis == "aurora":
		_dur_turun_aurora_klien(id, slot, n)
	elif jenis == "senjata":
		if slot == "left_hand" or slot == "right_hand" or slot == "drone":
			_dur_turun_alat_klien(id, slot, n)

## Cari slot tangan yang memegang alat (pickaxe/drill) untuk turun durability.
func _dur_turun_alat_tangan(id: int, id_alat: String, n: int = 1) -> int:
	if not _klien.has(id):
		return -1
	var klien: Dictionary = _klien[id]
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return -1
	for slot in ["right_hand", "left_hand"]:
		if str((tw as Dictionary).get(slot, "")) == id_alat:
			return _dur_turun_alat_klien(id, slot, n)
	return -1

## Snapshot durability dari klien tidak boleh menimpa nilai server. Hantar
## semula snapshot rasmi supaya klien lama/nyahsegerak pulih.
func _dur_sync(id: int, _data: Dictionary) -> void:
	if not _klien.has(id):
		return
	_hantar_equip_dura(id)

## Item patah (durability 0) di klien: kosongkan slot dan pulangkan ke beg.
func _dur_patah(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	var klien: Dictionary = _klien[id]
	var slot := str(data.get("slot", ""))
	var id_item := str(data.get("id", ""))
	var data_item: Dictionary = data.get("data", {}) if typeof(data.get("data", {})) == TYPE_DICTIONARY else {}
	if data_item.is_empty():
		data_item = {"id": id_item, "nama": id_item, "ikon_path": _laluan_ikon_item({"id": id_item}), "scene_path": ""}
	if DurabilityRef.ada(id_item):
		data_item["durability"] = 0
	if slot == "suit":
		return
	var jenis_auto := ""
	var peralatan: Dictionary = klien.get("peralatan", {})
	var peta_a: Dictionary = klien.get("peralatan_dura", {})
	var peta_uid_a: Dictionary = klien.get("peralatan_uid", {})
	var tw: Dictionary = klien.get("tool_weapon", {})
	var peta_tw: Dictionary = klien.get("tool_weapon_dura", {})
	var peta_uid_tw: Dictionary = klien.get("tool_weapon_uid", {})
	if typeof(peta_uid_a) != TYPE_DICTIONARY:
		peta_uid_a = {}
	if typeof(peta_uid_tw) != TYPE_DICTIONARY:
		peta_uid_tw = {}
	if typeof(peralatan) == TYPE_DICTIONARY and peralatan.has(slot):
		jenis_auto = "aurora"
		peralatan.erase(slot)
		if typeof(peta_a) == TYPE_DICTIONARY:
			peta_a.erase(slot)
		var u_pa: String = str(peta_uid_a.get(slot, ""))
		if DurabilityRef.uid(data_item) == "" and u_pa != "":
			data_item["uid"] = u_pa
		peta_uid_a.erase(slot)
		klien["peralatan"] = peralatan
		klien["peralatan_dura"] = peta_a
		klien["peralatan_uid"] = peta_uid_a
		klien["aurora"] = EquipAuroraRef.mask_dari_items(peralatan)
	elif typeof(tw) == TYPE_DICTIONARY and tw.has(slot):
		jenis_auto = "senjata"
		tw.erase(slot)
		if typeof(peta_tw) == TYPE_DICTIONARY:
			peta_tw.erase(slot)
			var u_pt: String = str(peta_uid_tw.get(slot, ""))
			if DurabilityRef.uid(data_item) == "" and u_pt != "":
				data_item["uid"] = u_pt
			peta_uid_tw.erase(slot)
			klien["tool_weapon"] = tw
			klien["tool_weapon_dura"] = peta_tw
			klien["tool_weapon_uid"] = peta_uid_tw
			if slot == "drone" and int(klien.get("drone", -1)) >= 0:
				klien["drone"] = -1
				if has_method("_hantar_drone_state"):
					call("_hantar_drone_state", id, -1)
			if slot == "left_hand" or slot == "right_hand":
				var masih_tangan: bool = str((tw as Dictionary).get("left_hand", "")) == "item_0043" \
					or str((tw as Dictionary).get("right_hand", "")) == "item_0043"
				if not masih_tangan:
					klien["senjata_aktif"] = ""
					if has_method("_reset_stat_gun"):
						call("_reset_stat_gun", id)
		else:
			return
	if DurabilityRef.ada(id_item):
		DurabilityRef.pastikan_uid(data_item)
	klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
	_klien[id] = klien
	_inventori_tambah(email, data_item, 1)
	if jenis_auto == "aurora":
		_dur_auto_slot_aurora(email, klien, peralatan, peta_a, peta_uid_a, slot, id_item)
	elif jenis_auto == "senjata":
		_dur_auto_slot_tw(email, klien, tw, peta_tw, peta_uid_tw, slot, id_item)
	_klien[id] = klien
	_kotor = true
	if bool(klien.get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_hantar_inventori(id)
	_hantar_equip_dura(id)

## Tolak tepat 1 unit item daripada inventori server (guna salinan konteks).
func _inventori_tolak_satu(email: String, id_item: String) -> bool:
	var senarai: Array = _konteks_inventori_email(email)
	for i in range(senarai.size() - 1, -1, -1):
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada <= 0:
			continue
		e["kuantiti"] = ada - 1
		StatusPemainRef.potong_tamat(e, 1)
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		return true
	return false

## Buang semua equipment yang dipakai pemain di server (mati/respawn).
func _kosongkan_equipment_pemain_server(id: int) -> void:
	if not _klien.has(id):
		return
	_klien[id]["aurora"] = 0
	_klien[id]["peralatan"] = {}
	_klien[id]["tool_weapon"] = {}
	_klien[id]["peralatan_dura"] = {}
	_klien[id]["tool_weapon_dura"] = {}
	_klien[id]["peralatan_uid"] = {}
	_klien[id]["tool_weapon_uid"] = {}
	_klien[id]["tool_weapon_upgrade"] = {}
	_klien[id]["equip_rev"] = int(_klien[id].get("equip_rev", 0)) + 1
	if bool(_klien[id].get("pos_dihantar", false)):
		_simpan_lokasi_klien(id)
	_kotor = true
	_hantar_equip_dura(id)

func _vital_respawn(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	# Keluarkan penunggang dari kapal; kapal kekal di posisinya tanpa penunggang.
	if has_method("_kapal_keluar_untuk_respawn"):
		call("_kapal_keluar_untuk_respawn", id)
	# Server uruskan tempoh state mati 1.5 saat sebelum respawn dibenarkan.
	if bool(v.get("mati", false)) and _baki_mati_vital(v) > 0.0:
		_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
		return
	v["hp"] = int(v["max_hp"])
	v["mati"] = false
	v["masa_mati"] = 0
	v["baki_rehat"] = 0.0
	v["hunger"] = 100.0
	v["thirsty"] = 100.0
	v["oxygen"] = 100.0
	v["baki_oxygen"] = 0.0
	v["baki_lapar"] = 0.0
	v["baki_dahaga"] = 0.0
	v["pulih_hunger"] = 0.0
	v["pulih_thirsty"] = 0.0
	v["progres_hp"] = 0.0
	if _klien.has(id):
		_klien[id]["aurora"] = 0
		_klien[id]["peralatan"] = {}
		_klien[id]["tool_weapon"] = {}
		_klien[id]["pos"] = POS_RESPAWN
		_klien[id]["pos_dihantar"] = true
		_klien[id]["dalam_kapal"] = false
		_klien[id]["kapal_id"] = 0
		_klien[id]["id_lapisan_kawasan"] = 0
		_klien[id]["lokasi"] = POS_RESPAWN
		_klien[id]["state"] = "base"
		_klien[id]["lombong"] = {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "alat": false}
		_kotor = true
		if has_method("_reset_mayat_jika_jauh"):
			call("_reset_mayat_jika_jauh", id)
		if has_method("_reset_sarang_jika_jauh"):
			call("_reset_sarang_jika_jauh", id)
	_vital_kirim_bila_berubah(id, v)
	# Paksa hantar vital penuh (Hunger/Thirsty 100) walaupun HP sudah penuh.
	if _klien.has(id) and bool(_klien[id].get("siap", false)):
		_klien[id]["vital_masa"] = Time.get_ticks_msec()
		_klien[id]["vital_tenaga"] = float(v["tenaga"])
		_klien[id]["vital_hp"] = int(v["hp"])
		_klien[id]["vital_oxygen"] = float(v["oxygen"])
		_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
	# Kesan respawn: semua klien mainkan animasi platform; pemilik tukar BaseState.
	for id_lain in _klien.keys():
		if _klien[id_lain].get("siap", false):
			_hantar(int(id_lain), {"type": "kesan", "kesan": "respawn", "id": str(id)})
	# Siarkan posisi respawn dan kapal tanpa penunggang kepada semua klien.
	if has_method("_hantar_world"):
		call("_hantar_world")
	if has_method("_hantar_kapal"):
		call("_hantar_kapal")

## Salin vital semasa satu klien ke rekod ikut email (sebelum klien dibuang).
func _simpan_vital_klien(id: int) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	_vital_kotor = true
	var data := {}
	for e in _vital_klien.keys():
		data[e] = _vital_untuk_header(_vital_klien[e])
	var f := FileAccess.open(FAIL_VITAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	_vital_kotor = false

## Simpan HP dan tenaga semua pemain/bot (ikut email) ke fail berasingan.
func _simpan_vital() -> void:
	_vital_kotor = false
	var data := {}
	for email in _vital_klien.keys():
		var v: Dictionary = _vital_klien[email]
		data[email] = _vital_untuk_header(v)
	var f := FileAccess.open(FAIL_VITAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _vital_untuk_header(v: Dictionary) -> Dictionary:
	return {
		"hp": int(v.get("hp", HP_MAKS_LALAI)), "max_hp": int(v.get("max_hp", HP_MAKS_LALAI)),
		"mati": bool(v.get("mati", false)),
		"tenaga": float(v.get("tenaga", TENAGA_MAKS_LALAI)), "max_energy": float(v.get("max_energy", TENAGA_MAKS_LALAI)),
		"hunger": float(v.get("hunger", 100.0)), "thirsty": float(v.get("thirsty", 100.0)),
		"oxygen": float(v.get("oxygen", 100.0)), "baki_oxygen": float(v.get("baki_oxygen", 0.0)),
		"pulih_hunger": float(v.get("pulih_hunger", 0.0)), "pulih_thirsty": float(v.get("pulih_thirsty", 0.0)),
		"progres_hp": float(v.get("progres_hp", 0.0)),
		"masa": int(v.get("masa", 0)),
		"baki_rehat": float(v.get("baki_rehat", 0.0)),
	}

func _muat_vital() -> void:
	_vital_klien.clear()
	if not FileAccess.file_exists(FAIL_VITAL):
		print("[Server] 0 vital pemain dimuatkan")
		return
	var f := FileAccess.open(FAIL_VITAL, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for kunci in data.keys():
		var email := str(kunci)
		var v = data[kunci]
		if not SkripNetwork.email_sah(email) or typeof(v) != TYPE_DICTIONARY:
			continue
		var rekod := _vital_lalai()
		rekod["hp"] = clampi(int(v.get("hp", HP_MAKS_LALAI)), 0, maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1))
		rekod["max_hp"] = maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1)
		rekod["tenaga"] = clampf(float(v.get("tenaga", TENAGA_MAKS_LALAI)), 0.0, maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0))
		rekod["max_energy"] = maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0)
		rekod["hunger"] = clampf(float(v.get("hunger", 100.0)), 0.0, 100.0)
		rekod["thirsty"] = clampf(float(v.get("thirsty", 100.0)), 0.0, 100.0)
		rekod["oxygen"] = clampf(float(v.get("oxygen", 100.0)), 0.0, 100.0)
		rekod["baki_oxygen"] = 0.0
		rekod["baki_lapar"] = 0.0
		rekod["baki_dahaga"] = 0.0
		rekod["pulih_hunger"] = maxf(float(v.get("pulih_hunger", 0.0)), 0.0)
		rekod["pulih_thirsty"] = maxf(float(v.get("pulih_thirsty", 0.0)), 0.0)
		rekod["progres_hp"] = clampf(float(v.get("progres_hp", 0.0)), 0.0, StatusPemainRef.HUNGER_PER_HP)
		rekod["mati"] = int(rekod["hp"]) <= 0
		rekod["baki_rehat"] = float(v.get("baki_rehat", 0.0))
		rekod["masa"] = int(v.get("masa", 0))
		_vital_klien[email] = rekod
	print("[Server] %d vital pemain dimuatkan" % _vital_klien.size())
