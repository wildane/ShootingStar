extends Node2D

## Ujian Oxygen (SP dan MP):
## - Bar Oxygen putih, nilai penuh 100, label English, saiz UI kekal.
## - Susut di angkasa dan asteroid (BaseState/AngkasaState) luar zon beroksigen;
##   tidak susut di The Gate, Ant Island dan Bee Biome.
## - Tidak susut bila pakai Space Helmet + Space Suit (Aurora Helmet + Body);
##   pakai salah satu sahaja masih susut.
## - Basic EVA Suit + Basic EVA Helmet berdura > 0 mengisi Oxygen 0 -> 100
##   dalam 5 s di mana-mana lokasi (termasuk asteroid, angkasa dan Bee Biome).
## - Zon selamat The Gate/Ant Island kekal seperti sebelum ini; tiada isian
##   jika salah satu gear tiada atau durability 0.
## - Tanpa perlindungan habis ~2 minit; bila 0 tolak 1 HP setiap 5 s + popup
##   merah "HP -1 due to oxygen".
## - Simpan/muat SP dan state server MP kekal selepas reconnect.
## SP: default
## MP: -- --mod=mp

const StatusRef := preload("res://scene/astro/StatusPemain.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PanelRef := preload("res://scene/ui/StatusPemainPanel.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const DATA_DIR := "/tmp/ss_oxygen_mp_test"
const PORT := 8893
const PORT_ENET := 8892
const URL := "ws://127.0.0.1:8893"
const POS_GATE := Vector2(141, 250)
const POS_ANT := Vector2(2262, 2307)
const POS_BEE := Vector2(980, -1240)
const POS_ANGKASA := Vector2(600, 1200)
const POS_ASTEROID := Vector2(-260, 380)

var MODE := "sp"
var lulus: bool = true
var _dunia: Node = null
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _level: Node = null
var _vital_terakhir: Dictionary = {}
var _hp_turun := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

# ==========================================================
# Panel UI
# ==========================================================
func _semak_panel(status, awalan: String, teks_nilai: String) -> void:
	var cl := CanvasLayer.new()
	cl.name = "CanvasLayer"
	add_child(cl)
	var panel = PanelRef.new()
	cl.add_child(panel)
	await _tunggu(120)
	var bar := panel.find_child("Fill_Oxygen", true, false) as ProgressBar
	var label := panel.find_child("Label_Oxygen", true, false) as Label
	var nilai := panel.find_child("Nilai_Oxygen", true, false) as Label
	var ikon := panel.find_child("Ikon_Oxygen", true, false) as TextureRect
	_semak(bar != null and label != null and nilai != null and ikon != null,
		"%s1: elemen bar Oxygen wujud" % awalan)
	if bar != null and label != null and nilai != null and ikon != null:
		var isi = bar.get_theme_stylebox("fill")
		var putih := false
		if isi is StyleBoxFlat:
			putih = (isi as StyleBoxFlat).bg_color.is_equal_approx(Color(1, 1, 1, 1))
		_semak(putih, "%s2: bar Oxygen berwarna putih" % awalan)
		_semak(label.text == "Oxygen", "%s3: label English 'Oxygen' (%s)" % [awalan, label.text])
		_semak(nilai.text == teks_nilai,
			"%s4: nilai Oxygen '%s' (dapat '%s')" % [awalan, teks_nilai, nilai.text])
		_semak(ikon.texture != null, "%s5: ikon Oxygen ada" % awalan)
		var label_h := panel.find_child("Label_Health", true, false) as Label
		var nilai_h := panel.find_child("Nilai_Health", true, false) as Label
		var bar_h := panel.find_child("Fill_Health", true, false) as ProgressBar
		_semak(label.get_theme_font_size("font_size") == label_h.get_theme_font_size("font_size")
			and nilai.get_theme_font_size("font_size") == nilai_h.get_theme_font_size("font_size")
			and bar.custom_minimum_size == bar_h.custom_minimum_size,
			"%s6: saiz UI Oxygen sama dengan bar sedia ada (fon %d/%d, tinggi %.1f)" % [
				awalan, label.get_theme_font_size("font_size"),
				nilai.get_theme_font_size("font_size"), bar.custom_minimum_size.y])
		_semak(panel.find_child("AnakPanah_Oxygen", true, false) == null,
			"%s7: tiada panah pemulihan pada Oxygen" % awalan)
	cl.queue_free()
	await get_tree().process_frame

# ==========================================================
# Static logic
# ==========================================================
func _semak_static() -> void:
	_semak(is_equal_approx(StatusRef.KADAR_OXYGEN, 100.0 / 120.0)
		and is_equal_approx(StatusRef.SELANG_KEROSAKAN_OXYGEN, 5.0),
		"0: kadar 100/120 s dan tick 5 s")
	var h: Dictionary = StatusRef.langkah_oxygen(100.0, 0.0, 119.9, true)
	_semak(float(h["oxygen"]) > 0.0 and float(h["oxygen"]) < 0.2 and int(h["kerosakan"]) == 0,
		"0b: 119.9 s belum habis (%.3f)" % float(h["oxygen"]))
	h = StatusRef.langkah_oxygen(float(h["oxygen"]), 0.0, 0.1, true)
	_semak(float(h["oxygen"]) == 0.0 and int(h["kerosakan"]) == 0,
		"0c: 120 s Oxygen habis tanpa kerosakan serta-merta")
	h = StatusRef.langkah_oxygen(0.0, 4.8, 0.1, true)
	_semak(int(h["tik_oxygen"]) == 0 and int(h["kerosakan"]) == 0,
		"0d: belum 5 s pada Oxygen 0, tiada tolak HP")
	h = StatusRef.langkah_oxygen(0.0, float(h["baki_oxygen"]), 0.2, true)
	_semak(int(h["tik_oxygen"]) == 1 and int(h["kerosakan"]) == 1,
		"0e: setiap 5 s pada Oxygen 0 tolak 1 HP")
	h = StatusRef.langkah_oxygen(0.0, 4.9, 1.0, false)
	_semak(int(h["kerosakan"]) == 0 and float(h["baki_oxygen"]) == 0.0,
		"0f: dalam zon beroksigen timer damai ditetapkan semula")
	var a: Dictionary = StatusRef.langkah_amaran_nafas(-1.0, false, 1.0)
	_semak(float(a["masa"]) == -1.0 and int(a["popup"]) == 0,
		"0g: amaran nafas tidak aktif bila Oxygen tidak susut")
	a = StatusRef.langkah_amaran_nafas(-1.0, true, 0.1)
	_semak(int(a["popup"]) == 1 and absf(float(a["masa"]) - 0.1) < 0.001,
		"0h: amaran nafas serta-merta bila Oxygen mula susut")
	a = StatusRef.langkah_amaran_nafas(float(a["masa"]), true, 4.8)
	_semak(int(a["popup"]) == 0 and float(a["masa"]) < 5.0,
		"0i: belum 5 s tiada amaran kedua")
	a = StatusRef.langkah_amaran_nafas(float(a["masa"]), true, 0.1)
	_semak(int(a["popup"]) == 1, "0j: amaran nafas berulang setiap 5 s")
	a = StatusRef.langkah_amaran_nafas(float(a["masa"]), false, 5.0)
	_semak(int(a["popup"]) == 0 and float(a["masa"]) == -1.0,
		"0k: amaran nafas ditetapkan semula bila berhenti susut")
	_semak(is_equal_approx(StatusRef.MASA_ISIAN_OXYGEN, 5.0)
			and is_equal_approx(StatusRef.KADAR_ISIAN_OXYGEN, 20.0),
		"0l: isian semula 0 -> 100 dalam 5 s (20/s)")
	h = StatusRef.langkah_oxygen(0.0, 2.5, 2.5, false, true)
	_semak(is_equal_approx(float(h["oxygen"]), 50.0)
			and is_equal_approx(float(h["baki_oxygen"]), 0.0)
			and int(h["kerosakan"]) == 0,
		"0m: isian linear 2.5 s = 50, baki timer dikosongkan")
	h = StatusRef.langkah_oxygen(float(h["oxygen"]), 0.0, 2.5, false, true)
	_semak(is_equal_approx(float(h["oxygen"]), 100.0),
		"0n: isian 5 s penuh 100")
	h = StatusRef.langkah_oxygen(100.0, 0.0, 3.0, false, true)
	_semak(is_equal_approx(float(h["oxygen"]), 100.0),
		"0o: kekal 100 selepas penuh")
	_semak(StatusRef.perlindungan_oxygen_berdura("item_0039", "item_0038", 100, 100)
			and not StatusRef.perlindungan_oxygen_berdura("item_0039", "item_0038", 0, 100)
			and not StatusRef.perlindungan_oxygen_berdura("item_0039", "item_0038", 100, 0)
			and not StatusRef.perlindungan_oxygen_berdura("item_0039", "", 100, 100)
			and StatusRef.perlindungan_oxygen_peta(
				{"head": "item_0039", "body": "item_0038"}, {"head": 100, "body": 100})
			and not StatusRef.perlindungan_oxygen_peta(
				{"head": "item_0039", "body": "item_0038"}, {"head": 0, "body": 100}),
		"0p: syarat isian perlukan suit + helmet berdura > 0")

# ==========================================================
# SP
# ==========================================================
func _popup_dengan_teks(teks: String) -> Control:
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		for anak in nod.get_children():
			if anak is Label and (anak as Label).text == teks:
				return nod as Control
	return null

func _tunggu_popup(teks: String, ms: int) -> Control:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		var p := _popup_dengan_teks(teks)
		if p != null:
			return p
		await get_tree().process_frame
	return _popup_dengan_teks(teks)

func _bersih_popup(teks: String) -> void:
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		for anak in nod.get_children():
			if anak is Label and (anak as Label).text == teks:
				nod.queue_free()
				break
	await get_tree().process_frame

func _semak_popup_merah(popup: Control, teks: String, pemain: Node2D, awalan: String) -> void:
	_semak(popup != null, "%s1: popup '%s' muncul" % [awalan, teks])
	if popup == null:
		return
	var label: Label = null
	for anak in popup.get_children():
		if anak is Label and (anak as Label).text == teks:
			label = anak as Label
			break
	_semak(label != null and label.get_theme_font_size("font_size") == 7,
		"%s2: teks popup betul dan saiz fon sama (7px)" % awalan)
	_semak(label != null and label.get_theme_color("font_color").is_equal_approx(Color(1.0, 0.42, 0.36, 1.0)),
		"%s3: teks popup merah" % awalan)
	_semak(str(popup.get_parent().name) == "CanvasLayer",
		"%s4: popup dalam CanvasLayer" % awalan)
	var bil_label := 0
	var bil_ikon := 0
	for anak in popup.get_children():
		if anak is Label:
			bil_label += 1
		elif anak is TextureRect:
			bil_ikon += 1
	_semak(label != null and popup.get_theme_constant("separation") == 1
		and label.get_theme_constant("outline_size") == 3
		and bil_label == 1 and bil_ikon == 0,
		"%s4b: gaya popup sama seperti +1, teks '%s' sahaja tanpa ikon" % [awalan, teks])
	await _tunggu(1100)
	_semak(not is_instance_valid(popup) and _popup_dengan_teks(teks) == null,
		"%s5: popup hilang sendiri" % awalan)

func _sedia_pemain_sp() -> Node:
	var pemain: Node = load("res://scene/astro/astro2.tscn").instantiate()
	add_child(pemain)
	await _tunggu(150)
	var status = pemain.get_node_or_null("StatusPemain")
	if status == null:
		var s = StatusRef.new()
		s.name = "StatusPemain"
		pemain.add_child(s)
		await get_tree().process_frame
		status = pemain.get_node("StatusPemain")
	status.set("rangkaian", false)
	return pemain

func _ke_angkasa(pemain: Node, pos: Vector2) -> void:
	var sm = pemain.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await get_tree().process_frame
	pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	sm.set_physics_process(false)
	pemain.set_physics_process(false)
	await get_tree().process_frame

func _ke_base(pemain: Node, pos: Vector2) -> void:
	var sm = pemain.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("BaseState"))
	await get_tree().process_frame
	pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	sm.set_physics_process(false)
	pemain.set_physics_process(false)
	await get_tree().process_frame

