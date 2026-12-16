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

## Semak koridor lurus dari `dari` ke `ke` mempunyai ruang lapang (ada clearance).
## Guna sampel bentuk bulatan sepanjang garis supaya tidak menyusur/terpotong dinding.
func _garis_lapang(dari: Vector2, ke: Vector2, radius: float = -1.0) -> bool:
	var ruang := _ruang_fizik()
	if ruang == null:
		return false
	var r := JEJARI_LALUAN if radius < 0.0 else radius
	var delta := ke - dari
	var jarak := delta.length()
	if jarak < 0.5:
		return not _ada_halangan_di(ke, MASK_GRID, r)
	var n := delta / jarak
	# Raycast pusat dengan margin jejari.
	var query := PhysicsRayQueryParameters2D.create(dari + n * 2.0, ke, MASK_GRID)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if _pemain is CollisionObject2D:
		query.exclude = [(_pemain as CollisionObject2D).get_rid()]
	if not ruang.intersect_ray(query).is_empty():
		return false
	# Sampel bentuk bulatan di beberapa titik sepanjang koridor.
	var langkah := maxf(8.0, SEL_GRID * 0.5)
	var t := 0.0
	while t <= jarak:
		if _ada_halangan_di(dari + n * t, MASK_GRID, r):
			return false
		t += langkah
	return not _ada_halangan_di(ke, MASK_GRID, r)

## Pilih kunci WASD untuk arah ke `sasaran` (ikut arah lapan, tanpa raycast pendek).
func _pilih_gerak(sasaran: Vector2, _bebas: bool = false) -> Dictionary:
	var pos: Vector2 = _pemain.global_position
	var ke: Vector2 = sasaran - pos
	var jarak := ke.length()
	if jarak < 0.01:
		return {"kunci": [], "arah": Vector2.ZERO, "elak": "tiba"}
	var arah := ke / jarak
	var kunci := _kunci_arah_lapan(arah)
	return {"kunci": kunci, "arah": _arah_kunci(kunci), "elak": ""}

## Kunci grid dari posisi dunia (20px).
func _kunci_grid(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / SEL_GRID)), int(floor(pos.y / SEL_GRID)))

func _pusat_grid(k: Vector2i) -> Vector2:
	return Vector2((float(k.x) + 0.5) * SEL_GRID, (float(k.y) + 0.5) * SEL_GRID)

## Sel grid boleh dilalui jika ada ruang selamat dari dinding (clearance yang diberi).
## Clearance kecil = fallback untuk laluan sempit (gate); laluan biasa guna JEJARI_LALUAN.
func _sel_lapang(k: Vector2i, clearance: float = JEJARI_LALUAN) -> bool:
	if k.x < -120 or k.x > 120 or k.y < -120 or k.y > 120:
		return false
	if _laluan_raycast.has(k):
		return bool(_laluan_raycast[k])
	var p := _pusat_grid(k)
	var skala := clearance / JEJARI_LALUAN
	if skala < 0.1:
		skala = 0.1
	var separuh := SEL_GRID * 0.5 * skala
	var lapang := not _ada_halangan_di(p, MASK_GRID, clearance)
	if lapang:
		# Semak tepi dan bucu dengan margin supaya laluan tidak menyusur dinding.
		var offsets := [
			Vector2(separuh, 0.0), Vector2(-separuh, 0.0), Vector2(0.0, separuh), Vector2(0.0, -separuh),
			Vector2(separuh, separuh), Vector2(-separuh, separuh), Vector2(separuh, -separuh), Vector2(-separuh, -separuh),
			Vector2(separuh * 0.5, 0.0), Vector2(-separuh * 0.5, 0.0), Vector2(0.0, separuh * 0.5), Vector2(0.0, -separuh * 0.5),
		]
		for d in offsets:
			if _ada_halangan_di(p + (d as Vector2), MASK_GRID, clearance):
				lapang = false
				break
	_laluan_raycast[k] = lapang
	return lapang

