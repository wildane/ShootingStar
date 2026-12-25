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

	# 2. Equip drone: ikon bertukar ke ikon drone.
	await _set_weapon("weapon", "drone_ringan")
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE,
		"W3: equip drone tukar ikon butang kepada ikon drone")
	var ikon_drone_off: Texture2D = _deployer.icon

	# 3. Tekan: drone aktif, ikon menyala, drone berpusing.
	_deployer.pressed.emit()
	await _tunggu(180)
	var dron: Node2D = _deployer.get("active_drone") as Node2D
	var ikon_drone_on: Texture2D = _deployer.icon
	_semak(int(_deployer.get("active_index")) == 0 and dron != null and is_instance_valid(dron),
		"W4: tekan ikon menghidupkan drone yang di-equip")
	_semak(ikon_drone_on != null and ikon_drone_on != ikon_drone_off and ikon_drone_on.resource_path == "",
		"W5: ikon butang menyala (glow sian) semasa drone aktif")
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

	# 5. Equip Gun: ikon bertukar ke ikon Gun (tidak menyala), pistol tersimpan.
	await _set_weapon("weapon", "item_0043")
	var pistol_awal := _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_GUN
			and not bool(_deployer.get("_gun_aktif"))
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol_awal == null or not pistol_awal.visible),
		"W8: equip Gun tukar ikon ke ikon Gun (tidak menyala) dan pistol tidak nampak di tangan")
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
		"W9: tekan Gun menyalakan ikon dan keluarkan pistol di tangan pemain")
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
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_GUN
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W11: tekan Gun sekali lagi hilangkan nyala ikon dan simpan pistol")

	# 6. Tukar kepada Gun semasa drone aktif -> drone dimatikan automatik.
	await _set_weapon("weapon", "drone_ringan")
	_deployer.pressed.emit()
	await _tunggu(140)
	var aktif_sebelum: int = int(_deployer.get("active_index"))
	await _set_weapon("weapon", "item_0043")
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(aktif_sebelum == 0 and int(_deployer.get("active_index")) == -1
			and _deployer.get("active_drone") == null
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_GUN
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W12: equip Gun semasa drone aktif mematikan drone, tukar ikon dan simpan pistol")

	# 6b. Pistol aktif, kemudian tukar item Weapon lain -> pistol terus disimpan.
	_deployer.pressed.emit()
	await _tunggu(80)
	await _set_weapon("weapon", "drone_ringan")
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(not bool(_deployer.get("_gun_aktif"))
			and _deployer.icon != null and _deployer.icon.resource_path == IKON_DRONE
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W12b: tukar item Weapon semasa pistol aktif menyimpan pistol dan tukar ikon")

	# 6c. Equip semula Gun: pistol kekal tersimpan sehingga ditekan.
	await _set_weapon("weapon", "item_0043")
	pistol = _pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_GUN
			and EquipSenjataRef.senjata_aktif(_pemain) == ""
			and (pistol == null or not pistol.visible),
		"W12c: equip semula Gun simpan pistol sehingga butang ditekan")

	# 7. Kosongkan Weapon (Tool sahaja) -> ikon lalai semula.
	await _set_weapon("weapon", "")
	await _set_weapon("tool", "item_0009")
	_semak(_deployer.icon != null and _deployer.icon.resource_path == IKON_LALAI,
		"W13: slot Weapon kosong (Tool sahaja) kembali ke ikon lalai")

	print("MOD=SP LULUS=%s" % str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
