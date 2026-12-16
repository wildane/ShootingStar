extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine + gate.
## Bot bergerak macam pemain sebenar:
## - Jalan dengan WASD: InputEventKey fizikal yang dibaca
##   AstroAntaramuka.arah_papan_kunci dalam AngkasaState & BaseState.
## - Klik kiri (InputEventMouseButton melalui Viewport, laluan sama dengan
##   tetikus pemain) pada meteorit untuk melombong dan pada pintu untuk guna
##   gate.
## Bot tidak menulis global_position, tidak menetapkan velocity dan tidak
## memanggil _naik / _togol_alat_lombong / _tukar_state / _teleport_badan.
## Semua state dan kesan datang daripada MultiplayerWorld.gd,
## AstroStateMachine.gd dan doorway_actual.gd seperti klien PC sebenar.
## Jalankan: godot --headless --path . res://tests/bot_pemain_lombong.tscn -- --url=ws://127.0.0.1:8765

const LEVEL := preload("res://scene/level_3/level_3.tscn")

## Tempoh fasa melombong dan berhenti (saat).
const TEMPOH_MINE := 10.0
const TEMPOH_BERHENTI := 2.0
## Titik dekat tengah kawasan MeteoriteSpawner6 (144, -16) yang padat meteorit.
const KUNCI_AWAL := Vector2(144.0, 20.0)
## Titik berdiri di gate: Doorway di (141, 186), Area2D meliputi
## x 131..151, y 154..197. Badan pintu menghalang pemain pada y ~198,
## iaitu di pinggir bawah kawasan Area2D.
const TITIK_GATE := Vector2(141.0, 198.0)
## Jarak sentuh meteorit (badan 6 + sempadan meteorit 25.5 + sedikit).
const JARAK_SENTUH := 30.0
## Julat meteorit "kawasan kunci" (dekat gate).
const JARAK_LAWATAN := 140.0
## Jarak dianggap sampai ke titik sasaran.
const JARAK_SAMPAI := 3.0
## Selang klik semula semasa melombong (saat).
const SELA_KLIK_MINE := 1.0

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
# KITARAN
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
		# Di pangkalan (BaseState): jalan WASD ke gate dan klik gate seperti
		# pemain. Pintu yang teleport pemain keluar ke AngkasaState.
		if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
			await _pergi_dan_guna_gate()
			continue
		# Selepas satu pusingan mine di angkasa: jalan balik ke gate dan klik
		# gate untuk masuk semula ke pangkalan (BaseState).
		# Di angkasa: jalan WASD ke meteorit dan klik meteorit untuk melombong.
		var id_met := _cari_meteorit(false)
		if id_met == "":
			_log("Tiada meteorit dekat gate; tunggu spawner")
			_kosong_kali += 1
			if _kosong_kali >= 9:
				_kosong_kali = 0
				id_met = _cari_meteorit(true)
			if id_met == "":
				await _tunggu(2.0)
				continue
		else:
			_kosong_kali = 0
		await _pergi_dan_lombong(id_met)
		await _pergi_dan_guna_gate()

## Jalan WASD ke tepi meteorit dan klik meteorit. Klik pada meteorit ialah
## input pemain sebenar (sentuhan), bukan metadata.
func _pergi_dan_lombong(id_met: String) -> void:
	var met := _meteorit(id_met)
	if met == null:
		return
	var tiba := await _jalan_ke(met.global_position, JARAK_SENTUH, 14.0)
	if not tiba:
		_log("Belum sampai meteorit %s (jarak %.0f); cuba lagi" % [
			id_met, _pemain.global_position.distance_to(met.global_position)])
		_pemain.set_meta("meteorit_gagal", id_met)
		_pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
		await _tunggu(1.0)
		return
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
			break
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

## Jalan WASD ke gate dan klik pintu. doorway_actual.gd yang mengesan klik,
## menukar state dan memainkan kesan teleport (termasuk menghantar kesan gate).
func _pergi_dan_guna_gate() -> void:
	if _gate == null or not is_instance_valid(_gate):
		_cari_gate()
	if _gate == null or _pemain == null:
		return
	# Berdiri di sisi pintu: badan pintu (StaticBody2D, x 131..151,
	# y 179.75..192.25) menghalang pendekatan lurus; Area2D meliputi
	# x 131..151, y 154..196.6. Pemain berdiri di x~128, y 186 (sisi kiri,
	# dalam lingkungan Area2D tetapi di luar badan), kemudian klik pintu.
	var tepi := Vector2(_gate.global_position.x - 14.0, _gate.global_position.y)
	_log("Jalan WASD ke gate (%.0f, %.0f) state=%s" % [TITIK_GATE.x, TITIK_GATE.y, _nama_state()])
	await _jalan_ke(tepi, 6.0, 14.0)
	var tiba := await _jalan_ke(tepi, 4.0, 2.0)
	_lepas_semua_wasd()
	if not tiba and _pemain.global_position.distance_to(TITIK_GATE) > 12.0:
		_log("Belum sampai gate (%.0f, %.0f); cuba lagi" % [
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
		_log("GATE digunakan: (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			pos_sebelum.x, pos_sebelum.y, _pemain.global_position.x, _pemain.global_position.y,
			_nama_state()])
	else:
		_log("Klik gate tiada kesan; posisi masih (%.0f, %.0f)" % [
			_pemain.global_position.x, _pemain.global_position.y])
	await _tunggu(0.4)
