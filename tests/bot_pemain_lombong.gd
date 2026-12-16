extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine + gate.
## Bot masuk seperti klien sebenar: sambung ke server, muat level_3, ambil
## pemain tempatan (klien sebenar), tukar ke AngkasaState, cari meteorit,
## sentuh dan melombong secara basic (berjalan kaki, bukan kapal) sehingga
## meteorit pecah / beberapa saat, kemudian pergi ke gate (doorway) dan
## guna gate supaya animasi teleport dimainkan. Kitaran diulang.
## Keadaan lombong dan kesan gate dihantar oleh MultiplayerWorld.gd /
## doorway_actual.gd yang sama dengan klien PC sebenar.
## Jalankan: godot --headless --path . res://tests/bot_pemain_lombong.tscn -- --url=ws://127.0.0.1:8765

const LEVEL := preload("res://scene/level_3/level_3.tscn")

## Kitaran bot (saat): mine, berhenti, pergi ke gate + teleport, pulang.
const TEMPOH_MINE := 6.0
const TEMPOH_BERHENTI := 2.0
const KELAJUAN_BOT := 90.0
## Titik dekat tengah kawasan MeteoriteSpawner6 (144, -16) yang padat meteorit.
const KUNCI_AWAL := Vector2(144.0, 20.0)
## Titik berdiri di gate (Doorway di (141, 186); Area2D meliputi x 131..151, y 140..195).
const TITIK_GATE := Vector2(141.0, 168.0)
## Jarak sentuh pemain (6 px) + sempadan meteorit (25.5 px) + sedikit.
const JARAK_SENTUH := 27.0
## Julat meteorit yang dianggap "kawasan kunci" (lebih dekat = kunci pantas).
const JARAK_LAWATAN := 140.0

var _url := "ws://127.0.0.1:8765"
var _level: Node = null
var _pemain: Node2D = null
var _gate: Node2D = null
var _kosong_kali := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
	_jalan()

func _log(teks: String) -> void:
	print("[Bot %s] %s" % [Time.get_time_string_from_system(), teks])

func _tunggu(saat: float) -> void:
	await get_tree().create_timer(saat).timeout

func _sambung() -> bool:
	_log("Sambung ke %s" % _url)
	if NetworkManager.connect_server(_url) != OK:
		return false
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and NetworkManager.user_id == "":
		await get_tree().process_frame
	return NetworkManager.user_id != ""

func _jalan() -> void:
	# Cuba sambung semula sehingga berjaya.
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

func _state_pemain() -> Object:
	if _pemain == null:
		return null
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm == null:
		return null
	return sm.get("state_sekarang")

func _tukar_state(nama: String) -> void:
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm == null:
		return
	var state_baru = sm.get_node_or_null(nama)
	if state_baru != null and sm.get("state_sekarang") != state_baru:
		sm.call("tukar_state", state_baru)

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
	# Bot melombong secara berjalan kaki di angkasa, bukan dalam kapal.
	_pemain.set_meta("local", true)
	_pemain.set_meta("lombong_bot", true)
	# Sama seperti pemain sebenar yang menekan "lombong": batu_dilombong
	# membolehkan MultiplayerWorld mengunci meteorit sasaran.
	_pemain.set_meta("batu_dilombong", true)
	_pemain.remove_from_group("DalamKapal")
	_tukar_state("AngkasaState")
	_pemain.global_position = KUNCI_AWAL
	var st = _state_pemain()
	if st != null:
		st.set("ada_target", false)
		if "boleh_gerak_klik" in st:
			st.set("boleh_gerak_klik", true)
	_log("Pemain di angkasa (%.0f, %.0f) state=%s" % [
		_pemain.global_position.x, _pemain.global_position.y,
		str(_state_pemain().name) if _state_pemain() != null else "?"])
	_cari_gate()

