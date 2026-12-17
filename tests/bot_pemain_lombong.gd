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

## Berapa meteorit dilombong dalam satu lawatan ke angkasa.
const MET_MINE_PERLAWATAN := 3
## Tempoh melombong satu meteorit (saat).
const TEMPOH_MINE := 10.0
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
## Jejari kapsul pemain ~6 px; jarak selamat tambahan supaya laluan jauh dari dinding.
const JEJARI_LALUAN := 18.0
## Pusat pintu gate (Untungkan Doorway di level_3): titik gate hanya sah
## sebagai kalengan berdiri, bukan titik yang mesti dicapai tepat.
const GATE_POS := Vector2(141.0, 186.0)
## Saiz sel grid A* (px) dan had sel yang diterokai.
const SEL_GRID := 20.0
const HAD_GRID := 1600
## Tenaga (nilai server dalam NetworkManager.vital_tersimpan).
const TENAGA_KE_CHARGER := 50.0
const TENAGA_PULIH_MIN := 30.0
const TENAGA_PENUH := 100.0
## Stesen cas sebenar di level_3 (ChargingStationNeutral).
const NAMA_KUMPULAN_CAS := "StesenCas"
const NAMA_NOD_CAS := "ChargingStationNeutral"
const JARAK_CAS := 20.0

var _url := "ws://127.0.0.1:8765"
var _level: Node = null
var _pemain: Node2D = null
var _gate: Node2D = null
var _kosong_kali := 0
var _sasaran_kunci_id := ""
var _sasaran_kunci_hingga := 0.0
var _sasaran_gagal_kali := 0
var _sasaran_tukar_gagal_masa := 0.0
var _meteor_blok: Dictionary = {}
var _kunci_ditekan: Dictionary = {} # KEY_* -> true (kunci fizikal sedang ditekan)
var _kunci_terakhir: Array = []
var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _laluan_raycast: Dictionary = {} # Vector2i sel -> bool lapang (cache)
var _masa_cas_gagal := 0

func _ready() -> void:
	_bentuk_grid.radius = JEJARI_LALUAN
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
		elif arg == "--debug-grid":
			_debug_grid = true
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
	_grid_ready()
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

func _kira_output_steel() -> int:
	var k = NetworkManager.smelter_tersimpan
	if typeof(k) != TYPE_DICTIONARY:
		return 0
	var total := 0
	for e in k.get("hasil", []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_STEEL:
			total += int(e.get("kuantiti", 0))
	return total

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
func _ada_halangan_di(pos: Vector2, mask: int = MASK_GRID, radius: float = -1.0) -> bool:
	var ruang := _ruang_fizik()
	if ruang == null:
		return false
	var guna_radius := JEJARI_LALUAN if radius < 0.0 else radius
	var bentuk: Shape2D = _bentuk_grid
	if absf(guna_radius - _bentuk_grid.radius) > 0.01:
		var b := CircleShape2D.new()
		b.radius = guna_radius
		bentuk = b
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = bentuk
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if _pemain is CollisionObject2D:
		query.exclude = [(_pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_shape(query, 1).is_empty()


## Semak ada halangan pejal di titik.
func _halangan_di(pos: Vector2) -> bool:
	return _ada_halangan_di(pos, MASK_HALANGAN, 8.0)

## Gerak WASD ke arah `arah` selama beberapa frame. Pulangkan jarak yang bergerak.
func _gerak_arah(arah: Vector2, saat: float) -> float:
	if arah.length() < 0.01:
		return 0.0
	var mula: Vector2 = _pemain.global_position
	var akhir_t: int = Time.get_ticks_msec() + int(saat * 1000.0)
	var kunci: Array = _kunci_arah_lapan(arah.normalized())
	while Time.get_ticks_msec() < akhir_t:
		_tekan_wasd(kunci)
		await get_tree().physics_frame
	_lepas_semua_wasd()
	if _pemain == null or not is_instance_valid(_pemain):
		return 0.0
	return _pemain.global_position.distance_to(mula)

## Cuba gerak ke sasaran. Jika terhalang, pusing arah sampai boleh bergerak.
## Tanpa A*, tanpa grid, tanpa teleport.
func _jalan_ke(sasaran: Vector2, julat: float = JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if _pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = _pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < akhir:
		if _pemain == null or not is_instance_valid(_pemain):
			return false
		if _tenaga() <= 0.0:
			_lepas_semua_wasd()
			_log("Tenaga kosong semasa jalan; berhenti.")
			await _urus_tenaga(true)
			return false
		var pos: Vector2 = _pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await _gerak_arah(arah_sasar, 0.12))
		pos = _pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua_wasd()
			return true
		if gerak >= 2.0:
			if Time.get_ticks_msec() - masa_jejak >= 1200:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		_lepas_semua_wasd()
		var berjaya: bool = false
		var sudut_asas: float = arah_sasar.angle()
		for s_dir in [sisi, -sisi]:
			for step in [0.5, 1.0, 1.57, 2.2, 2.8]:
				var arah_cuba: Vector2 = Vector2.RIGHT.rotated(sudut_asas + step * float(s_dir))
				var depan: Vector2 = pos + arah_cuba * 14.0
				if _halangan_di(depan):
					continue
				var g2: float = float(await _gerak_arah(arah_cuba, 0.18))
				pos = _pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					_lepas_semua_wasd()
					return true
				if g2 >= 2.0:
					berjaya = true
					sisi = int(s_dir)
					break
			if berjaya:
				break
		if not berjaya:
			var arah8: Array = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, -1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, 1).normalized()]
			for a8 in arah8:
				var g3: float = float(await _gerak_arah(a8, 0.2))
				pos = _pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					_lepas_semua_wasd()
					return true
				if g3 >= 2.0:
					berjaya = true
					break
		if Time.get_ticks_msec() - masa_jejak >= 1500:
			if _pemain.global_position.distance_to(jejak) < 4.0:
				sisi = -sisi
				_log("Sangkut di (%.0f, %.0f) ke %s; tukar sisi." % [pos.x, pos.y, nama])
				var arah_lepas: Vector2 = Vector2.RIGHT.rotated(sudut_asas + 1.57 * float(sisi))
				await _gerak_arah(arah_lepas, 0.35)
			jejak = _pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	_lepas_semua_wasd()
	return _pemain != null and _pemain.global_position.distance_to(sasaran) <= julat + 6.0

## ================= GRID NAV (berlapis) =================
const GRID_SIZES := [16, 8, 4]
const GRID_X0 := -60
const GRID_Y0 := -140
const GRID_X1 := 340
const GRID_Y1 := 380
## Kotak maya perimeter luar base untuk pathfinding bot di angkasa.
## Dinding sebenar base melintang x~53..235, y~132..315; kotak ini diberi
## sedikit ruang supaya bot tidak menggesel dinding. Tidak dipakai dalam base.
const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)

