extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine + gate.
## Bot bergerak macam pemain sebenar:
## - Jalan dengan WASD: InputEventKey fizikal yang dibaca
##   AstroAntaramuka.arah_papan_kunci dalam AngkasaState & BaseState.
## - Klik kiri (InputEventMouseButton melalui Viewport, laluan sama dengan
##   tetikus pemain) pada meteorit untuk melombong dan pada pintu untuk guna
##   gate/doorway.
## Bot tidak menulis global_position, tidak menetapkan velocity dan tidak
## memanggil _naik / _togol_alat_lombong / _tukar_state / _teleport_badan.
## Semua state dan kesan datang daripada MultiplayerWorld.gd,
## AstroStateMachine.gd dan doorway_actual.gd seperti klien PC sebenar.
##
## Navigasi (semua dalam skrip bot ini sahaja, tiada kod game diubah):
## - Raycast fizik di hadapan bot (PhysicsRaycast/HARDBODY pada layer halangan
##   2 dinding, 3 perabot/pintu, 5 bangunan, 8 mob/bendasing pejal).
## - Jika raycast kena, arah mengelak dicuba; jika semua arah mengelak kena,
##   A* grid ringkas (20 px) di dunia cari jalan memutar.
## - Pengesan tersangkut: jika posisi tidak berubah, bot surut dan jalan
##   memutar (skirt tiga titik) atau guna laluan A*.
## Jalankan: godot --headless --path . res://tests/bot_pemain_lombong.tscn -- --url=ws://127.0.0.1:8765

const LEVEL := preload("res://scene/level_3/level_3.tscn")

## Berapa meteorit dilombong dalam satu lawatan ke angkasa, dan had masa
## lawatan itu (saat).
const MET_MINE_PERLAWATAN := 3
const TEMPOH_LAWATAN := 25.0
## Tempoh melombong satu meteorit dan berhenti selepas klik (saat).
const TEMPOH_MINE := 10.0
const TEMPOH_BERHENTI := 0.8
## Tempoh jalan-jalan dalam base sebelum keluar semula (saat).
const TEMPOH_JALAN_BASE := 5.0
## Titik dekat tengah kawasan MeteoriteSpawner6 (144, -16) yang padat meteorit.
const KUNCI_AWAL := Vector2(144.0, 20.0)
## Titik berdiri di gate dari sisi base: Doorway di (141, 186), badan pintu
## x 131..151, y 179.75..192.25, Area2D x 131..151, y 154.4..196.6. Kapsul
## pemain (6 px) + halangan pintu menahan pemain pada y ~197-201 di bawah
## pintu, di luar Area2D. Bot cuba beberapa titik berdiri (sisi kiri pintu,
## bawah kiri, atas/bawah) sehingga player_in_range menjadi true sebelum
## mengklik pintu. doorway_actual.gd: player.y <= 186 -> OUTSIDE_POS
## (144,200) + BaseState; player.y > 186 -> INSIDE_POS (144,128) +
## AngkasaState.
const TITIK_GATE_BASE := Vector2(129.0, 186.0)
## Calon titik berdiri dekat pintu (dicuba berurutan sampai in_range).
const CALON_GATE_BASE := [
	Vector2(129.0, 186.0), Vector2(133.0, 186.0), Vector2(137.0, 188.0),
	Vector2(141.0, 197.0), Vector2(137.0, 195.0), Vector2(133.0, 160.0),
	Vector2(141.0, 158.0),
]
## Titik berdiri dari sisi angkasa (atas/tepi pintu, dalam Area2D).
const TITIK_GATE_ANGKASA := Vector2(137.0, 162.0)
const CALON_GATE_ANGKASA := [
	Vector2(137.0, 162.0), Vector2(129.0, 166.0), Vector2(141.0, 158.0),
	Vector2(133.0, 170.0), Vector2(141.0, 197.0),
]
## Jarak sentuh meteorit: badan pejal meteorit 25.5 + badan pemain 6 + sedikit.
const JARAK_SENTUH := 36.0
## Julat meteorit "kawasan kunci" (dekat gate).
const JARAK_LAWATAN := 140.0
## Jarak dianggap sampai ke titik sasaran.
const JARAK_SAMPAI := 3.0
## Selang klik semula semasa melombong (saat).
const SELA_KLIK_MINE := 1.0
## Titik berdiri dalam base untuk jalan-jalan (WASD) sebelum balik ke gate.
## Keluasan base: dinding kiri x~89, kanan x~191, y ~144..344.
const JALAN_BASE_A := Vector2(120.0, 270.0)
const JALAN_BASE_B := Vector2(160.0, 270.0)

const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]

