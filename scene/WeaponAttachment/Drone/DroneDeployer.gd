extends Button

# --- SLOT INSPECTOR ---
# Senarai jenis dron yang boleh dipilih (3 jenis)
@export var drone_scenes: Array[PackedScene] = []
@export var drone_names: Array[String] = []
# ID item dalam beg yang membuka setiap jenis dron (selari dengan drone_scenes).
# Jenis hanya boleh dipilih selepas dron itu dibuat di Fabricator.
# Biarkan kosong untuk jenis yang sentiasa terbuka.
@export var drone_item_ids: Array[String] = []
@export var spawn_icon: Texture2D

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")

# --- KEADAAN ---
# Hanya SATU dron boleh aktif pada satu masa
var active_drone: Node2D = null
var active_index: int = -1
## true bila pemain sedang memandu kapal: dron dimatikan dan dikunci OFF.
var _dalam_kapal: bool = false

var _opsi: HBoxContainer
var _tween_opsi: Tween = null
var _butang_jenis: Dictionary = {} # indeks dron -> Button
var _kumpulan: ButtonGroup
var _butang_tool_weapon: Array[Button] = []
var _baris_tool_weapon: HBoxContainer = null
var _jenis_tool_weapon: String = ""

# Warna ikon setiap jenis (sama dengan warna dron dalam game)
const WARNA_JENIS: Array[Color] = [Color(0.45, 0.95, 1.0), Color.WHITE, Color(1.0, 0.65, 0.25)]
# Warna ikon semasa dron OFF: kelabu pertengahan supaya nampak atas
# background gelap (hitam) dan juga background cerah
const WARNA_OFF: Color = Color(0.62, 0.66, 0.72, 0.95)


func _ready() -> void:
	add_to_group("DroneDeployer")
	pressed.connect(_on_self_pressed)
	if spawn_icon:
		icon = spawn_icon
	# Belum ada dron dipilih: ikon butang utama jadi kelabu (OFF)
	self_modulate = WARNA_OFF
	# _ready() boleh berlaku semasa induk masih menyediakan anak-anak,
	# jadi bina baris pilihan secara deferred supaya add_child() tak gagal.
	_bina_pemilih.call_deferred()
	_sambung_inventori.call_deferred()
	_sambung_panel_pemain.call_deferred()
	_bina_butang_tool_weapon.call_deferred()
	# Butang child ikut saiz/kedudukan butang utama bila layout HUD berubah.
	if not item_rect_changed.is_connected(_letak_baris_tool_weapon):
		item_rect_changed.connect(_letak_baris_tool_weapon)

## Panel Player Tools / Weapon (jika HUD Player ada). Bila pemain memilih
## Tool / Weapon dalam UI Tools / Weapon, item itu keluar sebagai child
## button supaya pemain boleh memilihnya untuk digunakan.
func _panel_tools_weapon() -> Node:
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(hud):
			var panel = hud.get("_panel")
			if panel != null and is_instance_valid(panel) and str(panel.get("mod_sumber")) == "pemain_tools_weapon":
				return panel
	return null

## Item yang sedang di-equip dalam slot Tool atau Weapon pemain ("", "tool", "weapon").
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

## Pilih item untuk slot Tool / Weapon sebagai child button. Butang anak
## menggunakan ikon item dan menandakan pilihan aktif pada butang utama.
func _ada_tool_weapon_terpilih() -> bool:
	return not _id_tool_weapon("tool").is_empty() or not _id_tool_weapon("weapon").is_empty()

## Bina child button kiri/kanan butang utama bagi setiap Tool / Weapon yang
## dipilih dalam UI Tools / Weapon. Dipanggil setiap kali menu dibuka.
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
	_isi_butang_tool_weapon()
	_isi_butang_jenis()
	if active_index >= 0 and not _butang_jenis.has(active_index):
		_matikan_drone()
	_susun_tanda_aktif()
	Sfx.pasang_klik(self)

