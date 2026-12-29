extends Node2D

## Ujian Basic EVA Suit (item_0038) + Basic EVA Helmet (item_0039) SP (default)
## dan MP (-- --mod=mp):
## - Nama paparan baharu, id kekal, ikon Aurora sedia ada.
## - Resipi Fabricator: Suit = 1 Steel + 1 Oxygen Can; Helmet = 1 Steel + 1 Raw Silica.
## - Durability 100; susut 2 setiap 60 s dipakai; tolak 5 setiap 1 damage
##   serangan mob sahaja. Tick hunger/thirsty/oxygen dan damage diri tidak
##   menolak durability.
## - Nilai kekal melalui simpan/muat SP dan server MP, serta tersegerak ke klien.
## - Oxygen masih mengenali item_0038 (Suit) dan item_0039 (Helmet).

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const FAB_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const StatusRef := preload("res://scene/astro/StatusPemain.gd")
const PANEL_SCRIPT := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")

const DATA_DIR := "/tmp/ss_space_suit_mp_test"
const PORT := 8909
const PORT_ENET := 8908
const URL := "ws://127.0.0.1:8909"
const ID_SUIT := "item_0038"
const ID_HELMET := "item_0039"
const ID_BACKPACK := "item_0042"
const ID_STEEL := "item_0009"
const ID_OXYGEN := "item_0011"
const ID_OXYFUEL := "item_0046"
const ID_SILICA := "item_0003"
const NAMA_BARU := "Basic EVA Suit"
const NAMA_HELMET := "Basic EVA Helmet"
const NAMA_JETPACK := "Basic EVA Jetpack"
const IKON_SUIT := "res://assets/aurora/icon_baju.png"
const IKON_HELMET := "res://assets/aurora/icon_helmet.png"
const IKON_OXYFUEL := "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png"

class WsUji extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var MODE := "sp"
var lulus: bool = true
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _level: Node = null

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

func _inv():
	return get_node_or_null("/root/InventoryManager")

func _set_inv(senarai: Array) -> void:
	var inv = _inv()
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _item(id: String, nama: String, ikon_path: String, scene_path: String, n: int = 1) -> Dictionary:
	var tex: Texture2D = load(ikon_path) as Texture2D if ikon_path != "" and ResourceLoader.exists(ikon_path) else null
	return {"id": id, "nama": nama, "ikon": tex, "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": n}

func _qty_inv(id: String) -> int:
	var inv = _inv()
	if inv == null:
		return 0
	var n: int = 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

# ==========================================================
# Semakan kongsi SP/MP
# ==========================================================
func _semak_data() -> void:
	var d: Dictionary = EquipAuroraRef.data_item("body")
	_semak(str(d.get("id", "")) == ID_SUIT and str(d.get("nama", "")) == NAMA_BARU,
		"0a: data item id %s nama '%s' (%s)" % [ID_SUIT, str(d.get("nama", "")), str(d.get("id", ""))])
	_semak(str(d.get("ikon_path", "")) == IKON_SUIT
		and d.get("ikon") is Texture2D
		and (d.get("ikon") as Texture2D).resource_path == IKON_SUIT,
		"0b: ikon guna aset Aurora sedia ada %s" % IKON_SUIT)
	_semak(ResourceLoader.exists(IKON_SUIT) and not ResourceLoader.exists("res://assets/aurora/icon_space_suit.png"),
		"0c: tiada aset ikon baharu dibuat")
	_semak(int(d.get("durability", -1)) == 100 and DurRef.MAX == 100,
		"0d: durability penuh 100")
	var def: Dictionary = DefRef.definisi(ID_SUIT)
	_semak(str(def.get("id", "")) == ID_SUIT and str(def.get("nama", "")) == NAMA_BARU
		and str(def.get("slot", "")) == "body",
		"0e: DefinisiPeralatan body guna nama '%s'" % NAMA_BARU)
	_semak(EquipAuroraRef.nama_paparan(ID_SUIT) == NAMA_BARU
		and EquipAuroraRef.id_untuk_slot("body") == ID_SUIT
		and EquipAuroraRef.slot_untuk_id(ID_SUIT) == "body",
		"0f: id item_0038 kekal untuk slot body")
	_semak(DurRef.ID_SUIT == ID_SUIT and DurRef.MASA_SUSUT_SUIT == 60.0
		and DurRef.SUSUT_SUIT_DIPAKAI == 2 and DurRef.SUSUT_SUIT_KEROSAKAN == 5,
		"0g: konstanta durability 100, 2/60 s, 5/damage")
	_semak(StatusRef.ID_BADAN_AURORA == ID_SUIT,
		"0h: Oxygen masih guna item_0038 sebagai Space Suit")
	var dh: Dictionary = EquipAuroraRef.data_item("head")
	_semak(str(dh.get("id", "")) == ID_HELMET and str(dh.get("nama", "")) == NAMA_HELMET,
		"0i: data helmet id %s nama '%s' (%s)" % [ID_HELMET, str(dh.get("nama", "")), str(dh.get("id", ""))])
	_semak(str(dh.get("ikon_path", "")) == IKON_HELMET
			and dh.get("ikon") is Texture2D
			and (dh.get("ikon") as Texture2D).resource_path == IKON_HELMET,
		"0j: ikon helmet guna aset Aurora sedia ada %s" % IKON_HELMET)
	_semak(int(dh.get("durability", -1)) == 100,
		"0k: durability penuh helmet 100")
	var def_h: Dictionary = DefRef.definisi(ID_HELMET)
	_semak(str(def_h.get("id", "")) == ID_HELMET and str(def_h.get("nama", "")) == NAMA_HELMET
			and str(def_h.get("slot", "")) == "head",
		"0l: DefinisiPeralatan head guna nama '%s'" % NAMA_HELMET)
	_semak(EquipAuroraRef.nama_paparan(ID_HELMET) == NAMA_HELMET
			and EquipAuroraRef.id_untuk_slot("head") == ID_HELMET
			and EquipAuroraRef.slot_untuk_id(ID_HELMET) == "head",
		"0m: id item_0039 kekal untuk slot head")
	_semak(DurRef.ID_HELMET == ID_HELMET and DurRef.MASA_SUSUT_HELMET == 60.0
			and DurRef.SUSUT_HELMET_DIPAKAI == 2 and DurRef.SUSUT_HELMET_KEROSAKAN == 5,
		"0n: konstanta durability helmet 100, 2/60 s, 5/damage")
	_semak(StatusRef.ID_HELMET_AURORA == ID_HELMET,
		"0o: Oxygen masih guna item_0039 sebagai Space Helmet")

	var fab = FAB_SCENE.instantiate()
	add_child(fab)
	await _tunggu(140)
	_semak_resipi_sp(fab)
	fab.queue_free()
	await get_tree().process_frame

func _cari_resipi(fab: Node, nama: String) -> int:
	var resipi: Array = fab.get("senarai_resipi")
	for i in resipi.size():
		if str((resipi[i] as Dictionary).get("nama", "")) == nama:
			return i
	return -1

