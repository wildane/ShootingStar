extends Node2D

## Ujian headless: pistol sebagai item Weapon (item_0043).
## - Ikon dan sprite top-down dimuat dari aset yang dilampirkan.
## - Resipi Fabricator: 1 Steel sahaja; indeks sepadan dengan server MP.
## - Equip Gun ke slot Weapon menyimpan pistol (tidak nampak). Mengaktifkan
##   senjata menampilkan pistol di tangan; animasi ikut kepala sprite Base/
##   Angkasa dan skala sprite sedia ada.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const FABRICATOR_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const PISTOL_VISUAL := preload("res://scene/astro/PistolVisual.gd")
const ITEM_SCENE := preload("res://scene/Item/0043Pistol/0043Pistol.tscn")
const DefinisiRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const SHEET_IDLE := preload("res://assets/astronout/walk/astro_idle_base.png")
const SHEET_WALK := preload("res://assets/astronout/walk/astro_walk_base.png")
const SHEET_FLOAT_IDLE := preload("res://assets/astronout/walk/astro_float_idle.png")
const SHEET_FLOAT_MOVE := preload("res://assets/astronout/walk/astro_float_move.png")

const ID_PISTOL := "item_0043"
const IKON_PISTOL := "res://scene/Item/0043Pistol/Image_pistol.png"
const TOPDOWN_PISTOL := "res://scene/astro/pistol_topdown.png"
const SCENE_PISTOL := "res://scene/Item/0043Pistol/0043Pistol.tscn"

var lulus: bool = true
var _pemain: Node2D = null
var _panel = null


func _ready() -> void:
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


## Pecahan piksel badan sprite yang bertindih dengan kotak pistol (0..1).
## Kotak pistol dalam piksel bingkai: tebal 54, panjang 209 (selepas putaran).
func _tindih_badan(sprite: Node2D, sheet: Texture2D, fw: int, fh: int, pistol: Sprite2D) -> float:
	var pos_bingkai: Vector2 = pistol.position.rotated(-sprite.rotation) / absf(sprite.scale.x) \
		+ Vector2(fw * 0.5, fh * 0.5)
	var img: Image = sheet.get_image()
	var kiri: int = int(round(pos_bingkai.x - 27.0))
	var atas: int = int(round(pos_bingkai.y - 104.5))
	var kena := 0
	for y in range(atas, atas + 209):
		if y < 0 or y >= fh:
			continue
		for x in range(kiri, kiri + 54):
			if x < 0 or x >= img.get_width():
				continue
			if img.get_pixel(x, y).a > 0.12:
				kena += 1
	return float(kena) / float(54 * 209)


func _item_pistol() -> Dictionary:
	return {
		"id": ID_PISTOL,
		"nama": "Gun",
		"ikon": load(IKON_PISTOL) as Texture2D,
		"ikon_path": IKON_PISTOL,
		"scene_path": SCENE_PISTOL,
		"kuantiti": 1,
	}


func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)


func _buka_panel() -> Control:
	_panel = SHIP_PANEL.new()
	_panel.name = "PanelUjiPistol"
	add_child(_panel)
	_panel.sediakan(null, "pemain_tools_weapon")
	_panel.show_inventory()
	await _tunggu(120)
	return _panel


func _tutup_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	await _tunggu(80)