func _set_equip(pemain: Node, head: String, body: String) -> void:
	EquipAuroraRef.set_item(pemain, "head", head)
	EquipAuroraRef.set_item(pemain, "body", body)

func _uji_sp() -> void:
	await _semak_static()
	_dunia = LEVEL_SCENE.instantiate()
	add_child(_dunia)
	await _tunggu(350)
	_semak(StatusRef.kawasan_beroksigen(POS_GATE, self), "SP0a: The Gate zon beroksigen")
	_semak(StatusRef.kawasan_beroksigen(POS_ANT, self), "SP0b: Ant Island zon beroksigen")
	_semak(StatusRef.kawasan_beroksigen(POS_BEE, self), "SP0c: Bee Biome zon beroksigen")
	_semak(not StatusRef.kawasan_beroksigen(POS_ANGKASA, self), "SP0d: angkasa luar zon menyusut")
	var ast = get_tree().get_first_node_in_group("Asteroid")
	_semak(ast != null and bool(ast.call("dalam_asteroid", POS_ASTEROID))
			and not StatusRef.kawasan_beroksigen(POS_ASTEROID, _dunia),
		"SP0e: titik Asteroid bukan zon beroksigen")
	_semak(StatusRef.kawasan_selamat_oxygen(POS_GATE, self)
			and StatusRef.kawasan_selamat_oxygen(POS_ANT, self)
			and not StatusRef.kawasan_selamat_oxygen(POS_BEE, self)
			and not StatusRef.kawasan_selamat_oxygen(POS_ANGKASA, self)
			and not StatusRef.kawasan_selamat_oxygen(POS_ASTEROID, _dunia),
		"SP0f: zon isian semula hanya The Gate dan Ant Island")

	var cl := CanvasLayer.new()
	cl.name = "CanvasLayer"
	add_child(cl)
	var pemain: Node = await _sedia_pemain_sp()
	var status = pemain.get_node("StatusPemain")
	var hc = pemain.get_node("HealthComponent")
	hc.set("max_hp", 5)
	hc.set("hp", 5)
	hc.set("is_dead", false)
	status.set("hunger", 100.0)
	status.set("thirsty", 100.0)
	status.set("oxygen", 100.0)
	status.set("_baki_oxygen", 0.0)
	await _tunggu(120)
	await _semak_panel(status, "SPUI", "100.0 / 100.0")

	# 1) Susut di angkasa tanpa perlindungan.
	await _ke_angkasa(pemain, POS_ANGKASA)
	status.set("oxygen", 60.0)
	status.set("_baki_oxygen", 0.0)
	await _tunggu(1500)
	var ox1: float = float(status.get("oxygen"))
	_semak(ox1 < 60.0 and ox1 > 58.0,
		"SP1: Oxygen susut di angkasa tanpa perlindungan (60 -> %.2f)" % ox1)

	# 2) Helmet sahaja masih susut.
	_set_equip(pemain, "item_0039", "")
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var ox2: float = float(status.get("oxygen"))
	_semak(ox2 < 60.0 and ox2 > 58.0,
		"SP2: helmet sahaja masih susut (60 -> %.2f)" % ox2)

	# 3) Suit sahaja masih susut.
	_set_equip(pemain, "", "item_0038")
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var ox3: float = float(status.get("oxygen"))
	_semak(ox3 < 60.0 and ox3 > 58.0,
		"SP3: suit sahaja masih susut (60 -> %.2f)" % ox3)

	# 4) Helmet + suit lengkap: tidak susut dan Oxygen diisi semula (20/s).
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var ox4: float = float(status.get("oxygen"))
	_semak(ox4 > 75.0 and ox4 <= 100.0,
		"SP4: Space Helmet + Space Suit isi semula Oxygen di angkasa (60 -> %.2f)" % ox4)

	# 4b) Asteroid (BaseState): tanpa perlindungan masih susut.
	_set_equip(pemain, "", "")
	await _ke_base(pemain, POS_ASTEROID)
	_semak(str((pemain.get_node("StateMachine").get("state_sekarang") as Node).name) == "BaseState",
		"SP4b: pemain di asteroid dalam BaseState")
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var oxa: float = float(status.get("oxygen"))
	_semak(oxa < 60.0 and oxa > 58.0,
		"SP4c: Oxygen susut di asteroid tanpa perlindungan (60 -> %.2f)" % oxa)

	# 4d) Asteroid: helmet sahaja masih susut.
	_set_equip(pemain, "item_0039", "")
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var oxa_h: float = float(status.get("oxygen"))
	_semak(oxa_h < 60.0 and oxa_h > 58.0,
		"SP4d: asteroid helmet sahaja masih susut (60 -> %.2f)" % oxa_h)

	# 4e) Asteroid: suit sahaja masih susut.
	_set_equip(pemain, "", "item_0038")
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var oxa_s: float = float(status.get("oxygen"))
	_semak(oxa_s < 60.0 and oxa_s > 58.0,
		"SP4e: asteroid suit sahaja masih susut (60 -> %.2f)" % oxa_s)

	# 4f) Asteroid: suit + helmet sahaja Oxygen kekal dan diisi semula.
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	status.set("oxygen", 60.0)
	await _tunggu(1500)
	var oxa_k: float = float(status.get("oxygen"))
	_semak(oxa_k > 75.0 and oxa_k <= 100.0,
		"SP4f: asteroid dengan suit + helmet isi semula Oxygen (60 -> %.2f)" % oxa_k)

	# 5) Zon beroksigen: tidak susut (tanpa perlindungan).
	_set_equip(pemain, "", "")
	for zon in [["Gate", POS_GATE], ["Ant", POS_ANT], ["Bee", POS_BEE]]:
		pemain.global_position = zon[1]
		status.set("oxygen", 40.0)
		await _tunggu(1200)
		var oxz: float = float(status.get("oxygen"))
		_semak(is_equal_approx(oxz, 40.0),
			"SP5: tidak susut di %s (%.3f)" % [zon[0], oxz])

	# 5b) Amaran "Can't breathe": serta-merta, setiap 5 s, berhenti bila
	# selamat atau perlindungan lengkap.
	status.set_process(false)
	_set_equip(pemain, "item_0039", "item_0038")
	pemain.global_position = POS_ANGKASA
	status.set("oxygen", 60.0)
	status.set("_baki_oxygen", 0.0)
	status.call("_langkah_tempatan", 0.1)
	await _bersih_popup("Can't breathe")
	_set_equip(pemain, "", "item_0038")
	status.call("_langkah_tempatan", 0.2)
	await get_tree().process_frame
	var pn1 := _popup_dengan_teks("Can't breathe")
	_semak(pn1 != null, "SP5b: popup 'Can't breathe' serta-merta bila Oxygen mula susut")
	await _semak_popup_merah(pn1, "Can't breathe", pemain, "SP5c")
	status.call("_langkah_tempatan", 4.7)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"SP5d: belum 5 s tiada popup 'Can't breathe' kedua")
	status.call("_langkah_tempatan", 0.2)
	await get_tree().process_frame
	var pn2 := _popup_dengan_teks("Can't breathe")
	_semak(pn2 != null, "SP5e: popup 'Can't breathe' berulang setiap 5 s")
	await _bersih_popup("Can't breathe")
	_set_equip(pemain, "item_0039", "item_0038")
	status.call("_langkah_tempatan", 5.2)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"SP5f: popup berhenti bila suit + helmet dipakai dan masih elok")
	_set_equip(pemain, "", "item_0038")
	status.call("_langkah_tempatan", 0.2)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") != null,
		"SP5g: popup muncul semula di luar zon tanpa helmet")
	await _bersih_popup("Can't breathe")
	pemain.global_position = POS_GATE
	status.call("_langkah_tempatan", 5.2)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"SP5h: popup berhenti di zon selamat (The Gate)")
	_set_equip(pemain, "", "")
	await _bersih_popup("Can't breathe")

	# 5c) Isian semula Oxygen di The Gate/Ant Island: suit + helmet berdura.
	status.set_process(false)
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	pemain.global_position = POS_GATE
	status.set("oxygen", 0.0)
	status.set("_baki_oxygen", 2.5)
	status.set("_masa_amaran_nafas", -1.0)
	status.call("_langkah_tempatan", 2.5)
	var ox_gate_mid: float = float(status.get("oxygen"))
	_semak(is_equal_approx(ox_gate_mid, 50.0)
			and is_equal_approx(float(status.get("_baki_oxygen")), 0.0),
		"SP5i: Gate suit+helmet isi 0 -> 50 dalam 2.5 s (%.2f)" % ox_gate_mid)
	status.call("_langkah_tempatan", 2.5)
	_semak(is_equal_approx(float(status.get("oxygen")), 100.0),
		"SP5j: Gate suit+helmet isi penuh 100 dalam 5 s")
	status.call("_langkah_tempatan", 1.5)
	_semak(is_equal_approx(float(status.get("oxygen")), 100.0),
		"SP5k: kekal 100 selagi syarat dipenuhi")

	pemain.global_position = POS_ANT
	status.set("oxygen", 20.0)
	status.set("_baki_oxygen", 0.0)
	status.call("_langkah_tempatan", 2.5)
	_semak(is_equal_approx(float(status.get("oxygen")), 70.0),
		"SP5l: Ant Island 20 -> 70 dalam 2.5 s (%.2f)" % float(status.get("oxygen")))
	status.call("_langkah_tempatan", 2.5)
	_semak(is_equal_approx(float(status.get("oxygen")), 100.0),
		"SP5m: Ant Island 5 s ke 100")

	# Syarat tidak lengkap atau durability 0: tiada isian.
	pemain.global_position = POS_GATE
	_set_equip(pemain, "", "")
	status.set("oxygen", 20.0)
	status.call("_langkah_tempatan", 3.0)
	_semak(is_equal_approx(float(status.get("oxygen")), 20.0),
		"SP5n: tiada gear tiada isian")
	_set_equip(pemain, "item_0039", "")
	status.set("oxygen", 20.0)
	status.call("_langkah_tempatan", 3.0)
	_semak(is_equal_approx(float(status.get("oxygen")), 20.0),
		"SP5o: helmet sahaja tiada isian")
	_set_equip(pemain, "", "item_0038")
	status.set("oxygen", 20.0)
	status.call("_langkah_tempatan", 3.0)
	_semak(is_equal_approx(float(status.get("oxygen")), 20.0),
		"SP5p: suit sahaja tiada isian")
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	EquipAuroraRef.set_dura(pemain, "head", 0)
	status.set("oxygen", 20.0)
	status.call("_langkah_tempatan", 3.0)
	_semak(is_equal_approx(float(status.get("oxygen")), 20.0),
		"SP5q: helmet durability 0 tiada isian")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 0)
	status.set("oxygen", 20.0)
	status.call("_langkah_tempatan", 3.0)
	_semak(is_equal_approx(float(status.get("oxygen")), 20.0),
		"SP5r: suit durability 0 tiada isian")
	EquipAuroraRef.set_dura(pemain, "body", 100)
	# Gear lengkap berdura: isian 20/s di Bee Biome, angkasa dan asteroid.
	for zon in [["Bee", POS_BEE], ["Angkasa", POS_ANGKASA], ["Asteroid", POS_ASTEROID]]:
		EquipAuroraRef.set_dura(pemain, "head", 100)
		EquipAuroraRef.set_dura(pemain, "body", 100)
		pemain.global_position = zon[1]
		status.set("oxygen", 20.0)
		status.set("_baki_oxygen", 0.0)
		status.call("_langkah_tempatan", 2.5)
		var ox_z_mid: float = float(status.get("oxygen"))
		status.call("_langkah_tempatan", 2.5)
		var ox_z_penuh: float = float(status.get("oxygen"))
		status.call("_langkah_tempatan", 1.5)
		var ox_z_kekal: float = float(status.get("oxygen"))
		_semak(is_equal_approx(ox_z_mid, 70.0) and is_equal_approx(ox_z_penuh, 100.0)
				and is_equal_approx(ox_z_kekal, 100.0),
			"SP5s: suit + helmet isi semula di %s 20 -> 70 -> 100 (%.2f, %.2f, %.2f)" % [
				zon[0], ox_z_mid, ox_z_penuh, ox_z_kekal])
	# Durability 0: isian berhenti di asteroid, angkasa dan Bee Biome.
	for zon in [["Asteroid", POS_ASTEROID], ["Angkasa", POS_ANGKASA], ["Bee", POS_BEE]]:
		pemain.global_position = zon[1]
		EquipAuroraRef.set_dura(pemain, "head", 100)
		EquipAuroraRef.set_dura(pemain, "body", 100)
		EquipAuroraRef.set_dura(pemain, "head", 0)
		status.set("oxygen", 20.0)
		status.set("_baki_oxygen", 0.0)
		status.call("_langkah_tempatan", 3.0)
		var ox_h0: float = float(status.get("oxygen"))
		EquipAuroraRef.set_dura(pemain, "head", 100)
		EquipAuroraRef.set_dura(pemain, "body", 0)
		status.set("oxygen", 20.0)
		status.call("_langkah_tempatan", 3.0)
		var ox_b0: float = float(status.get("oxygen"))
		_semak(is_equal_approx(ox_h0, 20.0) and is_equal_approx(ox_b0, 20.0),
			"SP5s2: durability 0 hentikan isian di %s (helmet=%.2f, suit=%.2f)" % [
				zon[0], ox_h0, ox_b0])
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)

	# Popup berhenti bila isian semula bermula di zon selamat.
	pemain.global_position = POS_ANGKASA
	_set_equip(pemain, "item_0039", "")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	status.set("oxygen", 60.0)
	status.set("_baki_oxygen", 0.0)
	status.set("_masa_amaran_nafas", -1.0)
	await _bersih_popup("Can't breathe")
	status.call("_langkah_tempatan", 0.1)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") != null,
		"SP5t: popup 'Can't breathe' muncul sebelum isian")
	# Popup berhenti bila isian bermula di asteroid/angkasa dengan gear lengkap.
	pemain.global_position = POS_ASTEROID
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	var ox_sebelum_isi: float = float(status.get("oxygen"))
	status.call("_langkah_tempatan", 2.5)
	await _tunggu(1200)
	_semak(float(status.get("oxygen")) > ox_sebelum_isi
			and _popup_dengan_teks("Can't breathe") == null,
		"SP5t2: popup 'Can't breathe' berhenti dan Oxygen diisi di asteroid (%.2f -> %.2f)" % [
			ox_sebelum_isi, float(status.get("oxygen"))])
	status.call("_langkah_tempatan", 5.2)
	await _tunggu(150)
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"SP5t3: tiada popup semasa isian kekal di asteroid")
	await _bersih_popup("Can't breathe")
	pemain.global_position = POS_GATE
	_set_equip(pemain, "item_0039", "item_0038")
	EquipAuroraRef.set_dura(pemain, "body", 100)
	status.call("_langkah_tempatan", 5.5)
	await get_tree().process_frame
	_semak(is_equal_approx(float(status.get("oxygen")), 100.0)
			and _popup_dengan_teks("Can't breathe") == null,
		"SP5u: popup berhenti dan Oxygen 100 semasa isian di The Gate")
	status.call("_langkah_tempatan", 5.2)
	await get_tree().process_frame
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"SP5v: tiada popup semasa Oxygen kekal 100")
	_set_equip(pemain, "", "")
	await _bersih_popup("Can't breathe")

	# 6) Perlindungan lengkap habis ~2 minit (pecut melalui langkah SP).
	pemain.global_position = POS_ANGKASA
	await _tunggu(80)
	status.set_process(false)
	status.set("oxygen", 100.0)
	status.set("_baki_oxygen", 0.0)
	hc.set("hp", 5)
	status.call("_langkah_tempatan", 119.9)
	_semak(float(status.get("oxygen")) > 0.0 and float(status.get("oxygen")) < 0.2
		and int(hc.get("hp")) == 5,
		"SP6: 119.9 s Oxygen belum habis (%.3f)" % float(status.get("oxygen")))
	status.call("_langkah_tempatan", 0.1)
	_semak(float(status.get("oxygen")) == 0.0 and int(hc.get("hp")) == 5,
		"SP7: 120 s Oxygen habis, HP belum ditolak")
	status.call("_langkah_tempatan", 4.8)
	_semak(int(hc.get("hp")) == 5, "SP8: belum 5 s selepas habis, HP kekal")
	status.call("_langkah_tempatan", 0.2)
	_semak(int(hc.get("hp")) == 4, "SP9: tick pertama tolak 1 HP (HP=%d)" % int(hc.get("hp")))
	await _tunggu(80)
	var p1 := _popup_dengan_teks("HP -1 due to oxygen")
	_semak(p1 != null, "SP10: popup 'HP -1 due to oxygen' muncul")
	# Bersihkan popup dari ujian pecut sebelum ujian masa nyata.
	if p1 != null and is_instance_valid(p1):
		p1.queue_free()
	await _bersih_popup("Can't breathe")
	status.set_process(true)

	# 7) Masa nyata: Oxygen 0 tolak 1 HP setiap 5 s + popup merah.
	hc.set("max_hp", 5)
	hc.set("hp", 5)
	hc.set("is_dead", false)
	status.set("hunger", 20.0)
	status.set("thirsty", 20.0)
	status.set("oxygen", 0.0)
	status.set("_baki_oxygen", 0.0)
	await _tunggu(500)
	_semak(_popup_dengan_teks("HP -1 due to oxygen") == null and int(hc.get("hp")) == 5,
		"SP11: tiada popup serta-merta sebelum 5 s")
	var t0 := Time.get_ticks_msec()
	var pop := await _tunggu_popup("HP -1 due to oxygen", 7500)
	var dt := Time.get_ticks_msec() - t0
	_semak(pop != null and dt >= 3800 and dt <= 6200 and int(hc.get("hp")) == 4,
		"SP12: tick pertama ~5 s tolak 1 HP (%.1f s, HP=%d)" % [float(dt) / 1000.0, int(hc.get("hp"))])
	await _semak_popup_merah(pop, "HP -1 due to oxygen", pemain, "SP13")
	var pop2 := await _tunggu_popup("HP -1 due to oxygen", 7500)
	_semak(pop2 != null and int(hc.get("hp")) == 3,
		"SP14: tick kedua ~5 s tolak 1 HP lagi (HP=%d)" % int(hc.get("hp")))
	if pop2 != null and is_instance_valid(pop2):
		pop2.queue_free()

	# 8) Simpan/muat dan reset.
	status.set_process(false)
	status.set("oxygen", 37.5)
	status.set("_baki_oxygen", 2.25)
	var data: Dictionary = status.call("data_simpan")
	_semak(is_equal_approx(float(data.get("oxygen", -1.0)), 37.5)
		and is_equal_approx(float(data.get("baki_oxygen", -1.0)), 2.25),
		"SP15: data_simpan menyimpan oxygen dan baki")
	status.set("oxygen", 100.0)
	status.set("_baki_oxygen", 0.0)
	status.call("pakai_data_save", data)
	_semak(is_equal_approx(float(status.get("oxygen")), 37.5)
		and is_equal_approx(float(status.get("_baki_oxygen")), 2.25),
		"SP16: pakai_data_save memulihkan oxygen dan baki (%.2f, %.2f)" % [
			float(status.get("oxygen")), float(status.get("_baki_oxygen"))])
	status.call("reset_penuh")
	_semak(is_equal_approx(float(status.get("oxygen")), 100.0)
		and is_equal_approx(float(status.get("_baki_oxygen")), 0.0),
		"SP17: reset_penuh penuhkan Oxygen 100 dan baki 0")
	cl.queue_free()

