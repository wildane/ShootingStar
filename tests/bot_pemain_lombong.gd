extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine multiplayer.
## Bot masuk seperti klien sebenar: sambung ke server, muat level_3, ambil
## pemain tempatan (klik gerak, sama macam pemain PC), cipta kapal lombong,
## naik, hidupkan Mining Tool, kunci pada meteorit, kemudian kitaran
## mine / berhenti / mine semula.
## Keadaan lombong dihantar oleh MultiplayerWorld.gd yang sama dengan klien PC.
## Jalankan: godot --headless --path . res://tests/bot_pemain_lombong.tscn -- --url=ws://127.0.0.1:8765

const LEVEL := preload("res://scene/level_3/level_3.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

## Kitaran bot (saat): mine, berhenti, ulang.
const TEMPOH_MINE := 8.0
const TEMPOH_BERHENTI := 4.0
## Titik dekat tengah kawasan MeteoriteSpawner6 (144, -16) yang padat meteorit.
const KUNCI_AWAL := Vector2(144.0, 20.0)

var _url := "ws://127.0.0.1:8765"
var _level: Node = null
var _pemain: Node2D = null
var _kapal: Node2D = null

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
	# Pemain berjalan ke titik kunci (klik gerak; hanya dalam kawasan kosong).
	_pemain.global_position = KUNCI_AWAL
	var st := _state_pemain()
	if st != null:
		st.set("ada_target", false)
	_log("Pemain di (%.0f, %.0f)" % [_pemain.global_position.x, _pemain.global_position.y])
	await _buat_kapal()

## Cipta kapal lombong (di pemain) dan naik macam pemain sebenar.
func _buat_kapal() -> void:
	if _kapal != null and is_instance_valid(_kapal):
		_kapal.queue_free()
		await get_tree().process_frame
	var ysort := _level.get_node_or_null("Y_Sort_Container")
	if ysort == null:
		ysort = _level
	_kapal = KAPAL_LOMBONG.instantiate() as Node2D
	ysort.add_child(_kapal)
	_kapal.global_position = _pemain.global_position + Vector2(0.0, 18.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_pemain.set("ada_target", false)
	_kapal.call("_naik")
	# Tunggu animasi naik siap (0.28 s).
	await _tunggu(0.6)
	_log("Naik kapal lombong di (%.0f, %.0f), dipandu=%s" % [
		_kapal.global_position.x, _kapal.global_position.y, str(_kapal.call("dipandu"))])

func _kitaran() -> void:
	while true:
		if NetworkManager.socket == null:
			_log("Terputus dari server; sambung semula")
			NetworkManager.aktif = false
			if _kapal != null and is_instance_valid(_kapal):
				_kapal.queue_free()
			_kapal = null
			if _level != null and is_instance_valid(_level):
				_level.queue_free()
			await _tunggu(1.0)
			await _jalan()
			return
		# Kunci dulu ke meteorit terdekat sebelum mine.
		if _kapal == null or not is_instance_valid(_kapal) or not bool(_kapal.call("dipandu")):
			await _buat_kapal()
		await _kunci_meteorit()
		# Fasa mine.
		if not bool(_kapal.get("_alat_aktif")):
			_kapal.call("_togol_alat_lombong")
		await _tunggu(0.3)
		var gerudi = _kapal.get("_gerudi")
		_log("MINE mula: gerudi hidup=%s menyentuh=%s pos=(%.0f, %.0f)" % [
			str(gerudi.get("hidup")) if gerudi != null else "?",
			str(gerudi.get("menyentuh")) if gerudi != null else "?",
			_kapal.global_position.x, _kapal.global_position.y])
		await _tunggu(TEMPOH_MINE)
		# Fasa berhenti.
		if bool(_kapal.get("_alat_aktif")):
			_kapal.call("_togol_alat_lombong")
		_log("BERHENTI: gerudi mati")
		await _tunggu(TEMPOH_BERHENTI)

## Gerakkan kapal ke meteorit terdekat dengan gerudi (klik gerak pemain).
func _kunci_meteorit() -> void:
	if _kapal == null or not is_instance_valid(_kapal) or _pemain == null:
		return
	var gerudi: Vector2 = _kapal.global_position + Vector2(0.0, -15.0)
	# Cari meteorit cermin dalam bekas server (kumpulan Meteorit sudah dibuang
	# oleh MultiplayerWorld untuk cermin; dengan itu _cari_bahan_lombong tidak
	# menganggapnya sasaran, sama seperti di klien lain).
	var bekas_met := _level.get_node_or_null("MeteoritServer")
	var terdekat: Node2D = null
	var jarak := INF
	var jumlah_kand = 0
	if bekas_met != null:
		for m in bekas_met.get_children():
			if not (m is Node2D) or not is_instance_valid(m):
				continue
			jumlah_kand += 1
			var d: float = gerudi.distance_to((m as Node2D).global_position)
			if d < jarak:
				jarak = d
				terdekat = m
	if terdekat == null:
		_log("Tiada meteorit dalam bekas server")
		return
	# Meteorit cermin keluar dari kumpulan supaya lombong tempatan tidak
	# mengubahnya; bot masukkannya semula supaya kapal lombong klien bot
	# betul-betul melombong macam klien PC (klik/tap pada meteorit).
	if not terdekat.is_in_group("Meteorit"):
		terdekat.add_to_group("Meteorit")
	_log("Meteorit sasaran (%.0f, %.0f) jarak %.0f" % [
		terdekat.global_position.x, terdekat.global_position.y, jarak])
	# Hadapan kapal (-Y) mesti menuju ke meteorit: letak kapal di bawahnya.
	# Kapal bergerak ikut pemain; pemain pegang kapal (_ikut_pemain).
	# Gerudi di (0, -15) dari pusat, meteorit jejari 25.5: pusat kapal diletak
	# supaya hujung gerudi masuk ~4 px ke dalam sempadan batu (y = pusat + 36.5).
	# Meteorit hanyut perlahan (0.03 px/s x ~50 arah); kunci semula sampai gerudi
	# benar-benar menyentuh, sama seperti pemain menyesuaikan kapal.
	var sasaran: Vector2 = terdekat.global_position + Vector2(0.0, 36.5)
	# Gerak perlahan menuju sasaran sambil hadapan kapal kekal ke atas.
	var badan: Node2D = _kapal.get_node_or_null("Badan") as Node2D
	var akhir := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir:
		if not is_instance_valid(terdekat):
			break
		sasaran = terdekat.global_position + Vector2(0.0, 36.5)
		if _kapal.global_position.distance_to(sasaran) < 0.5:
			break
		var ke: Vector2 = sasaran - _kapal.global_position
		var langkah: float = minf(ke.length(), 100.0 * get_physics_process_delta_time())
		if langkah > 0.0:
			_kapal.global_position += ke.normalized() * langkah
			if badan != null:
				badan.rotation = 0.0
		_pemain.global_position = _kapal.global_position
		await get_tree().physics_frame
	var g = _kapal.get("_gerudi")
	_log("Kunci siap: gerudi menyentuh=%s pos=(%.0f, %.0f)" % [
		str(g.get("menyentuh")) if g != null else "?",
		_kapal.global_position.x, _kapal.global_position.y])
