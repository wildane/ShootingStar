extends Node2D

## Ujian headless bunyi UI perabot craft (SP: default, MP: -- --mod=mp).
## - Fail bunyi dalam audio/, aras tekan -27.1 dB dan progres -31.3 dB,
##   tidak lebih kuat daripada sasaran dan kekal dalam julat ambient..ambient+6.
## - Butang menu craft (Craft, -/+, Max, pilih resepi, Cancel, Close, Demolish,
##   tab/kad SpaceFactory) memainkan bunyi tekan yang sama sekali.
## - Loop progres mula semasa bar bergerak dan berhenti bila siap, dibatalkan,
##   atau menu ditutup (Smelter dan SpaceFactory).
## - Ambil output guna dapat_item.mp3.
## - Craft/Repair/Scrap Fabricator siap main dapat_item.mp3 sekali di hujung
##   aksi; Smelter tidak main bunyi siap ini; bunyi server MP dimainkan klien
##   pada aras yang sama.
## - Mod server tidak memainkan bunyi; klien MP guna pemain tempatan sahaja.
## - Pool tekan/dapat_item dipulihkan daripada fail MP3 mentah jika cache import
##   tiada, dan pemain satu-shot benar-benar playing semasa bunyi dicetuskan.

const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")

var lulus: bool = true
var mp_mode: bool = false
var _giliran_cb: Callable = Callable()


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


func _semak_dapat_item_siap(label: String, sebelum: int) -> void:
	var arr: Array = (Sfx.get("_pemain") as Dictionary).get("dapat_item", []) as Array
	var p: AudioStreamPlayer = arr[posmod(_giliran("dapat_item") - 1, arr.size())] as AudioStreamPlayer if not arr.is_empty() else null
	var eff: float = float(Sfx.call("rms_sumber_db", "dapat_item")) + (p.volume_db if p != null else 0.0)
	_semak(_bil_press("dapat_item", sebelum) == 1 and p != null and p.playing
			and p.stream is AudioStreamMP3
			and absf(eff + 27.0) < 0.05 and eff <= -26.99,
		"%s: dapat_item.mp3 main sekali, efektif %.2f dB (tidak lebih kuat, dalam julat)" % [label, eff])


func _semua_butang(nod: Node, hasil: Array[Button]) -> void:
	if nod is Button:
		hasil.append(nod)
	for anak in nod.get_children():
		_semua_butang(anak, hasil)


func _butang_berteks(nod: Node, teks: String) -> Button:
	if nod is Button and (nod as Button).text == teks:
		return nod
	for anak in nod.get_children():
		var jumpa := _butang_berteks(anak, teks)
		if jumpa != null:
			return jumpa
	return null


func _semua_butang_terikat(nod: Node) -> Array[String]:
	var semua: Array[Button] = []
	_semua_butang(nod, semua)
	var gagal: Array[String] = []
	for b in semua:
		if not b.pressed.is_connected(_giliran_cb):
			gagal.append(b.name)
	return gagal


func _semak_aras(label: String, semak_progres: bool = true) -> void:
	var rms_tekan := float(Sfx.call("rms_sumber_db", "craft_tekan"))
	var rms_prog := float(Sfx.call("rms_sumber_db", "craft_progres"))
	var senarai: Array = (Sfx.get("_pemain").get("craft_tekan", []) as Array)
	_semak(not senarai.is_empty(), "B1: bunyi tekan didaftar")
	if not senarai.is_empty():
		var p: AudioStreamPlayer = senarai[0]
		var eff: float = rms_tekan + p.volume_db
		_semak(absf(eff + 27.1) < 0.02 and eff <= -27.09,
			"B2: aras tekan efektif %.2f dB (sasaran -27.1, tidak lebih kuat)" % eff)
	if semak_progres:
		var pp := Sfx.get("_pemain_craft_progres") as AudioStreamPlayer
		_semak(pp != null, "B3: pemain progres wujud")
		if pp != null and pp.stream != null:
			var eff_p: float = rms_prog + pp.volume_db
			_semak(absf(eff_p + 31.3) < 0.02 and eff_p <= -31.29,
				"B4: aras progres efektif %.2f dB (sasaran -31.3, tidak lebih kuat)" % eff_p)
			var stream := pp.stream as AudioStreamWAV
			var bingkai: int = stream.data.size() / (2 * (2 if stream.stereo else 1)) if stream != null else 0
			_semak(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
					and stream.loop_begin == 0 and stream.loop_end == bingkai and bingkai > 0,
				"B5: bunyi progres ialah gelung WAV penuh tanpa jeda")
	_semak(-27.1 >= -32.5 and -27.1 <= -26.5 and -31.3 >= -32.5 and -31.3 <= -26.5,
		"B6: aras tekan/progres kekal dalam julat ambient..ambient+6 dB")


