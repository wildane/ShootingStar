extends Node2D

## Ujian headless SP: pemain permainan baharu mendapat Drill (Right Hand) dan
## Pickaxe (Left Hand) melalui peraturan equip sedia ada. Save lama, load save
## baharu, MP dan respawn selepas mati tidak menambah item permulaan semula.

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ID_GERUDI := "item_0045"
const ID_KAPAK := "item_0044"
const ID_GUN := "item_0043"
const ID_SUIT := "item_0037"

var lulus: bool = true
var _level: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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

func _pemain() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _qty(inv, id: String) -> int:
	if inv == null:
		return 0
	var n := 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _bil_entri(inv, id: String) -> int:
	if inv == null:
		return 0
	var n := 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += 1
	return n

func _jumlah_beg_id(id: String) -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b == null or not is_instance_valid(b):
			continue
		var simp = b.get("simpanan")
		if typeof(simp) != TYPE_ARRAY:
			continue
		for e in simp:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
				n += int(e.get("kuantiti", 0))
	return n

func _semua_tangan_kosong(pemain: Node) -> bool:
	for v in EquipSenjataRef.slot_items(pemain).values():
		if str(v) != "":
			return false
	return true

func _muat_level_baru() -> Node2D:
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null
		await _tunggu(250)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	SaveManager.mula_permainan_baru()
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var ok: bool = await _tunggu_syarat(6000, func(): return _pemain() != null)
	await _tunggu(300)
	return _pemain() if ok else null

func _item_simpan(id: String, nama: String, ikon_path: String, scene_path: String) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": ikon_path, "scene_path": scene_path, "kuantiti": 1}

