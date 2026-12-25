extends Node2D

## Ujian UI butang Weapon Attachment:
## - tiada ikon tambahan di sebelah butang utama;
## - ikon bertukar ikut item slot Weapon (drone / Gun / lalai);
## - tekan = aktif (ikon menyala, drone berpusing), tekan lagi = off;
## - Gun: equip = pistol tersimpan; tekan = ikon menyala + pistol di tangan;
##   tekan lagi = pistol disimpan; tukar item Weapon = pistol terus disimpan.

const DRONE_DEPLOYER := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_LALAI := "res://scene/WeaponAttachment/weapon_attachment_default.png"
const DRONE_RINGAN_PATH := "res://scene/WeaponAttachment/Drone/DroneRingan.tscn"
const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0
	var is_dead: bool = false

var lulus: bool = true
var _pemain: CharacterBody2D = null
var _deployer = null

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _set_weapon(slot: String, id_item: String) -> void:
	EquipSenjataRef.set_slot(_pemain, slot, id_item)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_dikemaskini"):
		inv.inventory_dikemaskini.emit()
	await _tunggu(100)

func _jalan() -> void:
	NetworkManager.aktif = false
	_pemain = CharacterBody2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	_pemain.global_position = Vector2(1200.0, 1000.0)
	add_child(_pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	_pemain.add_child(vital)
	await get_tree().process_frame

	var lapis := CanvasLayer.new()
	add_child(lapis)
	var deployer := DRONE_DEPLOYER.new()
	deployer.name = "WeaponAttachment"
	deployer.drone_scenes = [load("res://scene/WeaponAttachment/Drone/DroneRingan.tscn") as PackedScene]
	deployer.drone_names = ["Light Drone"]
	deployer.drone_item_ids = ["drone_ringan"]
	lapis.add_child(deployer)
	_deployer = deployer
	await _tunggu(120)

	# 0. Aset dron/ikon dipanaskan semasa load (bukan semasa tekan pertama).
	var ikon_dron_tex := load(IKON_DRONE) as Texture2D
	var glow_dron := IkonWarnaRef.ikon(ikon_dron_tex, Color(0.45, 0.95, 1.0, 1.0))
	_semak(bool(_deployer.get("_aset_dipanaskan"))
			and ResourceLoader.has_cached(DRONE_RINGAN_PATH)
			and ResourceLoader.has_cached(IKON_DRONE)
			and glow_dron != null,
		"W0: scene dron, tekstur dan ikon glow dipanaskan semasa load")

	# 1. Slot Weapon kosong: ikon lalai baharu, tiada ikon tambahan.
	_semak(_deployer.find_child("ButangToolWeaponAnak", true, false) == null
			and _deployer.get_child_count() == 0,
		"W1: tiada ikon/butang tambahan di sebelah butang Weapon Attachment")
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI,
		"W2: slot Weapon kosong guna weapon_attachment_default.png")
	_deployer.pressed.emit()
	await _tunggu(60)
	_semak(int(_deployer.get("active_index")) == -1 and _deployer.icon.resource_path == IKON_LALAI,
		"W2b: tekan bila slot kosong tidak mengaktifkan apa-apa")

	# 2. Equip drone dalam slot Drone: ikon bertukar ke ikon drone.
	await _set_weapon("drone", "drone_ringan")
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE,
		"W3: equip drone tukar ikon butang kepada ikon drone")
	var ikon_drone_off: Texture2D = _deployer.icon

	# 3. Tekan: drone aktif serta-merta, ikon menyala, drone berpusing.
	var t_tekan := Time.get_ticks_usec()
	_deployer.pressed.emit()
	var ms_tekan: float = float(Time.get_ticks_usec() - t_tekan) / 1000.0
	var dron: Node2D = _deployer.get("active_drone") as Node2D
	_semak(int(_deployer.get("active_index")) == 0 and dron != null and is_instance_valid(dron)
			and not dron.is_queued_for_deletion() and ms_tekan < 100.0,
		"W4: tekan pertama aktifkan drone serta-merta tanpa load (%.2f ms)" % ms_tekan)
	await _tunggu(180)
	var ikon_drone_on: Texture2D = _deployer.icon
	_semak(ikon_drone_on != null and ikon_drone_on == glow_dron and ikon_drone_on != ikon_drone_off
			and ikon_drone_on.resource_path == "",
		"W5: ikon butang menyala guna glow yang sudah dipanaskan semasa load")
	var pusing := false
	if dron != null and is_instance_valid(dron):
		var sudut0: float = float(dron.get("angle"))
		var pos0: Vector2 = dron.global_position
		await _tunggu(180)
		if is_instance_valid(dron):
			var sudut1: float = float(dron.get("angle"))
			var pos1: Vector2 = dron.global_position
			pusing = absf(sudut1 - sudut0) > 0.05 or pos0.distance_to(pos1) > 0.5
	_semak(pusing, "W6: drone berpusing semasa aktif")

	# 4. Tekan sekali lagi: off, nyala hilang, drone berhenti.
	_deployer.pressed.emit()
	await _tunggu(140)
	_semak(int(_deployer.get("active_index")) == -1
			and _deployer.get("active_drone") == null
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE,
		"W7: tekan sekali lagi matikan drone dan nyala ikon hilang")
	await _tunggu(80)
	var masih_ada := false
	for n in get_tree().get_nodes_in_group("Drone"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			masih_ada = true
	_semak(not masih_ada, "W7b: tiada drone aktif tertinggal selepas off")

	# 5. Equip Gun dalam Right Hand: ikon kekal lalai (slot Drone kosong),
	# pistol tersimpan.
	await _set_weapon("drone", "")
	await _set_weapon("right_hand", "item_0043")
	var pistol_awal := _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and not bool(_deployer.get("_gun_aktif"))
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol_awal == null or not pistol_awal.visible),
		"W8: equip Gun simpan pistol; ikon kekal lalai kerana slot Drone kosong")
	var ikon_gun_off: Texture2D = _deployer.icon
	var anak_sebelum: int = get_child_count()
	var dron_sebelum: int = get_tree().get_nodes_in_group("Drone").size()
	var peluru_sebelum: int = get_tree().get_nodes_in_group("DroneBullet").size()
	var hp_sebelum: float = float(_pemain.get_node("HealthComponent").get("hp"))
	var pos_pemain_sebelum: Vector2 = _pemain.global_position
	_deployer.pressed.emit()
	await _tunggu(100)
	var ikon_gun_on: Texture2D = _deployer.icon
	var pistol := _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(bool(_deployer.get("_gun_aktif")) and ikon_gun_on != null
			and ikon_gun_on != ikon_gun_off and ikon_gun_on.resource_path == ""
			and pistol != null and pistol.visible and pistol.get_parent() == _pemain
			and EquipSenjataRef.senjata_aktif(_pemain) == "item_0043",
		"W9: tekan bila tiada dron menyalakan ikon dan keluarkan pistol di tangan pemain")
	_semak(get_child_count() == anak_sebelum
			and get_tree().get_nodes_in_group("Drone").size() == dron_sebelum
			and get_tree().get_nodes_in_group("DroneBullet").size() == peluru_sebelum
			and is_equal_approx(float(_pemain.get_node("HealthComponent").get("hp")), hp_sebelum)
			and _pemain.global_position.is_equal_approx(pos_pemain_sebelum),
		"W10: Gun tidak cipta peluru/drone dan tidak ubah gameplay")
	_deployer.pressed.emit()
	await _tunggu(100)
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(not bool(_deployer.get("_gun_aktif"))
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W11: tekan sekali lagi hilangkan nyala ikon dan simpan pistol")

	# 6. Dron aktif, kemudian kosongkan slot Drone: dron dimatikan automatik,
	# ikon kembali lalai; Gun di Right Hand tidak disentuh.
	await _set_weapon("drone", "drone_ringan")
	_deployer.pressed.emit()
	await _tunggu(140)
	var aktif_sebelum: int = int(_deployer.get("active_index"))
	await _set_weapon("drone", "")
	_semak(aktif_sebelum == 0 and int(_deployer.get("active_index")) == -1
			and _deployer.get("active_drone") == null
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and EquipSenjataRef.item_slot(_pemain, "right_hand") == "item_0043",
		"W12: kosongkan slot Drone semasa dron aktif -> dron OFF, ikon lalai, Gun kekal")

	# 6b. Pistol aktif, kemudian equip dron: slot bebas, pistol kekal aktif,
	# ikon butang ikut dron. Butang kemudian kawal dron sahaja.
	_deployer.pressed.emit()
	await _tunggu(80)
	await _set_weapon("drone", "drone_ringan")
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(bool(_deployer.get("_gun_aktif"))
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE
			and EquipSenjataRef.senjata_aktif(_pemain) == "item_0043"
			and pistol != null and pistol.visible,
		"W12b: equip dron semasa pistol aktif tidak simpan pistol; ikon ikut dron")
	_deployer.pressed.emit()
	await _tunggu(120)
	_semak(int(_deployer.get("active_index")) == 0
			and EquipSenjataRef.pistol_aktif(_pemain),
		"W12c: tekan dengan dron menskelar dron aktif sahaja; pistol kekal aktif")
	_deployer.pressed.emit()
	await _tunggu(80)

	# 6d. Kosongkan dron: ikon lalai menyala kerana pistol masih aktif;
	# tekan = simpan pistol.
	await _set_weapon("drone", "")
	_semak(bool(_deployer.get("_gun_aktif"))
			and _deployer.icon != null and _deployer.icon.resource_path == "",
		"W12d: pistol aktif dengan slot Drone kosong -> ikon lalai menyala")
	_deployer.pressed.emit()
	await _tunggu(80)
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(not bool(_deployer.get("_gun_aktif"))
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W12e: tekan sekali lagi simpan pistol dan ikon lalai semula")

	# 7. Kosongkan kedua-dua tangan / Drone (tool sahaja) -> ikon lalai.
	await _set_weapon("right_hand", "")
	await _set_weapon("left_hand", "item_0045")
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI,
		"W13: slot Drone kosong (tool sahaja) kekal ikon lalai")

	# 8. Simulasi load save/relog: tinkron slot tanpa isyarat inventori.
	EquipSenjataRef.set_slot_items(_pemain, {"drone": "drone_ringan"})
	await _tunggu(120)
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE,
		"W14: load save pulihkan dron -> ikon Weapon Attachment ikut dron")
	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": "item_0043"})
	await _tunggu(120)
	var pistol_simpan := _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and not bool(_deployer.get("_gun_aktif"))
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol_simpan == null or not pistol_simpan.visible),
		"W15: load save pulihkan Gun -> ikon lalai tidak menyala dan pistol tersimpan")

	# 9. Dron berbeza dalam slot Drone menukar ikon; slot kosong kembali lalai.
	EquipSenjataRef.set_slot_items(_pemain, {"left_hand": "item_0044", "right_hand": "item_0045"})
	await _tunggu(100)
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI
			and EquipSenjataRef.item_slot(_pemain, "left_hand") == "item_0044"
			and EquipSenjataRef.item_slot(_pemain, "right_hand") == "item_0045",
		"W16: Pickaxe kiri + Drill kanan sah, ikon butang kekal lalai")

	print("MOD=SP LULUS=%s" % str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