## Bina child button Tool / Weapon sebagai anak butang utama (ikon
## WeaponAttachment) supaya ia sentiasa rapat dan ikut kedudukan ikon.
## Butang ini muncul bila pemain memilih item dalam UI Tools / Weapon.
func _bina_butang_tool_weapon() -> void:
	for b in _butang_tool_weapon:
		if is_instance_valid(b):
			b.queue_free()
	_butang_tool_weapon.clear()
	# Bekas sebaris di kanan ikon utama untuk child button Tool / Weapon.
	if _baris_tool_weapon == null or not is_instance_valid(_baris_tool_weapon):
		_baris_tool_weapon = HBoxContainer.new()
		_baris_tool_weapon.name = "ButangToolWeaponAnak"
		_baris_tool_weapon.visible = false
		_baris_tool_weapon.z_index = 100
		_baris_tool_weapon.add_theme_constant_override("separation", 2)
		_baris_tool_weapon.set_meta("hud_urus_visible", true)
		add_child(_baris_tool_weapon)
		_letak_baris_tool_weapon()
	_isi_butang_tool_weapon()

## Letak baris child button rapat di kanan ikon utama, sejajar tengah.
## Bawah ikon sudah ada ButangThreat, jadi kanan ikon ialah ruang kosong.
func _letak_baris_tool_weapon() -> void:
	if _baris_tool_weapon == null or not is_instance_valid(_baris_tool_weapon):
		return
	var tinggi := maxf(_baris_tool_weapon.size.y, _baris_tool_weapon.get_combined_minimum_size().y)
	if tinggi <= 0.0:
		tinggi = 28.0
	_baris_tool_weapon.position = Vector2(size.x + 2.0, maxf(0.0, (size.y - tinggi) * 0.5))

## Lebar baris child button bila kelihatan (0 bila kosong/tersembunyi).
func _lebar_baris_tool_weapon() -> float:
	if _baris_tool_weapon == null or not is_instance_valid(_baris_tool_weapon) or not _baris_tool_weapon.visible:
		return 0.0
	return maxf(_baris_tool_weapon.size.x, _baris_tool_weapon.get_combined_minimum_size().x)

func _isi_butang_tool_weapon() -> void:
	if _baris_tool_weapon != null and is_instance_valid(_baris_tool_weapon):
		# Buang semua anak baris (bukan hanya yang dijejak) supaya tiada butang
		# lama tertinggal/berganda bila senarai dibina semula.
		for anak in _baris_tool_weapon.get_children():
			_baris_tool_weapon.remove_child(anak)
			anak.queue_free()
	_butang_tool_weapon.clear()
	if _baris_tool_weapon == null or not is_instance_valid(_baris_tool_weapon):
		return
	var inv = _inventori()
	var pemain: Node = EquipSuitRef.cari_pemain_tempatan(get_tree()) if is_inside_tree() else null
	for slot in ["tool", "weapon"]:
		var id: String = _id_tool_weapon(slot)
		if id.is_empty():
			continue
		var data: Dictionary = {}
		if inv != null:
			for barang in inv.senarai_barang:
				if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id:
					data = barang
					break
		# Item sudah di-equip (keluar dari beg): guna snapshot slot / data lalai.
		if data.is_empty() and pemain != null:
			data = EquipSenjataRef.data_slot(pemain, slot)
		if not (data.get("ikon") is Texture2D):
			var lalai: Dictionary = EquipSenjataRef.data_lalai(id)
			if lalai.get("ikon") is Texture2D:
				data["ikon"] = lalai["ikon"]
			if str(data.get("nama", "")) == "" or str(data.get("nama", "")) == id:
				data["nama"] = str(lalai.get("nama", id))
		var b := Button.new()
		b.name = "Butang_%s" % slot.capitalize()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(28, 28)
		b.flat = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.icon = data.get("ikon")
		b.tooltip_text = str(data.get("nama", id))
		b.set_meta("jenis_slot", slot)
		b.set_meta("id_item", id)
		b.toggled.connect(_on_tool_weapon_ditukar.bind(slot, id))
		_baris_tool_weapon.add_child(b)
		Sfx.pasang_klik(b)
		_butang_tool_weapon.append(b)
	_baris_tool_weapon.visible = not _butang_tool_weapon.is_empty()
	_baris_tool_weapon.reset_size()
	_letak_baris_tool_weapon()
	_susun_tanda_aktif()

func _on_tool_weapon_ditukar(ditekan: bool, slot: String, id: String) -> void:
	if ditekan:
		_jenis_tool_weapon = slot
		for b in _butang_tool_weapon:
			if is_instance_valid(b) and str(b.get_meta("jenis_slot", "")) != slot:
				b.set_pressed_no_signal(false)
		_tunjuk_hint("%s selected" % id)
	elif _jenis_tool_weapon == slot:
		_jenis_tool_weapon = ""



