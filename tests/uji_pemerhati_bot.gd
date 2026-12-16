extends Node

## Ujian headless: klien pemerhati kedua tengok bot pemain (klien lain)
## 1) dalam AngkasaState (SpriteAngkasa kelihatan, SpriteBase tersembunyi),
## 2) sedang melombong meteorit berjalan kaki (meteorit bercahaya api /
##    SparkVFX dan bergegar), kesan berhenti bila bot berhenti,
## 3) guna gate (KesanTeleport di dua hujung + pemain jauh melompat).
## Jalankan bot dahulu di latar: res://tests/bot_pemain_lombong.tscn
## Jalankan: godot --headless --path . res://tests/uji_pemerhati_bot.tscn -- --url=ws://127.0.0.1:8765

const URL_LALAI := "ws://127.0.0.1:8765"

var _lulus := true
var _url := URL_LALAI
var _init_diterima := false

func _semak(syarat: bool, mesej: String) -> void:
	if not syarat:
		_lulus = false
		print("[GAGAL] ", mesej)
	else:
		print("[OK] ", mesej)

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(_d) -> void:
	_init_diterima = true

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
	await _uji()

func _keadaan_pemain(jauh: Node2D) -> String:
	var sm = jauh.get_node_or_null("StateMachine")
	if sm == null:
		return "?"
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return "?"
	return str(semasa.name)

func _kesan_gate_ada(level: Node, pada: Vector2) -> bool:
	for anak in level.get_node("Y_Sort_Container").get_children():
		var skrip := anak.get_script() as Script
		if skrip != null and str(skrip.resource_path).ends_with("KesanTeleport.gd"):
			var pos_kesan: Vector2 = (anak as Node2D).global_position
			if pos_kesan.distance_to(pada) < 4.0:
				return true
	return false