# ==========================================================
# MP
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_vital_mp(oxygen: float, hp: int = 5, lokasi: Variant = null,
		hunger: float = 100.0, thirsty: float = 100.0,
		peralatan: Dictionary = {}, dura: Dictionary = {}) -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var vital := {}
	vital[_email] = {
		"hp": hp, "max_hp": 5, "mati": false,
		"tenaga": 100.0, "max_energy": 100.0,
		"hunger": hunger, "thirsty": thirsty,
		"oxygen": oxygen, "baki_oxygen": 0.0,
	}
	var f := FileAccess.open(dir + "/pemain_vital.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(vital))
		f.close()
	if lokasi != null:
		var loc := {}
		var rekod_lok: Dictionary = (lokasi as Dictionary).duplicate()
		if not peralatan.is_empty():
			rekod_lok["peralatan"] = peralatan.duplicate()
			rekod_lok["aurora"] = 3
			rekod_lok["peralatan_dura"] = dura.duplicate()
		loc[_email] = rekod_lok
		var fl := FileAccess.open(dir + "/pemain_lokasi.json", FileAccess.WRITE)
		if fl != null:
			fl.store_string(JSON.stringify(loc))
			fl.close()
	var fi := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if fi != null:
		var inv := {}
		inv[_email] = []
		fi.store_string(JSON.stringify(inv))
		fi.close()

func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
	]), false)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _on_init_data(_data = null) -> void:
	_init = true

