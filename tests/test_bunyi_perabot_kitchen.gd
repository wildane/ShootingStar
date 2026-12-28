extends Node2D

## Ujian headless bunyi UI perabot Kitchen (SP: default, MP: -- --mod=mp).
## - Empat fail WAV Kitchen ada dalam audio/, tidak diubah (saiz asal), aras
##   one-shot -28 dB dan gelung proses -26.45 dB (tepat pada had atas julat
##   ambient..ambient+6; perabot lain kekal aras asal).
## - Gelung proses Kitchen diproses dalam memori: julat dinamik diketatkan,
##   puncak di bawah clipping, fail asal dan panjang 3.0 saat dikekalkan,
##   dan kandungan jalur boleh dengar (300..3000 Hz) wujud untuk speaker telefon.
## - Gelung proses ialah WAV penuh 3.0 saat (LOOP_FORWARD, loop penuh), tidak
##   set semula stream setiap frame.
## - Buka/tutup menu dan tukar halaman kad resipi Kitchen main bunyi tempatan.
## - Loop proses Kitchen mula semasa bar bergerak, berhenti bila unit siap,
##   Cancel, atau menu ditutup. SP dan klien MP kongsi logik yang sama.
## - Smelter (perabot lain) tidak memainkan bunyi Kitchen ini.

const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const SAIZ_FAIL := {
	"bunyi_perabot_buka_ui.wav": 34440,
	"bunyi_perabot_tutup_ui.wav": 36204,
	"bunyi_perabot_next_page.wav": 35324,
	"bunyi_perabot_process_panjang.wav": 529244,
}

var lulus: bool = true
var mp_mode: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
	else:
		NetworkManager.aktif = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _giliran(nama: String) -> int:
	return int((Sfx.get("_giliran") as Dictionary).get(nama, 0))


func _bil_press(nama: String, sebelum: int) -> int:
	return posmod(_giliran(nama) - sebelum, 4)


func _rms_wav(w: AudioStreamWAV) -> float:
	if w == null:
		return 0.0
	var d: PackedByteArray = w.data
	var n: int = d.size() / 2
	if n <= 0:
		return 0.0
	var jumlah: float = 0.0
	for i in n:
		var v: float = float(d.decode_s16(i * 2)) / 32768.0
		jumlah += v * v
	return 10.0 * log(maxf(jumlah / float(n), 0.000000000001)) / log(10.0)


## Bukti loop Kitchen benar-benar dimainkan dengan stream WAV proses yang
## betul, bas SFX->Master, dan isipadu berkesan dalam julat ambient..ambient+6
## (sasaran tepat -26.45 dB).
func _semak_loop_kitchen_aktif(kitchen: Node2D, label: String) -> void:
	var pp := Sfx.get("_pemain_perabot_proses") as AudioStreamPlayer
	var ag: Dictionary = Sfx.get("_aliran_gelung") as Dictionary
	var stream_w := ag.get("perabot_proses") as AudioStreamWAV
	var rms: float = float(Sfx.call("rms_sumber_db", "perabot_proses"))
	var eff: float = rms + (pp.volume_db if pp != null else 0.0)
	var rms_stream: float = _rms_wav(stream_w)
	var idx_sfx := AudioServer.get_bus_index(Sfx.bus_sfx())
	_semak(Sfx.perabot_proses_aktif() and pp != null and pp.playing
			and Sfx.get("_pemilik_perabot_proses") == kitchen
			and pp.bus == Sfx.bus_sfx()
			and pp.stream == stream_w
			and idx_sfx >= 0
			and AudioServer.get_bus_send(idx_sfx) == &"Master"
			and absf(rms_stream - rms) < 0.05
			and absf(eff + 26.45) < 0.02
			and eff > -32.45 and eff <= -26.45 + 0.0001,
		"%s: loop Kitchen playing, efektif %.2f dB, bus SFX->Master, stream WAV proses" % [label, eff])