func _semak_resipi_sp(fab: Node) -> void:
	var idx := _cari_resipi(fab, NAMA_BARU)
	_semak(idx >= 0, "1a: resipi '%s' wujud dalam Fabricator" % NAMA_BARU)
	if idx < 0:
		return
	var r: Dictionary = (fab.get("senarai_resipi") as Array)[idx]
	var bahan: Array = r.get("bahan", [])
	var kel: Array = r.get("keluaran", [])
	var steel_ok := bahan.size() >= 1 and str(bahan[0].get("id", "")) == ID_STEEL \
		and int(bahan[0].get("kuantiti", 0)) == 1
	var ox_ok := bahan.size() == 2 and str(bahan[1].get("id", "")) == ID_OXYGEN \
		and int(bahan[1].get("kuantiti", 0)) == 1
	var kel_ok := kel.size() == 1 and str(kel[0].get("id", "")) == ID_SUIT \
		and str(kel[0].get("nama", "")) == NAMA_BARU \
		and int(kel[0].get("kuantiti", 0)) == 1 \
		and str(kel[0].get("ikon", "")) == IKON_SUIT
	_semak(steel_ok and ox_ok and kel_ok,
		"1b: resipi = 1 Steel + 1 Oxygen Can -> 1 Basic EVA Suit (%s)" % str(bahan))
	var peta := (load("res://server/server_resipi.gd") as Script).get_script_constant_map()
	var srv: Array = peta.get("FABRICATOR_RESIPI", [])
	var sepadan: bool = srv.size() == (fab.get("senarai_resipi") as Array).size() and idx < srv.size()
	if sepadan:
		var rs: Dictionary = srv[idx]
		var bs: Array = rs.get("bahan", [])
		var ks: Array = rs.get("keluaran", [])
		sepadan = str(rs.get("nama", "")) == NAMA_BARU and bs.size() == 2 \
			and str(bs[0].get("id", "")) == ID_STEEL and int(bs[0].get("kuantiti", 0)) == 1 \
			and str(bs[1].get("id", "")) == ID_OXYGEN and int(bs[1].get("kuantiti", 0)) == 1 \
			and ks.size() == 1 and str(ks[0].get("id", "")) == ID_SUIT \
			and str(ks[0].get("nama", "")) == NAMA_BARU
	_semak(sepadan, "1c: resipi server MP sepadan dengan Fabricator SP (%d/%d)" % [srv.size(), (fab.get("senarai_resipi") as Array).size()])
	var idx_h := _cari_resipi(fab, NAMA_HELMET)
	_semak(idx_h >= 0, "1d: resipi '%s' wujud dalam Fabricator" % NAMA_HELMET)
	if idx_h >= 0:
		var rh: Dictionary = (fab.get("senarai_resipi") as Array)[idx_h]
		var bh: Array = rh.get("bahan", [])
		var kh: Array = rh.get("keluaran", [])
		var helmet_ok := bh.size() == 2 \
			and str(bh[0].get("id", "")) == ID_STEEL and int(bh[0].get("kuantiti", 0)) == 1 \
			and str(bh[1].get("id", "")) == ID_SILICA and int(bh[1].get("kuantiti", 0)) == 1 \
			and kh.size() == 1 and str(kh[0].get("id", "")) == ID_HELMET \
			and str(kh[0].get("nama", "")) == NAMA_HELMET \
			and int(kh[0].get("kuantiti", 0)) == 1 \
			and str(kh[0].get("ikon", "")) == IKON_HELMET
		_semak(helmet_ok,
			"1e: resipi helmet = 1 Steel + 1 Raw Silica -> 1 Basic EVA Helmet (%s)" % str(bh))
		var sepadan_h: bool = srv.size() == (fab.get("senarai_resipi") as Array).size() and idx_h < srv.size()
		if sepadan_h:
			var rsh: Dictionary = srv[idx_h]
			var bsh: Array = rsh.get("bahan", [])
			var ksh: Array = rsh.get("keluaran", [])
			sepadan_h = str(rsh.get("nama", "")) == NAMA_HELMET and bsh.size() == 2 \
				and str(bsh[0].get("id", "")) == ID_STEEL and int(bsh[0].get("kuantiti", 0)) == 1 \
				and str(bsh[1].get("id", "")) == ID_SILICA and int(bsh[1].get("kuantiti", 0)) == 1 \
				and ksh.size() == 1 and str(ksh[0].get("id", "")) == ID_HELMET \
				and str(ksh[0].get("nama", "")) == NAMA_HELMET
		_semak(sepadan_h, "1f: resipi helmet server MP sepadan dengan Fabricator SP")
	var idx_j := _cari_resipi(fab, NAMA_JETPACK)
	_semak(idx_j >= 0, "1g: resipi '%s' wujud dalam Fabricator" % NAMA_JETPACK)
	if idx_j >= 0:
		var rj: Dictionary = (fab.get("senarai_resipi") as Array)[idx_j]
		var bj: Array = rj.get("bahan", [])
		var kj: Array = rj.get("keluaran", [])
		var jetpack_ok := bj.size() == 2 \
				and str(bj[0].get("id", "")) == ID_STEEL and int(bj[0].get("kuantiti", 0)) == 1 \
				and str(bj[1].get("id", "")) == ID_OXYFUEL and int(bj[1].get("kuantiti", 0)) == 1 \
				and kj.size() == 1 and str(kj[0].get("id", "")) == ID_BACKPACK \
				and str(kj[0].get("nama", "")) == NAMA_JETPACK \
				and int(kj[0].get("kuantiti", 0)) == 1
		_semak(jetpack_ok,
			"1h: resipi jetpack = 1 Steel + 1 Oxyfuel -> 1 Basic EVA Jetpack (%s)" % str(bj))
		var sepadan_j: bool = srv.size() == (fab.get("senarai_resipi") as Array).size() and idx_j < srv.size()
		if sepadan_j:
			var rsj: Dictionary = srv[idx_j]
			var bsj: Array = rsj.get("bahan", [])
			var ksj: Array = rsj.get("keluaran", [])
			sepadan_j = str(rsj.get("nama", "")) == NAMA_JETPACK and bsj.size() == 2 \
					and str(bsj[0].get("id", "")) == ID_STEEL and int(bsj[0].get("kuantiti", 0)) == 1 \
					and str(bsj[1].get("id", "")) == ID_OXYFUEL and int(bsj[1].get("kuantiti", 0)) == 1 \
					and ksj.size() == 1 and str(ksj[0].get("id", "")) == ID_BACKPACK \
					and str(ksj[0].get("nama", "")) == NAMA_JETPACK
		_semak(sepadan_j, "1i: resipi jetpack server MP sepadan dengan Fabricator SP")

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	NetworkManager.aktif = false
	await _semak_data()
	var fab = FAB_SCENE.instantiate()
	add_child(fab)
	await _tunggu(140)
	fab.set("has_power", true)
	var idx := _cari_resipi(fab, NAMA_BARU)
	_set_inv([
		_item(ID_STEEL, "Steel", "res://scene/Item/0009Steel/Image_steel.png", "res://scene/Item/0009Steel/Steel.tscn", 1),
		_item(ID_OXYGEN, "Oxygen Can", "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "res://scene/Item/0011OxygenCan/OxygenCan.tscn", 1),
	])
	fab.set("resipi_semasa", idx)
	fab.set("kuantiti_pilihan", 1)
	var kad_ui: Array = fab.get("kad_ui")
	if idx >= 0 and idx < kad_ui.size():
		(kad_ui[idx]["butang_craft"] as Button).pressed.emit()
	var siap: bool = await _tunggu_syarat(9000, func():
		for e in fab.get("inventori_perabot"):
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_SUIT:
				return not bool(fab.get("sedang_lebur"))
		return false)
	var hasil: Dictionary = {}
	for e in fab.get("inventori_perabot"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_SUIT:
			hasil = e
			break
	_semak(siap and not hasil.is_empty() and int(hasil.get("durability", -1)) == 100
			and str(hasil.get("nama", "")) == NAMA_BARU,
		"SP1: craft 1 Steel + 1 Oxygen Can hasilkan Basic EVA Suit durability 100 (%s)" % str(hasil))
	_semak(_qty_inv(ID_STEEL) == 0 and _qty_inv(ID_OXYGEN) == 0,
		"SP1b: bahan Steel dan Oxygen Can ditolak (steel=%d, oxygen=%d)" % [_qty_inv(ID_STEEL), _qty_inv(ID_OXYGEN)])
	var idx_h := _cari_resipi(fab, NAMA_HELMET)
	_set_inv([
		_item(ID_STEEL, "Steel", "res://scene/Item/0009Steel/Image_steel.png", "res://scene/Item/0009Steel/Steel.tscn", 1),
		_item(ID_SILICA, "Raw Silica", "res://scene/Item/0003RawSilica/Image_495.png", "res://scene/Item/0003RawSilica/0003RawSilica.tscn", 1),
	])
	if idx_h >= 0 and idx_h < kad_ui.size():
		fab.set("resipi_semasa", idx_h)
		fab.set("kuantiti_pilihan", 1)
		(kad_ui[idx_h]["butang_craft"] as Button).pressed.emit()
	var siap_h: bool = await _tunggu_syarat(9000, func():
		for e in fab.get("inventori_perabot"):
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_HELMET:
				return not bool(fab.get("sedang_lebur"))
		return false)
	var hasil_h: Dictionary = {}
	for e in fab.get("inventori_perabot"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_HELMET:
			hasil_h = e
			break
	_semak(siap_h and not hasil_h.is_empty() and int(hasil_h.get("durability", -1)) == 100
			and str(hasil_h.get("nama", "")) == NAMA_HELMET,
		"SP1c: craft 1 Steel + 1 Raw Silica hasilkan Basic EVA Helmet durability 100 (%s)" % str(hasil_h))
	_semak(_qty_inv(ID_STEEL) == 0 and _qty_inv(ID_SILICA) == 0,
		"SP1d: bahan Steel dan Raw Silica ditolak (steel=%d, silica=%d)" % [_qty_inv(ID_STEEL), _qty_inv(ID_SILICA)])
	var idx_j := _cari_resipi(fab, NAMA_JETPACK)
	_set_inv([
		_item(ID_STEEL, "Steel", "res://scene/Item/0009Steel/Image_steel.png", "res://scene/Item/0009Steel/Steel.tscn", 1),
		_item(ID_OXYFUEL, "Oxyfuel", IKON_OXYFUEL, "res://scene/Item/0046Oxyfuel/Oxyfuel.tscn", 1),
	])
	if idx_j >= 0 and idx_j < kad_ui.size():
		fab.set("resipi_semasa", idx_j)
		fab.set("kuantiti_pilihan", 1)
		(kad_ui[idx_j]["butang_craft"] as Button).pressed.emit()
	var siap_j: bool = await _tunggu_syarat(9000, func():
		for e in fab.get("inventori_perabot"):
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_BACKPACK:
				return not bool(fab.get("sedang_lebur"))
		return false)
	var hasil_j: Dictionary = {}
	for e in fab.get("inventori_perabot"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_BACKPACK:
			hasil_j = e
			break
	_semak(siap_j and not hasil_j.is_empty() and int(hasil_j.get("durability", -1)) == 100
			and str(hasil_j.get("nama", "")) == NAMA_JETPACK
			and _qty_inv(ID_STEEL) == 0 and _qty_inv(ID_OXYFUEL) == 0,
		"SP1e: craft 1 Steel + 1 Oxyfuel hasilkan Basic EVA Jetpack durability 100 (%s)" % str(hasil_j))
	fab.queue_free()
	await _tunggu(100)

	# Pemain SP: damage -5 durability setiap 1 damage; masa -2 setiap 60 s.
	var pemain: Node = ASTRO_SCENE.instantiate()
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu(160)
	var hc = pemain.get_node("HealthComponent")
	var status = pemain.get_node("StatusPemain")
	status.set("rangkaian", false)
	status.set_process(false)
	status.set("hunger", 100.0)
	status.set("thirsty", 100.0)
	hc.set("max_hp", 10)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	_set_inv([])
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	_set_inv([_item(ID_SUIT, NAMA_BARU, IKON_SUIT, "", 1)])

	hc.call("take_damage", 1.0, true)
	_semak(int(hc.get("hp")) == 9 and EquipAuroraRef.dura_slot(pemain, "body") == 95,
		"SP2: serangan mob damage 1 tolak 5 durability (100 -> %d, hp=%d)" % [
			EquipAuroraRef.dura_slot(pemain, "body"), int(hc.get("hp"))])
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 7 and EquipAuroraRef.dura_slot(pemain, "body") == 85,
		"SP3: serangan mob damage 2 tolak 10 durability (85 -> %d)" % EquipAuroraRef.dura_slot(pemain, "body"))

	# Bukan serangan mob: damage diri dan tick hunger/thirsty/oxygen tidak menolak
	# durability suit, helmet atau perisai berdura.
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT, "head": ID_HELMET})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	EquipAuroraRef.set_dura(pemain, "head", 100)
	EquipSenjataRef.set_slot(pemain, "attachment", "item_0014",
		{"id": "item_0014", "nama": "Magnetic Shield", "durability": 5})
	_set_inv([])
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 2.0)
	_semak(int(hc.get("hp")) == 8 and EquipAuroraRef.dura_slot(pemain, "body") == 100
			and EquipAuroraRef.dura_slot(pemain, "head") == 100
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 5,
		"SP3c: damage diri bukan mob tidak tolak durability suit/helmet/shield (hp=%d, suit=%d, helmet=%d, shield=%d)" % [
			int(hc.get("hp")), EquipAuroraRef.dura_slot(pemain, "body"),
			EquipAuroraRef.dura_slot(pemain, "head"),
			int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1))])
	status.set("hunger", 0.0)
	status.set("thirsty", 0.0)
	status.set("_baki_lapar", 19.9)
	status.set("_baki_dahaga", 11.9)
	status.set("oxygen", 100.0)
	status.set("_baki_oxygen", 0.0)
	status.set("_masa_suit_dura", 0.0)
	status.set("_masa_helmet_dura", 0.0)
	hc.set("hp", 10)
	status.call("_langkah_tempatan", 0.2)
	_semak(int(hc.get("hp")) == 8 and EquipAuroraRef.dura_slot(pemain, "body") == 100
			and EquipAuroraRef.dura_slot(pemain, "head") == 100
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 5,
		"SP3d: tick hunger dan thirsty tidak tolak durability (hp=%d)" % int(hc.get("hp")))
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	status.set("hunger", 100.0)
	status.set("thirsty", 100.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 0.0)
	status.set("oxygen", 0.0)
	status.set("_baki_oxygen", 4.9)
	status.set("_masa_suit_dura", 0.0)
	hc.set("hp", 10)
	status.call("_langkah_tempatan", 0.2)
	_semak(int(hc.get("hp")) == 9 and EquipAuroraRef.dura_slot(pemain, "body") == 100
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 5,
		"SP3e: tick oxygen tidak tolak durability suit (hp=%d, suit=%d)" % [
			int(hc.get("hp")), EquipAuroraRef.dura_slot(pemain, "body")])
	EquipAuroraRef.set_slot_items(pemain, {"head": ID_HELMET})
	EquipAuroraRef.set_dura(pemain, "head", 100)
	status.set("oxygen", 0.0)
	status.set("_baki_oxygen", 4.9)
	status.set("_masa_helmet_dura", 0.0)
	hc.set("hp", 10)
	status.call("_langkah_tempatan", 0.2)
	_semak(int(hc.get("hp")) == 9 and EquipAuroraRef.dura_slot(pemain, "head") == 100
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 5,
		"SP3f: tick oxygen tidak tolak durability helmet (hp=%d, helmet=%d)" % [
			int(hc.get("hp")), EquipAuroraRef.dura_slot(pemain, "head")])

	# Magnetic Shield (attachment): beg tidak bagi kesan; <=5 sekat penuh; >5 serap
	# 5 sahaja dan baki tolak HP + durability suit; durability 10; 0 kekal slot
	# dan glow padam.
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	EquipSenjataRef.set_slot(pemain, "attachment", "", {})
	_set_inv([_item("item_0014", "Magnetic Shield", "", "", 1)])
	_semak(DurRef.nilai(_inv().senarai_barang[0]) == 10
			and EquipSenjataRef.slot_sah_untuk_id("item_0014", "attachment"),
		"SP-S1: Magnetic Shield durability 10 dan sah untuk slot Attachment")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 8 and DurRef.nilai(_inv().senarai_barang[0]) == 10
			and EquipAuroraRef.dura_slot(pemain, "body") == 90,
		"SP-S2: Shield dalam beg tidak menyerap; serangan mob tolak HP dan suit seperti biasa")
	EquipSenjataRef.set_slot(pemain, "attachment", "item_0014",
		{"id": "item_0014", "nama": "Magnetic Shield", "durability": 10})
	_set_inv([])
	await _tunggu(80)
	var glow_sh = hc.get("_kesan_perisai")
	_semak(hc.perisai_sedia() and glow_sh != null and bool(glow_sh.get("aktif")),
		"SP-S3: Shield dalam slot Attachment aktif dan glow menyala")
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 5.0, true)
	_semak(int(hc.get("hp")) == 10 and EquipAuroraRef.dura_slot(pemain, "body") == 100
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 9,
		"SP-S4: damage 5 disekat penuh, HP dan suit kekal, durability shield 10 -> 9")
	hc.call("take_damage", 8.0, true)
	_semak(int(hc.get("hp")) == 7 and EquipAuroraRef.dura_slot(pemain, "body") == 85
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 8,
		"SP-S5: damage 8 serap 5, baki 3 tolak HP dan 15 durability suit, shield 9 -> 8")
	for i in 8:
		hc.call("take_damage", 1.0, true)
	_semak(EquipSenjataRef.item_slot(pemain, "attachment") == "item_0014"
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 0,
		"SP-S6: Shield durability 0 tidak berfungsi dan kekal dalam slot Attachment")
	await _tunggu(80)
	_semak(not hc.perisai_sedia() and glow_sh != null and not bool(glow_sh.get("aktif")),
		"SP-S7: Shield durability 0 -> glow padam")
	var hp_sblm: int = int(hc.get("hp"))
	var suit_sblm: int = EquipAuroraRef.dura_slot(pemain, "body")
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == hp_sblm - 2
			and EquipAuroraRef.dura_slot(pemain, "body") == suit_sblm - 10,
		"SP-S8: Shield durability 0 tidak menyerap; serangan mob tolak HP dan suit seperti biasa")
	# Pulihkan keadaan untuk ujian seterusnya.
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT})
	EquipAuroraRef.set_dura(pemain, "body", 100)
	EquipSenjataRef.set_slot(pemain, "attachment", "", {})
	_set_inv([])
	status.set("hunger", 100.0)
	status.set("thirsty", 100.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 0.0)
	status.set("oxygen", 100.0)
	status.set("_baki_oxygen", 0.0)
	status.set("_masa_suit_dura", 0.0)
	status.set("_masa_helmet_dura", 0.0)
	hc.set("hp", 10)
	hc.set("is_dead", false)

	# Pemakaian: 2 setiap 60 s; timer reset bila ditanggalkan.
	EquipAuroraRef.set_dura(pemain, "body", 100)
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 59.9)
	_semak(EquipAuroraRef.dura_slot(pemain, "body") == 100,
		"SP4: 59.9 s dipakai belum susut (100)")
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 0.1)
	_semak(EquipAuroraRef.dura_slot(pemain, "body") == 98,
		"SP5: 60 s dipakai susut 2 (100 -> %d)" % EquipAuroraRef.dura_slot(pemain, "body"))
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	EquipAuroraRef.set_item(pemain, "body", "")
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 1.0)
	EquipAuroraRef.set_item(pemain, "body", ID_SUIT)
	EquipAuroraRef.set_dura(pemain, "body", 98)
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	_semak(EquipAuroraRef.dura_slot(pemain, "body") == 98,
		"SP6: timer ditetapkan semula bila suit tidak dipakai (kekal %d)" % EquipAuroraRef.dura_slot(pemain, "body"))
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	_semak(EquipAuroraRef.dura_slot(pemain, "body") == 96,
		"SP7: 60 s dipakai seterusnya susut 2 lagi (98 -> %d)" % EquipAuroraRef.dura_slot(pemain, "body"))

	# Suit patah pada 0: ditanggalkan dan masuk beg dengan durability 0.
	_set_inv([])
	EquipAuroraRef.set_dura(pemain, "body", 5)
	hc.set("hp", 10)
	hc.call("take_damage", 1.0, true)
	var entri_patah: Dictionary = {}
	for e in _inv().senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_SUIT:
			entri_patah = e
			break
	_semak(EquipAuroraRef.item_slot(pemain, "body") == ""
			and int(entri_patah.get("durability", -1)) == 0
			and str(entri_patah.get("nama", "")) == NAMA_BARU,
		"SP8: durability 0 -> suit tertanggal dan masuk beg durability 0")

	# Basic EVA Helmet: damage -5 setiap 1 damage; masa -2 setiap 60 s.
	_set_inv([])
	EquipAuroraRef.set_slot_items(pemain, {"head": ID_HELMET})
	EquipAuroraRef.set_dura(pemain, "head", 100)
	_set_inv([_item(ID_HELMET, NAMA_HELMET, IKON_HELMET, "", 1)])
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 1.0, true)
	_semak(int(hc.get("hp")) == 9 and EquipAuroraRef.dura_slot(pemain, "head") == 95,
		"SP2b: serangan mob damage 1 tolak 5 durability helmet (100 -> %d, hp=%d)" % [
			EquipAuroraRef.dura_slot(pemain, "head"), int(hc.get("hp"))])
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 7 and EquipAuroraRef.dura_slot(pemain, "head") == 85,
		"SP3b: serangan mob damage 2 tolak 10 durability helmet (85 -> %d)" % EquipAuroraRef.dura_slot(pemain, "head"))
	# Reset status supaya ujian masa helmet tidak dicemari tick lapar/dahaga.
	status.set("hunger", 100.0)
	status.set("thirsty", 100.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 0.0)
	status.set("oxygen", 100.0)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	EquipAuroraRef.set_dura(pemain, "head", 100)
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 59.9)
	_semak(EquipAuroraRef.dura_slot(pemain, "head") == 100,
		"SP4b: helmet 59.9 s dipakai belum susut (100)")
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 0.1)
	_semak(EquipAuroraRef.dura_slot(pemain, "head") == 98,
		"SP5b: helmet 60 s dipakai susut 2 (100 -> %d)" % EquipAuroraRef.dura_slot(pemain, "head"))
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	EquipAuroraRef.set_item(pemain, "head", "")
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 1.0)
	EquipAuroraRef.set_item(pemain, "head", ID_HELMET)
	EquipAuroraRef.set_dura(pemain, "head", 98)
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	_semak(EquipAuroraRef.dura_slot(pemain, "head") == 98,
		"SP6b: timer helmet ditetapkan semula bila tidak dipakai (kekal %d)" % EquipAuroraRef.dura_slot(pemain, "head"))
	status.set("oxygen", 100.0)
	status.call("_langkah_tempatan", 30.0)
	_semak(EquipAuroraRef.dura_slot(pemain, "head") == 96,
		"SP7b: helmet 60 s seterusnya susut 2 lagi (98 -> %d)" % EquipAuroraRef.dura_slot(pemain, "head"))
	_set_inv([])
	EquipAuroraRef.set_dura(pemain, "head", 5)
	hc.set("hp", 10)
	hc.call("take_damage", 1.0, true)
	var entri_patah_h: Dictionary = {}
	for e in _inv().senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_HELMET:
			entri_patah_h = e
			break
	_semak(EquipAuroraRef.item_slot(pemain, "head") == ""
			and int(entri_patah_h.get("durability", -1)) == 0
			and str(entri_patah_h.get("nama", "")) == NAMA_HELMET,
		"SP8b: durability 0 -> helmet tertanggal dan masuk beg durability 0")

	# Basic EVA Jetpack: damage -5 setiap 1 damage; bukan mob tidak tolak.
	_set_inv([])
	EquipAuroraRef.set_slot_items(pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain, "backpack", 100)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 1.0, true)
	_semak(int(hc.get("hp")) == 9 and EquipAuroraRef.dura_slot(pemain, "backpack") == 95,
		"SP2j: serangan mob damage 1 tolak 5 durability jetpack (100 -> %d, hp=%d)" % [
			EquipAuroraRef.dura_slot(pemain, "backpack"), int(hc.get("hp"))])
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 7 and EquipAuroraRef.dura_slot(pemain, "backpack") == 85,
		"SP3j: serangan mob damage 2 tolak 10 durability jetpack (85 -> %d)" % EquipAuroraRef.dura_slot(pemain, "backpack"))
	hc.call("take_damage", 2.0)
	_semak(int(hc.get("hp")) == 5 and EquipAuroraRef.dura_slot(pemain, "backpack") == 85,
		"SP4j: damage diri bukan mob tidak tolak durability jetpack")
	hc.set("hp", 10)
	hc.set("is_dead", false)

	# Basic EVA Jetpack: terbang susut 1 durability setiap 18 s; 0 hentikan jet.
	_set_inv([])
	EquipAuroraRef.set_slot_items(pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain, "backpack", 100)
	var sm_jet = pemain.get_node("StateMachine")
	sm_jet.call("tukar_state", sm_jet.get_node("AngkasaState"))
	await get_tree().process_frame
	var state_jet = sm_jet.get_node("AngkasaState")
	var jet_uji = pemain.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	if jet_uji != null:
		jet_uji.emitting = false
		state_jet.call("_kemas_kini_dura", 17.9)
		jet_uji.emitting = true
		state_jet.call("_kemas_kini_dura", 17.9)
		var dura_terbang1: int = EquipAuroraRef.dura_slot(pemain, "backpack")
		state_jet.call("_kemas_kini_dura", 0.1)
		var dura_terbang2: int = EquipAuroraRef.dura_slot(pemain, "backpack")
		_semak(dura_terbang1 == 100 and dura_terbang2 == 99,
			"SP4k: jetpack terbang susut 1 setiap 18 s (100 -> %d -> %d)" % [dura_terbang1, dura_terbang2])
		jet_uji.emitting = false
		state_jet.call("_kemas_kini_dura", 2.0)
		jet_uji.emitting = true
		state_jet.call("_kemas_kini_dura", 17.9)
		_semak(EquipAuroraRef.dura_slot(pemain, "backpack") == 99,
			"SP5k: timer jetpack ditetapkan semula bila tidak terbang (kekal 99)")
		EquipAuroraRef.set_dura(pemain, "backpack", 1)
		jet_uji.emitting = true
		state_jet.call("_kemas_kini_dura", 18.0)
		_semak(EquipAuroraRef.item_slot(pemain, "backpack") == "" and not jet_uji.emitting,
			"SP6k: jetpack durability 0 tertanggal dan jet berhenti")
	else:
		_semak(false, "SP4k: JetThruster wujud untuk ujian durability terbang")

	# Oxygen: perlindungan kekal dengan id item_0038 dan item_0039.
	status.set_process(false)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	status.set("oxygen", 60.0)
	status.set("_baki_oxygen", 0.0)
	EquipAuroraRef.set_slot_items(pemain, {"body": ID_SUIT, "head": ID_HELMET})
	var sm = pemain.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await get_tree().process_frame
	pemain.global_position = Vector2(600, 1200)
	_semak(not bool(status.call("_menyusut_oxygen")),
		"SP9: Basic EVA Helmet (item_0039) + Basic EVA Suit (item_0038) hentikan penyusutan Oxygen")
	EquipAuroraRef.set_item(pemain, "head", "")
	_semak(bool(status.call("_menyusut_oxygen")),
		"SP9b: suit sahaja masih susut Oxygen (perlindungan perlu helmet)")
	EquipAuroraRef.set_item(pemain, "body", ID_SUIT)
	EquipAuroraRef.set_dura(pemain, "body", 77)
	status.call("reset_penuh")
	_semak(EquipAuroraRef.dura_slot(pemain, "body") == 77,
		"SP10: reset_penuh penuhkan Oxygen tanpa ubah durability suit (%d)" % EquipAuroraRef.dura_slot(pemain, "body"))
	pemain.queue_free()
	await get_tree().process_frame

