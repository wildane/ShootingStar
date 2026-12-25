extends Button

# --- SLOT INSPECTOR ---
# Senarai jenis dron yang boleh dipilih (3 jenis)
@export var drone_scenes: Array[PackedScene] = []
@export var drone_names: Array[String] = []
# ID item dalam beg yang membuka setiap jenis dron (selari dengan drone_scenes).
@export var drone_item_ids: Array[String] = []
@export var spawn_icon: Texture2D

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")
const IKON_LALAI: Texture2D = preload("res://scene/WeaponAttachment/weapon_attachment_default.png")
const IKON_DRON: Texture2D = preload("res://scene/WeaponAttachment/Drone/Image_836.png")
const IKON_PISTOL: Texture2D = preload("res://scene/Item/0043Pistol/Image_pistol.png")
## Aset dron dipanaskan semasa load supaya tekan pertama tidak memuatkan
## scene/tekstur/ikon glow secara mendadak.
const DRONE_PRAPRELOAD: Array = [
	preload("res://scene/WeaponAttachment/Drone/DroneRingan.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneSederhana.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneBerat.tscn"),
]
const WARNA_AKTIF: Color = Color(0.45, 0.95, 1.0, 1.0)

# --- KEADAAN ---
# Hanya SATU dron boleh aktif pada satu masa
var active_drone: Node2D = null
var active_index: int = -1
## true bila pemain sedang memandu kapal: dron dimatikan dan dikunci OFF.
var _dalam_kapal: bool = false
## Tanda aktif visual untuk Gun (belum ada logik tembak).
var _gun_aktif: bool = false
## Id item slot Weapon terakhir yang digunakan untuk ikon/keadaan.
var _id_slot_terakhir: String = ""
var _aset_dipanaskan: bool = false


func _ready() -> void:
	add_to_group("DroneDeployer")
	pressed.connect(_on_self_pressed)
	tooltip_text = "Weapon Attachment"
	_pra_panaskan_aset()
	icon = _ikon_slot_weapon()
	_id_slot_terakhir = _id_tool_weapon("drone")
	_sambung_inventori.call_deferred()
	_sambung_panel_pemain.call_deferred()
	_susun_tanda_aktif.call_deferred()

## Preload + panaskan semua aset dron dan ikon glow semasa load. Ini elak
## lag tekan pertama (instantiate scene, muat tekstur, jana ikon glow).
func _pra_panaskan_aset() -> void:
	if _aset_dipanaskan:
		return
	_aset_dipanaskan = true
	# Jana/cache ikon glow aktif untuk dron dan pistol sekali sahaja di sini.
	if IKON_DRON != null:
		IkonWarnaRef.ikon(IKON_DRON, WARNA_AKTIF)
	if IKON_PISTOL != null:
		IkonWarnaRef.ikon(IKON_PISTOL, WARNA_AKTIF)
	var sudah: Dictionary = {}
	var senarai: Array = []
	senarai.append_array(DRONE_PRAPRELOAD)
	senarai.append_array(drone_scenes)
	for s in senarai:
		if not (s is PackedScene):
			continue
		var ps := s as PackedScene
		var kunci: String = ps.resource_path
		if kunci != "" and sudah.has(kunci):
			continue
		if kunci != "":
			sudah[kunci] = true
		# Instantiate dan buang tanpa masuk pokok: cache scene/tekstur/subscene
		# sudah panas, jadi tekan pertama hanya add_child.
		var calon := ps.instantiate()
		if calon != null:
			calon.free()

## Semak slot Weapon setiap bingkai (murah): selepas relog/load save, slot
## dipulihkan oleh sistem simpan tanpa isyarat inventori; ikon mesti ikut.
func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	var id := _id_tool_weapon("drone")
	if id != _id_slot_terakhir:
		_kemas_kini_alat()

## Panel Player Tools / Weapon (jika HUD Player ada).
func _panel_tools_weapon() -> Node:
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(hud):
			var panel = hud.get("_panel")
			if panel != null and is_instance_valid(panel) and str(panel.get("mod_sumber")) == "pemain_tools_weapon":
				return panel
	return null

func _pemain_tempatan() -> Node:
	if not is_inside_tree():
		return null
	return EquipSuitRef.cari_pemain_tempatan(get_tree())

## Item yang sedang di-equip dalam slot pemain (cth. "drone", "left_hand", "right_hand").
func _id_tool_weapon(slot: String) -> String:
	if is_inside_tree():
		var pemain: Node = EquipSuitRef.cari_pemain_tempatan(get_tree())
		if pemain != null:
			var id: String = EquipSenjataRef.item_slot(pemain, slot)
			if id != "":
				return id
	var panel := _panel_tools_weapon()
	if panel != null and panel.has_method("id_slot_tool_weapon"):
		return str(panel.call("id_slot_tool_weapon", slot))
	return ""