func _on_vital(v) -> void:
	if typeof(v) != TYPE_DICTIONARY:
		return
	_vital_terakhir = v.duplicate(true)
	if int(v.get("hp", 5)) < 5:
		_hp_turun = true

func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _status_mp():
	var p := _pemain_mp()
	if p == null:
		return null
	return p.get_node_or_null("StatusPemain")

func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init_data):
		NetworkManager.init_received.connect(_on_init_data)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "OxygenTest")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 12000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var siap: bool = await _tunggu_syarat(9000, func():
		return _level != null and _pemain_mp() != null and _status_mp() != null)
	return siap

func _putus_dan_tutup_level() -> void:
	NetworkManager.putuskan()
	await _tunggu(500)
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		_level = null
	await _tunggu(300)

func _ke_angkasa_mp(pos: Vector2, base: bool = false) -> void:
	var pemain := _pemain_mp()
	if pemain == null:
		return
	var sm = pemain.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("BaseState" if base else "AngkasaState"))
	await get_tree().process_frame
	pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	sm.set_physics_process(false)
	pemain.set_physics_process(false)
	await _tunggu(250)

func _mp_oxygen() -> float:
	return float(NetworkManager.vital_tersimpan.get("oxygen", -1.0))

func _semak_hud_mp(status, awalan: String, jangka: float) -> void:
	await _tunggu(100)
	var cl := CanvasLayer.new()
	cl.name = "CanvasLayerHudMP"
	add_child(cl)
	var panel = PanelRef.new()
	cl.add_child(panel)
	await _tunggu(120)
	var nilai := panel.find_child("Nilai_Oxygen", true, false) as Label
	var bar := panel.find_child("Fill_Oxygen", true, false) as ProgressBar
	var label := panel.find_child("Label_Oxygen", true, false) as Label
	var isi = bar.get_theme_stylebox("fill") if bar != null else null
	_semak(bar != null and label != null and nilai != null
		and label.text == "Oxygen" and isi is StyleBoxFlat
		and (isi as StyleBoxFlat).bg_color.is_equal_approx(Color(1, 1, 1, 1)),
		"%s: bar Oxygen putih dan label English" % awalan)
	var semasa: float = float(status.get("oxygen")) if status != null else -1.0
	var beza: float = absf(float(nilai.text.split(" /")[0]) - semasa) if nilai != null else 999.0
	_semak(nilai != null and nilai.text.ends_with(" / 100.0") and beza <= 1.0,
		"%s: nilai HUD ikut status (%.2f, teks '%s')" % [
			awalan, semasa, nilai.text if nilai != null else "-"])
	cl.queue_free()
	await get_tree().process_frame