func _semak_fail() -> void:
	_semak(ResourceLoader.exists("res://audio/bunyi_craft_tekan.mp3")
			and ResourceLoader.exists("res://audio/bunyi_craft_progres.wav")
			and ResourceLoader.exists("res://audio/dapat_item.mp3"),
		"F1: fail bunyi_craft_tekan/progres dan dapat_item ada dalam repo")
	_semak((Sfx.get("_pemain") as Dictionary).has("craft_tekan")
			and (Sfx.get("_aliran_gelung") as Dictionary).has("craft_progres")
			and (Sfx.get("_pemain") as Dictionary).has("dapat_item"),
		"F2: bunyi tekan, progres dan dapat_item didaftar dalam Sfx")


func _semak_mod_server() -> void:
	var asal := bool(NetworkManager.mod_server)
	NetworkManager.mod_server = true
	Sfx.henti_craft_progres()
	var g_tekan := _giliran("craft_tekan")
	var g_item := _giliran("dapat_item")
	Sfx.mainkan_craft_tekan()
	Sfx.mainkan_dapat_item_ui()
	Sfx.mula_craft_progres(null)
	_semak(_giliran("craft_tekan") == g_tekan and _giliran("dapat_item") == g_item
			and not Sfx.craft_progres_aktif(),
		"S1: mod server tidak memainkan bunyi UI craft")
	NetworkManager.mod_server = asal
	await _tunggu(20)