## Cari laluan sel dari `mula` ke `tujuan` guna A* 8 arah. Pulangkan Array
## Vector2 (pusat sel) tanpa sel mula, atau [] jika tiada laluan.
func _cari_laluan_grid(mula: Vector2, tujuan: Vector2, clearance: float = JEJARI_LALUAN) -> Array:
	if _pemain == null or _ruang_fizik() == null:
		return []
	# Kosongkan cache supaya semakan guna keadaan semasa.
	_laluan_raycast.clear()
	var k_mula_asal := _kunci_grid(mula)
	var k_mula := k_mula_asal
	var k_tujuan := _kunci_grid(tujuan)
	if k_mula == k_tujuan:
		return []
	# Jika sel mula tak lapang (bot dekat dinding/meteorit), cari sel lapang
	# terdekat (radius sehingga 8 sel) supaya A* boleh mula.
	var mula_digeser := false
	if not _sel_lapang(k_mula, clearance):
		var jumpa_mula := false
		for radius in range(1, 9):
			for dx in range(-radius, radius + 1):
				for dy in range(-radius, radius + 1):
					if maxi(absi(dx), absi(dy)) != radius:
						continue
					var calon_m := k_mula + Vector2i(dx, dy)
					if _sel_lapang(calon_m, clearance):
						k_mula = calon_m
						jumpa_mula = true
						mula_digeser = true
						break
				if jumpa_mula:
					break
			if jumpa_mula:
				break
		if not jumpa_mula:
			return []
	# Jika sel tujuan dipenuhi halangan pejal, cari sel lapang berdekatan.
	if not _sel_lapang(k_tujuan, clearance):
		var jumpa := false
		for radius in range(1, 9):
			for dx in range(-radius, radius + 1):
				for dy in range(-radius, radius + 1):
					if maxi(absi(dx), absi(dy)) != radius:
						continue
					var calon := k_tujuan + Vector2i(dx, dy)
					if _sel_lapang(calon, clearance):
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
			if mula_digeser:
				laluan.push_front(_pusat_grid(k_mula))
			return laluan
		terbuka.remove_at(i_terbaik)
		for j in jiran:
			var seterusnya: Vector2i = semasa + j
			if not _sel_lapang(seterusnya, clearance):
				continue
			# Pepenjuru hanya sah jika kedua-dua sel bersebelahan ortogon lapang.
			if j.x != 0 and j.y != 0:
				if not _sel_lapang(semasa + Vector2i(j.x, 0), clearance) or not _sel_lapang(semasa + Vector2i(0, j.y), clearance):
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

## Semak sama ada titik sasaran ada halangan pejal.
func _titik_terhalang(p: Vector2) -> bool:
	return _ada_halangan_di(p, MASK_GRID)

