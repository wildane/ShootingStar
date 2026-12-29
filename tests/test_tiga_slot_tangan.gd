extends Node2D

## Ujian SP ciri tiga slot tangan:
## - item Steel Pickaxe (item_0044) dan Steel Drill (item_0045) + ikon 256x256;
## - model EquipSenjata: Left Hand / Right Hand / Drone, auto Right -> Left,
##   migrasi data lama, aksi ikut tangan;
## - panel Tools / Weapon: tiga slot, label hide bila berisi, ikon penuh;
## - visual kapak/gerudi/gun ikut tangan kiri/kanan;
## - resipi Fabricator Steel Pickaxe/Steel Drill (1 Steel) sepadan server.

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const FABRICATOR_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const ALAT_SCRIPT := preload("res://scene/astro/AlatVisual.gd")
const IKON_KAPAK := "res://scene/Item/0044Pickaxe/Image_pickaxe.png"
const IKON_GERUDI := "res://scene/Item/0045Drill/Image_drill.png"
const IKON_KAPAK_ALAT := "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn"
const IKON_GERUDI_ALAT := "res://scene/Item/0045Drill/0045Drill.tscn"
const ID_KAPAK := "item_0044"
const ID_GERUDI := "item_0045"
const ID_GUN := "item_0043"

var lulus: bool = true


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


func _entri(id: String, nama: String, ikon_path: String) -> Dictionary:
	var ikon = load(ikon_path) as Texture2D if ikon_path != "" else null
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": ikon_path,
		"scene_path": "", "kuantiti": 1}


func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)


func _qty(id: String) -> int:
	var inv := get_node("/root/InventoryManager")
	for b in inv.senarai_barang:
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == id:
			return int(b.get("kuantiti", 0))
	return 0


func _data_inv(id: String) -> Dictionary:
	var inv := get_node("/root/InventoryManager")
	for b in inv.senarai_barang:
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == id:
			return (b as Dictionary).duplicate(true)
	return {"id": id, "nama": id, "kuantiti": 1}