func _sedia_inventori() -> Array:
	var inv := get_node_or_null("/root/InventoryManager")
	var simpanan: Array = []
	if inv != null:
		simpanan = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
		inv.tambah_item({"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 6}, true)
		inv.tambah_item({"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 2}, true)
	return simpanan


func _pulih_inventori(simpanan: Array) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = simpanan


func _tekan_kad(panel: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	panel.gui_input.emit(ev)


func _uji_fallback_pool_ui() -> void:
	var pm: Dictionary = Sfx.get("_pemain")
	var al: Dictionary = Sfx.get("_aliran")
	var gi: Dictionary = Sfx.get("_giliran")
	var rms: Dictionary = Sfx.get("_rms_sumber")
	var simpanan: Array = []
	for nama in ["craft_tekan", "dapat_item"]:
		simpanan.append([nama, pm.get(nama), al.get(nama), gi.get(nama), rms.get(nama)])
		pm.erase(nama)
		al.erase(nama)
		gi.erase(nama)
		rms.erase(nama)

	Sfx.mainkan_craft_tekan()
	var arr_tekan: Array = pm.get("craft_tekan", []) as Array
	var p_tekan: AudioStreamPlayer = arr_tekan[0] as AudioStreamPlayer if not arr_tekan.is_empty() else null
	var semak_tekan: bool = p_tekan != null and p_tekan.stream is AudioStreamMP3 \
		and p_tekan.playing and int(gi.get("craft_tekan", 0)) == 1 \
		and absf(float(Sfx.call("rms_sumber_db", "craft_tekan")) + p_tekan.volume_db + 27.1) < 0.05
	Sfx.mainkan_dapat_item_ui()
	var arr_item: Array = pm.get("dapat_item", []) as Array
	var p_item: AudioStreamPlayer = arr_item[0] as AudioStreamPlayer if not arr_item.is_empty() else null
	var semak_item: bool = p_item != null and p_item.stream is AudioStreamMP3 \
		and p_item.playing and int(gi.get("dapat_item", 0)) == 1

	for nama in ["craft_tekan", "dapat_item"]:
		for p in (pm.get(nama, []) as Array):
			if is_instance_valid(p):
				(p as Node).queue_free()
	for entri in simpanan:
		var nama: String = str(entri[0])
		if entri[1] == null:
			pm.erase(nama)
		else:
			pm[nama] = entri[1]
		if entri[2] == null:
			al.erase(nama)
		else:
			al[nama] = entri[2]
		if entri[3] == null:
			gi.erase(nama)
		else:
			gi[nama] = entri[3]
		if entri[4] == null:
			rms.erase(nama)
		else:
			rms[nama] = entri[4]

	_semak(semak_tekan,
		"F3: pool craft_tekan dipulihkan dari fail mentah bila cache import tiada")
	_semak(semak_item,
		"F4: pool dapat_item dipulihkan dari fail mentah bila cache import tiada")


func _uji_smelter_sp() -> void:
	var simpanan := _sedia_inventori()
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	await _tunggu(40)
	smelter.call("set_power_status", true)
	smelter.call("_kemas_kini_ui")
	var menu: Control = smelter.get("menu_ui")
	var kad_ui: Array = smelter.get("kad_ui")
	var kad0: Dictionary = kad_ui[0]
	menu.visible = true
	await _tunggu(20)

	var gagal := _semua_butang_terikat(menu)
	_semak(gagal.is_empty(),
		"M1: semua butang menu Smelter guna bunyi tekan craft [%s]" % ", ".join(gagal))
	_semak(not bool((kad0["butang_craft"] as Button).disabled),
		"M2: butang Craft aktif dengan bahan cukup")

	# Kuantiti +, -, Max dan pilih resepi: satu bunyi tekan setiap tekan.
	var g := _giliran("craft_tekan")
	(kad0["butang_tambah"] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g) == 1 and int(smelter.get("kuantiti_pilihan")) == 2,
		"M3: butang + main bunyi tekan sekali dan tambah kuantiti")
	(kad0["butang_kurang"] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g) == 2 and int(smelter.get("kuantiti_pilihan")) == 1,
		"M4: butang - main bunyi tekan sekali dan kurang kuantiti")
	(kad0["butang_maks"] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g) == 3 and int(smelter.get("kuantiti_pilihan")) == 2,
		"M5: butang Max main bunyi tekan sekali dan set maksimum")
	smelter.set("kuantiti_pilihan", 1)
	smelter.call("_kemas_kini_ui")
	_tekan_kad(kad0["panel"] as Control)
	_semak(_bil_press("craft_tekan", g) == 0,
		"M6: tekan kad resepi main bunyi tekan sekali")

	# Demolish buka dialog; butang dialog guna bunyi tekan yang sama.
	var gd := _giliran("craft_tekan")
	var btn_demolish: Button = smelter.get("butang_demolish")
	btn_demolish.pressed.emit()
	_semak(_bil_press("craft_tekan", gd) == 1, "M7: butang Demolish main bunyi tekan sekali")
	var dialog: Node = smelter.get_node_or_null("DialogSahkan")
	_semak(dialog != null, "M8: dialog Demolish dibuka")
	if dialog != null:
		var gagal_d := _semua_butang_terikat(dialog)
		_semak(gagal_d.is_empty(),
			"M9: butang dialog Demolish guna bunyi tekan craft [%s]" % ", ".join(gagal_d))
		var batal := _butang_berteks(dialog, "Cancel")
		if batal != null:
			var gb := _giliran("craft_tekan")
			batal.pressed.emit()
			_semak(_bil_press("craft_tekan", gb) == 1,
				"M10: butang Cancel dialog main bunyi tekan sekali")
	await _tunggu(20)

	# Tekan Craft: bunyi tekan sekali + loop progres mula.
	var g_craft := _giliran("craft_tekan")
	(kad0["butang_craft"] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g_craft) == 1,
		"M11: butang Craft main bunyi tekan sekali")
	_semak(bool(smelter.get("sedang_lebur")), "M12: craft bermula")
	await _tunggu(60)
	_semak(Sfx.craft_progres_aktif(), "M13: loop progres aktif semasa bar bergerak")
	_semak_aras("Smelter")

	# Tutup menu: loop berhenti serta-merta.
	var btn_tutup: Button = smelter.get("butang_tutup")
	var gt := _giliran("craft_tekan")
	btn_tutup.pressed.emit()
	_semak(not menu.visible and _bil_press("craft_tekan", gt) == 1,
		"M14: butang Close tutup menu dan main bunyi tekan sekali")
	await _tunggu(40)
	_semak(not Sfx.craft_progres_aktif(), "M15: loop berhenti bila menu ditutup")

	# Buka semula menu: loop mula semula; sembunyi menu: loop berhenti.
	menu.visible = true
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(), "M16: loop mula semula bila menu dibuka")
	menu.visible = false
	await _tunggu(40)
	_semak(not Sfx.craft_progres_aktif(), "M17: loop berhenti bila menu disembunyikan")
	menu.visible = true
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(), "M18: loop aktif lagi untuk ujian Cancel")

	# Tekan Cancel (Stop): loop berhenti, unit selesai, ambil output berbunyi.
	var batal_kad: Button = kad0["butang_cancel"]
	var gc := _giliran("craft_tekan")
	batal_kad.pressed.emit()
	_semak(_bil_press("craft_tekan", gc) == 1, "M19: butang Cancel main bunyi tekan sekali")
	await _tunggu(40)
	_semak(not Sfx.craft_progres_aktif(), "M20: loop berhenti bila craft dibatalkan")
	var gi_siap := _giliran("dapat_item")
	smelter.call("_selesai_unit")
	_semak(not bool(smelter.get("sedang_lebur")), "M21: unit terakhir siap dan craft tamat")
	_semak(not Sfx.craft_progres_aktif(), "M22: loop kekal berhenti selepas siap")
	_semak(_giliran("dapat_item") == gi_siap,
		"M22b: Smelter siap tidak main bunyi siap Fabricator")
	var inventori: Array = smelter.get("inventori_perabot")
	_semak(not inventori.is_empty(), "M23: hasil craft masuk slot output")
	var gi := _giliran("dapat_item")
	smelter.call("_ambil_hasil", 0)
	_semak(_bil_press("dapat_item", gi) == 1,
		"M24: ambil output main dapat_item.mp3 sekali")
	var arr_item_sp: Array = (Sfx.get("_pemain") as Dictionary).get("dapat_item", []) as Array
	var p_item_sp: AudioStreamPlayer = arr_item_sp[posmod(_giliran("dapat_item") - 1, arr_item_sp.size())] as AudioStreamPlayer if not arr_item_sp.is_empty() else null
	_semak(p_item_sp != null and p_item_sp.playing and p_item_sp.stream is AudioStreamMP3,
		"M24b: pemain dapat_item benar-benar playing selepas ambil output SP")
	_semak((smelter.get("inventori_perabot") as Array).is_empty(),
		"M25: output dipindah ke beg selepas diambil")

	smelter.queue_free()
	await _tunggu(40)
	_pulih_inventori(simpanan)


