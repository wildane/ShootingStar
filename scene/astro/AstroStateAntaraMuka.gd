extends Node
class_name AstroAntaramuka

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

var astro: CharacterBody2D  # Rujukan kepada Astro2 utama

# ==========================================================
# KAWALAN PAPAN KEKUNCI (WASD)
# Berfungsi dalam kedua-dua state (Base & Angkasa).
# Joystick sentuh KEKAL diutamakan: kalau jari sedang menekan,
# WASD diabaikan sepenuhnya untuk state itu.
# ==========================================================
@export_group("Papan Kekunci (WASD)")
@export var papan_kekunci_aktif: bool = true

func arah_papan_kekunci() -> Vector2:
	if not papan_kekunci_aktif:
		return Vector2.ZERO

	var arah := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		arah.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		arah.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		arah.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		arah.y += 1.0

	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

# Gabungkan joystick sentuh dengan WASD. Sentuhan menang bila aktif.
func arah_gabungan(arah_joystick: Vector2) -> Vector2:
	if arah_joystick.length() > 0.01:
		return arah_joystick
	return arah_papan_kekunci()

# ==========================================================
# SAMBUNG KAWALAN SENTUH MERENTAS STATE
# State bertukar ketika jari masih menekan skrin. State baru mengambil
# semula jari itu sebagai joystick (dan sasaran click-to-move) supaya player
# terus bergerak tanpa perlu angkat jari dan tekan semula.
# ==========================================================
func warisi_kawalan_sentuh(julat_joystick: float, zon_mati: float) -> Dictionary:
	var hasil := {
		"ada": false,
		"id": -1,
		"pusat": Vector2.ZERO,
		"arah": Vector2.ZERO,
		"sentuhan": {},
		"sasaran_ada": false,
		"sasaran_pos": Vector2.ZERO,
	}
	if astro == null:
		return hasil

	var sm = astro.get_node_or_null("StateMachine")
	if sm == null:
		return hasil

	var sentuhan: Dictionary = sm.jari_tertekan.duplicate()
	hasil["sentuhan"] = sentuhan
	hasil["sasaran_ada"] = bool(sm.sasaran_lama_ada)
	hasil["sasaran_pos"] = sm.sasaran_lama_pos

	if sm.jari_joystick == -1 or not sentuhan.has(sm.jari_joystick):
		return hasil

	var id: int = sm.jari_joystick
	var posisi: Vector2 = sentuhan[id]
	var pusat: Vector2 = sm.pusat_jari.get(id, posisi)
	var julat: float = maxf(julat_joystick, 1.0)
	var delta: Vector2 = posisi - pusat
	if delta.length() > julat:
		delta = delta.limit_length(julat)
	var normalized: Vector2 = delta / julat

	hasil["ada"] = true
	hasil["id"] = id
	hasil["pusat"] = pusat
	hasil["arah"] = Vector2.ZERO if normalized.length() < zon_mati else normalized
	return hasil

# ==========================================================
# AKSI YANG MENAHAN PEMAIN (bina / roboh / baiki)
# ==========================================================
# Nod aksi (BuildGrid, RancanganPerabot, AnimasiBaiki) masuk kumpulan ini
# hanya selagi kerja berjalan. Pemain berhenti sepenuhnya semasa itu dan
# boleh bergerak semula sebaik nod keluar dari kumpulan.
const KUMPULAN_AKSI: StringName = &"AksiSekatGerak"

## Lapor cubaan gerak kepada pemantau berat tempatan (logik kongsi SP/MP).
## Popup amaran berat hanya keluar bila pemain benar-benar cuba bergerak.
func _lapor_cubaan_gerak_berat(aktif: bool) -> void:
	if astro == null:
		return
	var pemantau := astro.get_node_or_null("PemantauBerat")
	if pemantau != null and pemantau.has_method("cuba_gerak"):
		pemantau.call("cuba_gerak", aktif)

## Faktor kelajuan pemain ikut berat inventori semasa (logik kongsi SP/MP).
func faktor_kelajuan_pemain() -> float:
	if astro == null:
		return 1.0
	var inv = astro.get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 1.0
	var senarai = inv.get("senarai_barang")
	if typeof(senarai) != TYPE_ARRAY:
		return 1.0
	var berat: float = StatusPemainRef.berat_senarai(senarai)
	return StatusPemainRef.faktor_kelajuan(berat, StatusPemainRef.HAD_BERAT_PEMAIN)

func gerak_disekat() -> bool:
	if astro == null or not astro.is_inside_tree():
		return false
	var pokok := astro.get_tree()
	if pokok == null:
		return false
	return pokok.get_first_node_in_group(KUMPULAN_AKSI) != null

# ==========================================================
# JET PACK (Zarah api di belakang SpriteAngkasa)
# Semasa sprite angkasa disembunyikan (dalam asteroid), zarah jet boleh
# "tersangkut" di tempat lama. Setiap kali state bertukar, jet dimatikan
# dan masa zarahnya di-reset supaya tiada api tertinggal di tempat lama.
# ==========================================================
func set_jet_aktif(hidup: bool) -> void:
	if astro == null:
		return
	var jet := astro.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	if jet == null:
		return
	if hidup:
		# Jetpack hanya berfungsi jika Basic EVA Jetpack dipakai dan durability > 0.
		if EquipAuroraRef.item_slot(astro, "backpack") != "item_0042" \
				or EquipAuroraRef.dura_slot(astro, "backpack") <= 0:
			jet.emitting = false
			return
		jet.emitting = true
		return
	jet.emitting = false
	# restart() menghidupkan semula `emitting`, jadi ia dimatikan selepas ini.
	jet.restart()
	jet.emitting = false

## Lepaskan satu jari yang sedang diikuti. Dipanggil bila event lepas jari
## ditelan UI/HUD, supaya joystick kembali netral dan pemain berhenti.
func lepaskan_sentuhan(index: int) -> void:
	var daftar_sentuhan = get("touches")
	if typeof(daftar_sentuhan) == TYPE_DICTIONARY:
		(daftar_sentuhan as Dictionary).erase(index)
	if index == int(get("joystick_id")):
		set("joystick_id", -1)
		set("joystick_active", false)
		set("joystick_center", Vector2.ZERO)
		set("joystick_dir", Vector2.ZERO)

func masuk_state() -> void:
	pass

func keluar_state() -> void:
	pass

func kendalikan_input(_event: InputEvent) -> void:
	pass

func kemas_kini_fizik(_delta: float) -> void:
	pass
