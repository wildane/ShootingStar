extends Node2D

## Ujian tiga spawner Broken Wall Console TheAquaHusk (section 1/2/3):
## - Ada tiga spawner BrokenWallConsoleSpawner1/2/3, spawner_id unik, min 3
##   max 5, respawn 30 s, Container/Timer sendiri dan >= 5 titik dinding.
## - Tujuh titik konsol asal masih ada dan diagihkan ke section mengikut kedudukan.
## - Setiap section spawn 3-5 konsol aktif pada titik sendiri; id_konsol unik
##   merentas ketiga-tiga spawner.
## - Respawn satu section tidak mengganggu section lain; snapshot state MP
##   menggabungkan ketiga-tiga spawner tanpa id bertindih.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const SPAWNER_KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsoleSpawner.gd")
const POS_AREA := Vector2(-312.0, -992.0)
const NAMA_SPAWNER := [
	"BrokenWallConsoleSpawner1",
	"BrokenWallConsoleSpawner2",
	"BrokenWallConsoleSpawner3",
]
## Tujuh titik asal sebelum dipecahkan kepada tiga section.
const TITIK_ASAL := [
	Vector2(174.0, 150.0), Vector2(400.0, 196.0), Vector2(292.0, -307.0),
	Vector2(72.0, 456.0), Vector2(562.0, -152.0), Vector2(432.0, 456.0),
	Vector2(-10.0, -152.0),
]
## Julat y lokal section (mengikut susunan HuskLurkerSpawner1/2/3).
const JULAT_Y := [
	Vector2(-400.0, -70.0),
	Vector2(-70.0, 440.0),
	Vector2(440.0, 800.0),
]

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _titik(sp: Node) -> Array:
	var hasil: Array = []
	if sp == null:
		return hasil
	for anak in sp.get_children():
		if anak is Marker2D:
			hasil.append(anak)
	return hasil


func _aktif_sp(sp: Node) -> Array:
	if sp == null or not sp.has_method("senarai_konsol_aktif"):
		return []
	return sp.call("senarai_konsol_aktif")


func _spawner(luas: Node) -> Array:
	var hasil: Array = []
	if luas == null:
		return hasil
	for anak in luas.get_children():
		if anak is Node2D and anak.is_in_group("BrokenWallConsoleSpawner"):
			hasil.append(anak)
	return hasil


func _dalam_julat_lokal(luas: Node, pos_dunia: Vector2, idx: int) -> bool:
	var lokal: Vector2 = luas.to_local(pos_dunia)
	var julat: Vector2 = JULAT_Y[idx]
	return lokal.y >= julat.x and lokal.y <= julat.y