# ==========================================================
# NAVIGASI: RAYCAST + A* GRID
# ==========================================================
## Badan fizik yang boleh menghalang bot: dinding (layer 2), perabot/pintu
## (layer 3), bangunan pemain (layer 5) dan mob/bendasing pejal (layer 8).
## Pemain adalah layer 1 (tidak disertakan), jadi raycast tidak kena diri bot.
const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
## Layer pejal (2 dinding, 3 perabot/pintu, 5 bangunan) untuk pemeriksaan
## "boleh lalu". Mob (layer 8) bergerak, jadi tidak dijadikan halangan kekal.
const MASK_GRID := 2 | 4 | 16
## Jejari kapsul pemain ~6 px; grid anggap tempat lapang 7.5 px.
const JEJARI_LALUAN := 7.5
## Arah mengelak relatif kepada arah sasaran (darjah, positif = ke kanan
## dalam koordinat Godot y-ke-bawah): cuba sikit-sikit dulu.
const SUDUT_ELAK := [35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 360.0]
## Jika kelajuan raycast ke sasaran tersekat, cuba memutar dengan sudut ini.
const SUDUT_MEMUTAR := [55.0, -55.0, 110.0, -110.0]
## Jarak raycast hadapan (px).
const JARAK_RAY := 24.0
## Saiz sel grid A* (px) dan had sel yang diterokai.
const SEL_GRID := 20.0
const HAD_GRID := 1400

var _url := "ws://127.0.0.1:8765"
var _level: Node = null
var _pemain: Node2D = null
var _gate: Node2D = null
var _kosong_kali := 0
var _kunci_ditekan: Dictionary = {} # KEY_* -> true (kunci fizikal sedang ditekan)
var _kunci_terakhir: Array = []
var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _laluan_raycast: Dictionary = {} # Vector2i sel -> bool lapang (cache)

func _ready() -> void:
	_bentuk_grid.radius = JEJARI_LALUAN
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
	_jalan()

func _log(teks: String) -> void:
	print("[Bot %s] %s" % [Time.get_time_string_from_system(), teks])

func _tunggu(saat: float) -> void:
	await get_tree().create_timer(saat).timeout

# ==========================================================
# INPUT SEBENAR: WASD + KLIK KIRI
# ==========================================================
## Tekan/lepas kunci WASD sebagai InputEventKey fizikal. Hanya kunci yang
## berubah keadaan dihantar, sama seperti papan kekunci sebenar.
func _tekan_wasd(kunci: Array) -> void:
	for k in KUNCI_WASD:
		var mahu: bool = kunci.has(k)
		if mahu == bool(_kunci_ditekan.get(k, false)):
			continue
		_kunci_ditekan[k] = mahu
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.keycode = k
		ev.pressed = mahu
		Input.parse_input_event(ev)
	_kunci_terakhir = kunci.duplicate()

func _lepas_semua_wasd() -> void:
	_tekan_wasd([])

## Kunci WASD untuk arah vektor (komponen x/y). Arah pepenjuru = dua kunci.
func _kunci_untuk_arah(arah: Vector2) -> Array:
	var kunci: Array = []
	if arah.length() < 0.01:
		return kunci
	var n := arah.normalized()
	if n.x > 0.35:
		kunci.append(KEY_D)
	elif n.x < -0.35:
		kunci.append(KEY_A)
	if n.y > 0.35:
		kunci.append(KEY_S)
	elif n.y < -0.35:
		kunci.append(KEY_W)
	return kunci

## Arah sebenar yang dihasilkan oleh kunci WASD (8 arah). Arah ini yang
## digerakkan oleh pemain, jadi raycast mesti mengikut arah kunci sebenar.
func _arah_kunci(kunci: Array) -> Vector2:
	var arah := Vector2.ZERO
	if kunci.has(KEY_D):
		arah.x += 1.0
	if kunci.has(KEY_A):
		arah.x -= 1.0
	if kunci.has(KEY_S):
		arah.y += 1.0
	if kunci.has(KEY_W):
		arah.y -= 1.0
	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

## Kunci WASD untuk arah tertentu yang paling hampir (lapan arah).
func _kunci_arah_lapan(arah: Vector2) -> Array:
	if arah.length() < 0.01:
		return []
	var terbaik: Array = []
	var dot_terbaik := -2.0
	for i in 8:
		var sudut := float(i) * PI / 4.0
		var calon := Vector2.RIGHT.rotated(sudut)
		var d := arah.normalized().dot(calon)
		if d > dot_terbaik + 0.0001:
			dot_terbaik = d
			terbaik = _kunci_lapan(sudut)
	return terbaik

## Kunci WASD untuk sudut lapan arah (0 = kanan, 90 = bawah, 180 = kiri,
## 270 = atas dalam koordinat Godot).
func _kunci_lapan(sudut: float) -> Array:
	var i := int(round(fposmod(sudut, TAU) / (PI / 4.0))) % 8
	match i:
		0:
			return [KEY_D]
		1:
			return [KEY_D, KEY_S]
		2:
			return [KEY_S]
		3:
			return [KEY_A, KEY_S]
		4:
			return [KEY_A]
		5:
			return [KEY_A, KEY_W]
		6:
			return [KEY_W]
		_:
			return [KEY_D, KEY_W]