func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

# ==========================================================
# MP: server sebenar + klien sebenar
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

## Fixture sengaja guna nama lama (Aurora Body/Aurora Helmet) untuk uji
## keserasian save lama: server mesti papar nama baharu Basic EVA.
func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var inv := {}
	inv[_email] = [
		{"id": ID_SUIT, "nama": "Aurora Body", "ikon_path": IKON_SUIT, "scene_path": "", "kuantiti": 1, "durability": 100},
		{"id": ID_HELMET, "nama": "Aurora Helmet", "ikon_path": IKON_HELMET, "scene_path": "", "kuantiti": 1},
		{"id": "item_0014", "nama": "Magnetic Shield", "ikon_path": "res://scene/Item/0014MagneticShield/Image_shield.png", "scene_path": "", "kuantiti": 1, "durability": 7},
	]
	var f := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(inv))
		f.close()
	var vital := {}
	vital[_email] = {"hp": 10, "max_hp": 10, "mati": false,
		"tenaga": 100.0, "max_energy": 100.0, "hunger": 100.0, "thirsty": 100.0,
		"oxygen": 100.0, "baki_oxygen": 0.0}
	var fv := FileAccess.open(dir + "/pemain_vital.json", FileAccess.WRITE)
	if fv != null:
		fv.store_string(JSON.stringify(vital))
		fv.close()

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