func _jalan() -> void:
	await get_tree().process_frame
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await _tunggu_frames(4)
	luas.set_process(false)

	# ---- 1. Tiga spawner dan konfigurasi ----
	var semua_sp := _spawner(luas)
	var nama_ok: bool = semua_sp.size() == 3
	var id_unik := {}
	var semua_titik: Array = []
	for sp in semua_sp:
		nama_ok = nama_ok and NAMA_SPAWNER.has(str(sp.name))
		var sid := str(sp.get("spawner_id"))
		if sid == "" or id_unik.has(sid):
			nama_ok = false
		id_unik[sid] = true
	var konfig_ok: bool = semua_sp.size() == 3
	var titik_sp: Array = []
	for sp in semua_sp:
		if sp.get_script() != SPAWNER_KONSOL \
				or sp.get_node_or_null("Container") == null \
				or sp.get_node_or_null("Timer") == null:
			konfig_ok = false
		if int(sp.get("min_konsol")) != 3 or int(sp.get("max_konsol")) != 5 \
				or not is_equal_approx(float(sp.get("respawn_time")), 30.0):
			konfig_ok = false
		var t := _titik(sp)
		titik_sp.append(t)
		if t.size() < 5:
			konfig_ok = false
		for mk in t:
			semua_titik.append((mk as Marker2D).global_position)
	_semak(semua_sp.size() == 3 and nama_ok and id_unik.size() == 3,
		"T1: Tiga spawner BrokenWallConsoleSpawner1/2/3 dengan spawner_id unik")
	_semak(konfig_ok,
		"T2: Setiap spawner min_konsol 3, max_konsol 5, respawn_time 30 s, Container, Timer dan >=5 titik dinding")

	# ---- 2. Tujuh titik asal dikekalkan dan diagihkan ikut section ----
	var asal_ada: int = 0
	for p in TITIK_ASAL:
		var jumpa: bool = false
		for q in semua_titik:
			if (q as Vector2).distance_to(luas.to_global(p)) < 0.1:
				jumpa = true
				break
		if jumpa:
			asal_ada += 1
	_semak(asal_ada == TITIK_ASAL.size(),
		"T3: Semua 7 titik konsol asal dikekalkan dalam tiga spawner (%d/7)" % asal_ada)
	var agihan_ok: bool = titik_sp.size() == 3
	if agihan_ok:
		for i in titik_sp.size():
			var jln: Array = titik_sp[i]
			if jln.size() < 5:
				agihan_ok = false
			for mk in jln:
				if not _dalam_julat_lokal(luas, (mk as Marker2D).global_position, i):
					agihan_ok = false
	_semak(agihan_ok,
		"T4: Titik setiap spawner berada dalam section sendiri (1: atas, 2: tengah, 3: bawah), 5+ setiap satu")

	# ---- 3. Bilangan aktif setiap section dan id_konsol unik ----
	var jumlah_aktif: int = 0
	var aktif_ok: bool = semua_sp.size() == 3
	var id_konsol := {}
	var pos_ok: bool = true
	var jumlah_sp := [0, 0, 0]
	for i in semua_sp.size():
		var sp: Node = semua_sp[i]
		var aktif := _aktif_sp(sp)
		var target := int(sp.get("target_count"))
		jumlah_sp[i] = aktif.size()
		jumlah_aktif += aktif.size()
		if target < 3 or target > 5 or aktif.size() != target:
			aktif_ok = false
		var t := _titik(sp)
		var indeks_dipakai := {}
		for k in aktif:
			var id_k := int((k as Node).get("id_konsol"))
			if id_k <= 0 or id_konsol.has(id_k):
				aktif_ok = false
			id_konsol[id_k] = true
			var idx := int((k as Node).get_meta("titik_spawn", -1))
			if idx < 0 or idx >= t.size() or indeks_dipakai.has(idx):
				pos_ok = false
				continue
			indeks_dipakai[idx] = true
			var marker := t[idx] as Marker2D
			if (k as Node2D).global_position.distance_to(marker.global_position) > 0.1:
				pos_ok = false
			if absf(angle_difference((k as Node2D).global_rotation, marker.global_rotation)) > 0.001:
				pos_ok = false
			if not _dalam_julat_lokal(luas, (k as Node2D).global_position, i):
				pos_ok = false
			if not bool(luas.call("dalam_kawasan", (k as Node2D).global_position)):
				pos_ok = false
	_semak(aktif_ok,
		"T5: Setiap section ada 3-5 konsol aktif mengikut target_count (%d/%d/%d)" % [jumlah_sp[0], jumlah_sp[1], jumlah_sp[2]])
	_semak(pos_ok,
		"T6: Semua konsol duduk di titik section sendiri dan dalam kawasan gelap")
	_semak(id_konsol.size() == jumlah_aktif and jumlah_aktif >= 9 and jumlah_aktif <= 15,
		"T7: id_konsol unik merentas ketiga-tiga spawner (%d aktif, %d id unik)" % [jumlah_aktif, id_konsol.size()])

	# ---- 4. Snapshot state MP gabungan tiga spawner ----
	var snapshot: Array = []
	for sp in semua_sp:
		var s = sp.call("dapatkan_state_server")
		if typeof(s) == TYPE_ARRAY:
			snapshot.append_array(s)
	var id_snap := {}
	var snap_sah: bool = snapshot.size() == jumlah_aktif
	for e in snapshot:
		if typeof(e) != TYPE_DICTIONARY:
			snap_sah = false
			continue
		var id_e := int(e.get("id", 0))
		if id_e <= 0 or id_snap.has(id_e):
			snap_sah = false
		id_snap[id_e] = true
		if not e.has("x") or not e.has("y") or not e.has("rot") or not e.has("baki") or not e.has("habis"):
			snap_sah = false
	_semak(snap_sah and id_snap.size() == jumlah_aktif,
		"T8: Snapshot MP gabungan tiga spawner ada %d konsol dengan id unik" % jumlah_aktif)

	# ---- 5. Respawn satu section tidak ganggu section lain ----
	var sp_respawn: Node = semua_sp[1]
	var aktif_sebelum_1 := _aktif_sp(semua_sp[0])
	var aktif_sebelum_3 := _aktif_sp(semua_sp[2])
	var id_lain1 := {}
	for k in aktif_sebelum_1:
		id_lain1[int((k as Node).get("id_konsol"))] = true
	var id_lain3 := {}
	for k in aktif_sebelum_3:
		id_lain3[int((k as Node).get("id_konsol"))] = true
	var sasaran := _aktif_sp(sp_respawn)
	var target_respawn := int(sp_respawn.get("target_count"))
	var respawn_ok: bool = sasaran.size() >= 3
	var idx_lama := -1
	if respawn_ok:
		var pilih: Node = sasaran[0]
		idx_lama = int(pilih.get_meta("titik_spawn", -1))
		for _i in 5:
			pilih.call("ambil_ketukan")
		sp_respawn.set("respawn_time", 0.06)
		var timer := sp_respawn.get_node_or_null("Timer") as Timer
		if timer != null:
			timer.start(0.06)
		var id_awal := {}
		for k in _aktif_sp(semua_sp[0]):
			id_awal[int((k as Node).get("id_konsol"))] = true
		for k in _aktif_sp(semua_sp[2]):
			id_awal[int((k as Node).get("id_konsol"))] = true
		for k in sasaran:
			id_awal[int((k as Node).get("id_konsol"))] = true
		var baru_ada: bool = false
		var idx_baru := -1
		var akhir := Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < akhir:
			await get_tree().process_frame
			var aktif_kini := _aktif_sp(sp_respawn)
			if aktif_kini.size() == target_respawn:
				for k in aktif_kini:
					if not id_awal.has(int((k as Node).get("id_konsol"))):
						baru_ada = true
						idx_baru = int((k as Node).get_meta("titik_spawn", -1))
				if baru_ada:
					break
		var sp1_sama: bool = _aktif_sp(semua_sp[0]).size() == aktif_sebelum_1.size()
		for k in _aktif_sp(semua_sp[0]):
			if not id_lain1.has(int((k as Node).get("id_konsol"))):
				sp1_sama = false
		var sp3_sama: bool = _aktif_sp(semua_sp[2]).size() == aktif_sebelum_3.size()
		for k in _aktif_sp(semua_sp[2]):
			if not id_lain3.has(int((k as Node).get("id_konsol"))):
				sp3_sama = false
		if not baru_ada or idx_baru == idx_lama or not sp1_sama or not sp3_sama:
			respawn_ok = false
	_semak(respawn_ok,
		"T9: Respawn section 2 pulihkan 3-5 konsol di titik lain tanpa ganggu section 1 dan 3")

	luas.queue_free()
	await _tunggu_frames(3)
	print("HASIL_KONSOL_TIGA_SPAWNER=" + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
