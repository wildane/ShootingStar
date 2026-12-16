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
## Tempoh melombong satu meteorit (saat).
const TEMPOH_MINE := 10.0
## Tempoh jalan-jalan dalam base sebelum keluar semula (saat).
const TEMPOH_JALAN_BASE := 3.0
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
## Titik berdiri dekat smelter base (SmelterNeutral di Y_Sort_Container).
const TITIK_SMELTER := Vector2(165.0, 250.0)

## Craft Steel di smelter: 10 unit, jangan ambil output (untuk pemain).
const SASARAN_STEEL := 10
const ID_BESI := "item_0001"
const ID_AIS := "item_0002"
const ID_STEEL := "item_0009"
const RESIPI_STEEL := 0
const BESI_PER_STEEL := 3
const AIS_PER_STEEL := 1

const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]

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
## Jika titik sasaran ada halangan pejal, bot berhenti bila dalam jarak ini.
const JARAK_TUJUAN_HALANGAN := 70.0
## Pusat pintu gate (Untungkan Doorway di level_3): titik gate hanya sah
## sebagai kalengan berdiri, bukan titik yang mesti dicapai tepat.
const GATE_POS := Vector2(141.0, 186.0)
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
## Email sah dan nama bot untuk join (server wajib email sah sebelum hantar init).
const EMAIL_BOT := "bot@shootingstar.test"
const NAMA_BOT := "PesaTheBot"

func _sambung() -> bool:
	_log("Sambung ke %s (email %s, nama %s)" % [_url, EMAIL_BOT, NAMA_BOT])
	if NetworkManager.connect_server(_url, EMAIL_BOT, NAMA_BOT) != OK:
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
	_cari_smelter()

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

var _smelter: Node2D = null
var _steel_siap := 0
var _steel_diminta := 0

func _cari_smelter() -> void:
	_smelter = null
	if _level != null:
		_smelter = _level.get_node_or_null("Y_Sort_Container/SmelterNeutral") as Node2D
	if _smelter != null:
		_log("Smelter dijumpai di (%.0f, %.0f)" % [_smelter.global_position.x, _smelter.global_position.y])

func _kira_inventori(id_item: String) -> int:
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _cukup_bahan_10() -> bool:
	return _kira_inventori(ID_BESI) >= BESI_PER_STEEL * SASARAN_STEEL and _kira_inventori(ID_AIS) >= AIS_PER_STEEL * SASARAN_STEEL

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
## `bebas`: dalam mod laluan A*, tidak perlu mengelak raycast - ikut
## hala tuju titik laluan. `tanpa_elak`: elak raycast belum berjanji (elak
## hanya satu langkah), jadi jangan guna elak untuk mengulang langkah.
func _pilih_gerak(sasaran: Vector2, bebas: bool = false) -> Dictionary:
	var pos: Vector2 = _pemain.global_position
	var ke: Vector2 = sasaran - pos
	var jarak := ke.length()
	if jarak < 0.01:
		return {"kunci": [], "arah": Vector2.ZERO, "elak": "tiba"}
	var arah := ke / jarak
	var ray_jarak := minf(JARAK_RAY, jarak + 4.0)
	var kunci_terus := _kunci_arah_lapan(arah)
	var arah_terus := _arah_kunci(kunci_terus)
	if bebas:
		# Laluan A*: ikut hala tanpa semakan elak (elak raycast boleh menyimpang).
		return {"kunci": kunci_terus, "arah": arah_terus, "elak": ""}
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
	if k_mula == k_tujuan:
		return []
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

## Semak sama ada semua sel dalam laluan A* masih lapang (tiada halangan
## pejal pada sel atau sambungan terus ke titik berikut).
func _laluan_sedia(laluan: Array, pos: Vector2, sasaran: Vector2) -> bool:
	var sebelum := pos
	for p in laluan:
		if _ada_halangan_di(p as Vector2, MASK_GRID):
			return false
		# Sampel tengah sambungan supaya garis tidak memotong bucu.
		var tengah: Vector2 = sebelum.lerp(p as Vector2, 0.5)
		if _ada_halangan_di(tengah, MASK_GRID):
			return false
		sebelum = p as Vector2
	if _ada_halangan_di(sebelum.lerp(sasaran, 0.5), MASK_GRID):
		return false
	return true