func _jalan() -> void:
	await _tunggu(60)

	# 1) Aset dan item pistol.
	_semak(ResourceLoader.exists(IKON_PISTOL) and ResourceLoader.exists(TOPDOWN_PISTOL)
			and ResourceLoader.exists(SCENE_PISTOL),
		"P1: aset ikon, sprite top-down dan scene item pistol wujud")
	var ikon := load(IKON_PISTOL) as Texture2D
	var topdown := load(TOPDOWN_PISTOL) as Texture2D
	_semak(ikon != null and topdown != null and ikon.get_size() == Vector2(256, 256)
			and topdown.get_size() == Vector2(256, 256),
		"P2: ikon dan sprite pistol 256x256 dimuatkan")
	var item := ITEM_SCENE.instantiate()
	_semak(str(item.get("id_barang")) == ID_PISTOL and str(item.get("nama_barang")) == "Gun"
			and item.get("ikon_barang") == ikon,
		"P3: scene item Gun ada id, nama dan ikon yang betul")
	item.free()

	# 2) Resipi Fabricator: 1 Steel, kad KadPistol, sepadan dengan server.
	var fab = FABRICATOR_SCENE.instantiate()
	add_child(fab)
	await _tunggu(160)
	var resipi: Array = fab.get("senarai_resipi")
	var idx_pistol := -1
	for i in resipi.size():
		if str((resipi[i] as Dictionary).get("nama", "")) == "Gun":
			idx_pistol = i
			break
	var resipi_ok := false
	if idx_pistol >= 0:
		var r: Dictionary = resipi[idx_pistol]
		var bahan: Array = r.get("bahan", [])
		var keluaran: Array = r.get("keluaran", [])
		resipi_ok = bahan.size() == 1 and str(bahan[0].get("id", "")) == "item_0009" \
			and int(bahan[0].get("kuantiti", 0)) == 1 and str(bahan[0].get("nama", "")) == "Steel" \
			and keluaran.size() == 1 and str(keluaran[0].get("id", "")) == ID_PISTOL \
			and int(keluaran[0].get("kuantiti", 0)) == 1 \
			and ResourceLoader.exists(str(keluaran[0].get("ikon", "")))
	_semak(idx_pistol >= 0 and resipi_ok,
		"P4: resipi Fabricator Gun kos 1 Steel sahaja (indeks %d)" % idx_pistol)
	var akar_fab := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	_semak(akar_fab != null and akar_fab.get_node_or_null("KadPistol") != null,
		"P5: kad KadPistol wujud dalam menu Fabricator")
	var peta_srv: Dictionary = (load("res://server/server_resipi.gd") as Script).get_script_constant_map()
	var resipi_srv: Array = peta_srv.get("FABRICATOR_RESIPI", [])
	var srv_ok: bool = resipi_srv.size() == resipi.size() and idx_pistol >= 0 \
		and idx_pistol < resipi_srv.size() \
		and str(((resipi_srv[idx_pistol] as Dictionary).get("keluaran", [{}])[0] as Dictionary).get("id", "")) == ID_PISTOL
	_semak(srv_ok, "P6: indeks resipi Gun sepadan dengan FABRICATOR_RESIPI server (%d/%d)" % [resipi_srv.size(), resipi.size()])
	fab.queue_free()
	await _tunggu(100)

	# 3) Slot Weapon: pistol jadi anak pemain dan ikut arah/skala sprite.
	_pemain = ASTRO_SCENE.instantiate() as Node2D
	_pemain.set_meta("local", true)
	add_child(_pemain)
	await _tunggu(160)
	_set_inv([_item_pistol()])
	var panel := await _buka_panel()
	_semak(SHIP_PANEL._jenis_slot_tool(ID_PISTOL) == false
			and SHIP_PANEL._jenis_slot_tool("drone_ringan") == false
			and SHIP_PANEL._jenis_slot_tool("item_0009") == true,
		"P7: Pistol dan dron dikelaskan Weapon; item lain kekal Tool")
	panel.call("_pilih_untuk_slot_tool_weapon", _item_pistol())
	await _tunggu(100)
	_semak(str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_PISTOL
			and str(panel.call("id_slot_tool_weapon", "left_hand")) == ""
			and str(panel.call("id_slot_tool_weapon", "drone")) == "",
		"P8: pistol auto masuk Right Hand dahulu (Drone kosong)")
	var pistol := _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak((pistol == null or not pistol.visible)
			and PISTOL_VISUAL.senjata_aktif(_pemain) == "",
		"P9a: pistol tidak nampak di tangan selepas equip Gun")
	EquipSenjataRef.set_senjata_aktif(_pemain, ID_PISTOL)
	await _tunggu(40)
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(pistol != null and pistol.get_parent() == _pemain and pistol.visible
			and pistol.texture == topdown and PISTOL_VISUAL.senjata_aktif(_pemain) == ID_PISTOL
			and EquipSenjataRef.pistol_aktif(_pemain),
		"P9b: aktifkan senjata -> pistol menjadi anak pemain, tekstur top-down dan kelihatan")

	var sprite_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	var sprite_angkasa := _pemain.get_node_or_null("SpriteAngkasa") as Node2D
	if pistol != null and sprite_base != null:
		var walk_script = sprite_base.get_script()
		if walk_script != null:
			sprite_base.set_process(false)
		sprite_base.texture = SHEET_IDLE
		sprite_base.frame = 0
		sprite_base.rotation = -PI * 0.5
		await _tunggu(50)
		var arah_kanan: bool = absf(angle_difference(pistol.rotation, 0.0)) < 0.01
		# Menghadap kanan (rotation -90°): tangan kanan di sisi bawah skrin.
		var pos_kanan: bool = pistol.position.y > 4.0
		sprite_base.rotation = 0.0
		sprite_base.texture = SHEET_IDLE
		sprite_base.frame = 0
		pistol.call("_kemas_kini")
		await _tunggu(50)
		var ikut_bawah: bool = absf(angle_difference(pistol.rotation, PI * 0.5)) < 0.01
		var skala_ikut: bool = pistol.scale.is_equal_approx(sprite_base.scale)
		var tindih_bawah: float = _tindih_badan(sprite_base, SHEET_IDLE, 400, 330, pistol)
		_semak(arah_kanan and pos_kanan and ikut_bawah and skala_ikut and tindih_bawah < 0.10,
			"P10: pistol di kanan pemain, ikut putaran/skala, di luar badan (tindih %.1f%%, %s)" % [
				tindih_bawah * 100.0, str(pistol.position)])
		# Kepala beranimasi: pistol ikut sudut dan anjakan kepala setiap bingkai.
		sprite_base.texture = SHEET_WALK
		sprite_base.frame = 0
		pistol.call("_kemas_kini")
		var pos_f0: Vector2 = pistol.position
		var rot_f0: float = pistol.rotation
		sprite_base.frame = 1
		pistol.call("_kemas_kini")
		var sudut_walk: float = deg_to_rad(float(
			DefinisiRef.ANIMASI_BAHAGIAN["jalan"]["kepala"]["sudut"][1]))
		_semak(absf(angle_difference(pistol.rotation, rot_f0 + sudut_walk)) < 0.001
				and pistol.position.distance_to(pos_f0) > 0.02,
			"P10b: pistol ikut gerak kepala semasa berjalan (frame 1)")
		sprite_base.texture = SHEET_IDLE
		sprite_base.frame = 0
		pistol.call("_kemas_kini")
	var sm := _pemain.get_node_or_null("StateMachine")
	if sm != null and pistol != null and sprite_angkasa != null:
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await _tunggu(180)
		if sprite_angkasa.get_script() != null:
			sprite_angkasa.set_process(false)
		sprite_angkasa.texture = SHEET_FLOAT_MOVE
		sprite_angkasa.frame = 0
		sprite_angkasa.rotation = PI * 0.5
		await _tunggu(60)
		var ikut_angkasa: bool = absf(angle_difference(pistol.rotation, 0.0)) < 0.01 \
			and pistol.scale.is_equal_approx(sprite_angkasa.scale) and pistol.visible \
			and pistol.position.y > 4.0
		_semak(ikut_angkasa, "P11: pistol ikut arah dan skala SpriteAngkasa dalam AngkasaState")
		# Terbang menghadap atas (rotation 0): pistol mesti di tangan kanan,
		# di luar siluet badan, bukan tenggelam dalam helmet.
		sprite_angkasa.rotation = 0.0
		sprite_angkasa.texture = SHEET_FLOAT_IDLE
		sprite_angkasa.frame = 0
		pistol.call("_kemas_kini")
		var pos_terbang: Vector2 = pistol.position
		var tindih_terbang: float = _tindih_badan(sprite_angkasa, SHEET_FLOAT_IDLE, 400, 450, pistol)
		_semak(pos_terbang.x > 6.5 and pos_terbang.y < 0.0 and tindih_terbang < 0.10,
			"P11b: pistol terbang di tangan kanan, luar badan (tindih %.1f%%, %s)" % [
				tindih_terbang * 100.0, str(pos_terbang)])
		# Kepala terapung beranimasi: pistol ikut sudut kepala setiap bingkai.
		sprite_angkasa.texture = SHEET_FLOAT_IDLE
		sprite_angkasa.frame = 0
		pistol.call("_kemas_kini")
		var pos_ang_f0: Vector2 = pistol.position
		var rot_ang_f0: float = pistol.rotation
		sprite_angkasa.frame = 3
		pistol.call("_kemas_kini")
		var sudut_float: float = deg_to_rad(float(
			DefinisiRef.ANIMASI_BAHAGIAN["terapung_idle"]["kepala"]["sudut"][3]))
		_semak(absf(angle_difference(pistol.rotation, rot_ang_f0 + sudut_float)) < 0.001
				and pistol.position.distance_to(pos_ang_f0) > 0.01,
			"P11c: pistol ikut gerak kepala semasa terbang (frame 3)")
		sprite_angkasa.texture = SHEET_FLOAT_MOVE
		sprite_angkasa.frame = 0
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(120)

	# Space Suit: SuitVisual mesti menyalin sprite badan, bukan pistol.
	if is_instance_valid(_pemain) and pistol != null:
		if sprite_base != null:
			sprite_base.visible = true
		EquipSuitRef.set_aktif(_pemain, true)
		await _tunggu(120)
		var suit := _pemain.get_node_or_null("SuitVisual") as Sprite2D
		var suit_ok: bool = suit != null and suit.visible and suit.texture != pistol.texture \
			and sprite_base != null and suit.texture == (sprite_base as Sprite2D).texture
		_semak(suit_ok, "P14: SuitVisual menyalin sprite badan, bukan tekstur pistol")
		EquipSuitRef.set_aktif(_pemain, false)
		if suit != null:
			suit.queue_free()
		await _tunggu(60)

	# Panel dibuka semula: pilihan Weapon kekal.
	await _tutup_panel()
	panel = await _buka_panel()
	_semak(str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_PISTOL
			and PISTOL_VISUAL.senjata_aktif(_pemain) == ID_PISTOL,
		"P12: pilihan pistol (Right Hand) dan keadaan aktif kekal bila panel dibuka semula")
	# Pilih pistol sekali lagi = kosongkan slot; visual pistol tersorok.
	panel.call("_pilih_untuk_slot_tool_weapon", _item_pistol())
	await _tunggu(80)
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(str(panel.call("id_slot_tool_weapon", "right_hand")) == ""
			and PISTOL_VISUAL.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"P13: kosongkan slot Right Hand menyorokkan pistol dari tangan")
	await _tutup_panel()
	if is_instance_valid(_pemain):
		_pemain.queue_free()
		_pemain = null
	await _tunggu(80)
	_set_inv([])

	print("LULUS=" + str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