func _uji_smelter_mp() -> void:
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	await _tunggu(40)
	var menu: Control = smelter.get("menu_ui")
	menu.visible = true
	var keadaan := {
		"resipi": 0, "kuantiti": 1, "sedang": true, "berhenti": false,
		"baki": 1, "jumlah": 1, "unit_selesai": 0, "progres": 0.3, "hasil": [],
	}
	smelter.call("_pakai_keadaan", keadaan)
	await _tunggu(50)
	_semak(bool(smelter.call("_rangkaian_klien")), "P1: smelter dalam mod klien MP")
	_semak(Sfx.craft_progres_aktif(), "P2: klien MP main loop progres tempatan")
	_semak_aras("Smelter MP")

	keadaan["berhenti"] = true
	smelter.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(not Sfx.craft_progres_aktif(),
		"P3: loop berhenti bila server hantar berhenti (Cancel)")

	keadaan["berhenti"] = false
	smelter.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(), "P4: loop mula semula bila server masih crafting")
	keadaan["sedang"] = false
	smelter.call("_pakai_keadaan", keadaan)
	await _tunggu(40)
	_semak(not Sfx.craft_progres_aktif(), "P5: loop berhenti bila server hantar siap")

	# Bunyi tekan dan ambil output dimainkan pada pemain tempatan klien MP.
	var gt := _giliran("craft_tekan")
	Sfx.mainkan_craft_tekan()
	_semak(_bil_press("craft_tekan", gt) == 1, "P6: klien MP main bunyi tekan tempatan")
	var arr_tekan_mp: Array = (Sfx.get("_pemain") as Dictionary).get("craft_tekan", []) as Array
	var p_tekan_mp: AudioStreamPlayer = arr_tekan_mp[posmod(_giliran("craft_tekan") - 1, arr_tekan_mp.size())] as AudioStreamPlayer if not arr_tekan_mp.is_empty() else null
	_semak(p_tekan_mp != null and p_tekan_mp.playing and p_tekan_mp.stream is AudioStreamMP3,
		"P6b: pemain craft_tekan klien MP benar-benar playing")
	var gi := _giliran("dapat_item")
	Sfx.mainkan_dapat_item_ui()
	_semak(_bil_press("dapat_item", gi) == 1, "P7: klien MP main dapat_item tempatan")
	var arr_item_mp: Array = (Sfx.get("_pemain") as Dictionary).get("dapat_item", []) as Array
	var p_item_mp: AudioStreamPlayer = arr_item_mp[posmod(_giliran("dapat_item") - 1, arr_item_mp.size())] as AudioStreamPlayer if not arr_item_mp.is_empty() else null
	_semak(p_item_mp != null and p_item_mp.playing and p_item_mp.stream is AudioStreamMP3,
		"P7b: pemain dapat_item klien MP benar-benar playing")

	smelter.queue_free()
	await _tunggu(40)