func _tunggu_muat_mp() -> bool:
	var ok := await _tunggu_syarat(6000, func():
		return _status_mp() != null and _pemain_mp() != null and not NetworkManager.vital_tersimpan.is_empty())
	if not ok:
		return false
	# Tunggu MultiplayerWorld memakai posisi/lokasi tersimpan dan mula hantar pos.
	var mw = _level.get_node_or_null("MultiplayerWorld")
	await _tunggu_syarat(3500, func():
		return mw != null and bool(mw.get("_pos_tersimpan_dipaka")))
	await _tunggu(250)
	return true

func _semak_tak_susut_mp(pos: Vector2, label: String, awalan: String, base: bool = false) -> void:
	var pemain := _pemain_mp()
	if pemain == null:
		_semak(false, "%s: pemain wujud" % awalan)
		return
	await _ke_angkasa_mp(pos, base)
	await _tunggu(350)
	var ox0 := _mp_oxygen()
	var kl0: float = float(_status_mp().get("oxygen"))
	await _tunggu(1600)
	var ox1 := _mp_oxygen()
	var kl1: float = float(_status_mp().get("oxygen"))
	_semak(absf(ox1 - ox0) < 0.05 and absf(kl1 - kl0) < 0.05,
		"%s: tidak susut di %s (server %.2f -> %.2f, klien %.2f -> %.2f)" % [
			awalan, label, ox0, ox1, kl0, kl1])