func _jalan() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	var inv = get_node_or_null("/root/InventoryManager")

	# 1) Permainan baharu: item berada dalam inventori dahulu.
	SaveManager.mula_permainan_baru()
	_semak(_qty(inv, ID_GERUDI) == 1 and _qty(inv, ID_KAPAK) == 1
			and _qty(inv, ID_SUIT) == 1 and _qty(inv, "item_0038") == 1
			and _qty(inv, "item_0042") == 1 and inv.senarai_barang.size() == 8,
		"SP1: new game inventory ada Drill + Pickaxe (1 setiap satu) bersama item permulaan sedia ada")

	# Spawn pemain: Drill -> Right Hand, Pickaxe -> Left Hand melalui auto slot.
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var ada_p: bool = await _tunggu_syarat(6000, func(): return _pemain() != null)
	await _tunggu(350)
	var p := _pemain()
	_semak(ada_p and p != null, "SP2: pemain new game di-spawn")
	if p == null:
		print("MOD=SP LULUS=false")
		get_tree().quit(1)
		return
	var tw: Dictionary = EquipSenjataRef.slot_items(p)
	_semak(str(tw.get("right_hand", "")) == ID_GERUDI
			and str(tw.get("left_hand", "")) == ID_KAPAK
			and str(tw.get("drone", "")) == "",
		"SP3: Drill di Right Hand dan Pickaxe di Left Hand (%s)" % str(tw))
	var d_kanan: Dictionary = EquipSenjataRef.data_slot(p, "right_hand")
	var d_kiri: Dictionary = EquipSenjataRef.data_slot(p, "left_hand")
	_semak(str(d_kanan.get("nama", "")) == "Drill" and d_kanan.get("ikon") is Texture2D
			and str(d_kanan.get("ikon_path", "")) != ""
			and str(d_kiri.get("nama", "")) == "Pickaxe" and d_kiri.get("ikon") is Texture2D
			and str(d_kiri.get("ikon_path", "")) != "",
		"SP4: data slot tangan ada nama, ikon dan ikon_path Drill/Pickaxe")
	_semak(_qty(inv, ID_GERUDI) == 0 and _qty(inv, ID_KAPAK) == 0
			and _bil_entri(inv, ID_GERUDI) == 0 and _bil_entri(inv, ID_KAPAK) == 0
			and inv.senarai_barang.size() == 6,
		"SP5: Drill/Pickaxe keluar dari inventori selepas equip; tiada pendua, item lain kekal")
	_semak(bool(p.get_meta("equip_dipindah", false)),
		"SP6: meta equip_dipindah ditanda untuk pemain baharu")

	# 2) Save permainan baharu menyimpan tangan dipakai, bukan item dalam bag.
	var slot_baru := "uji_permulaan_%d" % Time.get_ticks_msec()
	SaveManager.hapus_slot(slot_baru)
	var simpan_ok: bool = SaveManager.simpan_ke_slot(slot_baru)
	_semak(simpan_ok, "SP7: simpan new game berjaya")
	var fail = SaveManager._baca_fail_slot(SaveManager._laluan_slot(slot_baru))
	var pd = fail.get("player_data", {}) if typeof(fail) == TYPE_DICTIONARY else {}
	var tw_simpan = pd.get("tool_weapon", {}) if typeof(pd) == TYPE_DICTIONARY else {}
	_semak(typeof(tw_simpan) == TYPE_DICTIONARY
			and str(tw_simpan.get("right_hand", "")) == ID_GERUDI
			and str(tw_simpan.get("left_hand", "")) == ID_KAPAK,
		"SP8: fail save simpan Drill di right_hand dan Pickaxe di left_hand (%s)" % str(tw_simpan))
	var inv_disk: Array = fail.get("inventory_items", []) if typeof(fail) == TYPE_DICTIONARY else []
	var ada_tool_disk := false
	for e in inv_disk:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) in [ID_GERUDI, ID_KAPAK]:
			ada_tool_disk = true
	_semak(not ada_tool_disk and inv_disk.size() == 6,
		"SP9: fail save tiada Drill/Pickaxe dalam inventory_items (6 item lain sahaja)")

	# Load semula save baharu: tangan kekal dipakai, tiada item ditambah.
	_level.queue_free()
	_level = null
	await _tunggu(250)
	SaveManager.tetapkan_slot(slot_baru)
	SaveManager.load_game(get_tree().current_scene)
	var p_load := ASTRO_SCENE.instantiate() as Node2D
	p_load.set_meta("local", true)
	add_child(p_load)
	await _tunggu(150)
	SaveManager.pakai_data_player(p_load)
	var tw_load: Dictionary = EquipSenjataRef.slot_items(p_load)
	_semak(str(tw_load.get("right_hand", "")) == ID_GERUDI
			and str(tw_load.get("left_hand", "")) == ID_KAPAK
			and _qty(inv, ID_GERUDI) == 0 and _qty(inv, ID_KAPAK) == 0,
		"SP10: load save baharu pulihkan Drill/Pickaxe di tangan tanpa tambah dalam bag")
	p_load.queue_free()
	await _tunggu(100)
	SaveManager.hapus_slot(slot_baru)

	# 3) Save lama (tanpa tool_weapon) tidak diubah / tidak dapat item permulaan.
	var slot_lama := "uji_lama_%d" % Time.get_ticks_msec()
	SaveManager.hapus_slot(slot_lama)
	var items_lama: Array = []
	for d in [EquipSuitRef.data_suit()] + EquipAuroraRef.data_semua_item():
		items_lama.append(_item_simpan(str(d.get("id", "")), str(d.get("nama", "")),
			str(d.get("ikon_path", "")), str(d.get("scene_path", ""))))
	var data_lama := {
		"versi_simpanan": 1,
		"inventory_items": items_lama,
		"placed_objects": [], "plans": [], "bags": [], "spawner_data": {},
		"player_data": {
			"pos_x": 0.0, "pos_y": 0.0, "hp": 10, "tenaga": 100.0,
			"hunger": 100.0, "thirsty": 100.0, "suit_dipasang": false,
			"aurora_dipasang": 0, "peralatan": {}, "kepala": 0,
			"tool_weapon": {"left_hand": "", "right_hand": "", "drone": ""},
			"tool_weapon_data": {}, "equip_dipindah": true,
		},
	}
	SaveManager._tulis_fail_slot(slot_lama, data_lama)
	SaveManager.mula_permainan_baru()
	SaveManager.tetapkan_slot(slot_lama)
	SaveManager.load_game(get_tree().current_scene)
	var p_lama := ASTRO_SCENE.instantiate() as Node2D
	p_lama.set_meta("local", true)
	add_child(p_lama)
	await _tunggu(150)
	SaveManager.pakai_data_player(p_lama)
	_semak(_semua_tangan_kosong(p_lama) and _qty(inv, ID_GERUDI) == 0
			and _qty(inv, ID_KAPAK) == 0 and inv.senarai_barang.size() == 6,
		"SP11: save lama tiada Drill/Pickaxe dalam tangan atau bag; inventori kekal 6 item")
	p_lama.queue_free()
	await _tunggu(100)
	SaveManager.hapus_slot(slot_lama)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}

	# 4) Right Hand penuh -> alat permulaan masuk Left Hand (peraturan sedia ada).
	NetworkManager.aktif = false
	SaveManager.sesi_mp = false
	SaveManager.mula_permainan_baru()
	var p_penuh := ASTRO_SCENE.instantiate() as Node2D
	p_penuh.set_meta("local", true)
	add_child(p_penuh)
	await _tunggu(120)
	EquipSenjataRef.set_slot(p_penuh, "right_hand", ID_GUN, EquipSenjataRef.data_lalai(ID_GUN))
	# Simulasikan hanya Drill sebagai alat permulaan yang tinggal dalam inventori.
	inv.tolak_item(ID_KAPAK, 1)
	SaveManager.pakai_data_player(p_penuh)
	var tw_penuh: Dictionary = EquipSenjataRef.slot_items(p_penuh)
	_semak(str(tw_penuh.get("right_hand", "")) == ID_GUN
			and str(tw_penuh.get("left_hand", "")) == ID_GERUDI
			and _qty(inv, ID_GERUDI) == 0,
		"SP12: Right Hand penuh -> Drill permulaan masuk Left Hand, Gun kanan kekal (%s)" % str(tw_penuh))
	p_penuh.queue_free()
	await _tunggu(100)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}

	# 5) Mula baru kemudian mati/respawn: item tidak ditambah semula.
	var p_mati := await _muat_level_baru()
	_semak(p_mati != null, "SP13: new game kedua spawn pemain")
	if p_mati != null:
		_semak(EquipSenjataRef.item_slot(p_mati, "right_hand") == ID_GERUDI
				and EquipSenjataRef.item_slot(p_mati, "left_hand") == ID_KAPAK,
			"SP14: new game kedua juga dapat Drill/Pickaxe di tangan")
		var hc = p_mati.get_node_or_null("HealthComponent")
		var rc = p_mati.get_node_or_null("RespawnComponent")
		var status = p_mati.get_node_or_null("StatusPemain")
		if status != null:
			status.set_process(false)
		_semak(hc != null and rc != null, "SP15: komponen kesihatan/respawn wujud")
		if hc != null and rc != null:
			rc.set("respawn_delay", 0.0)
			hc.set("hp", 10)
			hc.call("take_damage", 99.0)
			var mati: bool = await _tunggu_syarat(3500, func(): return bool(rc.get("_is_respawning")))
			_semak(mati and _semua_tangan_kosong(p_mati) and _qty(inv, ID_GERUDI) == 0
					and _qty(inv, ID_KAPAK) == 0,
				"SP16: mati kosongkan tangan dan bag seperti peraturan sedia ada")
			var beg_ok: bool = _jumlah_beg_id(ID_GERUDI) == 1 and _jumlah_beg_id(ID_KAPAK) == 1
			_semak(beg_ok, "SP17: satu Drill dan satu Pickaxe di beg lokasi mati (%d/%d)"
				% [_jumlah_beg_id(ID_GERUDI), _jumlah_beg_id(ID_KAPAK)])
			rc.call("_on_respawn_pressed")
			var hidup: bool = await _tunggu_syarat(3500, func():
				return bool(p_mati.get("visible")) and not bool(rc.get("_is_respawning")))
			await _tunggu(250)
			_semak(hidup and _semua_tangan_kosong(p_mati) and _qty(inv, ID_GERUDI) == 0
					and _qty(inv, ID_KAPAK) == 0,
				"SP18: respawn selepas mati tidak tambah semula Drill/Pickaxe ke tangan atau bag")
			_semak(_jumlah_beg_id(ID_GERUDI) == 1 and _jumlah_beg_id(ID_KAPAK) == 1,
				"SP19: beg lokasi mati masih ada satu Drill/Pickaxe sahaja selepas respawn")
	if is_instance_valid(_level):
		_level.queue_free()
		await _tunggu(150)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	if inv != null:
		inv.senarai_barang.clear()
		inv.inventory_dikemaskini.emit()

	print("MOD=SP LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