func _on_init(_d = null) -> void:
	_init = true

func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "SpaceSuit")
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
	return await _tunggu_syarat(9000, func():
		return _level != null and _pemain_mp() != null and _level.get_node_or_null("MultiplayerWorld") != null)

func _tunggu_muat_mp() -> bool:
	var ok := await _tunggu_syarat(6000, func():
		return _pemain_mp() != null and not NetworkManager.vital_tersimpan.is_empty())
	if not ok:
		return false
	var mw = _level.get_node_or_null("MultiplayerWorld")
	await _tunggu_syarat(3500, func():
		return mw != null and bool(mw.get("_pos_tersimpan_dipaka")))
	await _tunggu(300)
	return true

func _putus_dan_tutup_level(tunggu_simpan: bool = false) -> void:
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(2600 if tunggu_simpan else 400)
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		_level = null
	await _tunggu(300)

func _rekod_lokasi_disk() -> Dictionary:
	var laluan := _dir_data() + "/pemain_lokasi.json"
	if not FileAccess.file_exists(laluan):
		return {}
	var f := FileAccess.open(laluan, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var rekod = (data as Dictionary).get(_email, {})
	return rekod if typeof(rekod) == TYPE_DICTIONARY else {}

func _semak_panel_nama_mp(pemain: Node, tag: String) -> void:
	var panel = PANEL_SCRIPT.new()
	panel.name = "PanelUjiSuitMP"
	add_child(panel)
	panel.sediakan(null, "pemain_equipment")
	panel.show_inventory()
	await _tunggu(140)
	var data_body: Dictionary = panel.call("_data_slot_ganti", "body")
	var body_ok: bool = str(data_body.get("id", "")) == ID_SUIT \
		and str(data_body.get("nama", "")) == NAMA_BARU \
		and int(data_body.get("durability", -1)) == EquipAuroraRef.dura_slot(pemain, "body")
	var data_head: Dictionary = panel.call("_data_slot_ganti", "head")
	var head_ok: bool = true
	if EquipAuroraRef.item_slot(pemain, "head") == ID_HELMET:
		head_ok = str(data_head.get("id", "")) == ID_HELMET \
			and str(data_head.get("nama", "")) == NAMA_HELMET \
			and int(data_head.get("durability", -1)) == EquipAuroraRef.dura_slot(pemain, "head")
	_semak(body_ok and head_ok,
		"%s: panel Equipment papar suit '%s' dura %d dan helmet '%s' dura %d" % [
			tag, NAMA_BARU, EquipAuroraRef.dura_slot(pemain, "body"),
			NAMA_HELMET if head_ok else str(data_head.get("nama", "")), EquipAuroraRef.dura_slot(pemain, "head")])
	panel.queue_free()
	await get_tree().process_frame

func _semak_server_serangan_mob() -> void:
	var srv = load("res://server/server.gd").new()
	var email := "mob.dur@shootingstar.test"
	var ws := WsUji.new()
	var klien := {
		"jenis_sambungan": "ws", "ws": ws, "enet_id": 0,
		"pos": Vector2.ZERO, "pos_dihantar": true, "lokasi": Vector2.ZERO,
		"nama": "MobDur", "state": "base", "rot": 0.0, "rot_visual": 0.0,
		"bergerak": false, "siap": true, "putus": false, "putus_masa": 0,
		"email": email, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {}, "vital_masa": 0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "jantina": "lelaki", "kepala": 87,
		"aurora": EquipAuroraRef.mask_dari_items({"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK}),
		"peralatan": {"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK},
		"tool_weapon": {}, "peralatan_dura": {"body": 100, "head": 100, "backpack": 100},
		"tool_weapon_dura": {}, "equip_rev": 0,
		"mayat_id": 0, "mayat_masa": 0.0, "sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}
	srv._klien = {1: klien}
	srv._inventori_klien = {email: []}
	srv._vital_klien = {email: srv.call("_vital_lalai")}
	srv._lokasi_klien = {}

	# Proksi pemain diserang mob: 5 durability setiap 1 damage (server autoritatif).
	srv.call("_on_proksi_kerosakan", 2.0, 1)
	var kd: Dictionary = srv._klien[1]
	var pd = kd.get("peralatan_dura", {})
	var ws_ok := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "equip_dura":
			var ed = m.get("equip_dura", {})
			var pa = ed.get("peralatan", {}) if typeof(ed) == TYPE_DICTIONARY else {}
			if typeof(pa) == TYPE_DICTIONARY and int(pa.get("body", -1)) == 90 \
					and int(pa.get("head", -1)) == 90 \
					and int(pa.get("backpack", -1)) == 90:
				ws_ok = true
	_semak(typeof(pd) == TYPE_DICTIONARY and int(pd.get("body", -1)) == 90
			and int(pd.get("head", -1)) == 90
			and int(pd.get("backpack", -1)) == 90
			and int(srv._vital_klien[email].get("hp", -1)) == 8 and ws_ok,
		"MP-S1: serangan mob 2 tolak 10 durability suit + helmet + jetpack di server dan snapshot dihantar ke klien")
	var rekod = srv._lokasi_klien.get(email, {})
	var rd = rekod.get("peralatan_dura", {}) if typeof(rekod) == TYPE_DICTIONARY else {}
	_semak(typeof(rd) == TYPE_DICTIONARY and int(rd.get("body", -1)) == 90
			and int(rd.get("head", -1)) == 90
			and int(rd.get("backpack", -1)) == 90,
		"MP-S2: durability selepas serangan mob disimpan dalam rekod lokasi")

	# Tick status dan permintaan kerosakan klien (walaupun ditanda dari_mob) tidak
	# boleh menolak durability.
	srv.call("_vital_terapkan_kerosakan", 1, email, srv._vital_klien[email], {"jumlah": 1.0})
	srv.call("_vital_aksi", 1, {"aksi": "kerosakan", "jumlah": 1.0, "dari_mob": true})
	var kd2: Dictionary = srv._klien[1]
	var pd2 = kd2.get("peralatan_dura", {})
	_semak(int(srv._vital_klien[email].get("hp", -1)) == 6
			and typeof(pd2) == TYPE_DICTIONARY and int(pd2.get("body", -1)) == 90
			and int(pd2.get("head", -1)) == 90
			and int(pd2.get("backpack", -1)) == 90,
		"MP-S3: tick status dan damage klien bukan mob tidak tolak durability")

	# Magnetic Shield attachment (server): logik kongsi dengan SP.
	var klien_sh: Dictionary = srv._klien[1]
	klien_sh["tool_weapon"] = {"attachment": "item_0014"}
	klien_sh["tool_weapon_dura"] = {"attachment": 10}
	klien_sh["peralatan"] = {"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK}
	klien_sh["peralatan_dura"] = {"body": 100, "head": 100, "backpack": 100}
	srv._klien[1] = klien_sh
	srv._vital_klien[email]["hp"] = 10
	srv._vital_klien[email]["mati"] = false
	ws.mesej.clear()
	srv.call("_on_proksi_kerosakan", 5.0, 1)
	var dura_sh1: Dictionary = srv._klien[1].get("tool_weapon_dura", {})
	var pd_sh1: Dictionary = srv._klien[1].get("peralatan_dura", {})
	var ws_p1 := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "kerosakan" \
				and bool(m.get("perisai", false)) and int(m.get("baki_perisai", -1)) == 9 \
				and is_zero_approx(float(m.get("jumlah", -1.0))):
			ws_p1 = true
	_semak(int(srv._vital_klien[email].get("hp", -1)) == 10
			and int(dura_sh1.get("attachment", -1)) == 9
			and int(pd_sh1.get("body", -1)) == 100 and int(pd_sh1.get("head", -1)) == 100
			and int(pd_sh1.get("backpack", -1)) == 100
			and int(srv.call("_bilang_perisai", email)) == 9 and ws_p1,
		"MP-P1: serangan mob 5 disekat penuh, HP/suit/helmet/jetpack kekal, durability shield 10 -> 9, kesan perisai disiar")
	srv.call("_on_proksi_kerosakan", 8.0, 1)
	var dura_sh2: Dictionary = srv._klien[1].get("tool_weapon_dura", {})
	var pd_sh2: Dictionary = srv._klien[1].get("peralatan_dura", {})
	var ws_p2 := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "kerosakan" \
				and bool(m.get("perisai", false)) and int(m.get("baki_perisai", -1)) == 8 \
				and is_equal_approx(float(m.get("jumlah", -1.0)), 3.0):
			ws_p2 = true
	_semak(int(srv._vital_klien[email].get("hp", -1)) == 7
			and int(dura_sh2.get("attachment", -1)) == 8
			and int(pd_sh2.get("body", -1)) == 85 and int(pd_sh2.get("head", -1)) == 85
			and int(pd_sh2.get("backpack", -1)) == 85 and ws_p2,
		"MP-P2: serangan mob 8 serap 5 sahaja, baki 3 tolak HP dan 15 durability suit/helmet/jetpack, shield 9 -> 8, kesan baki 3 disiar")
	for i in 8:
		srv.call("_on_proksi_kerosakan", 1.0, 1)
	var klien_sh3: Dictionary = srv._klien[1]
	var tw_sh3 = klien_sh3.get("tool_weapon", {})
	var dura_sh3: Dictionary = klien_sh3.get("tool_weapon_dura", {})
	var rekod_sh: Dictionary = srv._lokasi_klien.get(email, {})
	var tw_rekod_sh = rekod_sh.get("tool_weapon", {}) if typeof(rekod_sh) == TYPE_DICTIONARY else {}
	var dura_rekod_sh = rekod_sh.get("tool_weapon_dura", {}) if typeof(rekod_sh) == TYPE_DICTIONARY else {}
	_semak(int(srv._vital_klien[email].get("hp", -1)) == 7
			and int(dura_sh3.get("attachment", -1)) == 0
			and typeof(tw_sh3) == TYPE_DICTIONARY
			and str((tw_sh3 as Dictionary).get("attachment", "")) == "item_0014"
			and int(srv.call("_bilang_perisai", email)) == 0
			and typeof(tw_rekod_sh) == TYPE_DICTIONARY
			and str((tw_rekod_sh as Dictionary).get("attachment", "")) == "item_0014"
			and int((dura_rekod_sh as Dictionary).get("attachment", -1)) == 0,
		"MP-P3: 8 serangan lagi habiskan durability shield (0), item kekal slot, snapshot perisai 0 dan rekod relog simpan durability 0")
	srv.call("_on_proksi_kerosakan", 2.0, 1)
	_semak(int(srv._vital_klien[email].get("hp", -1)) == 5,
		"MP-P4: shield durability 0 tidak menyerap; serangan mob 2 tolak HP seperti biasa")
	srv.free()

func _uji_mp() -> void:
	await _semak_data()
	_semak_server_serangan_mob()
	_email = "space.suit.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(5000)
	var siap := await _sambung_dan_muat_level()
	_semak(siap, "MP0: sambung dan muat level berjaya")
	if not siap:
		_henti_server()
		return
	var ok_muat := await _tunggu_muat_mp()
	var pemain := _pemain_mp()
	_semak(ok_muat and pemain != null, "MP1: pemain MP sedia")
	if pemain == null:
		_henti_server()
		return
	var inv = _inv()
	var entri_suit: Dictionary = {}
	var entri_helm: Dictionary = {}
	await _tunggu_syarat(4000, func(): return _qty_inv(ID_SUIT) >= 1 and _qty_inv(ID_HELMET) >= 1)
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_SUIT:
			entri_suit = e
		elif typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_HELMET:
			entri_helm = e
	_semak(not entri_suit.is_empty() and str(entri_suit.get("nama", "")) == NAMA_BARU
			and int(entri_suit.get("durability", -1)) == 100,
		"MP2: inventori dari server papar '%s' durability 100 (bukan nama lama) (%s)" % [NAMA_BARU, str(entri_suit)])
	_semak(not entri_helm.is_empty() and str(entri_helm.get("nama", "")) == NAMA_HELMET
			and int(entri_helm.get("durability", -1)) == 100,
		"MP2b: inventori dari server papar '%s' durability 100 (bukan nama lama) (%s)" % [NAMA_HELMET, str(entri_helm)])

	# Equip melalui aliran server MP (klien hantar niat, server pindah item).
	EquipAuroraRef.set_item(pemain, "body", ID_SUIT)
	EquipAuroraRef.set_dura(pemain, "body", 100)
	NetworkManager.equip_aksi(ID_SUIT, "body", true, 100)
	var sedia_equip: bool = await _tunggu_syarat(4000, func():
		return (EquipAuroraRef.item_slot(pemain, "body") == ID_SUIT
			and EquipAuroraRef.dura_slot(pemain, "body") == 100 and _qty_inv(ID_SUIT) == 0))
	_semak(sedia_equip, "MP3: suit dipakai pada slot body dengan durability 100")
	await _semak_panel_nama_mp(pemain, "MP3b")
	EquipAuroraRef.set_item(pemain, "head", ID_HELMET)
	EquipAuroraRef.set_dura(pemain, "head", 100)
	NetworkManager.equip_aksi(ID_HELMET, "head", true, 100)
	var sedia_helm: bool = await _tunggu_syarat(4000, func():
		return (EquipAuroraRef.item_slot(pemain, "head") == ID_HELMET
			and EquipAuroraRef.dura_slot(pemain, "head") == 100 and _qty_inv(ID_HELMET) == 0))
	_semak(sedia_helm, "MP3c: helmet dipakai pada slot head dengan durability 100")
	await _semak_panel_nama_mp(pemain, "MP3d")
	NetworkManager.equip_aksi("item_0014", "attachment", true, 7)
	var sedia_sh: bool = await _tunggu_syarat(4000, func():
		return (EquipSenjataRef.item_slot(pemain, "attachment") == "item_0014"
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 7
			and _qty_inv("item_0014") == 0))
	_semak(sedia_sh, "MP3e: Magnetic Shield dipakai pada slot Attachment dengan durability 7")

	# Damage 2 -> server tolak 10 durability suit dan helmet, klien terima snapshot.
	var hc = pemain.get_node("HealthComponent")
	var sedia_hc: bool = await _tunggu_syarat(4000, func():
		return bool(hc.get("rangkaian")) and not NetworkManager.vital_tersimpan.is_empty())
	_semak(sedia_hc and int(NetworkManager.vital_tersimpan.get("hp", -1)) == 10,
		"MP4: HP rasmi server 10 dan HealthComponent rangkaian")
	hc.call("take_damage", 2.0)
	var damage_ok: bool = await _tunggu_syarat(5000, func():
		return int(NetworkManager.vital_tersimpan.get("hp", -1)) == 8)
	await _tunggu(350)
	_semak(damage_ok and EquipAuroraRef.dura_slot(pemain, "body") == 100
			and EquipAuroraRef.dura_slot(pemain, "head") == 100
			and EquipSenjataRef.item_slot(pemain, "attachment") == "item_0014"
			and int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)) == 7,
		"MP5: damage bukan mob dari klien turunkan HP tanpa tolak durability (suit 100 -> %d, helmet 100 -> %d, shield 7 -> %d, hp=%s)" % [
			EquipAuroraRef.dura_slot(pemain, "body"), EquipAuroraRef.dura_slot(pemain, "head"),
			int(EquipSenjataRef.data_slot(pemain, "attachment").get("durability", -1)),
			str(NetworkManager.vital_tersimpan.get("hp"))])

	# Pemakaian 60 s: server susut 2 dan hantar ke klien (100 -> 98).
	var t0 := Time.get_ticks_msec()
	var wear_ok: bool = await _tunggu_syarat(66000, func():
		return EquipAuroraRef.dura_slot(pemain, "body") <= 98 and EquipAuroraRef.dura_slot(pemain, "head") <= 98)
	var dt_wear: float = float(Time.get_ticks_msec() - t0) / 1000.0
	_semak(wear_ok and EquipAuroraRef.dura_slot(pemain, "body") == 98
			and EquipAuroraRef.dura_slot(pemain, "head") == 98
			and dt_wear >= 57.0 and dt_wear <= 65.0,
		"MP6: 60 s dipakai susut 2 di server (suit 100 -> %d, helmet 100 -> %d, %.1f s)" % [
			EquipAuroraRef.dura_slot(pemain, "body"), EquipAuroraRef.dura_slot(pemain, "head"), dt_wear])

	# Putus, server simpan, mula semula, sambung semula: durability kekal.
	var dura_sebelum := EquipAuroraRef.dura_slot(pemain, "body")
	var dura_helm_sebelum := EquipAuroraRef.dura_slot(pemain, "head")
	await _putus_dan_tutup_level(true)
	_henti_server()
	await _tunggu(700)
	var rekod := _rekod_lokasi_disk()
	var eq_disk = rekod.get("peralatan", {})
	var dura_disk = rekod.get("peralatan_dura", {})
	var tw_disk = rekod.get("tool_weapon", {})
	var dura_tw_disk = rekod.get("tool_weapon_dura", {})
	_semak(typeof(eq_disk) == TYPE_DICTIONARY and str((eq_disk as Dictionary).get("body", "")) == ID_SUIT
			and str((eq_disk as Dictionary).get("head", "")) == ID_HELMET
			and typeof(dura_disk) == TYPE_DICTIONARY
			and int((dura_disk as Dictionary).get("body", -1)) == dura_sebelum
			and int((dura_disk as Dictionary).get("head", -1)) == dura_helm_sebelum
			and typeof(tw_disk) == TYPE_DICTIONARY
			and str((tw_disk as Dictionary).get("attachment", "")) == "item_0014"
			and typeof(dura_tw_disk) == TYPE_DICTIONARY
			and int((dura_tw_disk as Dictionary).get("attachment", -1)) == 7,
		"MP7: server simpan equipment dan durability suit + helmet + shield attachment dalam pemain_lokasi.json (%s, %s, %s, %s)" % [str(eq_disk), str(dura_disk), str(tw_disk), str(dura_tw_disk)])

	_mula_server()
	await _tunggu(5000)
	var siap2 := await _sambung_dan_muat_level()
	_semak(siap2, "MP8: sambung semula selepas restart server berjaya")
	if siap2:
		var ok2 := await _tunggu_muat_mp()
		var p2 := _pemain_mp()
		var pulih: bool = await _tunggu_syarat(5000, func():
			return (p2 != null and EquipAuroraRef.item_slot(p2, "body") == ID_SUIT
				and EquipAuroraRef.item_slot(p2, "head") == ID_HELMET))
		_semak(ok2 and pulih and EquipAuroraRef.dura_slot(p2, "body") == dura_sebelum
				and EquipAuroraRef.dura_slot(p2, "head") == dura_helm_sebelum
				and EquipSenjataRef.item_slot(p2, "attachment") == "item_0014"
				and int(EquipSenjataRef.data_slot(p2, "attachment").get("durability", -1)) == 7,
			"MP9: klien terima suit dura %d, helmet dura %d dan shield attachment dura %d selepas join lewat (dapat %d, %d, %d)" % [
				dura_sebelum, dura_helm_sebelum, 7,
				EquipAuroraRef.dura_slot(p2, "body") if p2 != null else -1,
				EquipAuroraRef.dura_slot(p2, "head") if p2 != null else -1,
				int(EquipSenjataRef.data_slot(p2, "attachment").get("durability", -1)) if p2 != null else -1])
		if p2 != null:
			await _semak_panel_nama_mp(p2, "MP9b")
			var st = p2.get_node("StatusPemain")
			_semak(st != null and EquipAuroraRef.item_slot(p2, "head") == ID_HELMET
					and StatusRef.ID_HELMET_AURORA == ID_HELMET,
				"MP10: StatusPemain wujud bersama Basic EVA Helmet id item_0039")
		await _putus_dan_tutup_level()
	_henti_server()
	await _tunggu(400)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
		_henti_server()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