var _debug_grid := false
var _grid_static: Dictionary = {}  # size -> Dictionary (Vector2i -> bool)
var _grid_meteors: Array = []

func _cell_size_for_distance(d: float) -> int:
	if d > 512.0:
		return 16
	elif d > 256.0:
		return 8
	else:
		return 4

func _build_grid(size: int) -> void:
	# Grid dibina secara malas (on-demand) dalam _walkable; tiada had kotak tetap.
	if not _grid_static.has(size):
		_grid_static[size] = {}

func _grid_ready() -> void:
	# Grid dibina secara malas (on-demand); tiada had kotak tetap.
	if _debug_grid:
		_log("Grid berlapis siap (16/8/4 px, on-demand).")

func _world_to_grid(w: Vector2, size: int) -> Vector2i:
	var gx := int(floor(w.x / float(size))) * size
	var gy := int(floor(w.y / float(size))) * size
	return Vector2i(gx, gy)

func _grid_to_world(t: Vector2i, size: int) -> Vector2:
	return Vector2(t.x + size * 0.5, t.y + size * 0.5)

func _refresh_meteor_tiles() -> void:
	_grid_meteors.clear()
	for id_k in _kamus_meteorit().keys():
		var m = _kamus_meteorit()[id_k]
		if m is Node2D and is_instance_valid(m):
			_grid_meteors.append((m as Node2D).global_position)

func _tile_blocked_dynamic(t: Vector2i, size: int) -> bool:
	var c := _grid_to_world(t, size)
	for mp in _grid_meteors:
		if c.distance_to(mp) < 28.0:
			return true
	return false

func _dalam_kotak_base(c: Vector2) -> bool:
	return c.x >= KOTAK_BASE_MIN.x and c.x <= KOTAK_BASE_MAKS.x and c.y >= KOTAK_BASE_MIN.y and c.y <= KOTAK_BASE_MAKS.y

func _dalam_lubang_gate_maya(c: Vector2) -> bool:
	# Lajur gate di tepi atas kotak maya, hingga ke titik berdiri gate.
	return c.x >= 128.0 and c.x <= 156.0 and c.y <= 200.0

func _dekat_kotak_base(c: Vector2) -> bool:
	var ruang := 32.0
	return c.x >= KOTAK_BASE_MIN.x - ruang and c.x <= KOTAK_BASE_MAKS.x + ruang and c.y >= KOTAK_BASE_MIN.y - ruang and c.y <= KOTAK_BASE_MAKS.y + ruang