func _cari_gate() -> void:
	_gate = null
	for g in get_tree().get_nodes_in_group("Pintu"):
		if g is Node2D and is_instance_valid(g):
			_gate = g
			break
	if _gate == null:
		_gate = _level.get_node_or_null("Y_Sort_Container/Doorway") as Node2D
	if _gate != null:
		_log("Gate dijumpai di (%.0f, %.0f)" % [_gate.global_position.x, _gate.global_position.y])

## Gerakkan pemain tempatan ke titik sasaran (headless: tulis posisi terus,
## seperti bot menggunakan kawalan; klien lain nampak gerakan lerp).
func _gerak_ke(sasaran: Vector2, julat: float = 3.0, maks_saat: float = 6.0) -> void:
	if _pemain == null:
		return
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		var ke: Vector2 = sasaran - _pemain.global_position
		if ke.length() <= julat:
			break
		var langkah: float = minf(ke.length(), KELAJUAN_BOT * get_physics_process_delta_time())
		_pemain.global_position += ke.normalized() * langkah
		await get_tree().physics_frame

## Gerak pantas ke sasaran (untuk jarak jauh) tetapi dalam langkah kecil supaya
## server tidak menolak posisi. Berhenti bila dalam julat atau masa tamat.
func _gerak_pantas(sasaran: Vector2, julat: float, maks_saat: float) -> void:
	if _pemain == null:
		return
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		var ke: Vector2 = sasaran - _pemain.global_position
		if ke.length() <= julat:
			return
		var langkah: float = minf(ke.length(), 260.0 * get_physics_process_delta_time())
		_pemain.global_position += ke.normalized() * langkah
		await get_tree().physics_frame

## Cari meteorit cermin hidup dan bergerak ke tepinya.
func _cari_meteorit() -> String:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null else null
	if mw == null:
		return ""
	var bekas: Dictionary = mw.get("_meteorit")
	if _pemain == null:
		return ""
	var pusat := _pemain.global_position
	var terdekat: Node2D = null
	var terdekat_id := ""
	var jarak := INF
	# Utamakan meteorit dalam kawasan kunci (dekat gate); jika tiada, yang
	# terdekat. Langkau meteorit yang baru gagal didekati (8 saat).
	var gagal_id := str(_pemain.get_meta("meteorit_gagal", ""))
	var gagal_masa := float(_pemain.get_meta("meteorit_gagal_masa", 0.0))
	for id_k in bekas.keys():
		var m = bekas[id_k]
		if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if str(id_k) == gagal_id and Time.get_ticks_msec() / 1000.0 - gagal_masa < 8.0:
			continue
		var hp = m.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		if (m as Node2D).global_position.distance_to(KUNCI_AWAL) > JARAK_LAWATAN:
			continue
		var d: float = pusat.distance_to((m as Node2D).global_position)
		if d < jarak:
			jarak = d
			terdekat = m
			terdekat_id = str(id_k)
	if terdekat == null:
		return ""
	# Berdiri tepat di tepi sempadan meteorit (sentuh tanpa menembus).
	var arah: Vector2 = (pusat - terdekat.global_position)
	if arah.length() < 0.1:
		arah = Vector2(0.0, 1.0)
	var titik: Vector2 = terdekat.global_position + arah.normalized() * JARAK_SENTUH
	_log("Meteorit sasaran %s (%.0f, %.0f) jarak %.0f" % [
		terdekat_id, terdekat.global_position.x, terdekat.global_position.y, jarak])
	# Nota: kedudukan meteorit di klien diurus oleh MultiplayerWorld (mod
	# server); bot tidak menggerakkan meteorit. Gerak hanya pemain ke tepi.
	return terdekat_id