func _sedia_inventori() -> Array:
	var inv := get_node_or_null("/root/InventoryManager")
	var simpanan: Array = []
	if inv != null:
		simpanan = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
		# Resipi Kitchen pertama: Protein Drink = 1 Bottle of Water + 1 Fish Fillet.
		inv.tambah_item({"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 4}, true)
		inv.tambah_item({"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 4}, true)
		# Resipi Smelter pertama: Steel = 3 Basic Iron Ore + 1 Meteorite Ice.
		inv.tambah_item({"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 3}, true)
		inv.tambah_item({"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1}, true)
	return simpanan


func _pulih_inventori(simpanan: Array) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = simpanan


func _semak_fail_dan_stream() -> void:
	for fail in SAIZ_FAIL.keys():
		var laluan: String = "res://audio/" + str(fail)
		var wujud: bool = FileAccess.file_exists(laluan)
		var saiz: int = -1
		if wujud:
			var f := FileAccess.open(laluan, FileAccess.READ)
			if f != null:
				saiz = f.get_length()
		_semak(wujud and saiz == int(SAIZ_FAIL[fail]),
			"F1: %s ada dan tidak diubah (%d bait)" % [fail, saiz])
	var pm: Dictionary = Sfx.get("_pemain") as Dictionary
	var ag: Dictionary = Sfx.get("_aliran_gelung") as Dictionary
	_semak(pm.has("perabot_buka") and pm.has("perabot_tutup") and pm.has("perabot_halaman")
			and ag.has("perabot_proses"),
		"F2: empat bunyi Kitchen didaftar dalam Sfx")
	for nama in ["perabot_buka", "perabot_tutup", "perabot_halaman"]:
		var senarai: Array = pm.get(nama, []) as Array
		var p: AudioStreamPlayer = senarai[0] as AudioStreamPlayer if not senarai.is_empty() else null
		_semak(p != null and p.stream is AudioStreamWAV,
			"F3: %s guna WAV satu-shot" % nama)
		var rms: float = float(Sfx.call("rms_sumber_db", nama))
		_semak(absf(rms + 28.0) < 0.1, "F4: RMS sumber %s %.2f dB (~-28 dB)" % [nama, rms])
	var w := ag.get("perabot_proses") as AudioStreamWAV
	var pemalar: Dictionary = (Sfx.get_script() as GDScript).get_script_constant_map()
	_semak(absf(float(pemalar.get("ARAS_PERABOT_PROSES", 0.0)) + 26.45) < 0.001,
		"F2b: sasaran gelung proses Kitchen -26.45 dB (had atas SFX ambient+6)")
	_semak(w != null, "F5: gelung proses Kitchen ialah AudioStreamWAV")
	if w != null:
		var saluran: int = 2 if w.stereo else 1
		var bingkai: int = w.data.size() / (2 * saluran)
		_semak(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_begin == 0
				and w.loop_end == bingkai and bingkai > 0,
			"F6: gelung proses ialah loop penuh WAV tanpa jeda")
		_semak(absf(w.get_length() - 3.0) < 0.02,
			"F7: gelung proses 3.0 saat (%.3f s)" % w.get_length())
		var rms_w: float = float(Sfx.call("rms_sumber_db", "perabot_proses"))
		_semak(rms_w > -28.0 and rms_w < -8.0,
			"F8: RMS sumber proses selepas diproses %.2f dB (lebih tinggi daripada asal -29 dB)" % rms_w)
		# Ukur puncak dan julat RMS setiap 100 ms (mono) untuk bukti tiada
		# clipping dan dinamik lebih ketat daripada fail asal (~12.5 dB).
		var puncak: float = 0.0
		var saiz_win: int = maxi(1, int(round(float(w.mix_rate) * 0.1)))
		var jumlah_win: int = maxi(1, int(ceil(float(bingkai) / float(saiz_win))))
		var min_db: float = 0.0
		var max_db: float = -120.0
		for b in jumlah_win:
			var mula: int = b * saiz_win
			var akhir: int = mini(bingkai, mula + saiz_win)
			var jum: float = 0.0
			for i in range(mula, akhir):
				var m: float = 0.0
				for c in saluran:
					var v: float = float(w.data.decode_s16((i * saluran + c) * 2)) / 32768.0
					puncak = maxf(puncak, absf(v))
					m += v
				m /= float(saluran)
				jum += m * m
			var db: float = 20.0 * log(maxf(sqrt(jum / float(maxi(1, akhir - mula))), 0.000001)) / log(10.0)
			if b == 0:
				min_db = db
			min_db = minf(min_db, db)
			max_db = maxf(max_db, db)
		_semak(puncak <= 0.72 and puncak > 0.6,
			"F8b: puncak gelung proses %.3f (~0.7, tiada clipping)" % puncak)
		_semak(max_db - min_db < 8.0,
			"F8c: julat 100 ms gelung proses %.2f dB lebih ketat daripada asal (~12.5 dB)" % (max_db - min_db))
		var lp_rendah: float = 0.0
		var lp_tinggi: float = 0.0
		var a_rendah: float = 1.0 - exp(-TAU * 300.0 / float(w.mix_rate))
		var a_tinggi: float = 1.0 - exp(-TAU * 3000.0 / float(w.mix_rate))
		var e_jalur: float = 0.0
		var e_semua: float = 0.0
		for i in bingkai:
			var x: float = 0.0
			for c in saluran:
				x += float(w.data.decode_s16((i * saluran + c) * 2)) / 32768.0
			x /= float(saluran)
			e_semua += x * x
			lp_rendah += a_rendah * (x - lp_rendah)
			lp_tinggi += a_tinggi * (x - lp_tinggi)
			var jalur: float = lp_tinggi - lp_rendah
			e_jalur += jalur * jalur
		var nisbah_jalur: float = e_jalur / maxf(e_semua, 0.000001)
		_semak(nisbah_jalur > 0.20,
			"F8d: gelung proses ada tenaga jalur boleh dengar 300..3000 Hz (%.2f)" % nisbah_jalur)


func _semak_one_shot(nama: String, kaedah: String, sasaran: float) -> void:
	var g := _giliran(nama)
	Sfx.call(kaedah)
	var senarai: Array = (Sfx.get("_pemain") as Dictionary).get(nama, []) as Array
	var p: AudioStreamPlayer = senarai[posmod(_giliran(nama) - 1, senarai.size())] as AudioStreamPlayer if not senarai.is_empty() else null
	var eff: float = float(Sfx.call("rms_sumber_db", nama)) + (p.volume_db if p != null else 0.0)
	_semak(_bil_press(nama, g) == 1 and p != null and p.playing and absf(eff - sasaran) < 0.02 and eff <= sasaran + 0.01,
		"L1: %s main sekali, efektif %.2f dB (sasaran %.0f, tidak lebih kuat)" % [nama, eff, sasaran])


func _semak_aras_dan_loop() -> void:
	_semak_one_shot("perabot_buka", "mainkan_perabot_buka", -28.0)
	_semak_one_shot("perabot_tutup", "mainkan_perabot_tutup", -28.0)
	_semak_one_shot("perabot_halaman", "mainkan_perabot_halaman", -28.0)
	Sfx.call("mula_perabot_proses", null)
	await _tunggu(20)
	var pp := Sfx.get("_pemain_perabot_proses") as AudioStreamPlayer
	var eff_p: float = float(Sfx.call("rms_sumber_db", "perabot_proses")) + (pp.volume_db if pp != null else 0.0)
	_semak(Sfx.perabot_proses_aktif() and pp != null and absf(eff_p + 26.45) < 0.02
			and eff_p > -32.45 and eff_p <= -26.45 + 0.0001,
		"L2: loop proses aktif, efektif %.2f dB (dalam julat ambient..ambient+6, sasaran -26.45)" % eff_p)
	if pp != null:
		var stream_awal: AudioStream = pp.stream
		var pos_awal: float = pp.get_playback_position()
		await _tunggu(120)
		_semak(pp.playing and pp.stream == stream_awal and pp.get_playback_position() > pos_awal,
			"L3: stream tidak ditetapkan semula setiap frame; posisi gelung maju")
	Sfx.henti_perabot_proses()
	_semak(not Sfx.perabot_proses_aktif(), "L4: henti_perabot_proses memberhentikan gelung")


func _semak_mod_server() -> void:
	var asal := bool(NetworkManager.mod_server)
	NetworkManager.mod_server = true
	Sfx.henti_perabot_proses()
	var gb := _giliran("perabot_buka")
	var gt := _giliran("perabot_tutup")
	var gh := _giliran("perabot_halaman")
	Sfx.mainkan_perabot_buka()
	Sfx.mainkan_perabot_tutup()
	Sfx.mainkan_perabot_halaman()
	Sfx.mula_perabot_proses(null)
	_semak(_giliran("perabot_buka") == gb and _giliran("perabot_tutup") == gt
			and _giliran("perabot_halaman") == gh and not Sfx.perabot_proses_aktif(),
		"S1: mod server tidak memainkan bunyi Kitchen")
	NetworkManager.mod_server = asal
	await _tunggu(20)


func _tekan_toggle(kitchen: Node2D) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2.ZERO
	ev.pressed = true
	kitchen.call("_on_area_input_event", get_viewport(), ev, 0)


func _uji_kitchen_sp() -> void:
	var simpanan := _sedia_inventori()
	var kitchen: Node2D = KITCHEN.instantiate()
	add_child(kitchen)
	await _tunggu(40)
	kitchen.call("set_power_status", true)
	kitchen.call("_kemas_kini_ui")
	var menu: Control = kitchen.get("menu_ui")
	var kad_ui: Array = kitchen.get("kad_ui")
	var kad0: Dictionary = kad_ui[0]
	kitchen.set("player_dekat", true)
	await _tunggu(20)
	_semak(int(kitchen.call("_jumlah_halaman")) == 2, "K1: Kitchen ada 2 halaman kad resipi")

	# Buka/tutup menu guna ketukan dunia: bunyi perabot Kitchen, bukan menu_relau/menu_tutup.
	var g_buka := _giliran("perabot_buka")
	var g_relau := _giliran("menu_relau")
	_tekan_toggle(kitchen)
	_semak(menu.visible and _bil_press("perabot_buka", g_buka) == 1
			and _giliran("menu_relau") == g_relau,
		"K2: buka menu Kitchen main buka_ui sekali sahaja")
	await _tunggu(20)
	var g_tutup := _giliran("perabot_tutup")
	var g_menu_tutup := _giliran("menu_tutup")
	_tekan_toggle(kitchen)
	_semak(not menu.visible and _bil_press("perabot_tutup", g_tutup) == 1
			and _giliran("menu_tutup") == g_menu_tutup,
		"K3: tutup menu Kitchen main tutup_ui sekali sahaja")

	# Tukar halaman kad resipi: next/prev main next_page sekali setiap tukar.
	var btn_next: Button = kitchen.get("_butang_seterusnya")
	var btn_prev: Button = kitchen.get("_butang_sebelum")
	var g_hal := _giliran("perabot_halaman")
	btn_next.pressed.emit()
	_semak(int(kitchen.get("_halaman_resipi")) == 1 and _bil_press("perabot_halaman", g_hal) == 1,
		"K4: butang halaman seterusnya tukar halaman dan main next_page sekali")
	btn_next.pressed.emit()
	_semak(int(kitchen.get("_halaman_resipi")) == 1 and _bil_press("perabot_halaman", g_hal) == 1,
		"K5: halaman terakhir tidak main bunyi lagi")
	btn_prev.pressed.emit()
	_semak(int(kitchen.get("_halaman_resipi")) == 0 and _bil_press("perabot_halaman", g_hal) == 2,
		"K6: butang halaman sebelumnya tukar halaman dan main next_page sekali")

	# Buka menu semula untuk ujian proses.
	await _tunggu(20)
	_tekan_toggle(kitchen)
	await _tunggu(20)
	_semak(menu.visible, "K7: menu Kitchen dibuka untuk ujian proses")

	var g_craft := _giliran("craft_tekan")
	(kad0["butang_craft"] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g_craft) == 1 and bool(kitchen.get("sedang_lebur")),
		"K8: butang Craft Kitchen mula proses")
	await _tunggu(80)
	var pp := Sfx.get("_pemain_perabot_proses") as AudioStreamPlayer
	_semak_loop_kitchen_aktif(kitchen, "K9")
	_semak(not Sfx.craft_progres_aktif(), "K10: bunyi craft_progres lama tidak dimainkan untuk Kitchen")
	var stream_awal: AudioStream = null
	if pp != null:
		stream_awal = pp.stream
		var pos_awal: float = pp.get_playback_position()
		await _tunggu(120)
		_semak(pp.playing and pp.stream == stream_awal and pp.get_playback_position() > pos_awal,
			"K11: loop proses Kitchen tidak restart stream setiap frame")
		var lain := Node.new()
		add_child(lain)
		Sfx.henti_perabot_proses(lain)
		await _tunggu(30)
		_semak(Sfx.perabot_proses_aktif() and pp.playing and pp.stream == stream_awal
				and Sfx.get("_pemilik_perabot_proses") == kitchen,
			"K11b: pemilik lain tidak dapat menghentikan loop proses Kitchen")
		Sfx.mula_perabot_proses(lain)
		await _tunggu(30)
		_semak(Sfx.perabot_proses_aktif() and pp.playing and pp.stream == stream_awal
				and Sfx.get("_pemilik_perabot_proses") == kitchen,
			"K11c: pemilik lain tidak dapat mengambil alih loop proses Kitchen")
		lain.queue_free()

	# Tutup menu guna butang Close: bunyi tutup + loop berhenti.
	var btn_tutup: Button = kitchen.get("butang_tutup")
	var g_tutup_btn := _giliran("perabot_tutup")
	btn_tutup.pressed.emit()
	_semak(not menu.visible and _bil_press("perabot_tutup", g_tutup_btn) == 1,
		"K12: butang Close Kitchen tutup menu dan main tutup_ui sekali")
	await _tunggu(40)
	_semak(not Sfx.perabot_proses_aktif(), "K13: loop proses berhenti bila menu ditutup")

	# Buka semula: loop mula semula; Cancel: loop berhenti.
	menu.visible = true
	await _tunggu(50)
	_semak(Sfx.perabot_proses_aktif(), "K14: loop proses mula semula bila menu dibuka")
	var batal: Button = kad0["butang_cancel"]
	batal.pressed.emit()
	await _tunggu(40)
	_semak(not Sfx.perabot_proses_aktif(), "K15: loop proses berhenti bila Cancel ditekan")
	kitchen.call("_selesai_unit")
	await _tunggu(40)
	_semak(not bool(kitchen.get("sedang_lebur")) and not Sfx.perabot_proses_aktif(),
		"K16: unit siap dan loop kekal berhenti")

	# Unit siap secara semula jadi (masa cukup): loop berhenti.
	await _tunggu(20)
	(kad0["butang_craft"] as Button).pressed.emit()
	await _tunggu(60)
	_semak(Sfx.perabot_proses_aktif(), "K17: loop aktif untuk unit baharu")
	kitchen.set("masa_berlalu", float(kitchen.get("MASA_LEBUR")) - 0.01)
	await _tunggu(80)
	_semak(not bool(kitchen.get("sedang_lebur")) and not Sfx.perabot_proses_aktif(),
		"K18: loop proses berhenti bila unit siap")

	# Menu ditutup melalui body_exited: bunyi tutup + loop berhenti.
	(kad0["butang_craft"] as Button).pressed.emit()
	await _tunggu(60)
	var g_tutup_keluar := _giliran("perabot_tutup")
	menu.visible = true
	# Pemain palsu tempatan: _pemain_tempatan hanya terima CharacterBody2D dalam group Player.
	var pemain := CharacterBody2D.new()
	pemain.add_to_group("Player")
	add_child(pemain)
	kitchen.call("_on_body_exited", pemain)
	await _tunggu(40)
	_semak(not menu.visible and _bil_press("perabot_tutup", g_tutup_keluar) == 1
			and not Sfx.perabot_proses_aktif(),
		"K19: pemain bergerak jauh tutup menu, main tutup_ui dan henti loop")
	pemain.queue_free()
	kitchen.queue_free()
	await _tunggu(50)

	# Batch SP: unit 2 dalam batch yang sama mesti memulakan semula gelung.
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.tambah_item({"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 2}, true)
		inv.tambah_item({"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 2}, true)
	var kitchen_b: Node2D = KITCHEN.instantiate()
	add_child(kitchen_b)
	await _tunggu(40)
	kitchen_b.call("set_power_status", true)
	kitchen_b.call("_kemas_kini_ui")
	kitchen_b.set("player_dekat", true)
	kitchen_b.set("kuantiti_pilihan", 2)
	var menu_b: Control = kitchen_b.get("menu_ui")
	menu_b.visible = true
	await _tunggu(20)
	var kad_b: Dictionary = (kitchen_b.get("kad_ui") as Array)[0]
	(kad_b["butang_craft"] as Button).pressed.emit()
	await _tunggu(60)
	var pp_b := Sfx.get("_pemain_perabot_proses") as AudioStreamPlayer
	_semak(bool(kitchen_b.get("sedang_lebur")) and int(kitchen_b.get("_jumlah_batch")) == 2
			and int(kitchen_b.get("_unit_selesai")) == 0,
		"B1: SP Kitchen batch 2 unit bermula")
	_semak_loop_kitchen_aktif(kitchen_b, "B2")
	var pos_awal: float = pp_b.get_playback_position() if pp_b != null else 0.0
	await _tunggu(320)
	var pos_unit1: float = pp_b.get_playback_position() if pp_b != null else 0.0
	_semak(pos_unit1 > pos_awal + 0.15,
		"B3: gelung unit 1 maju sebelum unit siap (%.2f -> %.2f)" % [pos_awal, pos_unit1])
	kitchen_b.set("masa_berlalu", float(kitchen_b.get("MASA_LEBUR")) - 0.01)
	await _tunggu(80)
	_semak(int(kitchen_b.get("_unit_selesai")) == 1 and bool(kitchen_b.get("sedang_lebur")),
		"B4: unit 1 siap dan unit 2 dalam batch bermula")
	_semak_loop_kitchen_aktif(kitchen_b, "B5")
	var pos_unit2: float = pp_b.get_playback_position() if pp_b != null else 0.0
	_semak(pos_unit2 < pos_unit1 - 0.1 and pos_unit2 < 0.25,
		"B6: loop dimulakan semula dari awal untuk unit 2 (%.2f -> %.2f)" % [pos_unit1, pos_unit2])
	var stream_b: AudioStream = pp_b.stream if pp_b != null else null
	await _tunggu(120)
	_semak(pp_b != null and pp_b.playing and pp_b.stream == stream_b,
		"B7: loop unit 2 berterusan tanpa restart setiap frame")
	kitchen_b.set("masa_berlalu", float(kitchen_b.get("MASA_LEBUR")) - 0.01)
	await _tunggu(80)
	_semak(not bool(kitchen_b.get("sedang_lebur")) and not Sfx.perabot_proses_aktif(),
		"B8: loop berhenti selepas unit 2 siap dan batch tamat")
	kitchen_b.queue_free()
	await _tunggu(50)

	# Perabot lain (Smelter) tidak memainkan bunyi Kitchen.
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	await _tunggu(40)
	smelter.call("set_power_status", true)
	smelter.call("_kemas_kini_ui")
	var menu_s: Control = smelter.get("menu_ui")
	var kad_s: Dictionary = (smelter.get("kad_ui") as Array)[0]
	smelter.set("player_dekat", true)
	menu_s.visible = false
	var gb := _giliran("perabot_buka")
	var gt := _giliran("perabot_tutup")
	var gh := _giliran("perabot_halaman")
	var gr := _giliran("menu_relau")
	var gmt := _giliran("menu_tutup")
	_tekan_toggle(smelter)
	await _tunggu(20)
	_tekan_toggle(smelter)
	await _tunggu(20)
	menu_s.visible = true
	(kad_s["butang_craft"] as Button).pressed.emit()
	await _tunggu(60)
	_semak(Sfx.craft_progres_aktif() and not Sfx.perabot_proses_aktif(),
		"O1: Smelter kekal guna craft_progres, bukan loop Kitchen")
	var pc := Sfx.get("_pemain_craft_progres") as AudioStreamPlayer
	var eff_c: float = float(Sfx.call("rms_sumber_db", "craft_progres")) + (pc.volume_db if pc != null else 0.0)
	_semak(pc != null and absf(eff_c + 31.3) < 0.02,
		"O1b: aras craft_progres Smelter kekal -31.3 dB (%.2f dB)" % eff_c)
	_semak(_giliran("perabot_buka") == gb and _giliran("perabot_tutup") == gt
			and _giliran("perabot_halaman") == gh
			and _bil_press("menu_relau", gr) == 1 and _bil_press("menu_tutup", gmt) == 1,
		"O2: Smelter kekal guna menu_relau/menu_tutup, tiada bunyi Kitchen")
	smelter.queue_free()
	await _tunggu(50)
	_pulih_inventori(simpanan)


func _uji_kitchen_mp() -> void:
	var kitchen: Node2D = KITCHEN.instantiate()
	add_child(kitchen)
	await _tunggu(40)
	var menu: Control = kitchen.get("menu_ui")
	menu.visible = true
	var keadaan := {
		"resipi": 0, "kuantiti": 1, "sedang": true, "berhenti": false,
		"baki": 1, "jumlah": 1, "unit_selesai": 0, "progres": 0.3, "hasil": [],
	}
	kitchen.call("_pakai_keadaan", keadaan)
	await _tunggu(60)
	_semak(bool(kitchen.call("_rangkaian_klien")), "P1: Kitchen dalam mod klien MP")
	var pp := Sfx.get("_pemain_perabot_proses") as AudioStreamPlayer
	_semak_loop_kitchen_aktif(kitchen, "P2")
	_semak(not Sfx.craft_progres_aktif(), "P3: klien MP tidak main craft_progres untuk Kitchen")
	var stream_awal: AudioStream = null
	if pp != null:
		stream_awal = pp.stream
		await _tunggu(120)
		_semak(pp.playing and pp.stream == stream_awal,
			"P4: loop proses Kitchen MP tidak restart stream setiap frame")
		var lain := Node.new()
		add_child(lain)
		Sfx.henti_perabot_proses(lain)
		await _tunggu(30)
		_semak(Sfx.perabot_proses_aktif() and pp.playing and pp.stream == stream_awal
				and Sfx.get("_pemilik_perabot_proses") == kitchen,
			"P4b: pemilik lain tidak menghentikan loop proses Kitchen MP")
		lain.queue_free()

	keadaan["berhenti"] = true
	kitchen.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(not Sfx.perabot_proses_aktif(), "P5: loop berhenti bila server hantar Cancel")

	keadaan["berhenti"] = false
	kitchen.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(Sfx.perabot_proses_aktif(), "P6: loop mula semula bila server masih crafting")
	keadaan["sedang"] = false
	kitchen.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(not Sfx.perabot_proses_aktif(), "P7: loop berhenti bila server hantar unit siap")

	# Bunyi tempatan Kitchen (tukar halaman, buka/tutup) dimainkan pada klien MP.
	var g_hal := _giliran("perabot_halaman")
	(kitchen.get("_butang_seterusnya") as Button).pressed.emit()
	_semak(_bil_press("perabot_halaman", g_hal) == 1,
		"P8: klien MP main next_page tempatan")
	var g_buka := _giliran("perabot_buka")
	kitchen.call("_bunyi_menu_dibuka")
	_semak(_bil_press("perabot_buka", g_buka) == 1,
		"P9: klien MP main buka_ui tempatan")

	# MP hanya-progres: menu ditutup tidak main loop; bila menu dibuka, snapshot
	# progres sahaja mesti memanggil _kemas_bunyi_craft dan memulakan loop.
	kitchen.set_process(false)
	menu.visible = false
	var kp := {
		"resipi": 0, "kuantiti": 1, "sedang": true, "berhenti": false,
		"baki": 1, "jumlah": 1, "unit_selesai": 0, "progres": 0.1, "hasil": [],
	}
	kitchen.call("_pakai_keadaan", kp)
	await _tunggu(20)
	_semak(not Sfx.perabot_proses_aktif(),
		"P11: menu tertutup tidak memainkan loop Kitchen MP")
	menu.visible = true
	kp["progres"] = 0.35
	kitchen.call("_pakai_keadaan", kp)
	var bar_mp: ProgressBar = ((kitchen.get("kad_ui") as Array)[0] as Dictionary)["bar_kemajuan"] as ProgressBar
	_semak(Sfx.perabot_proses_aktif() and Sfx.get("_pemilik_perabot_proses") == kitchen
			and absf(float(kitchen.get("masa_berlalu")) - 0.35 * float(kitchen.get("MASA_LEBUR"))) < 0.01
			and bar_mp != null and absf(bar_mp.value - 35.0) < 0.5,
		"P12: laluan hanya-progres MP kemas bunyi dan mula loop tanpa menunggu _process")
	_semak_loop_kitchen_aktif(kitchen, "P13")
	kitchen.set_process(true)

	# Batch MP: unit 2 (unit_selesai berubah) memulakan semula loop; snapshot
	# progres seterusnya tidak me-restart; menu ditutup menghentikan loop.
	await _tunggu(400)
	var pos_u1: float = pp.get_playback_position() if pp != null else 0.0
	var kb := {
		"resipi": 0, "kuantiti": 2, "sedang": true, "berhenti": false,
		"baki": 1, "jumlah": 2, "unit_selesai": 1, "progres": 0.02, "hasil": [],
	}
	kitchen.call("_pakai_keadaan", kb)
	await _tunggu(60)
	_semak(int(kitchen.get("_unit_selesai")) == 1 and bool(kitchen.get("sedang_lebur")),
		"P14: klien MP terima unit 2 dalam batch")
	_semak_loop_kitchen_aktif(kitchen, "P15")
	var pos_u2: float = pp.get_playback_position() if pp != null else 0.0
	_semak(pos_u2 < pos_u1 - 0.05 and pos_u2 < 0.35,
		"P16: loop MP dimulakan semula untuk unit 2 (%.2f -> %.2f)" % [pos_u1, pos_u2])
	var pos_u2_a: float = pp.get_playback_position() if pp != null else 0.0
	var kb2 := kb.duplicate(true)
	kb2["progres"] = 0.5
	kitchen.call("_pakai_keadaan", kb2)
	await _tunggu(120)
	var pos_u2_b: float = pp.get_playback_position() if pp != null else 0.0
	_semak(Sfx.perabot_proses_aktif() and pos_u2_b > pos_u2_a,
		"P17: hanya-progres unit 2 kekal bermain dan maju tanpa restart")

	var g_tutup := _giliran("perabot_tutup")
	menu.visible = true
	(kitchen.get("butang_tutup") as Button).pressed.emit()
	await _tunggu(40)
	_semak(not menu.visible and _bil_press("perabot_tutup", g_tutup) == 1
			and not Sfx.perabot_proses_aktif(),
		"P10: klien MP main tutup_ui tempatan dan loop berhenti bila menu ditutup")

	kitchen.queue_free()
	await _tunggu(50)


func _jalan() -> void:
	await _tunggu(80)
	_semak_fail_dan_stream()
	await _semak_aras_dan_loop()
	await _semak_mod_server()
	if mp_mode:
		await _uji_kitchen_mp()
	else:
		await _uji_kitchen_sp()
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