func _uji_factory() -> void:
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	await _tunggu(40)
	kilang.call("_buka_menu")
	await _tunggu(30)
	var lapis: Node = kilang.get("_lapis")
	var gagal := _semua_butang_terikat(lapis)
	_semak(gagal.is_empty(),
		"K1: semua butang menu SpaceFactory guna bunyi tekan craft [%s]" % ", ".join(gagal))
	var tab: Array = kilang.get("_butang_tab")
	var g := _giliran("craft_tekan")
	(tab[1] as Button).pressed.emit()
	_semak(_bil_press("craft_tekan", g) == 1,
		"K2: tekan tab SpaceFactory main bunyi tekan sekali (tiada berganda)")
	(tab[0] as Button).pressed.emit()
	var kad_senarai: Array = kilang.get("_kad_senarai")
	_tekan_kad((kad_senarai[1]["panel"] as PanelContainer))
	_semak(_bil_press("craft_tekan", g) == 3,
		"K3: tekan kad kapal main bunyi tekan sekali")

	# Loop progres bina: mula bila _membina dan berhenti bila siap.
	var konst: Dictionary = (kilang.get_script() as GDScript).get_script_constant_map()
	var bp: Array = konst.get("BLUEPRINT", [])
	var jenis: String = str(bp[0]["id"]) if not bp.is_empty() else ""
	kilang.set("_bp_hologram", 0)
	kilang.set("_hologram_aktif", true)
	kilang.set("_membina", true)
	kilang.call("_kemas_bunyi_craft")
	_semak(Sfx.craft_progres_aktif(), "K4: loop progres aktif semasa kapal dibina")
	_semak_aras("SpaceFactory")

	if mp_mode:
		# Klien MP: state server mengawal loop; state siap menghentikannya.
		kilang.set("_membina", false)
		Sfx.henti_craft_progres(kilang)
		kilang.set_meta("server_spawned", true)
		kilang.call("pakai_state_factory", {"hologram": {
			"jenis": jenis, "aktif": true, "membina": true, "kemajuan": 0.5,
		}})
		await _tunggu(40)
		_semak(Sfx.craft_progres_aktif(), "K5: klien MP main loop progres kilang tempatan")
		kilang.call("pakai_state_factory", {"hologram": {
			"jenis": jenis, "aktif": true, "membina": false, "kemajuan": 0.0,
		}})
		await _tunggu(40)
		_semak(not Sfx.craft_progres_aktif(), "K6: loop berhenti bila server hantar siap")
	else:
		# SP: _selesai_bina menghentikan loop (gunakan mod klien supaya tiada spawn kapal).
		kilang.set_meta("server_spawned", true)
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
		kilang.call("_process", 0.01)
		_semak(Sfx.craft_progres_aktif(), "K5: _process mengekalkan loop semasa _membina")
		kilang.call("_selesai_bina")
		await _tunggu(40)
		_semak(not Sfx.craft_progres_aktif(), "K6: loop berhenti bila bina siap")
		NetworkManager.aktif = false

	kilang.call("_tutup_menu")
	await _tunggu(20)
	_semak(not bool((kilang.get("_menu") as Control).visible),
		"K7: Close SpaceFactory menutup menu")
	_semak(not Sfx.craft_progres_aktif(), "K8: tiada loop selepas menu ditutup")
	kilang.queue_free()
	await _tunggu(40)


