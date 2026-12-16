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

var _url := "ws://127.0.0.1:8765"
var _level: Node = null
var _pemain: Node2D = null
var _gate: Node2D = null
var _kosong_kali := 0
var _kunci_ditekan: Dictionary = {} # KEY_* -> true (kunci fizikal sedang ditekan)

func _ready() -> void:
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
# PERGERAKAN DENGAN WASD
# ==========================================================
## Jalan dengan WASD ke titik sasaran sampai dalam `julat` atau masa tamat.
func _jalan_ke(sasaran: Vector2, julat: float = JARAK_SAMPAI, maks_saat: float = 12.0) -> bool:
	if _pemain == null:
		return false
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var tiba := false
	# Jejak posisi untuk kesan tersangkut pada halangan (dinding/pintu).
	var pos_jejak: Vector2 = _pemain.global_position
	var masa_jejak := Time.get_ticks_msec()
	while Time.get_ticks_msec() < akhir:
		var ke: Vector2 = sasaran - _pemain.global_position
		if ke.length() <= julat:
			tiba = true
			break
		_tekan_wasd(_kunci_untuk_arah(ke))
		await get_tree().physics_frame
		if Time.get_ticks_msec() - masa_jejak >= 600:
			if _pemain.global_position.distance_to(pos_jejak) < 1.5:
				# Tersangkut (halangan fizik): berhenti awal, jangan buang masa.
				break
			pos_jejak = _pemain.global_position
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
	var tiba := await _jalan_ke(met.global_position, JARAK_SENTUH, 14.0)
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
			await _jalan_ke(c, 4.0, 10.0)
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
		await _jalan_ke(sasaran, 6.0, 3.0)
		gilir += 1
		if _pemain.global_position.distance_to(TITIK_GATE_BASE) < 6.0 and gilir % titik.size() == 0:
			# Pegang gate sekejap, kemudian sambung jalan lagi.
			await _tunggu(0.4)
	_log("Selesai jalan-jalan dalam base di (%.0f, %.0f)" % [
		_pemain.global_position.x, _pemain.global_position.y])