func _induk_ui() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n is CanvasLayer:
			return n
		n = n.get_parent()
	return get_tree().current_scene


func _inventori():
	return get_node_or_null("/root/InventoryManager")


# Dron hanya muncul dalam senarai bila item dron itu ada dalam beg
func _sambung_inventori() -> void:
	var inv = _inventori()
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)


func _on_inventori_berubah() -> void:
	_isi_butang_jenis()
	_isi_butang_tool_weapon()
	# Dron yang sedang aktif tidak lagi di-equip dalam slot Weapon -> matikan
	if active_index >= 0 and not _butang_jenis.has(active_index):
		_matikan_drone()
	_susun_tanda_aktif()


func _ada_dalam_beg(id_item: String) -> bool:
	var inv = _inventori()
	if inv == null:
		return false
	for barang in inv.senarai_barang:
		if barang.get("id") == id_item and int(barang.get("kuantiti", 0)) > 0:
			return true
	return false


## Benar bila dron sedang di-equip dalam slot Weapon pemain.
func _ada_di_slot_weapon(id_item: String) -> bool:
	if id_item == "":
		return false
	return _id_tool_weapon("weapon") == id_item


# Senarai indeks jenis dron yang sah: hanya dron yang sedang di-equip dalam
# slot Weapon. Dron dalam beg tidak lagi muncul di dropdown.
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


func _warna_jenis(i: int) -> Color:
	return WARNA_JENIS[i % WARNA_JENIS.size()]


# Baris butang pilihan jenis dron - gaya sama dengan butang build (32x32, expand ke kanan)
func _bina_pemilih() -> void:
	var induk := _induk_ui()
	if induk == null or drone_scenes.is_empty():
		return

	_opsi = HBoxContainer.new()
	_opsi.visible = false
	_opsi.modulate.a = 0.0
	_opsi.scale.x = 0.0
	_opsi.z_index = 100
	_opsi.add_theme_constant_override("separation", 2)
	# Menu dron tidak ikut HUD lain bila HUD disembunyikan/ditunjuk semula
	# (contoh semasa keluar kapal). Tanpa ini _opsi.visible ditetapkan true
	# walaupun menu tertutup, jadi tap pertama hanya menutup semula.
	_opsi.set_meta("hud_urus_visible", true)

	induk.add_child(_opsi)
	_isi_butang_jenis()

	# Kemas kini baris bila dron baru siap dibuat di Fabricator
	_sambung_inventori()
	_susun_tanda_aktif()
	print("Pemilih dron dibina: ", _jenis_terbuka().size(), " jenis terbuka")


# Isi semula baris dengan jenis dron yang sudah dibuat sahaja
func _isi_butang_jenis() -> void:
	if _opsi == null:
		return

	for anak in _opsi.get_children():
		_opsi.remove_child(anak)
		anak.queue_free()
	_butang_jenis.clear()

	_kumpulan = ButtonGroup.new()
	_kumpulan.allow_unpress = true # tekan jenis yang sama = matikan dron

	for i in _jenis_terbuka():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _kumpulan
		b.custom_minimum_size = Vector2(32, 32)
		b.flat = true # sama macam butang build: tiada latar
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true # ikon 409x437 dikecilkan ke 32x32
		b.icon = spawn_icon
		b.self_modulate = _warna_jenis(i)
		b.tooltip_text = _nama_jenis(i)
		b.toggled.connect(_on_jenis_ditukar.bind(i))
		_opsi.add_child(b)
		Sfx.pasang_klik(b)
		_butang_jenis[i] = b


# Butang utama:
# - Dron aktif  -> tekan = matikan dron (ikon jadi kelabu semula)
# - Dron OFF    -> tekan = buka baris pilihan jenis dron yang sudah dibuat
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
	# Tutup menu pada kedua-dua arah (masuk dan keluar kapal) supaya state
	# menu sentiasa bersih dan satu tap terus membuka pilihan dron.
	tutup_menu()
	_susun_tanda_aktif()


## true bila pemain sedang memandu kapal (dron dikunci OFF).
func sedang_dalam_kapal() -> bool:
	return _dalam_kapal