func _sambung_panel_pemain() -> void:
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if not is_instance_valid(hud):
			continue
		var sig := "panel_ditukar"
		if not hud.has_signal(sig):
			continue
		if not hud.is_connected(sig, _on_panel_pemain_ditukar):
			hud.connect(sig, _on_panel_pemain_ditukar)

func _on_panel_pemain_ditukar(_panel, _mod: String) -> void:
	_kemas_kini_alat()

func _sambung_inventori() -> void:
	var inv = _inventori()
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)

func _on_inventori_berubah() -> void:
	_kemas_kini_alat()

func _induk_ui() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n is CanvasLayer:
			return n
		n = n.get_parent()
	return get_tree().current_scene

func _inventori():
	return get_node_or_null("/root/InventoryManager")

func _ada_dalam_beg(id_item: String) -> bool:
	var inv = _inventori()
	if inv == null:
		return false
	for barang in inv.senarai_barang:
		if barang.get("id") == id_item and int(barang.get("kuantiti", 0)) > 0:
			return true
	return false

## Benar bila dron sedang di-equip dalam slot Drone pemain.
func _ada_di_slot_weapon(id_item: String) -> bool:
	if id_item == "":
		return false
	return _id_tool_weapon("drone") == id_item

# Senarai indeks jenis dron yang sah: hanya dron yang sedang di-equip dalam
# slot Drone.
func _jenis_terbuka() -> Array:
	var hasil: Array = []
	for i in drone_scenes.size():
		if drone_scenes[i] == null:
			continue
		var id_item: String = drone_item_ids[i] if i < drone_item_ids.size() else ""
		if id_item != "" and not _ada_di_slot_weapon(id_item):
			continue
		hasil.append(i)
	return hasil

func _nama_jenis(i: int) -> String:
	if i < drone_names.size() and drone_names[i] != "":
		return drone_names[i]
	var s := drone_scenes[i]
	if s != null:
		return s.resource_path.get_file().get_basename()
	return "Drone %d" % (i + 1)

func _ialah_drone(id_item: String) -> bool:
	return EquipSenjataRef.DRONE_IDS.has(id_item)

func _indeks_drone_id(id_item: String) -> int:
	if id_item.is_empty():
		return -1
	for i in drone_item_ids.size():
		if drone_item_ids[i] == id_item:
			return i
	return -1

func _indeks_drone_slot_weapon() -> int:
	return _indeks_drone_id(_id_tool_weapon("drone"))

## Data item untuk satu slot: cari dalam beg dahulu, kemudian snapshot slot.
func _data_item_slot(slot: String, id_item: String) -> Dictionary:
	if id_item.is_empty():
		return {}
	var inv = _inventori()
	if inv != null:
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id_item:
				return barang
	var pemain: Node = EquipSuitRef.cari_pemain_tempatan(get_tree()) if is_inside_tree() else null
	if pemain != null:
		var data: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
		if str(data.get("id", "")) == id_item:
			return data
	return {}

## Ikon butang Weapon Attachment: ikut dron dalam slot Drone sahaja;
## slot kosong (atau bukan dron) = weapon_attachment_default.png.
func _ikon_slot_weapon() -> Texture2D:
	var id := _id_tool_weapon("drone")
	if id.is_empty() or not _ialah_drone(id):
		return IKON_LALAI
	var data: Dictionary = _data_item_slot("drone", id)
	if data.get("ikon") is Texture2D:
		return data["ikon"] as Texture2D
	var lalai: Dictionary = EquipSenjataRef.data_lalai(id)
	if lalai.get("ikon") is Texture2D:
		return lalai["ikon"] as Texture2D
	return IKON_LALAI

func _susun_tanda_aktif() -> void:
	var id := _id_tool_weapon("drone")
	var ikon: Texture2D = _ikon_slot_weapon()
	var aktif: bool = false
	var pemain := _pemain_tempatan()
	if pemain != null:
		_gun_aktif = EquipSenjataRef.pistol_aktif(pemain)
	if _ialah_drone(id):
		aktif = not _dalam_kapal and active_index >= 0 and active_index == _indeks_drone_id(id)
	elif _ialah_drone(id) == false and pemain != null \
			and EquipSenjataRef.tangan_guna(pemain, EquipSenjataRef.ID_PISTOL) != "":
		# Tiada dron: butang kekal boleh aktif/simpan Gun di tangan.
		aktif = not _dalam_kapal and _gun_aktif
	if aktif and ikon != null:
		icon = IkonWarnaRef.ikon(ikon, WARNA_AKTIF)
	else:
		icon = ikon
	self_modulate = Color.WHITE

## Dipanggil selepas inventory/panel/slot Drone atau tangan berubah.
func _kemas_kini_alat() -> void:
	var id := _id_tool_weapon("drone")
	_id_slot_terakhir = id
	if active_index >= 0 and _indeks_drone_id(id) != active_index:
		_matikan_drone()
	var pemain := _pemain_tempatan()
	if pemain != null:
		_gun_aktif = EquipSenjataRef.pistol_aktif(pemain)
	_susun_tanda_aktif()