## Semak sama ada titik sasaran ada halangan pejal (contoh: dalam badan
## pintu). Jika ya, jalan terhenti pada titik lapang terhampir.
func _titik_terhalang(p: Vector2) -> bool:
	return _ada_halangan_di(p, MASK_GRID)

func _heuristic_grid(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.4142 * float(mini(dx, dy))

## Posisi mula A*: jika kapsul bot bersentuhan halangan pejal (lekat dinding),
## guna posisi lapang terdekat dalam beberapa px supaya sel mula A* lapang.
func _posisi_mula_ast(pos: Vector2) -> Vector2:
	if not _ada_halangan_di(pos, MASK_GRID):
		return pos
	for radius in [6.0, 12.0, 20.0, 30.0, 44.0]:
		for i in 16:
			var calon: Vector2 = pos + Vector2.RIGHT.rotated(TAU * float(i) / 16.0) * float(radius)
			if not _ada_halangan_di(calon, MASK_GRID):
				return calon
	return pos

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
	# Titik gate (pintu pejal) berada tepat pada halangan: bot hanya perlu
	# berdiri dalam kalengan (jarak <= julat). Sasaran lain (contoh meteorit)
	# boleh dicapai terus.
	var benarkan_terhalang := sasaran.distance_to(GATE_POS) < 80.0
	var laluan: Array = [] # pusat sel A* yang belum dicapai
	var langkah_sasaran := sasaran
	var gelung_tersangkut := 0
	var gelung_elak := 0
	var gelung_laluan := 0
	var jejak_pos: Vector2 = _pemain.global_position
	var masa_jejak := Time.get_ticks_msec()
	var kunci_fail_pos := Vector2(99999.0, 99999.0)
	var kunci_fail_kali := 0
	# Kesan bot goyang (dua posisi berulang): terus minta A*.
	var goyang_a := Vector2(99999.0, 99999.0)
	var goyang_b := Vector2(99999.0, 99999.0)
	var goyang_kali := 0

	var _mula_laluan := func() -> bool:
		laluan = _cari_laluan_grid(_posisi_mula_ast(_pemain.global_position), sasaran)
		if laluan.is_empty():
			langkah_sasaran = sasaran
			return false
		langkah_sasaran = laluan[0]
		# Jika pusat sel pertama cukup dekat (kita sudah di situ), buang dulu.
		while not laluan.is_empty() and _pemain.global_position.distance_to(laluan[0]) <= maxf(julat, SEL_GRID * 0.4):
			laluan.pop_front()
		if laluan.is_empty():
			langkah_sasaran = sasaran
		else:
			langkah_sasaran = laluan[0]
		return true

	while Time.get_ticks_msec() < akhir:
		var pos: Vector2 = _pemain.global_position
		# 1. Sampai?
		if pos.distance_to(sasaran) <= julat:
			tiba = true
			break
		if pos.distance_to(langkah_sasaran) <= julat and laluan.is_empty():
			tiba = true
			break
		if _titik_terhalang(sasaran) and pos.distance_to(sasaran) <= julat + 6.0:
			tiba = true
			break
		# 3. Ikut laluan A* jika ada: semak masih sah, tuju sel seterusnya.
		if not laluan.is_empty():
			if not _laluan_sedia(laluan, pos, sasaran):
				laluan.clear()
				langkah_sasaran = sasaran
			else:
				while not laluan.is_empty() and pos.distance_to(laluan[0]) <= maxf(julat, SEL_GRID * 0.4):
					laluan.pop_front()
				if laluan.is_empty():
					langkah_sasaran = sasaran
				else:
					langkah_sasaran = laluan[0]
					# Jangan terus jalan ke sel seterusnya jika raycast halang:
					# tunggu pengesan tersangkut / laluan disemak semula.
		# 4. Pilih arah dengan raycast.
		var pilihan := _pilih_gerak(langkah_sasaran, not laluan.is_empty())
		var kunci: Array = pilihan["kunci"]
		var elak_teks := str(pilihan["elak"])
		if kunci.is_empty():
			# Terkepung: terus minta A*.
			gelung_laluan += 1
			if gelung_laluan <= 4:
				_log("Raycast: %s ke %s dari (%.0f, %.0f) -> cari laluan A*" % [
					elak_teks, nama, pos.x, pos.y])
			if not _mula_laluan.call():
				if laluan.is_empty() and gelung_laluan > 4:
					break
			_lepas_semua_wasd()
			await get_tree().physics_frame
			continue
		if gelung_laluan < 6:
			# Goyang: bot berayun antara dua posisi rapat (tersangkut sudut).
			if pos.distance_to(goyang_a) < 2.5 or pos.distance_to(goyang_b) < 2.5:
				goyang_kali += 1
			else:
				goyang_b = goyang_a
				goyang_a = pos
				goyang_kali = 0
			if goyang_kali >= 16 and laluan.is_empty():
				gelung_laluan += 1
				_log("Raycast: goyang di (%.0f, %.0f) ke %s; cuba arah lapang" % [pos.x, pos.y, nama])
				# 1) Cuba langkah ke arah yang lapang paling jauh daripada
				#    halangan (bukan terus A*; raycast 3 langkah jauh).
				var arah_lapang := Vector2.ZERO
				var skor_terbaik := -99.0
				for i in 8:
					var arah_u: Vector2 = Vector2.RIGHT.rotated(PI * float(i) / 4.0)
					var lapang := 0
					for d in [10.0, 20.0, 30.0, 40.0]:
						if not _raycast_halangan(pos, arah_u, float(d)):
							lapang += 1
					var skor := float(lapang) + 0.5 * arah_u.dot((sasaran - pos).normalized())
					if lapang >= 4 and skor > skor_terbaik:
						skor_terbaik = skor
						arah_lapang = arah_u
				if arah_lapang != Vector2.ZERO:
					langkah_sasaran = pos + arah_lapang * 80.0
					laluan.clear()
				else:
					# Tiada arah lapang: guna A*.
					if not _mula_laluan.call():
						laluan.clear()
				goyang_a = pos
				goyang_b = Vector2(99999.0, 99999.0)
				goyang_kali = 0
		_tekan_wasd(kunci)
		await get_tree().physics_frame

		# 5. Pengesan tersangkut: posisi tidak berubah dalam 0.7 s.
		if Time.get_ticks_msec() - masa_jejak >= 700:
			var pos_kini: Vector2 = _pemain.global_position
			var bergerak := pos_kini.distance_to(jejak_pos)
			if bergerak < 1.5:
				gelung_tersangkut += 1
				_log("Tersangkut di (%.0f, %.0f) ke %s; surut & A* (cubaan %d)" % [
					pos_kini.x, pos_kini.y, nama, gelung_tersangkut])
				if gelung_tersangkut >= 5:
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
				pos_kini = _pemain.global_position
				laluan.clear()
				# 1) Cuba arah lapang (raycast 4 langkah) sebelum A*.
				var arah_lapang2 := Vector2.ZERO
				var skor_terbaik2 := -99.0
				for i in 8:
					var arah_u: Vector2 = Vector2.RIGHT.rotated(PI * float(i) / 4.0)
					var lapang := 0
					for d in [10.0, 20.0, 30.0, 40.0]:
						if not _raycast_halangan(pos_kini, arah_u, float(d)):
							lapang += 1
					var skor := float(lapang) + 0.4 * arah_u.dot((sasaran - pos_kini).normalized())
					if lapang >= 4 and skor > skor_terbaik2:
						skor_terbaik2 = skor
						arah_lapang2 = arah_u
				if arah_lapang2 != Vector2.ZERO:
					langkah_sasaran = pos_kini + arah_lapang2 * 80.0
				elif not _mula_laluan.call():
					# Tiada laluan grid: cuba arah pepenjuru memutar.
					var arah_ke := (sasaran - pos_kini).normalized()
					for sudut in SUDUT_MEMUTAR:
						var calon: Vector2 = pos_kini + arah_ke.rotated(deg_to_rad(float(sudut))) * SEL_GRID * 2.5
						if not _ada_halangan_di(calon, MASK_GRID):
							langkah_sasaran = calon
							break
				jejak_pos = _pemain.global_position
				masa_jejak = Time.get_ticks_msec()
				continue
			jejak_pos = pos_kini
			masa_jejak = Time.get_ticks_msec()
			# Raycast masih kena halangan selepas 0.7 s (mengelak tidak berkesan):
			# guna laluan A* untuk memutar.
			if not laluan.is_empty():
				continue
			var pilih2 := _pilih_gerak(langkah_sasaran)
			if str(pilih2["elak"]) != "":
				# Cuba elak beberapa kali di posisi sama sebelum A*.
				if pos_kini.distance_to(kunci_fail_pos) > 6.0:
					kunci_fail_pos = pos_kini
					kunci_fail_kali = 0
				kunci_fail_kali += 1
				if kunci_fail_kali >= 3 or gelung_elak >= 3:
					gelung_elak += 1
					_log("Raycast: halangan berulang di (%.0f, %.0f) ke %s; guna A*" % [
						pos_kini.x, pos_kini.y, nama])
					_mula_laluan.call()
					_lepas_semua_wasd()
					await get_tree().physics_frame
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
	# Sahkan craft terdahulu yang sudah siap (tanpa tunggu).
	_sahkan_craft_siap()
	# Jika sasaran 10 Steel belum siap, semak bahan dulu.
	if _steel_siap < SASARAN_STEEL:
		var besi := _kira_inventori(ID_BESI)
		var ais := _kira_inventori(ID_AIS)
		var perlu := SASARAN_STEEL - _steel_siap
		_log("Status Steel: siap=%d/%d bahan besi=%d/%d ais=%d/%d" % [_steel_siap, SASARAN_STEEL, besi, BESI_PER_STEEL * perlu, ais, AIS_PER_STEEL * perlu])
		if besi >= BESI_PER_STEEL * perlu and ais >= AIS_PER_STEEL * perlu:
			await _craft_steel_di_base()
			if _steel_siap >= SASARAN_STEEL:
				_log("Sasaran 10 Steel selesai. Teruskan kitaran biasa (tanpa ambil output).")
			await _jalan_jalan_base()
			return
		_log("Bahan belum cukup untuk %d Steel; keluar ke angkasa untuk mine meteorit" % perlu)

	_log("Pusingan base: keluar melalui gate")
	await _pergi_dan_guna_gate(true)
	if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
		# Gate tidak berhasil; cuba lagi terus.
		await get_tree().physics_frame
		return
	await _mine_di_angkasa()
	# Balik ke base melalui gate dari sisi angkasa.
	await _pergi_dan_guna_gate(false)
	if not _di_base():
		_log("Belum masuk base (state=%s pos=(%.0f, %.0f)); cuba lagi" % [
			_nama_state(), _pemain.global_position.x, _pemain.global_position.y])
		await get_tree().physics_frame
		return
	# Selepas balik base, cuba craft jika bahan sudah cukup.
	if _steel_siap < SASARAN_STEEL:
		var besi2 := _kira_inventori(ID_BESI)
		var ais2 := _kira_inventori(ID_AIS)
		var perlu2 := SASARAN_STEEL - _steel_siap
		_log("Balik base. Semak bahan: besi=%d/%d ais=%d/%d" % [besi2, BESI_PER_STEEL * perlu2, ais2, AIS_PER_STEEL * perlu2])
		if besi2 >= BESI_PER_STEEL * perlu2 and ais2 >= AIS_PER_STEEL * perlu2:
			_log("Cukup bahan %d Steel. Pergi ke smelter." % perlu2)
			await _craft_steel_di_base()
		else:
			_log("Bahan belum cukup; akan mine lagi pusingan seterusnya.")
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
	var sasaran := MET_MINE_PERLAWATAN
	var tempoh := TEMPOH_LAWATAN
	# Bila bahan Steel belum cukup, mine lebih lama untuk kumpul bahan.
	if _steel_siap < SASARAN_STEEL:
		var perlu := SASARAN_STEEL - _steel_siap
		var besi := _kira_inventori(ID_BESI)
		var ais := _kira_inventori(ID_AIS)
		if besi < BESI_PER_STEEL * perlu or ais < AIS_PER_STEEL * perlu:
			sasaran = 8
			tempoh = 60.0
			_log("Perlu bahan Steel: mine sehingga cukup (sasaran lawatan %d meteorit)" % sasaran)
	var titik_ronda := [KUNCI_AWAL, Vector2(80.0, -20.0), Vector2(220.0, 40.0), Vector2(144.0, 90.0), KUNCI_AWAL]
	var ronda_i := 0
	while dikira < sasaran and Time.get_ticks_msec() - mula < int(tempoh * 1000.0):
		# Henti awal jika bahan sudah cukup.
		if _steel_siap < SASARAN_STEEL:
			var perlu2 := SASARAN_STEEL - _steel_siap
			if _kira_inventori(ID_BESI) >= BESI_PER_STEEL * perlu2 and _kira_inventori(ID_AIS) >= AIS_PER_STEEL * perlu2:
				_log("Cukup bahan %d Steel (besi=%d ais=%d); balik ke base" % [perlu2, _kira_inventori(ID_BESI), _kira_inventori(ID_AIS)])
				break
		var id_met := _cari_meteorit(false)
		if id_met == "":
			# Jangan berdiri tunggu spawner: cari lebih jauh dan terus bergerak.
			_kosong_kali += 1
			id_met = _cari_meteorit(true)
			if id_met == "":
				var sas_ronda: Vector2 = titik_ronda[ronda_i % titik_ronda.size()]
				ronda_i += 1
				_log("Tiada meteorit; bergerak ronda cari meteorit (%.0f, %.0f)" % [sas_ronda.x, sas_ronda.y])
				await _jalan_ke(sas_ronda, 18.0, 2.5, "ronda meteorit")
				await get_tree().physics_frame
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
			_log("Meteorit %s pecah; terus cari meteorit seterusnya" % id_met)
			_lepas_semua_wasd()
			return true
		# Kekal dalam jalur sentuh: geser dengan WASD bila meteorit hanyut.
		var ke: Vector2 = met.global_position - _pemain.global_position
		if ke.length() > JARAK_SENTUH:
			_tekan_wasd(_kunci_untuk_arah(ke))
		else:
			# Terus bergerak kecil (jangan berdiri diam) sambil tunggu kadar klik mine.
			_tekan_wasd(_kunci_untuk_arah(ke if ke.length() > 0.01 else Vector2.RIGHT))
		if Time.get_ticks_msec() >= klik_seterusnya:
			klik_seterusnya += int(SELA_KLIK_MINE * 1000.0)
			await _klik_dunia(met.global_position)
		await get_tree().physics_frame
	_lepas_semua_wasd()
	_log("Mine tamat tanpa pecah; teruskan")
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
			await get_tree().physics_frame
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
		await _tunggu(0.15)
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
	await get_tree().physics_frame

func _smelter_sedang() -> bool:
	var k = NetworkManager.smelter_tersimpan
	return typeof(k) == TYPE_DICTIONARY and bool(k.get("sedang", false))

func _tunggu_smelter_siap(minta: int) -> void:
	var akhir := Time.get_ticks_msec() + int((maxi(minta, 1) * 8 + 20) * 1000)
	while Time.get_ticks_msec() < akhir:
		if NetworkManager.socket == null:
			return
		var k = NetworkManager.smelter_tersimpan
		if typeof(k) == TYPE_DICTIONARY and not bool(k.get("sedang", false)):
			return
		await _tunggu(0.5)
	_log("Amaran: tunggu smelter tamat masa")

func _sahkan_craft_siap() -> void:
	# Jika craft dihantar sebelum ini dan smelter sudah tidak sedang, anggap batch siap.
	# Bot TIDAK ambil output; cuma kemas kini kiraan sasaran.
	if _steel_diminta <= 0:
		return
	if _smelter_sedang():
		_log("Smelter masih craft; semak lagi nanti (diminta=%d)" % _steel_diminta)
		return
	_steel_siap += _steel_diminta
	_log("Craft Steel disahkan siap: +%d (jumlah %d/%d). Output dibiarkan untuk pemain." % [_steel_diminta, _steel_siap, SASARAN_STEEL])
	_steel_diminta = 0

func _craft_steel_di_base() -> void:
	# Kemas kini kiraan jika craft sebelumnya sudah siap (semak bila balik base).
	_sahkan_craft_siap()
	if _steel_siap >= SASARAN_STEEL:
		return
	if not is_instance_valid(_smelter):
		_cari_smelter()
	if _smelter == null:
		_log("Smelter tidak dijumpai; langkau craft")
		return
	# Jika smelter sedang dipakai, jangan tunggu berdiri; teruskan kitaran biasa.
	if _smelter_sedang():
		_log("Smelter sedang craft; jangan tunggu, teruskan kitaran (semak semula bila balik base)")
		return
	var besi := _kira_inventori(ID_BESI)
	var ais := _kira_inventori(ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
	var perlu := SASARAN_STEEL - _steel_siap
	var minta := mini(perlu, boleh)
	if minta <= 0:
		_log("Bahan tak cukup untuk Steel (besi=%d/%d ais=%d/%d)" % [besi, BESI_PER_STEEL * perlu, ais, AIS_PER_STEEL * perlu])
		return
	_log("Cukup bahan untuk craft Steel: besi=%d ais=%d (perlukan %d besi + %d ais untuk %d Steel)" % [besi, ais, BESI_PER_STEEL * minta, AIS_PER_STEEL * minta, minta])
	var titik: Vector2 = _smelter.global_position + Vector2(0.0, 18.0)
	_log("Jalan ke smelter (%.0f, %.0f) untuk craft %d Steel" % [titik.x, titik.y, minta])
	await _jalan_ke(titik, 10.0, 12.0, "smelter")
	_lepas_semua_wasd()
	# Hantar aksi server (smelter base dikongsi). Jangan ambil output.
	NetworkManager.smelter_aksi({"aksi": "pilih_resipi", "resipi": RESIPI_STEEL, "kuantiti": minta})
	await get_tree().physics_frame
	NetworkManager.smelter_aksi({"aksi": "craft", "resipi": RESIPI_STEEL, "kuantiti": minta})
	_steel_diminta += minta
	_log("Craft %d Steel dihantar (smelter_aksi). TAK tunggu, TAK ambil output; teruskan kitaran." % minta)
	# Beri masa singkat untuk server terima, kemudian terus bergerak.
	await get_tree().physics_frame

## Jalan-jalan sekejap dalam base dengan WASD, kemudian kembali dekat gate.
func _jalan_jalan_base() -> void:
	_log("Jalan-jalan dalam base %.0f saat" % TEMPOH_JALAN_BASE)
	_lepas_semua_wasd()
	await get_tree().physics_frame
	var akhir := Time.get_ticks_msec() + int(TEMPOH_JALAN_BASE * 1000.0)
	var gilir := 0
	var titik := [JALAN_BASE_A, JALAN_BASE_B, JALAN_BASE_A, TITIK_GATE_BASE]
	while Time.get_ticks_msec() < akhir:
		var sasaran: Vector2 = titik[gilir % titik.size()]
		await _jalan_ke(sasaran, 6.0, 3.0, "jalan base")
		gilir += 1
		if _pemain.global_position.distance_to(TITIK_GATE_BASE) < 6.0 and gilir % titik.size() == 0:
			await get_tree().physics_frame
	_log("Selesai jalan-jalan dalam base di (%.0f, %.0f)" % [
		_pemain.global_position.x, _pemain.global_position.y])