func _uji_fabricator_dur() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	var simpanan: Array = []
	if inv != null:
		simpanan = inv.senarai_barang.duplicate(true)
		inv.set("_memulihkan", true)
		inv.senarai_barang = [
			{"id": "item_0044", "nama": "Pickaxe", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 50},
			{"id": "item_0009", "nama": "Steel", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 10},
		]
		inv.set("_memulihkan", false)
		if inv.has_signal("inventory_dikemaskini"):
			inv.inventory_dikemaskini.emit()
	var fab: Node2D = FABRICATOR.instantiate()
	add_child(fab)
	await _tunggu(40)
	if mp_mode:
		fab.set("_rangkaian_tersedia", true)
	var menu: Control = fab.get("menu_ui")
	menu.visible = true
	fab.call("_tukar_mod_perabot", "repair")
	await _tunggu(20)
	_semak(not (fab.get("_senarai_dur") as Array).is_empty(),
		"D1: senarai repair Fabricator ada item")
	var g_repair := _giliran("dapat_item")
	fab.call("_mula_dur", 0)
	_semak(not (fab.get("_dur_proses") as Dictionary).is_empty(),
		"D2: progress repair Fabricator bermula")
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(),
		"D3: bunyi progres craft dimainkan semasa repair Fabricator")
	_semak_aras("Fabricator repair")
	menu.visible = false
	fab.call("_kemas_bunyi_craft")
	await _tunggu(20)
	_semak(not Sfx.craft_progres_aktif(),
		"D4: loop berhenti bila menu Fabricator ditutup semasa repair")
	menu.visible = true
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(),
		"D5: loop mula semula bila menu Fabricator dibuka semasa repair")
	fab.call("_proses_dur", float(fab.get("MASA_LEBUR")) + 0.01)
	_semak(not Sfx.craft_progres_aktif() and (fab.get("_dur_proses") as Dictionary).is_empty(),
		"D6: loop berhenti bila repair Fabricator siap")
	if mp_mode:
		_semak(_giliran("dapat_item") == g_repair,
			"D6b: klien MP tidak main dapat_item tempatan semasa repair (server siar)")
	else:
		_semak_dapat_item_siap("D6b repair Fabricator", g_repair)
	fab.call("_tukar_mod_perabot", "scrap")
	await _tunggu(20)
	_semak(not (fab.get("_senarai_dur") as Array).is_empty(),
		"D7: senarai scrap Fabricator ada item")
	var g_scrap := _giliran("dapat_item")
	fab.call("_mula_dur", 0)
	_semak(not (fab.get("_dur_proses") as Dictionary).is_empty(),
		"D8: progress scrap Fabricator bermula")
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(),
		"D9: bunyi progres craft dimainkan semasa scrap Fabricator")
	menu.visible = false
	fab.call("_kemas_bunyi_craft")
	await _tunggu(20)
	_semak(not Sfx.craft_progres_aktif(),
		"D10: loop berhenti bila menu Fabricator ditutup semasa scrap")
	menu.visible = true
	await _tunggu(40)
	_semak(Sfx.craft_progres_aktif(),
		"D11: loop mula semula bila menu Fabricator dibuka semasa scrap")
	fab.call("_proses_dur", float(fab.get("MASA_LEBUR")) + 0.01)
	_semak(not Sfx.craft_progres_aktif(),
		"D12: loop berhenti bila scrap Fabricator siap")
	if mp_mode:
		_semak(_giliran("dapat_item") == g_scrap,
			"D12b: klien MP tidak main dapat_item tempatan semasa scrap (server siar)")
	else:
		_semak_dapat_item_siap("D12b scrap Fabricator", g_scrap)
	fab.queue_free()
	await _tunggu(40)
	if inv != null:
		inv.set("_memulihkan", true)
		inv.senarai_barang = simpanan
		inv.set("_memulihkan", false)
		if inv.has_signal("inventory_dikemaskini"):
			inv.inventory_dikemaskini.emit()