func _jalan() -> void:
	await _tunggu(60)

	# 1. Aset dan item baharu.
	var ikon_kapak := load(IKON_KAPAK) as Texture2D
	var ikon_gerudi := load(IKON_GERUDI) as Texture2D
	_semak(ikon_kapak != null and ikon_gerudi != null
			and ikon_kapak.get_size() == Vector2(256, 256)
			and ikon_gerudi.get_size() == Vector2(256, 256)
			and ikon_kapak.get_image().detect_alpha() != Image.ALPHA_NONE
			and ikon_gerudi.get_image().detect_alpha() != Image.ALPHA_NONE,
		"S1: ikon kapak dan drill 256x256 lut sinar dimuatkan")
	var kapak := (load(IKON_KAPAK_ALAT) as PackedScene).instantiate()
	var gerudi := (load(IKON_GERUDI_ALAT) as PackedScene).instantiate()
	_semak(str(kapak.get("id_barang")) == ID_KAPAK and str(kapak.get("nama_barang")) == "Steel Pickaxe"
			and str(kapak.get("category")) == "Tool" and kapak.get("ikon_barang") == ikon_kapak
			and str(gerudi.get("id_barang")) == ID_GERUDI and str(gerudi.get("nama_barang")) == "Steel Drill"
			and str(gerudi.get("category")) == "Tool" and gerudi.get("ikon_barang") == ikon_gerudi,
		"S2: scene item Steel Pickaxe dan Steel Drill ada id, nama, kategori dan ikon")
	var aurora_ref = load("res://scene/astro/EquipAurora.gd")
	var vital_srv = load("res://server/server_vital.gd").new()
	var data_kapak: Dictionary = vital_srv.call("_data_tool_weapon_asas", ID_KAPAK)
	var data_gerudi: Dictionary = vital_srv.call("_data_tool_weapon_asas", ID_GERUDI)
	_semak(EquipSenjataRef.nama_paparan(ID_KAPAK) == "Steel Pickaxe"
			and EquipSenjataRef.nama_paparan(ID_GERUDI) == "Steel Drill"
			and EquipSenjataRef.nama_kanonik(ID_KAPAK, "Pickaxe") == "Steel Pickaxe"
			and EquipSenjataRef.nama_kanonik(ID_GERUDI, "Drill") == "Steel Drill"
			and str(aurora_ref.nama_paparan(ID_KAPAK)) == "Steel Pickaxe"
			and str(aurora_ref.nama_paparan(ID_GERUDI)) == "Steel Drill"
			and str(data_kapak.get("nama", "")) == "Steel Pickaxe"
			and str(data_gerudi.get("nama", "")) == "Steel Drill",
		"S2b: nama paparan kanonik SP/MP item_0044/0045 ialah Steel Pickaxe/Steel Drill")
	vital_srv.free()
	kapak.free()
	gerudi.free()

	# 2. Resipi Fabricator 1 Steel setiap satu + sepadan server.
	var fab = FABRICATOR_SCENE.instantiate()
	add_child(fab)
	await _tunggu(160)
	var resipi: Array = fab.get("senarai_resipi")
	var peta_srv: Dictionary = (load("res://server/server_resipi.gd") as Script).get_script_constant_map()
	var resipi_srv: Array = peta_srv.get("FABRICATOR_RESIPI", [])
	var resipi_ok := resipi.size() == resipi_srv.size()
	var idx_kapak := -1
	var idx_gerudi := -1
	for nama in ["Steel Pickaxe", "Steel Drill"]:
		var idx := -1
		for i in resipi.size():
			if str((resipi[i] as Dictionary).get("nama", "")) == nama:
				idx = i
				break
		if nama == "Steel Pickaxe":
			idx_kapak = idx
		else:
			idx_gerudi = idx
		if idx < 0 or idx >= resipi_srv.size():
			resipi_ok = false
			continue
		var r: Dictionary = resipi[idx]
		var bahan: Array = r.get("bahan", [])
		var keluaran: Array = r.get("keluaran", [])
		var id_jangka: String = ID_KAPAK if nama == "Steel Pickaxe" else ID_GERUDI
		if bahan.size() != 1 or str(bahan[0].get("id", "")) != "item_0009" \
				or int(bahan[0].get("kuantiti", 0)) != 1 \
				or keluaran.size() != 1 or str(keluaran[0].get("id", "")) != id_jangka \
				or int(keluaran[0].get("kuantiti", 0)) != 1:
			resipi_ok = false
		var srv: Dictionary = resipi_srv[idx]
		if str((srv.get("keluaran", [{}])[0] as Dictionary).get("id", "")) != id_jangka:
			resipi_ok = false
	var akar_fab := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	_semak(idx_kapak >= 0 and idx_gerudi > idx_kapak and resipi_ok,
		"S3: resipi Fabricator Steel Pickaxe (%d) dan Steel Drill (%d) kos 1 Steel, sepadan server" % [idx_kapak, idx_gerudi])
	_semak(akar_fab != null and akar_fab.get_node_or_null("KadPickaxe") != null
			and akar_fab.get_node_or_null("KadDrill") != null,
		"S4: kad KadPickaxe dan KadDrill wujud dalam menu Fabricator")
	fab.queue_free()
	await _tunggu(80)

	# 3. Model tiga slot + validasi + auto + migrasi.
	var dummy := Node2D.new()
	add_child(dummy)
	_semak(EquipSenjataRef.SLOTS == ["left_hand", "right_hand", "drone", "attachment"]
			and EquipSenjataRef.slot_sah_untuk_id("item_0014", "attachment")
			and not EquipSenjataRef.slot_sah_untuk_id("item_0014", "right_hand")
			and EquipSenjataRef.slot_sah_untuk_id(ID_GERUDI, "right_hand")
			and EquipSenjataRef.slot_sah_untuk_id(ID_KAPAK, "left_hand")
			and EquipSenjataRef.slot_sah_untuk_id(ID_GUN, "left_hand")
			and not EquipSenjataRef.slot_sah_untuk_id(ID_GERUDI, "drone")
			and EquipSenjataRef.slot_sah_untuk_id("drone_ringan", "drone")
			and not EquipSenjataRef.slot_sah_untuk_id("drone_ringan", "right_hand")
			and not EquipSenjataRef.slot_sah_untuk_id("item_0009", "right_hand"),
		"M1: hanya Drill/Pickaxe/Gun untuk tangan, dron untuk slot Drone, Magnetic Shield untuk Attachment")
	EquipSenjataRef.set_slot(dummy, "right_hand", ID_GERUDI)
	EquipSenjataRef.set_slot(dummy, "left_hand", ID_KAPAK)
	EquipSenjataRef.set_slot(dummy, "drone", "drone_ringan")
	EquipSenjataRef.set_slot(dummy, "right_hand", "item_0009")
	_semak(EquipSenjataRef.item_slot(dummy, "right_hand") == ID_GERUDI
			and EquipSenjataRef.item_slot(dummy, "left_hand") == ID_KAPAK
			and EquipSenjataRef.item_slot(dummy, "drone") == "drone_ringan",
		"M2: tiga slot berisi serentak; item tidak sah ditolak")
	EquipSenjataRef.set_slot_items(dummy, {"tool": ID_GERUDI, "weapon": "drone_ringan"})
	_semak(EquipSenjataRef.item_slot(dummy, "right_hand") == ID_GERUDI
			and EquipSenjataRef.item_slot(dummy, "left_hand") == ""
			and EquipSenjataRef.item_slot(dummy, "drone") == "drone_ringan",
		"M3: data lama {tool, weapon} dimigrasi ke Right Hand + Drone")
	EquipSenjataRef.set_slot_items(dummy, {"right_hand": ID_GERUDI, "left_hand": ID_KAPAK})
	_semak(EquipSenjataRef.slot_tangan_auto(dummy, ID_GUN) == "right_hand"
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == "right_hand"
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == "left_hand",
		"M4: auto penuh kekal Right Hand; Drill kanan = lombong kanan, Pickaxe kiri = harvest kiri")
	EquipSenjataRef.set_slot_items(dummy, {"right_hand": ID_KAPAK, "left_hand": ID_GERUDI})
	_semak(EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == "right_hand"
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == "left_hand",
		"M5: kapak kanan = harvest kanan; drill kiri = lombong kiri")
	EquipSenjataRef.set_slot_items(dummy, {"right_hand": ID_KAPAK})
	_semak(EquipSenjataRef.slot_tangan_auto(dummy, ID_GERUDI) == "left_hand",
		"M6: Right Hand berisi -> tool seterusnya auto masuk Left Hand")
	dummy.queue_free()

	# 4. Panel Tools / Weapon + auto equip + label hide + ikon penuh.
	_set_inv([
		_entri(ID_GERUDI, "Steel Drill", IKON_GERUDI),
		_entri(ID_KAPAK, "Steel Pickaxe", IKON_KAPAK),
		_entri(ID_GUN, "Basic EVA Blaster", "res://scene/Item/0043Pistol/Image_pistol.png"),
		_entri("drone_ringan", "Mk I Combat Drone", "res://scene/WeaponAttachment/Drone/Image_836.png"),
	])
	var pemain := ASTRO_SCENE.instantiate() as Node2D
	pemain.name = "PemainTigaSlot"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu(160)
	var panel = SHIP_PANEL.new()
	panel.name = "PanelTigaSlot"
	add_child(panel)
	panel.sediakan(null, "pemain_tools_weapon")
	panel.show_inventory()
	await _tunggu(140)
	panel.call("_pilih_untuk_slot_tool_weapon", _data_inv(ID_GERUDI))
	await _tunggu(80)
	_semak(str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_GERUDI
			and _qty(ID_GERUDI) == 0,
		"U1: Drill auto masuk Right Hand dan keluar dari beg")
	panel.call("_pilih_untuk_slot_tool_weapon", _data_inv(ID_KAPAK))
	await _tunggu(80)
	_semak(str(panel.call("id_slot_tool_weapon", "left_hand")) == ID_KAPAK
			and str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_GERUDI
			and _qty(ID_KAPAK) == 0,
		"U2: Pickaxe auto masuk Left Hand; Drill kanan + Pickaxe kiri")
	panel.call("_pilih_untuk_slot_tool_weapon", _data_inv(ID_GUN))
	await _tunggu(80)
	_semak(str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_GUN
			and str(panel.call("id_slot_tool_weapon", "left_hand")) == ID_KAPAK
			and _qty(ID_GERUDI) == 1 and _qty(ID_GUN) == 0,
		"U3: dua tangan penuh -> Gun tukar Right Hand; Drill pulang ke beg")
	panel.call("_pilih_untuk_slot_tool_weapon", _data_inv("drone_ringan"))
	await _tunggu(80)
	_semak(str(panel.call("id_slot_tool_weapon", "drone")) == "drone_ringan"
			and str(panel.call("id_slot_tool_weapon", "right_hand")) == ID_GUN
			and str(panel.call("id_slot_tool_weapon", "left_hand")) == ID_KAPAK,
		"U4: Drone masuk slot Drone tanpa mengusik kedua-dua tangan")
	var slot_ganti: Dictionary = panel.get("_slot_ganti")
	var label_hide := true
	var ikon_penuh := true
	for id_slot in ["left_hand", "right_hand", "drone"]:
		var sl: Control = slot_ganti[id_slot].get("slot") as Control
		var lbl: Label = sl.get_meta("label_slot", null) as Label if sl != null else null
		var ruang := sl.find_child("RuangIkonSlot", true, false) as Control if sl != null else null
		var ikon := ruang.get_child(0) as TextureRect if ruang != null and ruang.get_child_count() > 0 else null
		if lbl == null or lbl.visible:
			label_hide = false
		if ikon == null or ikon.get_global_rect().size.x < ruang.get_global_rect().size.x - 3.0 \
				or ikon.get_global_rect().size.y < ruang.get_global_rect().size.y - 3.0:
			ikon_penuh = false
	_semak(label_hide, "U5: label Left Hand/Right Hand/Drone hide bila slot berisi")
	_semak(ikon_penuh, "U6: ikon mengisi slot penuh")
	panel.call("_tanggal_tool_weapon", panel.call("_data_slot_ganti", "left_hand"), "left_hand")
	await _tunggu(80)
	var sl_kiri: Control = slot_ganti["left_hand"].get("slot") as Control
	var lbl_kiri: Label = sl_kiri.get_meta("label_slot", null) as Label
	_semak(str(panel.call("id_slot_tool_weapon", "left_hand")) == ""
			and _qty(ID_KAPAK) == 1 and lbl_kiri != null and lbl_kiri.visible
			and lbl_kiri.text == "Left Hand",
		"U7: Unequip Left Hand pulangkan Pickaxe ke beg dan label muncul semula")
	var label_luar := true
	for id_slot in ["left_hand", "right_hand", "drone"]:
		var sl: Control = slot_ganti[id_slot].get("slot") as Control
		var lbl: Label = sl.get_meta("label_slot", null) as Label
		var ruang := sl.find_child("RuangIkonSlot", true, false) as Control
		if lbl == null or ruang == null:
			label_luar = false
			continue
		var lr: Rect2 = lbl.get_global_rect()
		var sr: Rect2 = sl.get_global_rect()
		var rr: Rect2 = ruang.get_global_rect()
		if lr.end.y > sr.position.y + 0.5 or lr.intersects(sr) or lr.intersects(rr):
			label_luar = false
	_semak(label_luar, "U8: label Tools / Weapon berada di luar atas kotak, tidak bertindih kotak atau ikon")
	panel.queue_free()
	await _tunggu(80)

	# 5. Visual ikut tangan: kapak (AlatVisual) dan gerudi (LombongVisual).
	var alat := pemain.get_node_or_null("SpriteAlat") as Sprite2D
	var lombong := pemain.get_node_or_null("SpriteLombong") as Sprite2D
	var sm = pemain.get_node_or_null("StateMachine")
	_semak(alat != null and alat.get_script() == ALAT_SCRIPT and lombong != null and sm != null,
		"V1: SpriteAlat, SpriteLombong dan StateMachine wujud")
	if alat != null and lombong != null and sm != null:
		alat.set_process(false)
		lombong.set_process(false)
		var mayat_tanda := Node2D.new()
		add_child(mayat_tanda)
		pemain.set_meta("mayat_harvest_aktif", mayat_tanda)
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK, "left_hand": ID_GERUDI})
		alat.call("_process", 0.01)
		_semak(alat.visible and not alat.flip_h and alat.offset.is_equal_approx(ALAT_SCRIPT.OFFSET_HARVEST),
			"V2: Pickaxe di Right Hand -> ayunan/offset tangan kanan")
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_GERUDI, "left_hand": ID_KAPAK})
		alat.call("_process", 0.01)
		_semak(alat.visible and alat.flip_h
				and alat.offset.is_equal_approx(Vector2(-ALAT_SCRIPT.OFFSET_HARVEST.x, ALAT_SCRIPT.OFFSET_HARVEST.y)),
			"V3: Pickaxe di Left Hand -> ayunan dicermin ke tangan kiri")
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await _tunggu(120)
		var batu_tanda := Node2D.new()
		add_child(batu_tanda)
		pemain.set_meta("batu_lombong_aktif", batu_tanda)
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK, "left_hand": ID_GERUDI})
		lombong.call("_process", 0.016)
		_semak(lombong.visible and lombong.flip_h,
			"V4: Drill di Left Hand -> gerudi keluar dari tangan kiri (flip_h)")
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_GERUDI, "left_hand": ID_KAPAK})
		lombong.call("_process", 0.016)
		_semak(lombong.visible and not lombong.flip_h,
			"V5: Drill di Right Hand -> gerudi keluar dari tangan kanan")
		# Gun di tangan kiri: pistol aktif automatik, anchor cermin dan meta tangan kiri.
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK, "left_hand": ID_GUN})
		await _tunggu(40)
		var pistol := pemain.get_node_or_null("Pistol") as Sprite2D
		_semak(EquipSenjataRef.tangan_senjata_aktif(pemain) == "left_hand"
				and PistolVisualRef.tangan_senjata(pemain) == "left_hand"
				and pistol != null and pistol.visible
				and PistolVisualRef.ANCHOR_KIRI_BASE.x == -PistolVisualRef.ANCHOR_BASE.x
				and PistolVisualRef.ANCHOR_KIRI_ANGKASA.x == -PistolVisualRef.ANCHOR_ANGKASA.x,
			"V6: Gun di Left Hand aktif di tangan kiri dengan anchor cermin")
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK})
		pistol = pemain.get_node_or_null("Pistol") as Sprite2D
		_semak(EquipSenjataRef.senjata_aktif(pemain) == ""
				and (pistol == null or not pistol.visible),
			"V7: keluarkan Gun dari tangan kiri menyembunyikan pistol")
		if is_instance_valid(alat):
			alat.set_process(true)

	print("LULUS=" + str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