## Keserasian: panggilan lama untuk segarkan pilihan jenis/ikon.
func _isi_butang_jenis() -> void:
	_susun_tanda_aktif()

func _isi_butang_tool_weapon() -> void:
	_susun_tanda_aktif()

## Tiada menu pilihan lagi; butang utama terus menghidupkan/mematikan alat.
func tutup_menu() -> void:
	pass

## Dipanggil kapal bila pemain masuk atau keluar kapal.
## Masuk kapal: dron (senjata pemain) dimatikan dan dikunci OFF.
## Keluar kapal: dron dimatikan automatik.
## Dalam multiplayer, server juga paksa drone_state OFF dan tolak cubaan
## menghidupkan dron semasa dalam kapal.
func set_dalam_kapal(nilai: bool) -> void:
	if _dalam_kapal == nilai:
		return
	_dalam_kapal = nilai
	_matikan_drone()
	_gun_aktif = false
	var pemain := _pemain_tempatan()
	if pemain != null:
		EquipSenjataRef.set_senjata_aktif(pemain, "")
	tutup_menu()
	_susun_tanda_aktif()

## true bila pemain sedang memandu kapal (dron dikunci OFF).
func sedang_dalam_kapal() -> bool:
	return _dalam_kapal

func _on_self_pressed() -> void:
	var id := _id_tool_weapon("drone")
	if _dalam_kapal:
		if _ialah_drone(id):
			_tunjuk_hint("Drone is off while piloting the ship")
		return
	if _ialah_drone(id):
		var i := _indeks_drone_id(id)
		if i < 0 or i >= drone_scenes.size() or drone_scenes[i] == null:
			return
		if active_index >= 0:
			_matikan_drone()
		else:
			_aktifkan(i)
		return
	# Slot Drone kosong: butang masih boleh aktif/simpan Gun yang di tangan.
	var pemain := _pemain_tempatan()
	if pemain != null and EquipSenjataRef.tangan_guna(pemain, EquipSenjataRef.ID_PISTOL) != "":
		var aktif: bool = not EquipSenjataRef.pistol_aktif(pemain)
		EquipSenjataRef.set_senjata_aktif(pemain, EquipSenjataRef.ID_PISTOL if aktif else "")
		_gun_aktif = EquipSenjataRef.pistol_aktif(pemain)
		_susun_tanda_aktif()
		return
	_tunjuk_hint("Equip a drone in the Drone slot first")

# Aktifkan jenis dron i (jenis lain automatik dimatikan)
func _aktifkan(i: int) -> void:
	# Dalam kapal: dron terkunci OFF dalam semua laluan (butang, isyarat, kod).
	if _dalam_kapal:
		_matikan_drone()
		return
	if i < 0 or i >= drone_scenes.size() or drone_scenes[i] == null:
		print("Gagal: Dron pada slot %d tiada di Inspector butang!" % i)
		return
	var id_item: String = drone_item_ids[i] if i < drone_item_ids.size() else ""
	if id_item == "" or not _ada_di_slot_weapon(id_item):
		_tunjuk_hint("Equip a drone in the Drone slot first")
		return

	# Multiplayer: server yang sahkan dan siar state dron.
	var net = get_node_or_null("/root/NetworkManager")
	if net != null and bool(net.get("aktif")):
		active_index = i
		_susun_tanda_aktif()
		net.call("send", {"type": "drone_toggle", "index": i})
		print("Dron aktif (rangkaian) slot ", i)
		return

	_kosongkan_drone()

	var player := get_tree().get_first_node_in_group("Player")
	if player == null:
		print("Gagal: Node Player tidak dijumpai dalam group 'Player'")
		return

	var dron: Node2D = drone_scenes[i].instantiate()
	dron.global_position = player.global_position
	get_tree().current_scene.add_child(dron)

	active_drone = dron
	active_index = i
	_susun_tanda_aktif()
	print("Dron aktif (", _nama_jenis(i), ") - ", dron.name)

func _matikan_drone() -> void:
	var net = get_node_or_null("/root/NetworkManager")
	if net != null and bool(net.get("aktif")):
		active_index = -1
		_kosongkan_drone()
		_susun_tanda_aktif()
		net.call("send", {"type": "drone_toggle", "index": -1})
		print("Dron telah dipadam (OFF) (rangkaian)")
		return
	_kosongkan_drone()
	active_index = -1
	_susun_tanda_aktif()
	print("Dron telah dipadam (OFF)")

func _kosongkan_drone() -> void:
	if is_instance_valid(active_drone):
		active_drone.queue_free()
	active_drone = null

# Mesej pendek pada panel info (tutup sendiri selepas 2 saat)
func _tunjuk_hint(teks: String) -> void:
	print("Dron: ", teks)
	var adegan := get_tree().current_scene
	if adegan == null:
		return
	var lbl := adegan.find_child("InfoText", true, false) as Label
	if lbl == null:
		return
	lbl.text = teks
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(lbl) and lbl.text == teks:
		lbl.text = ""