func _semak_isi_mp(pos: Vector2, label: String, awalan: String, base: bool = false) -> void:
	var pemain := _pemain_mp()
	if pemain == null:
		_semak(false, "%s: pemain wujud" % awalan)
		return
	await _ke_angkasa_mp(pos, base)
	var ox0 := _mp_oxygen()
	await _tunggu(1200)
	var ox1 := _mp_oxygen()
	var kl1: float = float(_status_mp().get("oxygen"))
	_semak(ox1 > ox0 + 0.5 and ox1 <= 100.01 and absf(kl1 - ox1) < 0.9,
		"%s: isi semula di %s (server %.2f -> %.2f, klien %.2f)" % [
			awalan, label, ox0, ox1, kl1])

func _semak_susut_mp(pos: Vector2, label: String, awalan: String, base: bool = false) -> void:
	var pemain := _pemain_mp()
	if pemain == null:
		_semak(false, "%s: pemain wujud" % awalan)
		return
	await _ke_angkasa_mp(pos, base)
	await _tunggu(350)
	var ox0 := _mp_oxygen()
	await _tunggu(1500)
	var ox1 := _mp_oxygen()
	var kl1: float = float(_status_mp().get("oxygen"))
	_semak(ox0 - ox1 > 0.8 and absf(kl1 - ox1) < 0.9,
		"%s: masih susut di %s (server %.2f -> %.2f, klien %.2f)" % [
			awalan, label, ox0, ox1, kl1])