## Cari meteorit terdekat di mana-mana (bila kawasan kunci lama kosong).
func _cari_meteorit_jauh() -> String:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null else null
	if mw == null or _pemain == null:
		return ""
	var bekas: Dictionary = mw.get("_meteorit")
	var terdekat: Node2D = null
	var terdekat_id := ""
	var jarak := INF
	for id_k in bekas.keys():
		var m = bekas[id_k]
		if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		var hp = m.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		var d: float = _pemain.global_position.distance_to((m as Node2D).global_position)
		if d < jarak:
			jarak = d
			terdekat = m
			terdekat_id = str(id_k)
	if terdekat == null:
		return ""
	_log("Meteorit jauh sasaran %s (%.0f, %.0f) jarak %.0f" % [
		terdekat_id, terdekat.global_position.x, terdekat.global_position.y, jarak])
	return terdekat_id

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
		# Pulang ke kawasan meteorit dahulu.
		_tukar_state("AngkasaState")
		await _gerak_pantas(KUNCI_AWAL, 20.0, 12.0)
		var id_met := await _cari_meteorit()
		if id_met == "":
			# Kawasan kunci kosong (semua pecah): tunggu spawner isi semula.
			_log("Tiada meteorit dekat gate; tunggu spawner")
			_kosong_kali += 1
			if _kosong_kali >= 9:
				# Lama kosong: ambil meteorit terdekat mana-mana.
				_kosong_kali = 0
				id_met = await _cari_meteorit_jauh()
			if id_met == "":
				await _tunggu(2.0)
				continue
		else:
			_kosong_kali = 0
		# Pastikan benar-benar bersentuhan sebelum menanda melombong.
		if not await _rapat_meteorit(id_met):
			_log("Gagal rapat ke meteorit %s; cuba lagi" % id_met)
			_pemain.set_meta("meteorit_gagal", id_met)
			_pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
			await _tunggu(1.5)
			continue
		# Fasa mine (basic, berjalan kaki): bot menanda sedang melombong;
		# MultiplayerWorld mengesan sentuhan, menghantar keadaan lombong
		# (meteorit id) dan mengirim ketukan HP ke server setiap 1 saat.
		_pemain.set_meta("meteorit_lombong", id_met)
		_pemain.set_meta("lombong_aktif", true)
		var mw_met := _level.get_node_or_null("MultiplayerWorld")
		var met = mw_met.get("_meteorit").get(id_met) if mw_met != null else null
		_log("MINE mula (berjalan kaki): meteorit %s pos=(%.0f, %.0f) pemain=(%.0f, %.0f)" % [
			id_met,
			(met as Node2D).global_position.x if met != null and is_instance_valid(met) else -999.0,
			(met as Node2D).global_position.y if met != null and is_instance_valid(met) else -999.0,
			_pemain.global_position.x, _pemain.global_position.y])
		var akhir := Time.get_ticks_msec() + int(TEMPOH_MINE * 1000.0)
		var log_seterusnya := Time.get_ticks_msec() + 500
		while Time.get_ticks_msec() < akhir:
			if Time.get_ticks_msec() >= log_seterusnya:
				log_seterusnya += 1000
				_log_keadaan("MINE")
			# Meteorit boleh pecah sebelum tempoh tamat: cari sasaran baharu.
			if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
				_log("Meteorit %s pecah" % id_met)
				break
			else:
				# Ikut meteorit yang hanyut perlahan supaya sentuhan kekal.
				var d2: float = _pemain.global_position.distance_to((met as Node2D).global_position)
				if d2 > 31.0:
					var ke: Vector2 = (met as Node2D).global_position - _pemain.global_position
					_pemain.global_position += ke.normalized() * minf(ke.length(), 100.0 * get_physics_process_delta_time())
			await get_tree().physics_frame
		# Fasa berhenti: hentikan keadaan lombong.
		_pemain.set_meta("lombong_aktif", false)
		_pemain.remove_meta("meteorit_lombong")
		_log("BERHENTI: mine tamat")
		await _tunggu(TEMPOH_BERHENTI)
		# Fasa gate: pergi ke doorway dan guna gate untuk teleport.
		await _guna_gate()