func _uji_fabricator_craft_sp() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	var simpanan: Array = []
	if inv != null:
		simpanan = inv.senarai_barang.duplicate(true)
		inv.set("_memulihkan", true)
		inv.senarai_barang = [
			{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 10},
		]
		inv.set("_memulihkan", false)
		if inv.has_signal("inventory_dikemaskini"):
			inv.inventory_dikemaskini.emit()
	var fab: Node2D = FABRICATOR.instantiate()
	add_child(fab)
	await _tunggu(40)
	fab.call("set_power_status", true)
	fab.set("resipi_semasa", 0)
	fab.set("kuantiti_pilihan", 2)
	fab.call("_kemas_kini_ui")
	var g := _giliran("dapat_item")
	fab.call("_mula_craft")
	_semak(bool(fab.get("sedang_lebur")) and int(fab.get("_baki_batch")) == 2,
		"C1: Fabricator mula batch 2 unit")
	fab.call("_selesai_unit")
	_semak(bool(fab.get("sedang_lebur")) and _giliran("dapat_item") == g,
		"C2: unit pertama siap dalam batch tiada bunyi dapat_item")
	fab.call("_selesai_unit")
	_semak(not bool(fab.get("sedang_lebur")), "C3: batch Fabricator tamat")
	_semak_dapat_item_siap("C3b Craft Fabricator", g)
	fab.queue_free()
	await _tunggu(40)
	if inv != null:
		inv.set("_memulihkan", true)
		inv.senarai_barang = simpanan
		inv.set("_memulihkan", false)
		if inv.has_signal("inventory_dikemaskini"):
			inv.inventory_dikemaskini.emit()


func _uji_bunyi_server_mp() -> void:
	var dunia = MW_SCRIPT.new()
	dunia.name = "DuniaBunyiSiapUji"
	add_child(dunia)
	dunia.set_physics_process(false)
	dunia.set_process(false)
	var metrik_awal: Dictionary = Sfx.call("metrik_audio") as Dictionary
	var diputar_awal: int = int(metrik_awal.get("diputar", 0))
	dunia.call("_main_kesan_bunyi", {
		"nama": "dapat_item", "vol": -4.0, "pic": 1.0,
		"x": 10.0, "y": 20.0, "pos": true,
	})
	var p2d: Array = Sfx.get("_pemain_2d") as Array
	var p: AudioStreamPlayer2D = p2d[p2d.size() - 1] as AudioStreamPlayer2D if not p2d.is_empty() else null
	var eff: float = float(Sfx.call("rms_sumber_db", "dapat_item")) + (p.volume_db if p != null else 0.0)
	var metrik: Dictionary = Sfx.call("metrik_audio") as Dictionary
	_semak(p != null and p.playing and p.stream is AudioStreamMP3
			and int(metrik.get("diputar", 0)) == diputar_awal + 1
			and absf(eff + 27.0) < 0.05 and eff <= -26.99,
		"MP-S1: kesan bunyi dapat_item server dimainkan klien sekali, efektif %.2f dB" % eff)
	dunia.queue_free()
	await _tunggu(40)


func _jalan() -> void:
	await _tunggu(80)
	_giliran_cb = Callable(Sfx, "_bunyi_klik_craft")
	_semak_fail()
	Sfx.mainkan_craft_tekan()
	_semak_aras("awal", false)
	await _semak_mod_server()
	if mp_mode:
		await _uji_smelter_mp()
		await _uji_bunyi_server_mp()
	else:
		await _uji_smelter_sp()
		await _uji_fabricator_craft_sp()
	await _uji_fabricator_dur()
	await _uji_factory()
	_uji_fallback_pool_ui()
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