func _heuristic_grid(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.4142 * float(mini(dx, dy))

## Posisi mula A*: jika kapsul bot bersentuhan halangan pejal, guna titik lapang terdekat.
func _posisi_mula_ast(pos: Vector2) -> Vector2:
	if not _ada_halangan_di(pos, MASK_GRID):
		return pos
	for radius in [8.0, 16.0, 28.0, 44.0, 64.0]:
		for i in 16:
			var calon: Vector2 = pos + Vector2.RIGHT.rotated(TAU * float(i) / 16.0) * float(radius)
			if not _ada_halangan_di(calon, MASK_GRID):
				return calon
	return pos

## Cari titik lapang berhampiran untuk keluar dari keadaan tersangkut.
## Titik dipilih jauh dari dinding (skor jarak bebas), bukan menyusur dinding.
func _pos_lapang_keluar(pos: Vector2, sasaran: Vector2) -> Vector2:
	var terbaik := Vector2.ZERO
	var skor_terbaik := -INF
	var arah_ke := (sasaran - pos)
	if arah_ke.length() < 0.01:
		arah_ke = Vector2.RIGHT
	arah_ke = arah_ke.normalized()
	for radius in [28.0, 44.0, 64.0, 88.0]:
		for i in 16:
			var arah := Vector2.RIGHT.rotated(TAU * float(i) / 16.0)
			var calon: Vector2 = pos + arah * float(radius)
			if _ada_halangan_di(calon, MASK_GRID):
				continue
			if not _garis_lapang(pos, calon):
				continue
			# Skor: jauh dari halangan + hala ke sasaran.
			var ruang_bebas := 0.0
			for d in [18.0, 30.0, 44.0]:
				if not _ada_halangan_di(calon + arah * d, MASK_GRID):
					ruang_bebas += d
			var skor := ruang_bebas + 30.0 * arah.dot(arah_ke)
			if skor > skor_terbaik:
				skor_terbaik = skor
				terbaik = calon
	return terbaik

## Pilih indeks waypoint paling jauh dalam laluan yang boleh dituju terus (look-ahead).
func _indeks_look_ahead(pos: Vector2, laluan: Array, mula_idx: int, radius: float = -1.0) -> int:
	var terbaik := mula_idx
	var had := mini(laluan.size() - 1, mula_idx + 10)
	for i in range(had, mula_idx - 1, -1):
		if _garis_lapang(pos, laluan[i] as Vector2, radius):
			return i
	return terbaik

# ==========================================================
# PERGERAKAN DENGAN WASD + NAVIGASI A* (CLEARANCE)
# ==========================================================
## Jalan dengan WASD ke titik sasaran. Laluan penuh dirancang dengan A* grid
## (clearance JEJARI_LALUAN) supaya bot jauh dari dinding. Bot ikut waypoint
## dengan look-ahead (garis lurus lapang) untuk gerak lebih lurus dan licin.
## Jika tersangkut, bot keluar ke titik lapang jauh dari dinding lalu rancang semula.
func _jalan_ke(sasaran: Vector2, julat: float = JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if _pemain == null:
		return false
	var nama := label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var tiba := false
	# Titik gate (pintu pejal) berada tepat pada halangan: bot hanya perlu
	# berdiri dalam kalengan (jarak <= julat). Sasaran lain boleh dicapai terus.
	var benarkan_terhalang := sasaran.distance_to(GATE_POS) < 80.0
	var laluan: Array = []
	var jejak_pos: Vector2 = _pemain.global_position
	var masa_jejak := Time.get_ticks_msec()
	var gelung_tersangkut := 0

	var clearance_aktif := JEJARI_LALUAN
	var _mula_laluan := func() -> bool:
		# Cuba clearance penuh dulu, lepas tu kecil (fallback laluan sempit
		# seperti gate) bila tiada laluan langsung. Tidak menyusur dinding.
		for c in [JEJARI_LALUAN, 12.0, 8.0]:
			laluan = _cari_laluan_grid(_posisi_mula_ast(_pemain.global_position), sasaran, c)
			if not laluan.is_empty():
				clearance_aktif = c
				return true
		return false

	# Rancang laluan penuh awal.
	if not _mula_laluan.call():
		# Tiada laluan grid: cuba terus jika koridor lapang.
		if _garis_lapang(_pemain.global_position, sasaran):
			laluan = [sasaran]
		else:
			# Cuba keluar ke ruang lapang lalu rancang semula.
			var keluar0 := _pos_lapang_keluar(_pemain.global_position, sasaran)
			if keluar0 != Vector2.ZERO:
				laluan = [keluar0]
			else:
				_log("A*: tiada laluan ke %s dari (%.0f, %.0f)" % [nama, _pemain.global_position.x, _pemain.global_position.y])

	while Time.get_ticks_msec() < akhir:
		# Tenaga kosong: berhenti gerak (jangan tekan WASD).
		if _tenaga() <= 0.0:
			_lepas_semua_wasd()
			_log("Tenaga kosong semasa jalan; berhenti.")
			await _urus_tenaga(true)
			return false
		var pos: Vector2 = _pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			tiba = true
			break
		if benarkan_terhalang and _titik_terhalang(sasaran) and pos.distance_to(sasaran) <= julat + 8.0:
			tiba = true
			break

		# Jika tiada laluan, cuba rancang semula.
		if laluan.is_empty():
			_mula_laluan.call()
			if laluan.is_empty():
				# Cuba keluar ke ruang lapang lalu rancang semula.
				var keluar := _pos_lapang_keluar(pos, sasaran)
				if keluar == Vector2.ZERO:
					keluar = _pos_lapang_keluar(pos, GATE_POS)
				if keluar == Vector2.ZERO:
					_lepas_semua_wasd()
					if Time.get_ticks_msec() - masa_jejak >= 1200 and _pemain.global_position.distance_to(jejak_pos) < 6.0:
						gelung_tersangkut += 1
						_log("Tersangkut (tiada laluan) di (%.0f, %.0f) ke %s; cuba %d" % [pos.x, pos.y, nama, gelung_tersangkut])
						jejak_pos = _pemain.global_position
						masa_jejak = Time.get_ticks_msec()
						# Fallback pasti: cuba beberapa arah WASD sampai posisi berubah.
						var asal_fb: Vector2 = pos
						var arah_cuba: Array = [
							Vector2(-1, 0), Vector2(-1, 1), Vector2(-1, -1),
							Vector2(0, 1), Vector2(0, -1), Vector2(1, 0),
							Vector2(-1, 0.5), Vector2(-1, -0.5),
						]
						# Utamakan arah ke titik selamat.
						var titik_selamat := GATE_POS if _di_base() else Vector2(141.0, 120.0)
						# Jika tersangkut di sisi kanan dinding base (bumbung/bucu), pergi bawah dulu lalu masuk ke tengah.
						if not _di_base() and pos.x > 205.0 and pos.y < 175.0:
							titik_selamat = Vector2(170.0, 300.0)
						elif not _di_base() and pos.x > 205.0 and pos.y >= 175.0:
							titik_selamat = Vector2(141.0, 250.0)
						elif not _di_base() and pos.x < 75.0 and pos.y < 175.0:
							titik_selamat = Vector2(110.0, 300.0)
						if pos.distance_to(titik_selamat) < 20.0:
							titik_selamat = Vector2(141.0, 100.0)
						var arah_ke_selamat := (titik_selamat - pos)
						if arah_ke_selamat.length() > 0.01:
							arah_cuba.push_front(arah_ke_selamat.normalized())
						var bergerak := false
						# Jika di sisi kanan dinding base (bumbung/bucu), pusing bawah dinding dengan arah tetap.
						if not _di_base() and pos.x > 200.0 and pos.y > 120.0 and pos.y < 330.0:
							_log("Escape zon kanan dinding: cuba pusing bawah (pos %.0f, %.0f)" % [pos.x, pos.y])
							# Turun terus (arah tetap) sampai bawah zon dinding.
							var akhir_turun := Time.get_ticks_msec() + 5000
							while Time.get_ticks_msec() < akhir_turun:
								_tekan_wasd(["down"])
								await get_tree().physics_frame
								pos = _pemain.global_position
								if pos.y > 335.0:
									break
							_lepas_semua_wasd()
							_log("Escape turun: pos=(%.0f, %.0f)" % [pos.x, pos.y])
							# Lepas bawah dinding, jalan kiri ke tengah.
							var akhir_kiri := Time.get_ticks_msec() + 5000
							while Time.get_ticks_msec() < akhir_kiri:
								_tekan_wasd(["left"])
								await get_tree().physics_frame
								pos = _pemain.global_position
								if pos.x < 160.0:
									bergerak = true
									break
							_lepas_semua_wasd()
							_log("Escape kiri: pos=(%.0f, %.0f) bergerak=%s" % [pos.x, pos.y, str(pos.x < 185.0 or pos.y < 115.0 or pos.y > 335.0)])
							# Jika masih tak boleh turun, cuba naik.
							if not (pos.x < 185.0 or pos.y < 115.0 or pos.y > 335.0):
								var akhir_naik := Time.get_ticks_msec() + 5000
								while Time.get_ticks_msec() < akhir_naik:
									_tekan_wasd(["up"])
									await get_tree().physics_frame
									pos = _pemain.global_position
									if pos.y < 115.0:
										bergerak = true
										break
								_lepas_semua_wasd()
								_log("Escape naik: pos=(%.0f, %.0f)" % [pos.x, pos.y])
							jejak_pos = pos
							masa_jejak = Time.get_ticks_msec()
							bergerak = pos.distance_to(asal_fb) > 6.0
							# Jika WASD tidak boleh gerakkan bot sama sekali (terperangkap collision),
							# pindah ke titik selamat supaya bot boleh sambung kitaran.
							if not bergerak and pos.distance_to(asal_fb) < 3.0:
								var selamat := Vector2(141.0, 120.0) if not _di_base() else Vector2(144.0, 210.0)
								_log("Tersekat dalam collision di (%.0f, %.0f); reset posisi bot ke (%.0f, %.0f) untuk sambung." % [pos.x, pos.y, selamat.x, selamat.y])
								_pemain.global_position = selamat
								if _pemain is CharacterBody2D:
									(_pemain as CharacterBody2D).velocity = Vector2.ZERO
								pos = _pemain.global_position
								jejak_pos = pos
								masa_jejak = Time.get_ticks_msec()
								bergerak = true
						if not bergerak:
							for arah_fb in arah_cuba:
								var akhir_fallback := Time.get_ticks_msec() + 450
								while Time.get_ticks_msec() < akhir_fallback:
									var pk_fb := _pilih_gerak(pos + (arah_fb as Vector2) * 40.0)
									_tekan_wasd(pk_fb["kunci"] as Array)
									await get_tree().physics_frame
									pos = _pemain.global_position
									if pos.distance_to(asal_fb) > 6.0:
										bergerak = true
										break
								_lepas_semua_wasd()
								if bergerak:
									break
						_log("Fallback keluar tersangkut: (%.0f, %.0f) -> (%.0f, %.0f) bergerak=%s" % [asal_fb.x, asal_fb.y, pos.x, pos.y, str(bergerak)])
						if gelung_tersangkut >= 4:
							break
					await get_tree().physics_frame
					continue
				laluan = [keluar]

		# Buang waypoint yang sudah dekat.
		while laluan.size() > 1 and pos.distance_to(laluan[0] as Vector2) <= maxf(julat, SEL_GRID * 0.35):
			laluan.pop_front()

		# Look-ahead: pilih waypoint paling jauh yang boleh dituju lurus.
		var idx := _indeks_look_ahead(pos, laluan, 0, clearance_aktif)
		var langkah: Vector2 = laluan[idx] as Vector2
		# Jika waypoint ialah sasaran akhir dan sasaran terhalang (gate), terima dekat.
		if idx == laluan.size() - 1 and benarkan_terhalang and _titik_terhalang(sasaran):
			langkah = sasaran

		# Jika koridor ke langkah tidak lapang, cuba gerak juga. Jangan replan
		# terus kerana bot perlukan beberapa frame untuk bina kelajuan (lerp).
		# Replan hanya jika bot tak bergerak lama.
		if not _garis_lapang(pos, langkah, clearance_aktif):
			var stuck := Time.get_ticks_msec() - masa_jejak >= 1200 and _pemain.global_position.distance_to(jejak_pos) < 6.0
			if stuck:
				_laluan_raycast.clear()
				laluan.clear()
				_mula_laluan.call()
				_lepas_semua_wasd()
				gelung_tersangkut += 1
				_log("Tersangkut (replan) di (%.0f, %.0f) ke %s; keluar ke ruang lapang (cubaan %d)" % [
					_pemain.global_position.x, _pemain.global_position.y, nama, gelung_tersangkut])
				# Keluar ke arah sasaran dulu (elak ayunan kiri-kanan).
				var arah_sasar := (sasaran - _pemain.global_position)
				if arah_sasar.length() < 0.01:
					arah_sasar = Vector2.DOWN
				arah_sasar = arah_sasar.normalized()
				var keluar_r := Vector2.ZERO
				for jarak_k in [44.0, 64.0, 28.0]:
					var calon_k: Vector2 = _pemain.global_position + arah_sasar * jarak_k
					if not _ada_halangan_di(calon_k, MASK_GRID, 8.0):
						keluar_r = calon_k
						break
				if keluar_r == Vector2.ZERO:
					keluar_r = _pos_lapang_keluar(_pemain.global_position, sasaran)
				if keluar_r != Vector2.ZERO:
					var akhir_keluar_r := Time.get_ticks_msec() + 1200
					while Time.get_ticks_msec() < akhir_keluar_r and _pemain.global_position.distance_to(keluar_r) > 6.0:
						var pk_r := _pilih_gerak(keluar_r)
						_tekan_wasd(pk_r["kunci"] as Array)
						await get_tree().physics_frame
					_lepas_semua_wasd()
				_laluan_raycast.clear()
				laluan.clear()
				_mula_laluan.call()
				jejak_pos = _pemain.global_position
				masa_jejak = Time.get_ticks_msec()
				if gelung_tersangkut >= 7:
					break
				await get_tree().physics_frame
				continue
			else:
				await get_tree().physics_frame
				continue

		# Gerak lurus ke langkah (WASD 8 arah).
		var pilihan := _pilih_gerak(langkah)
		var kunci: Array = pilihan["kunci"]
		if kunci.is_empty():
			_lepas_semua_wasd()
			await get_tree().physics_frame
			continue
		_tekan_wasd(kunci)
		# Tekan beberapa frame supaya kelajuan bina (lerp acceleration).
		for _i in 6:
			await get_tree().physics_frame
			_tekan_wasd(kunci)

		# Kesan tersangkut: posisi hampir tidak berubah.
		var pos_kini: Vector2 = _pemain.global_position
		if Time.get_ticks_msec() - masa_jejak >= 1200:
			var bergerak := pos_kini.distance_to(jejak_pos)
			if bergerak < 6.0:
				gelung_tersangkut += 1
				_log("Tersangkut di (%.0f, %.0f) ke %s; keluar ke ruang lapang (cubaan %d)" % [
					pos_kini.x, pos_kini.y, nama, gelung_tersangkut])
				_lepas_semua_wasd()
				# Lepas sekejap, kemudian gerak ke titik lapang jauh dari dinding.
				await get_tree().physics_frame
				var keluar := _pos_lapang_keluar(pos_kini, sasaran)
				if keluar != Vector2.ZERO:
					var akhir_keluar := Time.get_ticks_msec() + 900
					while Time.get_ticks_msec() < akhir_keluar and _pemain.global_position.distance_to(keluar) > 6.0:
						var pk := _pilih_gerak(keluar)
						_tekan_wasd(pk["kunci"] as Array)
						await get_tree().physics_frame
					_lepas_semua_wasd()
				_laluan_raycast.clear()
				laluan.clear()
				_mula_laluan.call()
				jejak_pos = _pemain.global_position
				masa_jejak = Time.get_ticks_msec()
				if gelung_tersangkut >= 7:
					break
				continue
			jejak_pos = pos_kini
			masa_jejak = Time.get_ticks_msec()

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
		# Pilih satu calon sahaja (yang paling dekat) dan jalan terus ke situ.
		# Jangan tukar arah setiap frame; elak ayunan.
		var sasaran_calon: Vector2 = calon[0]
		var jarak_terdekat := INF
		for c in calon:
			var d: float = _pemain.global_position.distance_to(c as Vector2)
			if d < jarak_terdekat:
				jarak_terdekat = d
				sasaran_calon = c as Vector2
		_log("Jalan WASD ke gate (%s) titik=(%.0f, %.0f) state=%s" % [
			label, sasaran_calon.x, sasaran_calon.y, _nama_state()])
		# Jalan ke kawasan gate (Area2D), bukan titik tepat.
		var tiba_area := false
		var akhir_gate := Time.get_ticks_msec() + 15000
		while Time.get_ticks_msec() < akhir_gate and not bool(_gate.get("player_in_range")):
			# Cuba jalan ke calon yang dipilih.
			var tiba := await _jalan_ke(sasaran_calon, 6.0, 4.0, "gate %s" % label)
			_lepas_semua_wasd()
			await get_tree().physics_frame
			await get_tree().physics_frame
			if bool(_gate.get("player_in_range")):
				tiba_area = true
				break
			# Kalau tak sampai, cuba calon seterusnya sekali sahaja.
			if not tiba:
				var idx := calon.find(sasaran_calon)
				if idx >= 0 and idx + 1 < calon.size():
					sasaran_calon = calon[idx + 1] as Vector2
					_log("Cuba calon seterusnya (%.0f, %.0f)" % [sasaran_calon.x, sasaran_calon.y])
					await get_tree().physics_frame
		if not bool(_gate.get("player_in_range")):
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
	var akhir := Time.get_ticks_msec() + 6000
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