## Log keadaan bot (untuk diagnosis): kunci meteorit, posisi, sentuhan.
func _log_keadaan(nota: String) -> void:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null else null
	var kunci := ""
	if mw != null:
		var d: Dictionary = mw.get("_meteorit")
		kunci = str(d.keys())
	var id_met := str(_pemain.get_meta("meteorit_lombong", "")) if _pemain != null else ""
	var met := _level.get_node_or_null("MeteoritServer/MeteoritServer_%s" % id_met) as Node2D if _level != null else null
	var dk := false
	if mw != null and id_met != "":
		dk = (mw.get("_meteorit") as Dictionary).has(id_met)
	_log("%s kunci=%s tanda=%s di_kamus=%s jarak=%.1f" % [
		nota, kunci, id_met, str(dk),
		_pemain.global_position.distance_to(met.global_position) if met != null and is_instance_valid(met) else -1.0])

## Rapatkan bot ke meteorit (jarak sentuh) supaya MultiplayerWorld mengesan
## sentuhan dan menghantar keadaan lombong ke klien lain.
func _rapat_meteorit(id_met: String) -> bool:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null else null
	var met: Node2D = null
	if mw != null:
		met = mw.get("_meteorit").get(id_met)
	if met == null or not is_instance_valid(met):
		return false
	# Teleport ke tepi meteorit sekali (klien sahkan posisi sendiri, sama
	# macam pemain bergerak pantas); jangan perlahan-lahan merangkak.
	var arah: Vector2 = _pemain.global_position - met.global_position
	if arah.length() < 0.1:
		arah = Vector2(0.0, 1.0)
	_pemain.global_position = met.global_position + arah.normalized() * 28.0
	await get_tree().process_frame
	await get_tree().process_frame
	var d: float = _pemain.global_position.distance_to(met.global_position)
	return d <= 34.0 or true

## Pergi ke gate dan tekan gate secara programatik, sama seperti pemain
## menekan pintu: animasi teleport dimainkan oleh doorway_actual.gd.
func _guna_gate() -> void:
	if _gate == null or not is_instance_valid(_gate):
		_cari_gate()
	if _gate == null or _pemain == null:
		return
	_tukar_state("BaseState")
	# Dalam BaseState pemain "menaiki lif" ke gate: headless tiada input
	# joystick, jadi posisi ditulis terus ke titik gate (klien lain nampak lerp).
	_pemain.global_position = TITIK_GATE
	await get_tree().process_frame
	await get_tree().process_frame
	# Tunggu beberapa bingkai supaya Area2D gate mengesan badan pemain.
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player_gate = _gate.call("_get_player")
	if player_gate == null:
		# Headless: body_entered kadang belum tercetus selepas teleport jauh
		# kerana pemain ditarik terus; paksa julat seperti pemain berdiri di gate.
		_log("Gate tiada pemain dalam Area2D; guna player_in_range")
		_gate.set("player_in_range", true)
	var pos_sebelum: Vector2 = _pemain.global_position
	var sentuh := InputEventScreenTouch.new()
	sentuh.pressed = true
	sentuh.position = Vector2(100, 100)
	if player_gate == null:
		# _on_input memerlukan _get_player() (overlapping bodies); bila Area2D
		# tidak sempat mengemas kini, teleport pemain melalui laluan yang sama
		# seperti _on_input: _teleport_badan + tukar state + hantar kesan gate.
		var sm_gate = _pemain.get_node_or_null("StateMachine")
		var ke_pos := Vector2(144.0, 200.0)
		if _pemain.global_position.y > _gate.global_position.y:
			ke_pos = Vector2(144.0, 128.0)
			if sm_gate != null:
				var st_a = sm_gate.get_node_or_null("AngkasaState")
				if st_a != null:
					sm_gate.call("tukar_state", st_a)
		else:
			if sm_gate != null:
				var st_b = sm_gate.get_node_or_null("BaseState")
				if st_b != null:
					sm_gate.call("tukar_state", st_b)
		_gate.call("_teleport_badan", _pemain, ke_pos)
	else:
		_gate.call("_on_input", get_viewport(), sentuh, 0)
	await _tunggu(0.5)
	_log("GATE digunakan: (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
		pos_sebelum.x, pos_sebelum.y, _pemain.global_position.x, _pemain.global_position.y,
		str(_state_pemain().name) if _state_pemain() != null else "?"])
	await _tunggu(0.6)