## Klik kiri di titik skrin melalui Viewport, laluan sama dengan tetikus.
func _klik_skrin(pos_skrin: Vector2) -> void:
	var tekan := InputEventMouseButton.new()
	tekan.button_index = MOUSE_BUTTON_LEFT
	tekan.pressed = true
	tekan.position = pos_skrin
	tekan.global_position = pos_skrin
	get_viewport().push_input(tekan, true)
	await get_tree().process_frame
	var lepas := InputEventMouseButton.new()
	lepas.button_index = MOUSE_BUTTON_LEFT
	lepas.pressed = false
	lepas.position = pos_skrin
	lepas.global_position = pos_skrin
	get_viewport().push_input(lepas, true)
	await get_tree().process_frame

## Klik kiri pada posisi dunia (transform kanvas termasuk kamera pemain).
func _klik_dunia(pos_dunia: Vector2) -> void:
	await _klik_skrin(get_viewport().get_canvas_transform() * pos_dunia)

# ==========================================================
# SAMBUNGAN DAN PEMAIN
# ==========================================================
func _sambung() -> bool:
	_log("Sambung ke %s" % _url)
	if NetworkManager.connect_server(_url) != OK:
		return false
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and NetworkManager.user_id == "":
		await get_tree().process_frame
	return NetworkManager.user_id != ""

func _jalan() -> void:
	while not await _sambung():
		_log("Tiada sambungan; cuba lagi 2 saat")
		NetworkManager.putuskan()
		await _tunggu(2.0)
	_log("Bersambung id=%s benih=%d" % [NetworkManager.user_id, NetworkManager.seed_dunia])
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL.instantiate()
	add_child(_level)
	await _tunggu(1.0)
	await _sedia_pemain()
	await _kitaran()

func _state_pemain() -> Node:
	if _pemain == null:
		return null
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm == null:
		return null
	return sm.get("state_sekarang")

func _nama_state() -> String:
	var st := _state_pemain()
	return str(st.name) if st != null else "?"

func _sedia_pemain() -> void:
	_pemain = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			_pemain = p
			break
	if _pemain == null:
		_log("Pemain tempatan tidak wujud; tunggu")
		await _tunggu(0.5)
		await _sedia_pemain()
		return
	_log("Pemain dijumpai di (%.0f, %.0f) state=%s" % [
		_pemain.global_position.x, _pemain.global_position.y, _nama_state()])
	_cari_gate()

func _cari_gate() -> void:
	_gate = null
	for g in get_tree().get_nodes_in_group("Pintu"):
		if g is Node2D and is_instance_valid(g):
			_gate = g
			break
	if _gate == null and _level != null:
		_gate = _level.get_node_or_null("Y_Sort_Container/Doorway") as Node2D
	if _gate != null:
		_log("Gate dijumpai di (%.0f, %.0f)" % [_gate.global_position.x, _gate.global_position.y])

# ==========================================================
# RAYCAST HALANGAN (DUNIA FIZIK)
# ==========================================================
## Ruang fizik 2D dunia bot (melalui pemain, tiada akses dalaman).
func _ruang_fizik() -> PhysicsDirectSpaceState2D:
	var w: World2D = null
	if _pemain != null and is_instance_valid(_pemain) and _pemain.is_inside_tree():
		w = _pemain.get_world_2d()
	if w == null and _level != null and _level.is_inside_tree():
		w = _level.get_world_2d()
	if w != null:
		_ruang = w.direct_space_state
	return _ruang