func _uji_mp() -> void:
	await _semak_static()
	_email = "oxygen.mp.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_vital_mp(100.0)
	NetworkManager.vital_update.connect(_on_vital)
	_mula_server()
	await _tunggu(5000)
	var siap := await _sambung_dan_muat_level()
	_semak(siap, "MP0: klien bersambung dan level dimuat")
	if not siap:
		_henti_server()
		return
	var ok_muat := await _tunggu_muat_mp()
	var status = _status_mp()
	var hc = _pemain_mp().get_node_or_null("HealthComponent")
	_semak(ok_muat and status != null and is_equal_approx(_mp_oxygen(), 100.0)
		and is_equal_approx(float(status.get("oxygen")), 100.0),
		"MP1: vital awal server dan klien Oxygen 100 (server %.2f, klien %.2f)" % [
			_mp_oxygen(), float(status.get("oxygen")) if status != null else -1.0])
	await _semak_hud_mp(status, "MPUI", 100.0)

	# 1) Susut di angkasa tanpa perlindungan; klien ikut server.
	var pemain := _pemain_mp()
	await _ke_angkasa_mp(POS_ANGKASA)
	var nafas1 := await _tunggu_popup("Can't breathe", 2500)
	_semak(nafas1 != null,
		"MP1b: popup 'Can't breathe' muncul bila Oxygen mula susut (server->klien)")
	await _semak_popup_merah(nafas1, "Can't breathe", pemain, "MP1c")
	var t_nafas := Time.get_ticks_msec()
	var nafas2 := await _tunggu_popup("Can't breathe", 7000)
	var dt_nafas := Time.get_ticks_msec() - t_nafas
	_semak(nafas2 != null and dt_nafas >= 2500 and dt_nafas <= 6000,
		"MP1d: popup 'Can't breathe' berulang setiap ~5 s (%.1f s)" % (float(dt_nafas) / 1000.0))
	await _bersih_popup("Can't breathe")
	await _tunggu(350)
	var ox0 := _mp_oxygen()
	await _tunggu(1800)
	var ox1 := _mp_oxygen()
	var kl1: float = float(status.get("oxygen"))
	_semak(ox0 - ox1 > 1.0 and absf(kl1 - ox1) < 0.9,
		"MP2: Oxygen susut di angkasa di server dan klien ikut (server %.2f -> %.2f, klien %.2f)" % [
			ox0, ox1, kl1])
	await _semak_hud_mp(status, "MPUI2", kl1)

	# 2) Helmet sahaja masih susut.
	EquipAuroraRef.set_item(pemain, "head", "item_0039")
	EquipAuroraRef.set_item(pemain, "body", "")
	await _semak_susut_mp(POS_ANGKASA, "angkasa (helmet sahaja)", "MP3")

	# 3) Suit sahaja masih susut.
	EquipAuroraRef.set_item(pemain, "head", "")
	EquipAuroraRef.set_item(pemain, "body", "item_0038")
	await _semak_susut_mp(POS_ANGKASA, "angkasa (suit sahaja)", "MP4")

	# 4) Helmet + suit lengkap: tidak susut dan Oxygen diisi semula.
	await _tunggu(2500)
	EquipAuroraRef.set_item(pemain, "head", "item_0039")
	EquipAuroraRef.set_item(pemain, "body", "item_0038")
	await _semak_isi_mp(POS_ANGKASA, "angkasa (helmet + suit)", "MP5")
	await _bersih_popup("Can't breathe")
	await _tunggu(5300)
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"MP5e: popup 'Can't breathe' berhenti bila suit + helmet dipakai")

	# 5) Asteroid (BaseState): tanpa perlindungan susut; satu bahagian masih
	# susut; suit + helmet sahaja Oxygen kekal.
	EquipAuroraRef.set_item(pemain, "head", "")
	EquipAuroraRef.set_item(pemain, "body", "")
	await _semak_susut_mp(POS_ASTEROID, "asteroid (tiada perlindungan)", "MP5a", true)
	EquipAuroraRef.set_item(pemain, "head", "item_0039")
	EquipAuroraRef.set_item(pemain, "body", "")
	await _semak_susut_mp(POS_ASTEROID, "asteroid (helmet sahaja)", "MP5b", true)
	EquipAuroraRef.set_item(pemain, "head", "")
	EquipAuroraRef.set_item(pemain, "body", "item_0038")
	await _semak_susut_mp(POS_ASTEROID, "asteroid (suit sahaja)", "MP5c", true)
	await _tunggu(2500)
	EquipAuroraRef.set_item(pemain, "head", "item_0039")
	EquipAuroraRef.set_item(pemain, "body", "item_0038")
	await _semak_isi_mp(POS_ASTEROID, "asteroid (helmet + suit)", "MP5d", true)

	# 5b) Zon beroksigen: tidak susut.
	EquipAuroraRef.set_item(pemain, "head", "")
	EquipAuroraRef.set_item(pemain, "body", "")
	await _semak_tak_susut_mp(POS_GATE, "The Gate", "MP6")
	await _bersih_popup("Can't breathe")
	await _tunggu(5300)
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"MP6b: popup 'Can't breathe' berhenti di zon selamat (The Gate)")
	await _semak_tak_susut_mp(POS_ANT, "Ant Island", "MP7")
	await _semak_tak_susut_mp(POS_BEE, "Bee Biome", "MP8")

	# Kembali ke angkasa (simpan posisi angkasa untuk ujian kekal).
	await _ke_angkasa_mp(POS_ANGKASA)
	await _tunggu(500)
	var ox_saved := _mp_oxygen()
	await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(800)

	# 6) State kekal di server selepas restart dan reconnect (snapshot join).
	_mula_server()
	await _tunggu(5000)
	_init = false
	var siap2 := await _sambung_dan_muat_level()
	_semak(siap2, "MP9: reconnect selepas restart server berjaya")
	if siap2:
		var ok2 := await _tunggu_muat_mp()
		var status2 = _status_mp()
		var ox2 := _mp_oxygen()
		_semak(ok2 and ox2 > 0.0 and ox2 <= ox_saved + 0.1 and ox2 >= ox_saved - 4.0,
			"MP10: Oxygen kekal di server selepas reconnect (%.2f -> %.2f)" % [ox_saved, ox2])
		await _tunggu(1200)
		var ox3 := _mp_oxygen()
		_semak(status2 != null and absf(float(status2.get("oxygen")) - ox3) < 0.9,
			"MP11: klien terima snapshot Oxygen selepas join lewat (server %.2f, klien %.2f)" % [
				ox3, float(status2.get("oxygen")) if status2 != null else -1.0])
		var p2 = _pemain_mp()
		var sm2 = p2.get_node_or_null("StateMachine") if p2 != null else null
		var state2 := ""
		if sm2 != null and sm2.get("state_sekarang") != null:
			state2 = str((sm2.get("state_sekarang") as Node).name)
		_semak(state2 == "AngkasaState",
			"MP11b: state angkasa masih kekal melalui simpan/join lewat (%s)" % state2)
		await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(800)

	# 7) Oxygen 0 di server: tolak 1 HP setiap 5 s + popup merah.
	_email = "oxygen.tick.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_vital_mp(0.0, 5, {"x": POS_ANGKASA.x, "y": POS_ANGKASA.y, "state": "angkasa"}, 20.0, 20.0)
	_hp_turun = false
	_mula_server()
	await _tunggu(5000)
	_init = false
	var siap3 := await _sambung_dan_muat_level()
	_semak(siap3, "MP12: klien tick bersambung")
	if not siap3:
		_henti_server()
		return
	var ok3 := await _tunggu_muat_mp()
	var status3 = _status_mp()
	var pemain3 := _pemain_mp()
	_semak(ok3 and status3 != null and is_equal_approx(_mp_oxygen(), 0.0)
		and int(NetworkManager.vital_tersimpan.get("hp", -1)) == 5,
		"MP13: vital awal server Oxygen 0 HP 5 (ox=%.2f hp=%s)" % [
			_mp_oxygen(), str(NetworkManager.vital_tersimpan.get("hp"))])
	var pop := await _tunggu_popup("HP -1 due to oxygen", 8500)
	if pop != null:
		var akhir_hp1 := Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < akhir_hp1 and (int(NetworkManager.vital_tersimpan.get("hp", -1)) != 4 or int(pemain3.get_node("HealthComponent").get("hp")) != 4):
			await get_tree().process_frame
	_semak(pop != null and int(NetworkManager.vital_tersimpan.get("hp", -1)) == 4
		and int(pemain3.get_node("HealthComponent").get("hp")) == 4 and _hp_turun,
		"MP14: tick pertama tolak 1 HP di server dan klien (server hp=%s, klien hp=%s)" % [
			str(NetworkManager.vital_tersimpan.get("hp")),
			str(pemain3.get_node("HealthComponent").get("hp"))])
	await _semak_popup_merah(pop, "HP -1 due to oxygen", pemain3, "MP15")
	_semak(is_equal_approx(float(status3.get("oxygen")), 0.0)
		and is_equal_approx(_mp_oxygen(), 0.0), "MP16: Oxygen kekal 0 di server dan klien")
	var pop2 := await _tunggu_popup("HP -1 due to oxygen", 8000)
	if pop2 != null:
		var akhir_hp2 := Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < akhir_hp2 and int(NetworkManager.vital_tersimpan.get("hp", -1)) != 3:
			await get_tree().process_frame
	_semak(pop2 != null and int(NetworkManager.vital_tersimpan.get("hp", -1)) == 3,
		"MP17: tick kedua ~5 s tolak 1 HP lagi (server hp=%s)" % str(
			NetworkManager.vital_tersimpan.get("hp")))
	if pop2 != null and is_instance_valid(pop2):
		pop2.queue_free()
	await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(300)

	# 8) Isian semula Oxygen di The Gate (MP): server & klien sama, 5 s linear.
	_email = "oxygen.refill.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_vital_mp(20.0, 5, {"x": POS_ANGKASA.x, "y": POS_ANGKASA.y, "state": "angkasa"})
	_mula_server()
	await _tunggu(5000)
	_init = false
	var siap4 := await _sambung_dan_muat_level()
	_semak(siap4, "MP18: klien sambung untuk ujian isian Oxygen")
	if not siap4:
		_henti_server()
		return
	var ok4 := await _tunggu_muat_mp()
	var pemain4 := _pemain_mp()
	var status4 = _status_mp()
	_semak(ok4 and pemain4 != null and status4 != null,
		"MP18b: pemain dan status MP tersedia")
	if pemain4 == null or status4 == null:
		await _putus_dan_tutup_level()
		_henti_server()
		return
	# Mulakan susutan/popup di angkasa, kemudian pindah ke The Gate.
	var nafas_awal := await _tunggu_popup("Can't breathe", 6500)
	_semak(nafas_awal != null, "MP19: popup 'Can't breathe' muncul sebelum isian")
	await _bersih_popup("Can't breathe")
	await _ke_angkasa_mp(POS_GATE, true)
	await _tunggu(500)
	await _bersih_popup("Can't breathe")
	# Tiada gear / helmet sahaja: tiada isian di The Gate.
	var ox_tanpa := _mp_oxygen()
	await _tunggu(1200)
	_semak(absf(_mp_oxygen() - ox_tanpa) < 0.05,
		"MP20: tiada gear di The Gate tiada isian (%.2f -> %.2f)" % [ox_tanpa, _mp_oxygen()])
	EquipAuroraRef.set_item(pemain4, "head", "item_0039")
	EquipAuroraRef.set_item(pemain4, "body", "")
	await _tunggu(500)
	var ox_helm := _mp_oxygen()
	await _tunggu(1000)
	_semak(absf(_mp_oxygen() - ox_helm) < 0.05,
		"MP21: helmet sahaja di The Gate tiada isian (%.2f -> %.2f)" % [ox_helm, _mp_oxygen()])
	# Pakai suit + helmet: Oxygen naik linear ke 100 dalam 5 s.
	EquipAuroraRef.set_item(pemain4, "body", "item_0038")
	var tunggu_mula := Time.get_ticks_msec() + 2000
	var ox_awal := _mp_oxygen()
	while Time.get_ticks_msec() < tunggu_mula and _mp_oxygen() <= ox_awal + 0.5:
		await get_tree().process_frame
	var ox_naik := _mp_oxygen()
	_semak(ox_naik > ox_awal + 0.5,
		"MP22: isian bermula dengan suit + helmet di The Gate (%.2f -> %.2f)" % [ox_awal, ox_naik])
	var t_a := Time.get_ticks_msec()
	var ox_a := _mp_oxygen()
	await _tunggu(2500)
	var ox_b := _mp_oxygen()
	var kl_b: float = float(status4.get("oxygen"))
	_semak(absf((ox_b - ox_a) - 50.0) <= 5.0 and absf(kl_b - ox_b) <= 1.0,
		"MP23: kadar isian ~20/s dan klien ikut server (%.2f -> %.2f, klien %.2f)" % [ox_a, ox_b, kl_b])
	var sisa_masa := maxf((100.0 - ox_a) / 20.0, 0.0)
	var akhir_penuh := await _tunggu_syarat(4500, func(): return _mp_oxygen() >= 99.9)
	var masa_penuh := float(Time.get_ticks_msec() - t_a) / 1000.0
	_semak(akhir_penuh and absf(masa_penuh - sisa_masa) <= 1.2,
		"MP24: capai 100 ikut kadar linear 5 s (jangka %.2f s, dapat %.2f s)" % [sisa_masa, masa_penuh])
	await _tunggu(1000)
	var kl_penuh: float = float(status4.get("oxygen"))
	_semak(is_equal_approx(_mp_oxygen(), 100.0) and absf(kl_penuh - 100.0) <= 0.6,
		"MP25: kekal 100 di server dan klien (server %.2f, klien %.2f)" % [_mp_oxygen(), kl_penuh])
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"MP26: popup 'Can't breathe' berhenti semasa isian di zon selamat")
	await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(300)

	# 9) Isian semula di Bee Biome, asteroid dan angkasa dengan gear lengkap (MP).
	_email = "oxygen.refill2.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_vital_mp(0.0, 5, {"x": POS_BEE.x, "y": POS_BEE.y, "state": "base"},
		100.0, 100.0, {"head": "item_0039", "body": "item_0038"}, {"head": 100, "body": 100})
	_mula_server()
	await _tunggu(5000)
	_init = false
	var siap5 := await _sambung_dan_muat_level()
	_semak(siap5, "MP27: klien sambung untuk ujian isian Bee/asteroid/angkasa")
	if not siap5:
		_henti_server()
		return
	var ok5 := await _tunggu_muat_mp()
	var pemain5 := _pemain_mp()
	var status5 = _status_mp()
	_semak(ok5 and pemain5 != null and status5 != null
			and EquipAuroraRef.item_slot(pemain5, "head") == "item_0039"
			and EquipAuroraRef.item_slot(pemain5, "body") == "item_0038",
		"MP27b: pemain MP di Bee Biome dengan suit + helmet")
	if pemain5 == null or status5 == null:
		await _putus_dan_tutup_level()
		_henti_server()
		return
	var penuh_bee := await _tunggu_syarat(7500, func(): return _mp_oxygen() >= 99.9)
	await _tunggu(300)
	_semak(penuh_bee and absf(_mp_oxygen() - 100.0) <= 0.1
			and absf(float(status5.get("oxygen")) - 100.0) <= 1.0,
		"MP28: isian di Bee Biome 0 -> 100 dengan suit + helmet (server %.2f, klien %.2f)" % [
			_mp_oxygen(), float(status5.get("oxygen"))])
	# Asteroid: lepas helmet untuk turunkan Oxygen, kemudian pakai semula -> isi.
	await _ke_angkasa_mp(POS_ASTEROID, true)
	EquipAuroraRef.set_item(pemain5, "head", "")
	await _tunggu(3800)
	var ox_ast_turun := _mp_oxygen()
	await _bersih_popup("Can't breathe")
	EquipAuroraRef.set_item(pemain5, "head", "item_0039")
	var isi_ast := await _tunggu_syarat(3500, func(): return _mp_oxygen() >= 99.9)
	await _tunggu(250)
	_semak(ox_ast_turun < 99.5 and isi_ast
			and absf(float(status5.get("oxygen")) - 100.0) <= 1.0,
		"MP29: asteroid isi semula selepas gear lengkap (%.2f -> %.2f, klien %.2f)" % [
			ox_ast_turun, _mp_oxygen(), float(status5.get("oxygen"))])
	await _tunggu(5300)
	_semak(_popup_dengan_teks("Can't breathe") == null,
		"MP29b: popup 'Can't breathe' berhenti semasa isian di asteroid")
	# Angkasa: sama, turunkan Oxygen tanpa suit kemudian pakai semula.
	await _ke_angkasa_mp(POS_ANGKASA)
	EquipAuroraRef.set_item(pemain5, "body", "")
	await _tunggu(3800)
	var ox_ang_turun := _mp_oxygen()
	EquipAuroraRef.set_item(pemain5, "body", "item_0038")
	var isi_ang := await _tunggu_syarat(3500, func(): return _mp_oxygen() >= 99.9)
	await _tunggu(250)
	_semak(ox_ang_turun < 99.5 and isi_ang
			and absf(float(status5.get("oxygen")) - 100.0) <= 1.0,
		"MP30: angkasa isi semula selepas gear lengkap (%.2f -> %.2f, klien %.2f)" % [
			ox_ang_turun, _mp_oxygen(), float(status5.get("oxygen"))])
	await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(300)

	# 10) Durability 0 di asteroid (MP): isian berhenti.
	_email = "oxygen.dura0.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_vital_mp(20.0, 5, {"x": POS_ASTEROID.x, "y": POS_ASTEROID.y, "state": "base"},
		100.0, 100.0, {"head": "item_0039", "body": "item_0038"}, {"head": 0, "body": 100})
	_mula_server()
	await _tunggu(5000)
	_init = false
	var siap6 := await _sambung_dan_muat_level()
	_semak(siap6, "MP31: klien sambung untuk ujian durability 0")
	if siap6:
		var ok6 := await _tunggu_muat_mp()
		var status6 = _status_mp()
		var ox_d0 := _mp_oxygen()
		await _tunggu(2200)
		var ox_d1 := _mp_oxygen()
		var kl_d1: float = float(status6.get("oxygen")) if status6 != null else -1.0
		_semak(ok6 and absf(ox_d1 - ox_d0) < 0.05 and absf(kl_d1 - ox_d1) < 0.9
				and ox_d1 <= 20.1,
			"MP32: durability 0 hentikan isian di asteroid (server %.2f -> %.2f, klien %.2f)" % [
				ox_d0, ox_d1, kl_d1])
		await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(300)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