func _on_self_pressed() -> void:
	# Semasa memandu kapal, dron tidak dibenarkan. Tekan ditolak dengan mesej.
	if _dalam_kapal:
		tutup_menu()
		_tunjuk_hint("Drone is off while piloting the ship")
		return
	if active_index >= 0:
		_matikan_drone()
		tutup_menu()
		return

	if _opsi == null:
		return

	if _jenis_terbuka().is_empty():
		tutup_menu()
		_tunjuk_hint("Equip a drone in the Weapon slot first")
		return

	# Menu benar-benar terbuka (kelihatan dan tidak terlipat) -> tekan tutup.
	# Menu yang visible tetapi scale/alpha 0 (state kotor) dianggap tertutup
	# supaya satu tap terus membuka pilihan dron.
	if _opsi.visible and _opsi.scale.x > 0.001 and _opsi.modulate.a > 0.001:
		tutup_menu()
		return

	# Tutup panel bina / inventori dulu supaya tak bertindih
	_tutup_menu_lain()

	# Segarkan senarai setiap kali menu dibuka (dron baru mungkin baru siap)
	_isi_butang_jenis()
	_susun_tanda_aktif()

	# Letak baris pilihan dron di kanan butang ini. Kalau child button Tool /
	# Weapon sedang kelihatan, letak selepas baris itu supaya tidak bertindih.
	var jarak := size.x + 2.0
	var lebar_baris := _lebar_baris_tool_weapon()
	if lebar_baris > 0.0:
		jarak += lebar_baris + 2.0
	_opsi.position = global_position + Vector2(jarak, 0.0)
	_opsi.pivot_offset = Vector2.ZERO
	_batal_tween_opsi()
	_opsi.scale.x = 0.0
	_opsi.modulate.a = 0.0
	_opsi.visible = true
	_tween_opsi = create_tween().set_parallel(true)
	_tween_opsi.tween_property(_opsi, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC)
	_tween_opsi.tween_property(_opsi, "modulate:a", 1.0, 0.2)


func _tutup_menu_lain() -> void:
	var induk := get_parent()
	if induk == null:
		return
	for nod in induk.get_children():
		if nod == self:
			continue
		if nod.has_method("tutup_menu_cepat"):
			nod.tutup_menu_cepat()
		elif nod.has_method("tutup_menu"):
			nod.tutup_menu()


func _batal_tween_opsi() -> void:
	if _tween_opsi != null and _tween_opsi.is_valid():
		_tween_opsi.kill()
	_tween_opsi = null


func tutup_menu() -> void:
	_batal_tween_opsi()
	if _opsi == null:
		return
	_opsi.scale.x = 0.0
	_opsi.modulate.a = 0.0
	_opsi.visible = false


func _on_jenis_ditukar(ditekan: bool, i: int) -> void:
	if ditekan:
		_aktifkan(i)
	elif active_index == i:
		_matikan_drone()


# Aktifkan jenis dron i (jenis lain automatik dimatikan)
func _aktifkan(i: int) -> void:
	# Dalam kapal: dron terkunci OFF dalam semua laluan (butang, isyarat, kod).
	if _dalam_kapal:
		_matikan_drone()
		tutup_menu()
		return
	if i < 0 or i >= drone_scenes.size() or drone_scenes[i] == null:
		print("Gagal: Dron pada slot %d tiada di Inspector butang!" % i)
		return

	if not _butang_jenis.has(i):
		_tunjuk_hint(_nama_jenis(i) + " has not been crafted yet")
		return

	# Multiplayer: server yang sahkan dan siar state dron.
	var net = get_node_or_null("/root/NetworkManager")
	if net != null and bool(net.get("aktif")):
		active_index = i
		_susun_tanda_aktif()
		tutup_menu()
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
	tutup_menu()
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


# Kemas kini ikon butang utama + tanda jenis yang sedang aktif
func _susun_tanda_aktif() -> void:
	for i in _butang_jenis.keys():
		var b: Button = _butang_jenis[i]
		b.set_pressed_no_signal(i == active_index)
		b.modulate = Color.WHITE if i == active_index else Color(0.55, 0.55, 0.55, 0.85)

	# Semasa dalam kapal, butang utama sentiasa kelabu (dron tidak dibenarkan).
	if _dalam_kapal:
		if spawn_icon:
			icon = spawn_icon
		self_modulate = WARNA_OFF
		return

	# Butang utama ikut jenis dron yang sedang aktif; OFF = kelabu
	if active_index >= 0 and _butang_jenis.has(active_index):
		icon = _butang_jenis[active_index].icon
		self_modulate = _warna_jenis(active_index)
	else:
		if spawn_icon:
			icon = spawn_icon
		self_modulate = WARNA_OFF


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