## Raycast fizik dari posisi bot ke arah `arah` sejauh `jarak`. Pulangkan
## true jika terkena halangan pejal (dinding, pintu, perabot, bangunan, mob).
func _raycast_halangan(pos: Vector2, arah: Vector2, jarak: float) -> bool:
	var ruang := _ruang_fizik()
	if ruang == null or arah.length() < 0.001:
		return false
	var n := arah.normalized()
	var query := PhysicsRayQueryParameters2D.create(pos + n * 2.0, pos + n * (jarak + JEJARI_LALUAN), MASK_HALANGAN)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if _pemain is CollisionObject2D:
		query.exclude = [(_pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_ray(query).is_empty()

## Semakan bentuk (shape cast) bulatan sebesar pemain pada `pos`. Pulangkan
## true jika ada halangan pejal bertindih di situ.
func _ada_halangan_di(pos: Vector2, mask: int = MASK_GRID) -> bool:
	var ruang := _ruang_fizik()
	if ruang == null:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _bentuk_grid
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if _pemain is CollisionObject2D:
		query.exclude = [(_pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_shape(query, 1).is_empty()

## Pilih kunci WASD untuk bergerak ke `sasaran`:
## 1) Arah terus ke sasaran + raycast pendek: jika bersih, terus.
## 2) Jika kena raycast, cuba arah mengelak (kanan/kiri sikit-sikit).
## 3) Jika semua mengelak kena, cuba berbelok lebih jauh.
## Pulangkan kamus { "kunci": Array, "arah": Vector2, "elak": String }.
func _pilih_gerak(sasaran: Vector2) -> Dictionary:
	var pos: Vector2 = _pemain.global_position
	var ke: Vector2 = sasaran - pos
	var jarak := ke.length()
	if jarak < 0.01:
		return {"kunci": [], "arah": Vector2.ZERO, "elak": "tiba"}
	var arah := ke / jarak
	var ray_jarak := minf(JARAK_RAY, jarak + 4.0)
	var kunci_terus := _kunci_arah_lapan(arah)
	var arah_terus := _arah_kunci(kunci_terus)
	if not _raycast_halangan(pos, arah_terus, ray_jarak):
		return {"kunci": kunci_terus, "arah": arah_terus, "elak": ""}
	# Cuba arah mengelak di hadapan.
	for darjah in SUDUT_ELAK:
		if float(darjah) >= 360.0:
			break
		var calon: Vector2 = arah.rotated(deg_to_rad(float(darjah)))
		var kunci := _kunci_arah_lapan(calon)
		var arah_k := _arah_kunci(kunci)
		if arah_k == Vector2.ZERO:
			continue
		if not _raycast_halangan(pos, arah_k, ray_jarak):
			return {"kunci": kunci, "arah": arah_k, "elak": "elak %+d" % int(darjah)}
	# Semua arah mengelak kena: cuba arah memutar yang lebih jauh.
	for darjah in SUDUT_MEMUTAR:
		var calon: Vector2 = arah.rotated(deg_to_rad(float(darjah)))
		for i in 3:
			var arah_c: Vector2 = calon.rotated(deg_to_rad(-20.0 * float(i) + 20.0))
			var kunci := _kunci_arah_lapan(arah_c)
			var arah_k := _arah_kunci(kunci)
			if arah_k == Vector2.ZERO:
				continue
			if not _raycast_halangan(pos, arah_k, ray_jarak):
				return {"kunci": kunci, "arah": arah_k, "elak": "belok %+d" % int(darjah)}
	return {"kunci": [], "arah": Vector2.ZERO, "elak": "tersekat"}

# ==========================================================
# A* GRID RINGKAS (DALAM SKRIP BOT)
# ==========================================================
func _kunci_grid(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / SEL_GRID)), int(floor(p.y / SEL_GRID)))

func _pusat_grid(k: Vector2i) -> Vector2:
	return Vector2((float(k.x) + 0.5) * SEL_GRID, (float(k.y) + 0.5) * SEL_GRID)

## Sel grid boleh dilalui jika tiada halangan pejal di pusatnya dan tiada
## dua sel jiran bersebelahan memotong halangan (semakan bentuk + garisan).
func _sel_lapang(k: Vector2i) -> bool:
	if k.x < -120 or k.x > 120 or k.y < -120 or k.y > 120:
		return false
	if _laluan_raycast.has(k):
		return bool(_laluan_raycast[k])
	var p := _pusat_grid(k)
	var lapang := not _ada_halangan_di(p, MASK_GRID)
	if lapang:
		# Semak tepi sel supaya laluan pepenjuru tidak memotong bucu dinding.
		var separuh := SEL_GRID * 0.5 - 2.0
		for d in [Vector2(separuh, 0.0), Vector2(-separuh, 0.0), Vector2(0.0, separuh), Vector2(0.0, -separuh),
				Vector2(separuh, separuh), Vector2(-separuh, separuh), Vector2(separuh, -separuh), Vector2(-separuh, -separuh)]:
			if _ada_halangan_di(p + (d as Vector2), MASK_GRID):
				lapang = false
				break
	_laluan_raycast[k] = lapang
	return lapang

## Cari laluan sel dari `mula` ke `tujuan` guna A* 8 arah. Pulangkan Array
## Vector2 (pusat sel) tanpa sel mula, atau [] jika tiada laluan.
func _cari_laluan_grid(mula: Vector2, tujuan: Vector2) -> Array:
	if _pemain == null or _ruang_fizik() == null:
		return []
	var k_mula := _kunci_grid(mula)
	var k_tujuan := _kunci_grid(tujuan)
	# Jika sel tujuan dipenuhi halangan pejal, cari sel lapang berdekatan.
	if not _sel_lapang(k_tujuan):
		var jumpa := false
		for radius in range(1, 6):
			for dx in range(-radius, radius + 1):
				for dy in range(-radius, radius + 1):
					if maxi(absi(dx), absi(dy)) != radius:
						continue
					var calon := k_tujuan + Vector2i(dx, dy)
					if _sel_lapang(calon):
						k_tujuan = calon
						jumpa = true
						break
				if jumpa:
					break
			if jumpa:
				break
		if not jumpa:
			return []
	# Jika sel mula sendiri bertindih (tersangkut pada sudut), tetap cuba
	# keluar ke jiran yang lapang.
	var terbuka: Array = [k_mula]
	var asal: Dictionary = {k_mula: k_mula}
	var g_skor: Dictionary = {k_mula: 0.0}
	var f_skor: Dictionary = {k_mula: _heuristic_grid(k_mula, k_tujuan)}
	var jiran := [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]
	var diterokai := 0
	while not terbuka.is_empty() and diterokai < HAD_GRID:
		diterokai += 1
		# Ambil nod dengan f terkecil.
		var i_terbaik := 0
		for i in range(1, terbuka.size()):
			if float(f_skor[terbuka[i]]) < float(f_skor[terbuka[i_terbaik]]):
				i_terbaik = i
		var semasa: Vector2i = terbuka[i_terbaik]
		if semasa == k_tujuan:
			var laluan: Array = []
			var n: Vector2i = semasa
			while n != k_mula:
				laluan.push_front(_pusat_grid(n))
				n = asal[n]
			return laluan
		terbuka.remove_at(i_terbaik)
		for j in jiran:
			var seterusnya: Vector2i = semasa + j
			if not _sel_lapang(seterusnya):
				continue
			# Pepenjuru hanya sah jika kedua-dua sel bersebelahan ortogon lapang.
			if j.x != 0 and j.y != 0:
				if not _sel_lapang(semasa + Vector2i(j.x, 0)) or not _sel_lapang(semasa + Vector2i(0, j.y)):
					continue
			var kos := 1.4142 if (j.x != 0 and j.y != 0) else 1.0
			var g_baru := float(g_skor[semasa]) + kos
			if g_skor.has(seterusnya) and g_baru >= float(g_skor[seterusnya]):
				continue
			asal[seterusnya] = semasa
			g_skor[seterusnya] = g_baru
			f_skor[seterusnya] = g_baru + _heuristic_grid(seterusnya, k_tujuan)
			if not terbuka.has(seterusnya):
				terbuka.append(seterusnya)
	return []

func _heuristic_grid(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.4142 * float(mini(dx, dy))

# ==========================================================
# PERGERAKAN DENGAN WASD + NAVIGASI
# ==========================================================
## Jalan dengan WASD ke titik sasaran sampai dalam `julat` atau masa tamat.
## Sebelum bergerak, bot buat raycast di hadapan: pilih arah mengelak atau
## jalan memutar (A* grid). Jika tersangkut, bot surut dan cuba semula.
func _jalan_ke(sasaran: Vector2, julat: float = JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if _pemain == null:
		return false
	var nama := label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var tiba := false
	var langkah_sasaran := sasaran
	var laluan: Array = []
	var langkah_indeks := 0
	var gelung_elak := 0
	var gelung_tersangkut := 0
	var corak_elak := 0
	var jejak_pos: Vector2 = _pemain.global_position
	var masa_jejak := Time.get_ticks_msec()
	var arah_semasa := Vector2.ZERO
	var elak_teks := ""
	while Time.get_ticks_msec() < akhir:
		var pos: Vector2 = _pemain.global_position
		var ke: Vector2 = langkah_sasaran - pos
		if ke.length() <= julat and laluan.is_empty():
			tiba = true
			break
		# Jika ada laluan A*, tuju pusat sel seterusnya.
		if not laluan.is_empty():
			var sel_seterusnya: Vector2 = laluan[0]
			if pos.distance_to(sel_seterusnya) <= maxf(julat, SEL_GRID * 0.5):
				laluan.pop_front()
				if laluan.is_empty():
					langkah_sasaran = sasaran
				continue
			langkah_sasaran = sel_seterusnya
			ke = langkah_sasaran - pos
		var pilihan := _pilih_gerak(langkah_sasaran)
		var kunci: Array = pilihan["kunci"]
		arah_semasa = pilihan["arah"]
		elak_teks = str(pilihan["elak"])
		if kunci.is_empty():
			# Tersekat oleh halangan walaupun raycast penuh: cuba A*.
			gelung_elak += 1
			_log("Raycast: %s ke %s dari (%.0f, %.0f) -> cari laluan A*" % [
				elak_teks, nama, pos.x, pos.y])
			laluan = _cari_laluan_grid(pos, sasaran)
			if laluan.is_empty():
				break
			langkah_indeks = 0
			langkah_sasaran = laluan[0]
			laluan.pop_front()
			_lepas_semua_wasd()
			await get_tree().physics_frame
			continue
		if elak_teks != "" and gelung_elak < 6:
			gelung_elak += 1
			_log("Raycast: halangan di hadapan ke %s dari (%.0f, %.0f); %s" % [
				nama, pos.x, pos.y, elak_teks])
		_tekan_wasd(kunci)
		await get_tree().physics_frame
		if Time.get_ticks_msec() - masa_jejak >= 700:
			var bergerak := _pemain.global_position.distance_to(jejak_pos)
			if bergerak < 1.5:
				# Tersangkut pada halangan fizik (dinding/pintu/sudut).
				gelung_tersangkut += 1
				pos = _pemain.global_position
				_log("Tersangkut di (%.0f, %.0f) ke %s; surut & A* (cubaan %d)" % [
					pos.x, pos.y, nama, gelung_tersangkut])
				if gelung_tersangkut >= 4:
					break
				# Surut dengan kunci bertentangan sekejap.
				var kunci_surut: Array = []
				for k in _kunci_terakhir:
					if k == KEY_W:
						kunci_surut.append(KEY_S)
					elif k == KEY_S:
						kunci_surut.append(KEY_W)
					elif k == KEY_A:
						kunci_surut.append(KEY_D)
					elif k == KEY_D:
						kunci_surut.append(KEY_A)
				_tekan_wasd(kunci_surut)
				await _tunggu(0.35)
				_lepas_semua_wasd()
				await get_tree().physics_frame
				# Pilih titik mula A*: posisi sekarang jika bot benar-benar
				# bergerak surut; jika masih terkunci (sudut), guna posisi asal
				# sebelum tersangkut.
				var pos_asal := pos
				pos = _pemain.global_position
				if pos.distance_to(jejak_pos) > 1.0:
					pos_asal = pos
				laluan = _cari_laluan_grid(pos_asal, sasaran)
				if laluan.is_empty():
					# Tiada laluan grid: skirt tiga arah mengelak.
					var arah_ke := (sasaran - pos).normalized()
					var sudut := float(SUDUT_MEMUTAR[corak_elak % SUDUT_MEMUTAR.size()])
					corak_elak += 1
					laluan = [pos + arah_ke.rotated(deg_to_rad(sudut)) * SEL_GRID * 2.0]
				langkah_sasaran = laluan[0]
				laluan.pop_front()
				jejak_pos = _pemain.global_position
				masa_jejak = Time.get_ticks_msec()
				continue
			jejak_pos = _pemain.global_position
			masa_jejak = Time.get_ticks_msec()
			if elak_teks != "":
				# Raycast masih kena lebih 0.7 s: guna laluan A* untuk memutar.
				_log("Raycast: masih kena halangan di (%.0f, %.0f) ke %s; guna A*" % [
					_pemain.global_position.x, _pemain.global_position.y, nama])
				laluan = _cari_laluan_grid(_pemain.global_position, sasaran)
				if not laluan.is_empty():
					langkah_sasaran = laluan[0]
					laluan.pop_front()
	_lepas_semua_wasd()
	return tiba

# ==========================================================
# METEORIT
# ==========================================================
func _kamus_meteorit() -> Dictionary:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null else null
	if mw == null:
		return {}
	var d = mw.get("_meteorit")
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _meteorit(id_met: String) -> Node2D:
	var m = _kamus_meteorit().get(id_met)
	if m is Node2D and is_instance_valid(m) and not m.is_queued_for_deletion():
		return m
	return null

## Cari meteorit hidup dalam julat kunci (atau di mana-mana jika julat_jauh).
func _cari_meteorit(julat_jauh: bool = false) -> String:
	if _pemain == null:
		return ""
	var pusat := _pemain.global_position
	var terdekat_id := ""
	var jarak := INF
	var gagal_id := str(_pemain.get_meta("meteorit_gagal", ""))
	var gagal_masa := float(_pemain.get_meta("meteorit_gagal_masa", 0.0))
	for id_k in _kamus_meteorit().keys():
		var m = _kamus_meteorit()[id_k]
		if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if str(id_k) == gagal_id and Time.get_ticks_msec() / 1000.0 - gagal_masa < 8.0:
			continue
		var hp = m.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		var pos: Vector2 = (m as Node2D).global_position
		if not julat_jauh and pos.distance_to(KUNCI_AWAL) > JARAK_LAWATAN:
			continue
		var d: float = pusat.distance_to(pos)
		if d < jarak:
			jarak = d
			terdekat_id = str(id_k)
	if terdekat_id != "":
		var m2 := _meteorit(terdekat_id)
		if m2 != null:
			_log("%s %s (%.0f, %.0f) jarak %.0f" % [
				"Meteorit jauh sasaran" if julat_jauh else "Meteorit sasaran",
				terdekat_id, m2.global_position.x, m2.global_position.y, jarak])
	return terdekat_id

# ==========================================================
# KITARAN: BASE -> GATE -> MINE ANGKASA -> BALIK BASE -> KELUAR SEMULA
# ==========================================================
func _kitaran() -> void:
	while true:
		if NetworkManager.socket == null:
			_log("Terputus dari server; sambung semula")
			NetworkManager.aktif = false
			if _level != null and is_instance_valid(_level):
				_level.queue_free()
			await _tunggu(1.0)
			await _jalan()
			return
		if not is_instance_valid(_gate):
			_cari_gate()
		if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
			await _pusingan_base()
		else:
			await _pusingan_angkasa()

## Pusingan dalam base: jalan dekat gate, klik gate untuk keluar ke angkasa
## (jika masih dalam base), melombong beberapa meteorit, balik ke gate dari
## sisi angkasa dan klik gate untuk masuk base semula, kemudian jalan-jalan
## sekejap dalam base.
func _pusingan_base() -> void:
	_log("Pusingan base: keluar melalui gate")
	await _pergi_dan_guna_gate(true)
	if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
		# Gate tidak berhasil; cuba lagi selepas jeda.
		await _tunggu(1.0)
		return
	await _mine_di_angkasa()
	# Balik ke base melalui gate dari sisi angkasa.
	await _pergi_dan_guna_gate(false)
	if not _di_base():
		_log("Belum masuk base (state=%s pos=(%.0f, %.0f)); cuba lagi" % [
			_nama_state(), _pemain.global_position.x, _pemain.global_position.y])
		await _tunggu(1.0)
		return
	await _jalan_jalan_base()

func _di_base() -> bool:
	var n := _nama_state()
	return n == "BaseState" or n == "AstroBaseState"

func _pusingan_angkasa() -> void:
	# Bot berada di angkasa tetapi belum dalam lawatan (contoh selepas mula
	# semula atau gate gagal): balik ke base dulu melalui gate.
	await _pergi_dan_guna_gate(false)
	if _di_base():
		return
	await _mine_di_angkasa()
	await _pergi_dan_guna_gate(false)

## Lombong beberapa meteorit dalam had masa satu lawatan.
func _mine_di_angkasa() -> void:
	var mula := Time.get_ticks_msec()
	var dikira := 0
	while dikira < MET_MINE_PERLAWATAN and Time.get_ticks_msec() - mula < int(TEMPOH_LAWATAN * 1000.0):
		var id_met := _cari_meteorit(false)
		if id_met == "":
			_log("Tiada meteorit dekat gate; tunggu spawner")
			_kosong_kali += 1
			if _kosong_kali >= 9:
				_kosong_kali = 0
				id_met = _cari_meteorit(true)
			if id_met == "":
				await _tunggu(1.0)
				continue
		else:
			_kosong_kali = 0
		var pecah := await _pergi_dan_lombong(id_met)
		if pecah:
			dikira += 1
	_log("Lawatan angkasa tamat: %d meteorit pecah; balik ke gate" % dikira)

## Jalan WASD ke tepi meteorit dan klik meteorit. Pulangkan true bila meteorit
## pecah.
func _pergi_dan_lombong(id_met: String) -> bool:
	var met := _meteorit(id_met)
	if met == null:
		return false
	var tiba := await _jalan_ke(met.global_position, JARAK_SENTUH, 14.0, "meteorit %s" % id_met)
	if not tiba:
		_log("Belum sampai meteorit %s (jarak %.0f); cuba lagi" % [
			id_met, _pemain.global_position.distance_to(met.global_position)])
		_pemain.set_meta("meteorit_gagal", id_met)
		_pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
		await _tunggu(1.0)
		return false
	_lepas_semua_wasd()
	_log("Tiba dekat meteorit %s (%.0f, %.0f) pemain=(%.0f, %.0f); klik untuk melombong" % [
		id_met, met.global_position.x, met.global_position.y,
		_pemain.global_position.x, _pemain.global_position.y])
	await _klik_dunia(met.global_position)
	var akhir := Time.get_ticks_msec() + int(TEMPOH_MINE * 1000.0)
	var klik_seterusnya := Time.get_ticks_msec() + int(SELA_KLIK_MINE * 1000.0)
	while Time.get_ticks_msec() < akhir:
		met = _meteorit(id_met)
		if met == null:
			_log("Meteorit %s pecah" % id_met)
			_lepas_semua_wasd()
			await _tunggu(TEMPOH_BERHENTI)
			return true
		# Kekal dalam jalur sentuh: geser dengan WASD bila meteorit hanyut.
		var ke: Vector2 = met.global_position - _pemain.global_position
		if ke.length() > JARAK_SENTUH:
			_tekan_wasd(_kunci_untuk_arah(ke))
		else:
			_tekan_wasd([])
		if Time.get_ticks_msec() >= klik_seterusnya:
			klik_seterusnya += int(SELA_KLIK_MINE * 1000.0)
			await _klik_dunia(met.global_position)
		await get_tree().physics_frame
	_lepas_semua_wasd()
	_log("BERHENTI: mine tamat")
	await _tunggu(TEMPOH_BERHENTI)
	return false

## Posisi berdiri pemain sebenar untuk klik pintu.
## doorway_actual.gd memilih destinasi ikut player.y vs door.y (186):
## - y > 186 (sisi base): klik -> INSIDE_POS (144,128) + AngkasaState
## - y <= 186 (sisi angkasa): klik -> OUTSIDE_POS (144,200) + BaseState
## Pemain mesti berada dalam Area2D (x 131..151, y 154.4..196.6) dan
## tidak tersekat pada StaticBody2D pintu (x 131..151, y 179.75..192.25).
## Jadi untuk sisi base: berdiri di kanan/kiri bawah pintu pada y~196;
## untuk sisi angkasa: berdiri di atas pintu atau kiri/kanan pada y~160.
func _titik_gate(ke_angkasa: bool) -> Vector2:
	if ke_angkasa:
		return TITIK_GATE_BASE
	return TITIK_GATE_ANGKASA

## Jalan WASD ke titik gate yang betul dan klik pintu. doorway_actual.gd yang
## mengesan klik, menukar state dan memainkan kesan teleport.
func _pergi_dan_guna_gate(ke_angkasa: bool) -> void:
	if _gate == null or not is_instance_valid(_gate):
		_cari_gate()
	if _gate == null or _pemain == null:
		return
	var label := "keluar ke angkasa" if ke_angkasa else "masuk ke base"
	var calon: Array = CALON_GATE_ANGKASA if not ke_angkasa else CALON_GATE_BASE
	if not bool(_gate.get("player_in_range")):
		# Cuba calon titik berdiri berurutan sampai Area2D pintu mengesan
		# pemain (player_in_range = true).
		var dapat := false
		for c in calon:
			_log("Jalan WASD ke gate (%s) titik=(%.0f, %.0f) state=%s" % [
				label, c.x, c.y, _nama_state()])
			await _jalan_ke(c, 4.0, 10.0, "gate %s" % label)
			_lepas_semua_wasd()
			await get_tree().physics_frame
			await get_tree().physics_frame
			if bool(_gate.get("player_in_range")):
				dapat = true
				break
		if not dapat:
			_log("Belum capai Area2D gate (%.0f, %.0f); cuba lagi" % [
				_pemain.global_position.x, _pemain.global_position.y])
			await _tunggu(0.5)
			return
	await get_tree().physics_frame
	var pos_sebelum: Vector2 = _pemain.global_position
	# Klik badan pintu (pusat sprite 8 px di atas posisi nod pintu). Cubaan
	# berulang sehingga berhasil; player_in_range (body_entered) kadang
	# tercetus lewat beberapa bingkai selepas pemain tiba.
	var pusat_klik: Vector2 = _gate.global_position + Vector2(0.0, -8.0)
	var akhir := Time.get_ticks_msec() + 4000
	var berjaya := false
	while Time.get_ticks_msec() < akhir:
		await _klik_dunia(pusat_klik)
		await _tunggu(0.25)
		if _pemain.global_position.distance_to(pos_sebelum) > 40.0:
			berjaya = true
			break
		await get_tree().physics_frame
	if berjaya:
		_log("GATE digunakan (%s): (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			label, pos_sebelum.x, pos_sebelum.y, _pemain.global_position.x,
			_pemain.global_position.y, _nama_state()])
	else:
		_log("Klik gate tiada kesan (%s); posisi masih (%.0f, %.0f)" % [
			label, _pemain.global_position.x, _pemain.global_position.y])
	await _tunggu(0.4)

## Jalan-jalan sekejap dalam base dengan WASD, kemudian kembali dekat gate.
func _jalan_jalan_base() -> void:
	_log("Jalan-jalan dalam base %.0f saat" % TEMPOH_JALAN_BASE)
	# Berhenti sekejap (seperti pemain melihat sekitar).
	_lepas_semua_wasd()
	await _tunggu(1.0)
	var akhir := Time.get_ticks_msec() + int((TEMPOH_JALAN_BASE - 1.0) * 1000.0)
	var gilir := 0
	var titik := [JALAN_BASE_A, JALAN_BASE_B, JALAN_BASE_A, TITIK_GATE_BASE]
	while Time.get_ticks_msec() < akhir:
		var sasaran: Vector2 = titik[gilir % titik.size()]
		await _jalan_ke(sasaran, 6.0, 3.0, "jalan base")
		gilir += 1
		if _pemain.global_position.distance_to(TITIK_GATE_BASE) < 6.0 and gilir % titik.size() == 0:
			# Pegang gate sekejap, kemudian sambung jalan lagi.
			await _tunggu(0.4)
	_log("Selesai jalan-jalan dalam base di (%.0f, %.0f)" % [
		_pemain.global_position.x, _pemain.global_position.y])