func _walkable(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	if not _grid_static.has(size):
		_grid_static[size] = {}
	var d: Dictionary = _grid_static[size]
	if not d.has(t):
		var c := _grid_to_world(t, size)
		var blocked := _ada_halangan_di(c, MASK_HALANGAN, 2.0)
		# Bukaan gate sentiasa boleh lalu.
		if c.x >= 128 and c.x <= 156 and c.y >= 148 and c.y <= 200:
			blocked = false
		d[t] = blocked
	if d[t]:
		return false
	if use_dynamic:
		if _tile_blocked_dynamic(t, size):
			return false
		var c2 := _grid_to_world(t, size)
		# Di angkasa, base diwakili sebagai satu kotak ringkas (kecuali lajur gate).
		if not _di_base() and _dalam_kotak_base(c2) and not _dalam_lubang_gate_maya(c2):
			return false
	return true

func _nearest_walkable(t: Vector2i, size: int, use_dynamic: bool) -> Variant:
	if _walkable(t, size, use_dynamic):
		return t
	for r in range(1, 10):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(t.x + dx * size, t.y + dy * size)
				if _walkable(nb, size, use_dynamic):
					return nb
	return null

func _heur(a: Vector2i, b: Vector2i, size: int) -> int:
	return (absi(a.x - b.x) + absi(a.y - b.y)) / size

func _astar_path(start_w: Vector2, goal_w: Vector2, size: int, use_dynamic: bool) -> Array:
	_refresh_meteor_tiles()
	var start = _nearest_walkable(_world_to_grid(start_w, size), size, use_dynamic)
	var goal = _nearest_walkable(_world_to_grid(goal_w, size), size, use_dynamic)
	if start == null or goal == null:
		return []
	var open: Array = [start]
	var came: Dictionary = {}
	var gscore: Dictionary = {start: 0}
	var fscore: Dictionary = {start: _heur(start, goal, size)}
	var closed: Dictionary = {}
	while open.size() > 0:
		var cur = open[0]
		var cur_i := 0
		for i in range(1, open.size()):
			if fscore.get(open[i], 1000000) < fscore.get(cur, 1000000):
				cur = open[i]
				cur_i = i
		if cur == goal:
			var path: Array = [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			var out: Array = []
			for t in path:
				out.append(_grid_to_world(t, size))
			return out
		open.remove_at(cur_i)
		closed[cur] = true
		# Had usaha carian supaya tidak meliar.
		if closed.size() > HAD_GRID:
			return []
		for d in [Vector2i(size, 0), Vector2i(-size, 0), Vector2i(0, size), Vector2i(0, -size)]:
			var nb: Vector2i = cur + (d as Vector2i)
			if closed.has(nb):
				continue
			if not _walkable(nb, size, use_dynamic):
				continue
			var tentative: int = int(gscore[cur]) + 1
			if tentative < int(gscore.get(nb, 1000000)):
				came[nb] = cur
				gscore[nb] = tentative
				fscore[nb] = tentative + _heur(nb, goal, size)
				if not open.has(nb):
					open.append(nb)
	return []

func _jalan_ke_simple(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	if _pemain == null:
		return false
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		if _pemain == null or not is_instance_valid(_pemain):
			return false
		if berhenti_gate and _gate != null and is_instance_valid(_gate) and bool(_gate.get("player_in_range")):
			_lepas_semua_wasd()
			return true
		if _pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua_wasd()
			return true
		var arah := sasaran - _pemain.global_position
		_tekan_wasd(_kunci_untuk_arah(arah))
		await get_tree().physics_frame
	_lepas_semua_wasd()
	return _pemain != null and _pemain.global_position.distance_to(sasaran) <= julat + 2.0

func _jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if _pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var dist := _pemain.global_position.distance_to(sasaran)
	var size := _cell_size_for_distance(dist)
	# Cuba grid saiz pilihan, kemudian saiz lebih kasar supaya tak gagal.
	var path: Array = []
	var size_guna := size
	for sz in [size, 16, 8, 4]:
		if sz < size:
			continue
		path = _astar_path(_pemain.global_position, sasaran, sz, true)
		if not path.is_empty():
			size_guna = sz
			break
	if path.is_empty():
		# Cuba juga saiz lebih halus kalau kasar gagal.
		for sz in [8, 4]:
			if sz == size_guna:
				continue
			path = _astar_path(_pemain.global_position, sasaran, sz, true)
			if not path.is_empty():
				size_guna = sz
				break
	if path.is_empty():
		if _debug_grid:
			_log("Grid tiada laluan ke %s; cuba terus." % nama)
		return await _jalan_ke(sasaran, julat, maks_saat, nama)
	if _debug_grid:
		_log("Grid %dpx %s: %d tile" % [size_guna, nama, path.size()])
	# Kurangkan langkah: jalan dekat guna setiap tile, jalan jauh guna setiap 4 tile.
	var langkah: Array = []
	var step_langkah := 1 if path.size() < 40 else maxi(1, 16 / maxi(size_guna, 1))
	# Dekat kotak maya base, jangan lompati tile supaya sudut kotak tidak dipotong.
	if step_langkah > 1 and not _di_base():
		for pt in path:
			if _dekat_kotak_base(pt):
				step_langkah = 1
				break
	var i := 0
	while i < path.size():
		langkah.append(path[i])
		i += step_langkah
	if langkah.is_empty() or langkah.back() != path.back():
		langkah.append(path.back())
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	for pt in langkah:
		if _pemain == null or not is_instance_valid(_pemain):
			return false
		if Time.get_ticks_msec() >= akhir:
			break
		if berhenti_gate and _gate != null and is_instance_valid(_gate) and bool(_gate.get("player_in_range")):
			break
		if _pemain.global_position.distance_to(sasaran) <= julat:
			break
		var sebelum := _pemain.global_position
		await _jalan_ke_simple(pt, 4.0, 2.2, berhenti_gate)
		_lepas_semua_wasd()
		await get_tree().physics_frame
		if berhenti_gate and _gate != null and is_instance_valid(_gate) and bool(_gate.get("player_in_range")):
			break
		# Jika hampir tak bergerak, cuba sekali lagi terus ke sasaran kecil.
		if _pemain != null and is_instance_valid(_pemain) and _pemain.global_position.distance_to(sebelum) < 1.0:
			await _jalan_ke_simple(pt, 4.0, 1.0, berhenti_gate)
			_lepas_semua_wasd()
	_lepas_semua_wasd()
	return _pemain != null and _pemain.global_position.distance_to(sasaran) <= julat + 6.0

## ================= END GRID =================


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

## Semak meteor boleh dicapai dengan A* (elak pilih yang tak boleh sampai).
func _boleh_capai(sasaran: Vector2) -> bool:
	if _pemain == null or not is_instance_valid(_pemain):
		return true
	if not _di_base() and _dalam_kotak_base(sasaran) and not _dalam_lubang_gate_maya(sasaran):
		return false
	var dist := _pemain.global_position.distance_to(sasaran)
	var size := _cell_size_for_distance(dist)
	var senarai_saiz: Array = [size]
	for sz in GRID_SIZES:
		if not senarai_saiz.has(sz):
			senarai_saiz.append(sz)
	for sz in senarai_saiz:
		if not _astar_path(_pemain.global_position, sasaran, int(sz), true).is_empty():
			return true
	return false

## Cari meteorit hidup dalam julat kunci (atau di mana-mana jika julat_jauh).
## Dua laluan: (1) hormat blok/gagal; (2) jika tiada calon, abaikan blok/gagal
## supaya bot tak terhenti menunggu meteor baru spawn depan gate.
func _cari_meteorit(julat_jauh: bool = false) -> String:
	if _pemain == null:
		return ""
	# Kunci sasaran: kalau masih sah dan belum tamat 15 saat, kekalkan.
	# Jika sasaran terkunci sedang diblok, kosongkan supaya pilih lain.
	if _sasaran_kunci_id != "" and _meteor_blok.has(_sasaran_kunci_id):
		if Time.get_ticks_msec() / 1000.0 < float(_meteor_blok[_sasaran_kunci_id]):
			_sasaran_kunci_id = ""
		else:
			_meteor_blok.erase(_sasaran_kunci_id)
	if _sasaran_kunci_id != "":
		var masa_kini := Time.get_ticks_msec() / 1000.0
		if masa_kini - _sasaran_kunci_hingga > 15.0:
			_log("Kunci sasaran %s tamat 15s; pilih semula" % _sasaran_kunci_id)
			_sasaran_kunci_id = ""
		else:
			var mk = _meteorit(_sasaran_kunci_id)
			if mk == null or (mk.get("hp") != null and int(mk.get("hp")) <= 0):
				_log("Kunci sasaran %s hilang/pecah; pilih semula" % _sasaran_kunci_id)
				_sasaran_kunci_id = ""
			else:
				return _sasaran_kunci_id
	var pusat := _pemain.global_position
	var gagal_id := str(_pemain.get_meta("meteorit_gagal", ""))
	var gagal_masa := float(_pemain.get_meta("meteorit_gagal_masa", 0.0))
	# Dua laluan pemilihan: hormat sekatan, kemudian abaikan sekatan.
	for abaikan_sekatan in [false, true]:
		var calon: Array = []  # setiap: {id, pos, d, reachable}
		for id_k in _kamus_meteorit().keys():
			var m = _kamus_meteorit()[id_k]
			if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
				continue
			var id_str := str(id_k)
			if not abaikan_sekatan and _meteor_blok.has(id_str):
				if Time.get_ticks_msec() / 1000.0 < float(_meteor_blok[id_str]):
					continue
				else:
					_meteor_blok.erase(id_str)
			if not abaikan_sekatan and id_str == gagal_id and Time.get_ticks_msec() / 1000.0 - gagal_masa < 8.0:
				continue
			var hp = m.get("hp")
			if hp != null and int(hp) <= 0:
				continue
			var pos: Vector2 = (m as Node2D).global_position
			# Elak meteorit dalam bilik bawah yang tersangkut (sealed room).
			if pos.y > 285.0 and pos.x > 78.0 and pos.x < 202.0:
				continue
			if not _di_base() and _dalam_kotak_base(pos) and not _dalam_lubang_gate_maya(pos):
				continue
			var d: float = pusat.distance_to(pos)
			calon.append({"id": id_str, "pos": pos, "d": d})
		if calon.is_empty():
			continue
		# Urutkan ikut jarak.
		calon.sort_custom(func(a, b): return a["d"] < b["d"])
		# Pilih yang paling dekat dan boleh dicapai; kalau tiada yang boleh
		# dicapai, ambil yang paling dekat supaya bot tetap bergerak.
		var terpilih := ""
		for c in calon:
			if _boleh_capai(c["pos"]):
				terpilih = c["id"]
				break
		if terpilih == "":
			terpilih = calon[0]["id"]
		var m2 := _meteorit(terpilih)
		if m2 != null:
			var jarak_terpilih := 0.0
			for c in calon:
				if c["id"] == terpilih:
					jarak_terpilih = c["d"]
					break
			_log("%s %s (%.0f, %.0f) jarak %.0f" % [
				"Meteorit jauh sasaran" if julat_jauh else "Meteorit sasaran",
				terpilih, m2.global_position.x, m2.global_position.y, jarak_terpilih])
			_sasaran_kunci_id = terpilih
			_sasaran_kunci_hingga = Time.get_ticks_msec() / 1000.0
			_sasaran_gagal_kali = 0
			return terpilih
	return ""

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
	# Tenaga lebih penting dari mine/craft.
	if _tenaga() <= 0.0:
		await _urus_tenaga(true)
		return
	if _tenaga() <= TENAGA_KE_CHARGER:
		await _urus_tenaga(false)
		return
	# Sahkan craft terdahulu yang sudah siap (tanpa tunggu).
	_sahkan_craft_siap()
	# Kira Steel dalam output smelter; top-up kalau kurang dari 10.
	var output := _kira_output_steel()
	var need := SASARAN_STEEL - output
	if need > 0:
		var besi := _kira_inventori(ID_BESI)
		var ais := _kira_inventori(ID_AIS)
		var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
		if boleh > 0:
			_log("Output Steel %d/%d; top-up sebelum keluar gate" % [output, SASARAN_STEEL])
			await _craft_steel_di_base()
		else:
			_log("Output Steel %d/%d; bahan tak cukup (besi=%d/%d ais=%d/%d); keluar mine" % [output, SASARAN_STEEL, besi, BESI_PER_STEEL * need, ais, AIS_PER_STEEL * need])
	else:
		_log("Output Steel %d/%d; cukup, mine macam biasa" % [output, SASARAN_STEEL])
	_log("Semak output sebelum keluar gate: Steel=%d/%d tenaga=%.0f" % [_kira_output_steel(), SASARAN_STEEL, _tenaga()])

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
	# Selepas balik base, top-up jika bahan cukup. Tiada jalan-jalan dalam base.
	_sahkan_craft_siap()
	var output2 := _kira_output_steel()
	var need2 := SASARAN_STEEL - output2
	if need2 > 0:
		var besi2 := _kira_inventori(ID_BESI)
		var ais2 := _kira_inventori(ID_AIS)
		var boleh2 := mini(int(floor(float(besi2) / float(BESI_PER_STEEL))), int(floor(float(ais2) / float(AIS_PER_STEEL))))
		if boleh2 > 0:
			_log("Balik base. Output Steel %d/%d; top-up" % [output2, SASARAN_STEEL])
			await _craft_steel_di_base()
		else:
			_log("Balik base. Output Steel %d/%d; bahan tak cukup; akan mine lagi." % [output2, SASARAN_STEEL])
func _di_base() -> bool:
	var n := _nama_state()
	return n == "BaseState" or n == "AstroBaseState"

func _tenaga() -> float:
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and v.has("tenaga"):
		return float(v["tenaga"])
	return TENAGA_PENUH

func _tenaga_maks() -> float:
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and v.has("max_energy"):
		return float(v["max_energy"])
	return TENAGA_PENUH

func _cari_stesen_cas() -> Node2D:
	if _level == null or not is_instance_valid(_level):
		return null
	var senarai := get_tree().get_nodes_in_group(NAMA_KUMPULAN_CAS)
	for n in senarai:
		if n is Node2D and is_instance_valid(n):
			return n as Node2D
	var nod := _level.find_child(NAMA_NOD_CAS, true, false)
	if nod is Node2D and is_instance_valid(nod):
		return nod as Node2D
	return null

func _tunggu_tenaga_pulih(sasaran: float, sebab: String) -> void:
	_lepas_semua_wasd()
	_log("Tenaga %.0f/%.0f: %s. Tunggu diam (tanpa WASD) sampai %.0f." % [
		_tenaga(), _tenaga_maks(), sebab, sasaran])
	while NetworkManager.socket != null and _tenaga() < sasaran:
		_lepas_semua_wasd()
		await _tunggu(0.5)
	_lepas_semua_wasd()
	_log("Tenaga pulih: %.0f/%.0f" % [_tenaga(), _tenaga_maks()])

func _cas_di_stesen(sasaran: float, sebab: String) -> void:
	if Time.get_ticks_msec() - _masa_cas_gagal < 20000:
		_log("Cas baru-baru ini gagal; tunggu %ds sebelum cuba lagi." % int((20000 - (Time.get_ticks_msec() - _masa_cas_gagal)) / 1000.0))
		await _tunggu(2.0)
		return
	var stesen := _cari_stesen_cas()
	if stesen == null:
		_log("Stesen cas tidak dijumpai (%s/%s): %s. Tunggu diam." % [NAMA_KUMPULAN_CAS, NAMA_NOD_CAS, sebab])
		await _tunggu_tenaga_pulih(sasaran, sebab)
		return
	var pos := stesen.global_position
	# Sasaran jalan: titik lapang berdekatan stesen (bukan tengah stesen, kerana stesen ialah halangan pejal).
	var sasaran_jalan := pos
	if _pemain != null:
		var jarak_bot := _pemain.global_position.distance_to(pos)
		if jarak_bot > JARAK_CAS:
			var arah := (_pemain.global_position - pos)
			if arah.length() < 0.01:
				arah = Vector2.UP
			arah = arah.normalized()
			sasaran_jalan = pos + arah * (JARAK_CAS - 4.0)
	_log("Tenaga %.0f/%.0f: %s. Pergi ke stesen cas (%.0f, %.0f) sampai %.0f." % [
		_tenaga(), _tenaga_maks(), sebab, pos.x, pos.y, sasaran])
	var gagal_jalan := 0
	if _pemain != null and _pemain.global_position.distance_to(pos) > JARAK_CAS:
		var tiba := await _jalan_ke(sasaran_jalan, 4.0, 20.0, "stesen cas")
		if not tiba:
			gagal_jalan += 1
			_log("Belum sampai stesen cas (jarak %.0f); cuba tunggu di sini (%d)." % [
				_pemain.global_position.distance_to(pos) if _pemain != null else -1.0, gagal_jalan])
	_lepas_semua_wasd()
	var gelung_tunggu := 0
	while NetworkManager.socket != null and _tenaga() < sasaran:
		# Kekal dekat stesen cas; jangan tekan WASD.
		_lepas_semua_wasd()
		if _pemain != null and stesen != null and is_instance_valid(stesen):
			var jarak := _pemain.global_position.distance_to(stesen.global_position)
			if jarak > JARAK_CAS + 6.0:
				gelung_tunggu += 1
				_log("Belum dalam radius cas (jarak %.0f); cuba jalan semula (%d)." % [jarak, gelung_tunggu])
				var tiba2 := await _jalan_ke(sasaran_jalan, 4.0, 8.0, "stesen cas")
				_lepas_semua_wasd()
				if not tiba2:
					gagal_jalan += 1
				if gagal_jalan >= 3:
					_log("Tak boleh sampai stesen cas selepas %d cubaan; berhenti tunggu/teruskan kitaran." % gagal_jalan)
					_masa_cas_gagal = Time.get_ticks_msec()
					break
		await _tunggu(0.5)
	_lepas_semua_wasd()
	_log("Status cas: tenaga %.0f/%.0f (sasaran %.0f)." % [_tenaga(), _tenaga_maks(), sasaran])

func _urus_tenaga(selepas_kosong: bool = false) -> bool:
	# Pulangkan true jika tenaga sudah cukup untuk kerja.
	var e := _tenaga()
	if e <= 0.0 or selepas_kosong:
		# Tenaga kosong: jangan tekan WASD sampai tenaga naik ke 30.
		await _tunggu_tenaga_pulih(TENAGA_PULIH_MIN, "tenaga kosong")
		# Selepas 30 boleh bergerak balik ke stesen cas.
		if _di_base():
			await _cas_di_stesen(TENAGA_PENUH, "sudah 30; cas sampai penuh")
		else:
			_log("Tenaga pulih ke 30 di luar base; balik ke base untuk cas.")
		return true
	if e <= TENAGA_KE_CHARGER:
		# Tenaga <= 50: balik base jika perlu, jalan ke stesen cas, tunggu sampai 100.
		if _di_base():
			await _cas_di_stesen(TENAGA_PENUH, "tenaga <= 50; perlu cas sampai 100")
		else:
			_log("Tenaga <= 50 di luar base; perlu balik ke base untuk cas.")
		return true
	return true

func _pusingan_angkasa() -> void:
	# Tenaga lebih penting: kalau rendah/kosong, balik base untuk rehat.
	if _tenaga() <= 0.0:
		await _urus_tenaga(true)
	# Bot berada di angkasa tetapi belum dalam lawatan (contoh selepas mula
	# semula atau gate gagal): balik ke base dulu melalui gate.
	if _tenaga() <= TENAGA_KE_CHARGER:
		_log("Tenaga <= 50 di angkasa; balik ke base untuk rehat/charge.")
		await _pergi_dan_guna_gate(false)
		return
	await _pergi_dan_guna_gate(false)
	if _di_base():
		return
	await _mine_di_angkasa()
	await _pergi_dan_guna_gate(false)

## Lombong beberapa meteorit dalam satu lawatan (tanpa had masa).
func _mine_di_angkasa() -> void:
	var dikira := 0
	var sasaran := MET_MINE_PERLAWATAN
	_log("Mula mine di angkasa: sasaran %d meteorit (tanpa had masa)" % sasaran)
	_sasaran_kunci_id = ""
	_sasaran_gagal_kali = 0
	_meteor_blok.clear()
	var titik_ronda := [KUNCI_AWAL, Vector2(80.0, -20.0), Vector2(220.0, 40.0), Vector2(144.0, 90.0), KUNCI_AWAL]
	var ronda_i := 0
	while dikira < sasaran:
		# Tenaga lebih penting dari mine.
		if _tenaga() <= 0.0:
			_log("Tenaga kosong semasa mine; berhenti gerak.")
			await _urus_tenaga(true)
			break
		if _tenaga() <= TENAGA_KE_CHARGER:
			_log("Tenaga <= 50 semasa mine; balik base untuk rehat/charge.")
			break
		# Henti awal hanya jika top-up masih diperlukan (output < 10) dan bahan sudah cukup.
		var output2m := _kira_output_steel() + _steel_diminta
		var need2m := maxi(0, SASARAN_STEEL - output2m)
		if need2m > 0:
			var besi2m := _kira_inventori(ID_BESI)
			var ais2m := _kira_inventori(ID_AIS)
			var boleh2m := mini(int(floor(float(besi2m) / float(BESI_PER_STEEL))), int(floor(float(ais2m) / float(AIS_PER_STEEL))))
			if boleh2m >= need2m:
				_log("Cukup bahan %d Steel (besi=%d ais=%d, output %d/%d); balik ke base untuk top-up" % [need2m, besi2m, ais2m, output2m, SASARAN_STEEL])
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
				await _jalan_grid(sas_ronda, 18.0, 4.0, "ronda meteorit")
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
	var titik_mine := met.global_position
	var tiba := await _jalan_grid(titik_mine, JARAK_SENTUH, 14.0, "meteorit %s" % id_met)
	if not tiba:
		met = _meteorit(id_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			_log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % id_met)
			_sasaran_kunci_id = ""
			return false
		if _pemain != null and is_instance_valid(_pemain):
			_log("Belum sampai meteorit %s (jarak %.0f); cuba lagi" % [
				id_met, _pemain.global_position.distance_to(met.global_position)])
			_pemain.set_meta("meteorit_gagal", id_met)
			_pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
		_sasaran_gagal_kali += 1
		if _sasaran_gagal_kali >= 2:
			_log("Laluan ke %s gagal %d kali; tukar sasaran sekali" % [id_met, _sasaran_gagal_kali])
			_meteor_blok[id_met] = Time.get_ticks_msec() / 1000.0 + 30.0
			_sasaran_kunci_id = ""
		return false
	_lepas_semua_wasd()
	met = _meteorit(id_met)
	if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
		_log("Meteorit %s pecah semasa ketibaan; terus cari meteorit seterusnya" % id_met)
		_sasaran_kunci_id = ""
		return true
	if _pemain == null or not is_instance_valid(_pemain):
		_sasaran_kunci_id = ""
		return false
	_log("Tiba dekat meteorit %s (%.0f, %.0f) pemain=(%.0f, %.0f); klik untuk melombong" % [
		id_met, met.global_position.x, met.global_position.y,
		_pemain.global_position.x, _pemain.global_position.y])
	await _klik_dunia(met.global_position)
	var akhir := Time.get_ticks_msec() + int(TEMPOH_MINE * 1000.0)
	var klik_seterusnya := Time.get_ticks_msec() + int(SELA_KLIK_MINE * 1000.0)
	while Time.get_ticks_msec() < akhir:
		met = _meteorit(id_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			_log("Meteorit %s pecah; terus cari meteorit seterusnya" % id_met)
			_lepas_semua_wasd()
			_sasaran_kunci_id = ""
			return true
		if _pemain == null or not is_instance_valid(_pemain):
			_lepas_semua_wasd()
			_sasaran_kunci_id = ""
			return false
		# Kekal dalam jalur sentuh: geser dengan WASD bila meteorit hanyut.
		var ke: Vector2 = met.global_position - _pemain.global_position
		if ke.length() > JARAK_SENTUH:
			_tekan_wasd(_kunci_untuk_arah(ke))
		else:
			# Terus bergerak kecil (jangan berdiri diam) sambil tunggu kadar klik mine.
			_tekan_wasd(_kunci_untuk_arah(ke if ke.length() > 0.01 else Vector2.RIGHT))
		if Time.get_ticks_msec() >= klik_seterusnya:
			klik_seterusnya += int(SELA_KLIK_MINE * 1000.0)
			if met != null and is_instance_valid(met) and not met.is_queued_for_deletion():
				await _klik_dunia(met.global_position)
		await get_tree().physics_frame
	_lepas_semua_wasd()
	_log("Mine tamat tanpa pecah; teruskan")
	_sasaran_kunci_id = ""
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

## Waypoint tetap untuk masuk/keluar base melalui gate.
## Bot mesti ikut urutan waypoint (WASD sahaja), bukan wall-follow buta.
func _waypoint_gate(ke_angkasa: bool) -> Array:
	# ke_angkasa=true: bot dalam base (y > 186) -> berdiri bawah gate lalu klik.
	# ke_angkasa=false: bot di angkasa (y <= 186) -> berdiri atas gate lalu klik.
	if ke_angkasa:
		var pos := _pemain.global_position if _pemain != null else Vector2(141, 220)
		var laluan: Array = []
		# Jika tersasar sangat (atas gate / sisi), turun ke koridor bawah dulu.
		if pos.y < 190.0:
			# Di atas paras pintu: elak badan pintu (x 131..151, y 172..184).
			var sisi_x := 120.0 if pos.x <= 141.0 else 162.0
			laluan.append(Vector2(sisi_x, pos.y))
			laluan.append(Vector2(sisi_x, 210.0))
		# Tarik ke koridor tengah base dulu supaya tidak sangkut di dinding sisi.
		if pos.x > 160.0:
			laluan.append(Vector2(160.0, maxf(pos.y, 215.0)))
			laluan.append(Vector2(141.0, 225.0))
		elif pos.x < 122.0:
			laluan.append(Vector2(122.0, maxf(pos.y, 215.0)))
			laluan.append(Vector2(141.0, 225.0))
		else:
			laluan.append(Vector2(141.0, 225.0))
		# Laluan masuk gate: bawah bukaan -> titik berdiri (y>186, dalam Area2D).
		laluan.append(Vector2(141.0, 206.0))
		laluan.append(Vector2(141.0, 197.0))
		return laluan
	# Masuk ke base dari angkasa: bot mesti berada di sisi atas (y <= 186) dalam Area2D.
	var pos2 := _pemain.global_position if _pemain != null else Vector2(141, 120)
	var laluan2: Array = []
	# Dinding kanan/kiri menutup x~80..200 dari y~133..314. Dinding bawah
	# menutup y~270..290 pada x~53..235. Jika bot di bawah/sisi, kena keluar
	# ke sisi luar dulu, naik melepasi dinding, baru lintas ke lajur gate.
	var di_poket_kanan := pos2.x > 195.0 and pos2.y > 170.0
	var di_poket_kiri := pos2.x < 85.0 and pos2.y > 170.0
	var di_bawah_dinding := pos2.y > 290.0 and pos2.x > 55.0 and pos2.x < 235.0
	var di_sealed := pos2.y > 285.0 and pos2.x > 78.0 and pos2.x < 202.0
	if di_sealed or di_bawah_dinding or di_poket_kanan or di_poket_kiri or pos2.y > 186.0:
		var x_sisi := 245.0 if (di_poket_kanan or pos2.x >= 141.0) else 35.0
		if di_poket_kiri:
			x_sisi = 35.0
		# Jika terperangkap dalam bilik bawah (sealed), turun dulu ke bawah
		# dinding sisi, baru lintas ke sisi luar.
		if di_sealed:
			laluan2.append(Vector2(pos2.x, 345.0))
			laluan2.append(Vector2(x_sisi, 345.0))
		elif di_bawah_dinding:
			# Di bawah dinding bawah tetapi luar sisi: pergi ke sisi luar pada y semasa.
			laluan2.append(Vector2(x_sisi, clampf(pos2.y, 295.0, 360.0)))
		# Jika bot sudah dalam koridor sisi, gerak mendatar dulu pada y semasa ke
		# x_sisi sebelum naik (elak laluan pepenjuru yang kena dinding).
		if not di_sealed and not di_bawah_dinding and (pos2.x > 200.0 or pos2.x < 80.0):
			laluan2.append(Vector2(x_sisi, pos2.y))
		# Naik melepasi semua dinding pada x selamat (di luar dinding kiri/kanan).
		laluan2.append(Vector2(x_sisi, 120.0))
		# Lintas ke lajur gate di atas dinding.
		laluan2.append(Vector2(141.0, 120.0))
	elif absf(pos2.x - 141.0) > 28.0:
		# Jauh di sisi atas: jajar ke lajur gate pada y selamat.
		var y_selamat := minf(pos2.y, 140.0)
		laluan2.append(Vector2(pos2.x, y_selamat))
		laluan2.append(Vector2(141.0, y_selamat))
	# Laluan masuk dari atas: titik luar -> tengah bukaan -> titik berdiri (y<=186).
	laluan2.append(Vector2(141.0, 145.0))
	laluan2.append(Vector2(141.0, 158.0))
	laluan2.append(Vector2(141.0, 160.0))
	return laluan2

## Gerak WASD ke satu waypoint. Bila tersekat dinding, cuba slide sisi
## (kiri/kanan relatif arah sasaran) atau undur sedikit, kemudian sambung.
## Tiada teleport, tiada A*.
func _jalan_ke_waypoint(sasaran: Vector2, julat: float = 5.0, maks_saat: float = 6.0, label: String = "") -> bool:
	if _pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = _pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < akhir:
		if _pemain == null or not is_instance_valid(_pemain):
			return false
		var pos: Vector2 = _pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await _gerak_arah(arah_sasar, 0.12))
		pos = _pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua_wasd()
			return true
		if gerak >= 1.5:
			if Time.get_ticks_msec() - masa_jejak >= 900:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		# Tersekat: cuba slide sisi secara bergilir, bukan pusing rawak.
		_lepas_semua_wasd()
		var berjaya := false
		for s_dir in [sisi, -sisi]:
			var sisi_arah := Vector2(-arah_sasar.y, arah_sasar.x) * float(s_dir)
			for langkah in [sisi_arah, sisi_arah + arah_sasar * 0.4, arah_sasar.rotated(0.8 * float(s_dir)), arah_sasar.rotated(-0.8 * float(s_dir))]:
				if langkah.length() < 0.01:
					continue
				var calon: Vector2 = (langkah as Vector2).normalized()
				if _halangan_di(pos + calon * 12.0):
					continue
				var g2: float = float(await _gerak_arah(calon, 0.18))
				pos = _pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					_lepas_semua_wasd()
					return true
				if g2 >= 1.5:
					berjaya = true
					sisi = int(s_dir)
					break
			if berjaya:
				break
		if not berjaya:
			# Undur sedikit dari halangan, kemudian cuba lagi ke sasaran.
			var undur := -arah_sasar
			await _gerak_arah(undur, 0.12)
		if Time.get_ticks_msec() - masa_jejak >= 1200:
			if _pemain.global_position.distance_to(jejak) < 4.0:
				sisi = -sisi
				_log("Sangkut ke waypoint %s di (%.0f, %.0f); tukar sisi." % [nama, pos.x, pos.y])
			jejak = _pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	_lepas_semua_wasd()
	return _pemain != null and _pemain.global_position.distance_to(sasaran) <= julat + 4.0

## Jalan WASD ke titik gate yang betul dan klik pintu. doorway_actual.gd yang
## mengesan klik, menukar state dan memainkan kesan teleport.
func _pergi_dan_guna_gate(ke_angkasa: bool) -> void:
	if _gate == null or not is_instance_valid(_gate):
		_cari_gate()
	if _gate == null or _pemain == null:
		return
	# Jika mahu masuk base tetapi bot sebenarnya dalam base (y>195), keluar ke
	# angkasa dulu (teleport ke sisi atas) supaya boleh klik gate dari sisi
	# angkasa dan masuk base semula. Elak sangkut di belakang dinding.
	if not ke_angkasa and _di_base():
		_log("Bot dalam base; keluar ke angkasa dulu sebelum masuk semula.")
		await _pergi_dan_guna_gate(true)
		if _di_base():
			return
		if _gate == null or not is_instance_valid(_gate):
			_cari_gate()
		if _gate == null or _pemain == null:
			return
	var label := "keluar ke angkasa" if ke_angkasa else "masuk ke base"
	var sasaran_gate: Vector2 = Vector2(141.0, 196.0) if ke_angkasa else Vector2(141.0, 160.0)
	_log("Gate %s: grid ke (%.0f, %.0f)" % [label, sasaran_gate.x, sasaran_gate.y])
	var akhir_total := Time.get_ticks_msec() + 25000
	var sasaran_senarai: Array = [sasaran_gate]
	if ke_angkasa:
		sasaran_senarai += CALON_GATE_BASE
	else:
		sasaran_senarai += CALON_GATE_ANGKASA
	var percubaan := 0
	for ct in sasaran_senarai:
		if _gate == null or not is_instance_valid(_gate) or _pemain == null:
			return
		if bool(_gate.get("player_in_range")):
			break
		if Time.get_ticks_msec() >= akhir_total:
			_log("Gate %s: masa habis, berhenti cuba." % label)
			break
		percubaan += 1
		var jarak_gate := _pemain.global_position.distance_to(ct)
		var julat_masa := 12.0 if jarak_gate < 120.0 else 20.0
		_log("Gate %s: cuba #%d ke (%.0f,%.0f) dari (%.0f,%.0f) jarak=%.0f" % [label, percubaan, ct.x, ct.y, _pemain.global_position.x, _pemain.global_position.y, jarak_gate])
		await _jalan_grid(ct, 4.0, julat_masa, "gate %s" % label, true)
		_lepas_semua_wasd()
		await get_tree().physics_frame
		await get_tree().physics_frame
		_log("Gate %s: selepas cuba #%d pos=(%.0f,%.0f) in_range=%s" % [label, percubaan, _pemain.global_position.x, _pemain.global_position.y, str(_gate.get("player_in_range"))])
		# Jika masih jauh, cuba jatuhkan ke titik antara supaya tak tersekat.
		if not bool(_gate.get("player_in_range")) and _pemain != null and _pemain.global_position.distance_to(ct) > 30.0:
			var tengah := _pemain.global_position.lerp(ct, 0.5)
			_log("Gate %s: cuba titik tengah (%.0f,%.0f)" % [label, tengah.x, tengah.y])
			await _jalan_grid(tengah, 6.0, 8.0, "gate tengah %s" % label, true)
			_lepas_semua_wasd()
			await get_tree().physics_frame
	if not bool(_gate.get("player_in_range")):
		_log("Gagal capai Area2D gate (%s) di (%.0f, %.0f) state=%s in_range=%s" % [
			label, _pemain.global_position.x, _pemain.global_position.y, _nama_state(), str(_gate.get("player_in_range"))])
		_log("Gate %s: akan cuba semula kitaran seterusnya (tiada teleport)." % label)
		return
	await get_tree().physics_frame
	var pos_sebelum: Vector2 = _pemain.global_position
	var pusat_klik: Vector2 = _gate.global_position + Vector2(0.0, -8.0)
	var akhir: int = Time.get_ticks_msec() + 6000
	var berjaya := false
	while Time.get_ticks_msec() < akhir:
		await _klik_dunia(pusat_klik)
		await _tunggu(0.15)
		if _pemain.global_position.distance_to(pos_sebelum) > 40.0:
			berjaya = true
			break
		await get_tree().physics_frame
	if berjaya:
		var label_teleport := "keluar ke angkasa" if pos_sebelum.y > _gate.global_position.y else "masuk ke base"
		_log("GATE digunakan (%s): (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			label_teleport, pos_sebelum.x, pos_sebelum.y, _pemain.global_position.x,
			_pemain.global_position.y, _nama_state()])
	else:
		_log("Klik gate tiada kesan (%s); posisi masih (%.0f, %.0f) state=%s in_range=%s" % [
			label, _pemain.global_position.x, _pemain.global_position.y,
			_nama_state(), str(_gate.get("player_in_range"))])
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
	# Bot TIDAK ambil output; output kekal dalam kotak output untuk pemain.
	if _steel_diminta <= 0:
		return
	if _smelter_sedang():
		_log("Smelter masih craft; semak lagi nanti (diminta=%d)" % _steel_diminta)
		return
	_log("Craft Steel siap masuk output: +%d (output kini %d/%d). Output dibiarkan untuk pemain." % [_steel_diminta, _kira_output_steel(), SASARAN_STEEL])
	_steel_diminta = 0

func _craft_steel_di_base() -> void:
	# Top-up output smelter supaya ada 10 Steel. Bot tak ambil output.
	_sahkan_craft_siap()
	if not is_instance_valid(_smelter):
		_cari_smelter()
	if _smelter == null:
		_log("Smelter tidak dijumpai; langkau craft")
		return
	if _smelter_sedang():
		_log("Smelter sedang craft; jangan tunggu, teruskan kitaran (semak semula bila balik base)")
		return
	var output := _kira_output_steel()
	var perlu := SASARAN_STEEL - output
	if perlu <= 0:
		_log("Output Steel sudah cukup (%d/%d); tak perlu craft." % [output, SASARAN_STEEL])
		return
	var besi := _kira_inventori(ID_BESI)
	var ais := _kira_inventori(ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
	var minta := mini(perlu, boleh)
	if minta <= 0:
		_log("Bahan tak cukup untuk top-up Steel (output=%d/%d besi=%d/%d ais=%d/%d)" % [output, SASARAN_STEEL, besi, BESI_PER_STEEL * perlu, ais, AIS_PER_STEEL * perlu])
		return
	_log("Top-up Steel: output=%d/%d, craft %d (besi=%d ais=%d)" % [output, SASARAN_STEEL, minta, besi, ais])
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
	await get_tree().physics_frame