func _uji() -> void:
	_init_diterima = false
	NetworkManager.init_received.connect(_on_init, CONNECT_ONE_SHOT)
	var ralat := NetworkManager.connect_server(_url, "bot@shootingstar.test", "PesaTheBot")
	_semak(ralat == OK, "pemerhati mula sambungan ke %s" % _url)
	var akhir := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir and not _init_diterima:
		await get_tree().process_frame
	_semak(_init_diterima and NetworkManager.user_id != "", "pemerhati terima init (id %s)" % NetworkManager.user_id)
	if not _init_diterima:
		print("LULUS=%s" % _lulus)
		get_tree().quit(0 if _lulus else 1)
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(800)
	var mw = level.get_node_or_null("MultiplayerWorld")
	_semak(mw != null, "pemerhati ada MultiplayerWorld")
	if mw == null:
		print("LULUS=%s" % _lulus)
		get_tree().quit(0 if _lulus else 1)
		return
	var id_bot := ""
	# Tunggu pemain jauh (bot) muncul dan tukar ke AngkasaState.
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and id_bot == "":
		await get_tree().process_frame
		var pemain_jauh: Dictionary = mw.get("_pemain_jauh")
		for id in pemain_jauh.keys():
			var pj = pemain_jauh[id]
			if pj != null and is_instance_valid(pj):
				id_bot = str(id)
				break
	_semak(id_bot != "", "pemerhati nampak pemain jauh bot (id %s)" % id_bot)
	if id_bot == "":
		print("LULUS=%s" % _lulus)
		get_tree().quit(0 if _lulus else 1)
		return
	var pj: Node2D = mw.get("_pemain_jauh")[id_bot]
	var angkasa := pj.get_node_or_null("SpriteAngkasa") as Node2D
	var base := pj.get_node_or_null("SpriteBase") as Node2D
	var angkasa_ok := false
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and not angkasa_ok:
		await get_tree().process_frame
		if _keadaan_pemain(pj) == "AngkasaState" and angkasa != null and angkasa.visible and base != null and not base.visible:
			angkasa_ok = true
	_semak(angkasa_ok, "pemain jauh dalam AngkasaState: SpriteAngkasa kelihatan, SpriteBase tersembunyi (state=%s)" % _keadaan_pemain(pj))
	# Bot headless memakai pemain berjalan kaki, yang merosakkan 2 HP setiap
	# ketukan (sela 1 s); bot kapal merosakkan 1 HP setiap 0.5 s dan ada kapal
	# cermin. Semakan kapal cermin hanya sah bila bot sedang melombong.
	var kapal_bot := false
	akhir = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir and not kapal_bot:
		await get_tree().process_frame
		var k = mw.get("_kapal_jauh").get(id_bot)
		if k != null and is_instance_valid(k):
			kapal_bot = true
	_semak(not kapal_bot, "bot tidak guna kapal lombong (tiada kapal cermin)")
	# Tunggu kesan meteorit: ada meteorit yang SparkVFX emitting + bergegar.
	# Bot melombong dalam fasa 6 saat; beri masa untuk kitaran seterusnya.
	# Forensik: rakam apa yang pemerhati nampak setiap bingkai (log ringkas).
	var id_met := ""
	var met_mine: Node2D = null
	var ada_aktif := false
	var pernah_kesan := {}
	var _percubaan_log := {}
	var _forensik := {"lombong_hidup": 0, "aktif": 0, "spark_emitting": 0, "spark_visible": 0, "tiada_met": 0, "gegar": 0}
	var _log_semua := {}
	var _bil_bingkai := 0
	var _log_id_dilihat := {}
	akhir = Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < akhir and id_met == "":
		await get_tree().process_frame
		_bil_bingkai += 1
		if _bil_bingkai % 20 == 0:
			# Rekod keadaan mentah _lombong_jauh untuk id_bot.
			var l_raw = mw.get("_lombong_jauh").get(id_bot, {})
			_log_semua["l_raw"] = str(l_raw)
			_log_semua["aktif_semua"] = str(mw.get("_meteorit_aktif_kesan"))
			_log_semua["pemain_jauh"] = str(mw.get("_pemain_jauh").keys())
			_log_semua["pos"] = str(mw.get("_posisi_sasaran").get(id_bot, null))
			_log_semua["state"] = str(mw.get("_state_jauh").get(id_bot, "?"))
		var aktif: Dictionary = mw.get("_meteorit_aktif_kesan")
		# Medan "lombong" bot yang terakhir diterima (ada meteorit hidup).
		var l_ke = mw.get("_lombong_jauh").get(id_bot, {})
		if bool(l_ke.get("hidup", false)):
			_log_semua["live"] = str(l_ke)
		if typeof(l_ke) == TYPE_DICTIONARY and bool(l_ke.get("hidup", false)):
			var id_l := str(int(l_ke.get("meteorit", 0)))
			if id_l != "0" and id_l != "":
				_forensik["lombong_hidup"] += 1
				var ml = mw.get("_meteorit").get(id_l)
				if ml == null or not is_instance_valid(ml):
					_forensik["tiada_met"] += 1
					if not _log_id_dilihat.has(id_l):
						_log_id_dilihat[id_l] = true
						_percubaan_log["tiada_" + id_l] = str(mw.get("_meteorit").keys())
					continue
				var spl = (ml as Node2D).get_node_or_null("SparkVFX") as CPUParticles2D
				var sprl = (ml as Node2D).get_node_or_null("Sprite2D") as Node2D
				if spl != null and spl.emitting:
					_forensik["spark_emitting"] += 1
				if spl != null and spl.visible:
					_forensik["spark_visible"] += 1
				if sprl != null and sprl.position.length() > 0.05:
					_forensik["gegar"] += 1
				_percubaan_log["sp_" + id_l] = "%s/%s/%s" % [
					str(spl != null and spl.emitting), str(spl != null and spl.visible),
					str(sprl != null and sprl.position.length())]
		if not aktif.is_empty():
			_forensik["aktif"] += 1
		for k in aktif.keys():
			if str(aktif[k]) != id_bot:
				continue
			ada_aktif = true
			var m = mw.get("_meteorit").get(str(k))
			if m == null or not is_instance_valid(m):
				continue
			var spark := (m as Node2D).get_node_or_null("SparkVFX") as CPUParticles2D
			if spark != null and spark.visible:
				pernah_kesan[str(k)] = m
				id_met = str(k)
				met_mine = m
				break
	_semak(id_met != "", "pemerhati nampak kesan mine pada meteorit cermin (SparkVFX bercahaya api) id=%s (aktif=%s pernah=%s forensik=%s log=%s sem=%s)" % [id_met, str(ada_aktif), str(pernah_kesan.keys()), str(_forensik), str(_percubaan_log), str(_log_semua)])
	if met_mine != null:
		var l: Dictionary = mw.get("_lombong_jauh").get(id_bot, {})
		_semak(int(l.get("meteorit", 0)) == int(id_met), "keadaan lombong bot menunjuk meteorit %s" % id_met)
		# Gegaran: sprite meteorit beralih dari posisi asal.
		var sprite := met_mine.get_node_or_null("Sprite2D") as Node2D
		var bergerak := false
		akhir = Time.get_ticks_msec() + 1500
		while Time.get_ticks_msec() < akhir and not bergerak:
			await get_tree().process_frame
			if sprite != null and sprite.position.length() > 0.05:
				bergerak = true
		_semak(bergerak, "meteorit cermin bergegar semasa dilombong (Sprite2D offset=%.2f)" % (sprite.position.length() if sprite != null else -1.0))
		# Kesannya bukan hanya pada klien lain: HP meteorit di klien turun.
		var hp_awal := int(met_mine.get("hp"))
		akhir = Time.get_ticks_msec() + 4000
		var hp_turun := false
		while Time.get_ticks_msec() < akhir and not hp_turun:
			await get_tree().process_frame
			if is_instance_valid(met_mine) and int(met_mine.get("hp")) < hp_awal:
				hp_turun = true
		_semak(hp_turun or not is_instance_valid(met_mine), "HP meteorit cermin turun/pecah semasa bot melombong")
	# Tunggu bot berhenti: SparkVFX berhenti dan gegaran hilang.
	var kesan_berhenti := false
	akhir = Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < akhir and not kesan_berhenti:
		await get_tree().process_frame
		var masih := false
		for k in mw.get("_meteorit_aktif_kesan").keys():
			if str(mw.get("_meteorit_aktif_kesan")[k]) == id_bot:
				masih = true
		if not masih:
			# semak spark mati pada meteorit id_met
			var m = mw.get("_meteorit").get(id_met)
			if m != null and is_instance_valid(m):
				var sp := (m as Node2D).get_node_or_null("SparkVFX") as CPUParticles2D
				kesan_berhenti = sp == null or not sp.emitting
			else:
				kesan_berhenti = true
	_semak(kesan_berhenti, "kesan mine meteorit berhenti bila bot berhenti")
	# Tunggu bot melombong semula pada meteorit (kitaran kedua).
	var muncul_semula := false
	# Bot boleh menghabiskan semua meteorit kawasan kunci dan menunggu spawner
	# (sehingga ~45 s) sebelum melombong semula; beri masa sampai 65 s.
	akhir = Time.get_ticks_msec() + 65000
	while Time.get_ticks_msec() < akhir and not muncul_semula:
		await get_tree().process_frame
		for k in mw.get("_meteorit_aktif_kesan").keys():
			if str(mw.get("_meteorit_aktif_kesan")[k]) == id_bot:
				muncul_semula = true
	_semak(muncul_semula, "kesan mine muncul semula pada kitaran seterusnya")
	# Tunggu kesan gate: KesanTeleport di dua hujung, pemain jauh di BaseState.
	var gate_ok := false
	akhir = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < akhir and not gate_ok:
		await get_tree().process_frame
		if not is_instance_valid(pj):
			break
		var ada_gate := false
		for anak in level.get_node("Y_Sort_Container").get_children():
			var skrip := anak.get_script() as Script
			if skrip != null and str(skrip.resource_path).ends_with("KesanTeleport.gd"):
				ada_gate = true
				break
		if ada_gate and pj.global_position.distance_to(Vector2(144.0, 200.0)) < 6.0 and _keadaan_pemain(pj) == "BaseState":
			gate_ok = true
	_semak(gate_ok, "pemerhati nampak kesan teleport gate dan pemain jauh berpindah (%.0f, %.0f) state=%s" % [
		pj.global_position.x if is_instance_valid(pj) else -999.0,
		pj.global_position.y if is_instance_valid(pj) else -999.0,
		_keadaan_pemain(pj) if is_instance_valid(pj) else "?"])
	_semak(_keadaan_pemain(pj) == "BaseState", "pemain jauh bertukar ke BaseState selepas guna gate")
	level.queue_free()
	await _tunggu(100)
	NetworkManager.putuskan()
	await _tunggu(100)
	print("LULUS=%s" % _lulus)
	get_tree().quit(0 if _lulus else 1)
