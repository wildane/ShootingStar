extends Node

## Ujian headless durability: formula repair/scrap, pecah stack, drain alat,
## auto-unequip pada 0, penanda slot, dan simpan/muat durability inventori.

const DurRef := preload("res://scene/Item/Durability.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

var lulus: bool = true

func _ready() -> void:
	NetworkManager.aktif = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
	if not lulus:
		pass

func _buat_pemain() -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PlayerDuraUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteAngkasa"
	pemain.add_child(sprite)
	add_child(pemain)
	return pemain

func _tolak_semua_inv() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.senarai_barang.clear()

func _jalan() -> void:
	var resipi := {"bahan": [
		{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 4},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 2},
	]}
	var kos0: Array = DurRef.kos_repair(resipi, 0)
	_semak(int(kos0[0]["kuantiti"]) == 1 and int(kos0[1]["kuantiti"]) == 1, "Kos repair dur 0 minimum 1 setiap bahan")
	var kos50: Array = DurRef.kos_repair(resipi, 50)
	_semak(int(kos50[0]["kuantiti"]) == 1 and int(kos50[1]["kuantiti"]) == 1, "Kos repair dur 50 minimum 1 setiap bahan")
	var resipi_besar := {"bahan": [{"id": "item_0001", "nama": "Iron", "kuantiti": 20}]}
	_semak(int(DurRef.kos_repair(resipi_besar, 0)[0]["kuantiti"]) == 5, "Kos repair ceil(20*100/400)=5")
	var scrap50: Array = DurRef.hasil_scrap({"bahan": [{"id": "item_0001", "nama": "Iron", "kuantiti": 5}]}, 50)
	_semak(int(scrap50[0]["kuantiti"]) == 2, "Scrap dur 50 floor(5*50/100)=2")
	var scrap1: Array = DurRef.hasil_scrap({"bahan": [{"id": "item_0001", "nama": "Iron", "kuantiti": 5}]}, 1)
	_semak(int(scrap1[0]["kuantiti"]) == 1, "Scrap dur 1 minimum 1")
	var scrap0: Array = DurRef.hasil_scrap(resipi, 0)
	_semak(scrap0.size() == 1 and str(scrap0[0]["id"]) == "item_0001" and int(scrap0[0]["kuantiti"]) == 1, "Scrap dur 0 dapat 1 bahan asas pertama sahaja")

	var senarai: Array = [{"id": "item_0044", "nama": "Pickaxe", "kuantiti": 3, "durability": 40}]
	DurRef.pecah_senarai(senarai)
	_semak(senarai.size() == 3 and int(senarai[0]["kuantiti"]) == 1 and int(senarai[1]["durability"]) == 40, "Stack lama dipecah ikut durability")
	_semak(not DurRef.ada("item_0001") and DurRef.ada("item_0044") and DurRef.ada("drone_ringan"), "Senarai item durable")

	var inv = get_node_or_null("/root/InventoryManager")
	_tolak_semua_inv()
	inv.tambah_item({"id": "item_0044", "nama": "Pickaxe", "ikon": null}, true)
	inv.tambah_item({"id": "item_0044", "nama": "Pickaxe", "ikon": null}, true)
	_semak(inv.senarai_barang.size() == 2 and int(inv.senarai_barang[0]["durability"]) == 100, "Pickaxe baru durability 100 dan tak stack")
	inv.senarai_barang[1]["durability"] = 55
	DurRef.set_nilai(inv.senarai_barang[0], 30)

	var pemain := _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {})
	var data_alat := {"id": "item_0044", "nama": "Pickaxe", "durability": 1}
	EquipSenjataRef.set_slot(pemain, "right_hand", "item_0044", data_alat)
	_tolak_semua_inv()
	var dur_baru: int = DurRef.kurangkan_alat(pemain, "right_hand", 1)
	_semak(dur_baru == 0, "Pickaxe -1 capai 0")
	_semak(EquipSenjataRef.item_slot(pemain, "right_hand") == "", "Tool 0 auto-unequip")
	_semak(inv.senarai_barang.size() == 1 and str(inv.senarai_barang[0]["id"]) == "item_0044" and int(inv.senarai_barang[0]["durability"]) == 0, "Tool patah kembali ke beg dengan durability 0")
	_semak(not EquipSenjataRef.ada_alat_untuk_aksi(pemain, "harvest"), "Tool 0 tak boleh harvest")
	EquipSenjataRef.set_slot(pemain, "right_hand", "item_0045", {"id": "item_0045", "durability": 0})
	_semak(not EquipSenjataRef.ada_alat_untuk_aksi(pemain, "lombong"), "Tool 0 tak boleh mining")

	# Shield: slot Attachment, durability 10, -1 setiap serangan disekat.
	_tolak_semua_inv()
	inv.tambah_item({"id": "item_0014", "nama": "Magnetic Shield", "ikon": null}, true)
	_semak(inv.senarai_barang.size() == 1 and int(inv.senarai_barang[0]["durability"]) == 10
			and DurRef.maks({"id": "item_0014"}) == 10,
		"Shield durability maks 10")
	var hc_skrip = load("res://scene/astro/HealthComponent.gd")
	var hc = hc_skrip.new()
	pemain.add_child(hc)
	await get_tree().process_frame
	_semak(not hc.perisai_sedia() and not hc._cuba_serap_dengan_perisai(2.0),
		"Shield dalam beg tidak memberi kesan")
	EquipSenjataRef.set_slot(pemain, "attachment", "item_0014",
		{"id": "item_0014", "nama": "Magnetic Shield", "durability": 10})
	_semak(hc.perisai_sedia(), "Shield dalam slot Attachment aktif")
	for i in 3:
		_semak(hc._cuba_serap_dengan_perisai(2.0), "Shield sekat serangan %d" % i)
	var data_sh: Dictionary = EquipSenjataRef.data_slot(pemain, "attachment")
	_semak(int(data_sh.get("durability", -1)) == 7
			and EquipSenjataRef.item_slot(pemain, "attachment") == "item_0014",
		"Shield -1 durability setiap serangan disekat (10 -> %d)" % int(data_sh.get("durability", -1)))
	EquipSenjataRef.set_dura_slot(pemain, "attachment", 0)
	_semak(not hc.perisai_sedia()
			and EquipSenjataRef.item_slot(pemain, "attachment") == "item_0014",
		"Shield durability 0 tidak berfungsi dan kekal dalam slot")
	hc.queue_free()
	EquipSenjataRef.set_slot(pemain, "attachment", "", {})

	# Equip Aurora simpan durability.
	_tolak_semua_inv()
	EquipAuroraRef.set_slot_items(pemain, {})
	EquipAuroraRef.set_slot(pemain, "backpack", true)
	EquipAuroraRef.set_dura(pemain, "backpack", 42)
	_semak(int(DurRef.data_aurora(pemain, "backpack").get("durability", -1)) == 42, "Durability jetpack disimpan")

	# Helper durability Basic EVA Jetpack: -1 setiap 18 s terbang; -5 setiap 1 damage.
	_semak(DurRef.ID_BACKPACK == "item_0042" and DurRef.MAX == 100
			and DurRef.MASA_SUSUT_JETPACK == 18.0
			and DurRef.SUSUT_JETPACK_DIPAKAI == 1
			and DurRef.SUSUT_JETPACK_KEROSAKAN == 5,
		"Jetpack: konstanta durability 100, 1/18 s terbang, 5/damage")
	_semak(DurRef.susut_kerosakan_jetpack(1.0) == 5 and DurRef.susut_kerosakan_jetpack(2.0) == 10
			and DurRef.susut_kerosakan_jetpack(0.0) == 0,
		"Jetpack: kerosakan 5 durability setiap 1 damage")
	var j1: Dictionary = DurRef.langkah_masa_jetpack(0.0, 17.9, true)
	var j2: Dictionary = DurRef.langkah_masa_jetpack(float(j1.get("masa", 0.0)), 0.1, true)
	_semak(int(j1.get("susut", -1)) == 0 and int(j2.get("susut", -1)) == 1
			and is_zero_approx(float(j2.get("masa", -1.0))),
		"Jetpack: 18 s terbang tolak 1 durability")
	var j_reset: Dictionary = DurRef.langkah_masa_jetpack(17.5, 1.0, false)
	var j_total: Dictionary = DurRef.langkah_masa_jetpack(0.0, 1800.0, true)
	_semak(float(j_reset.get("masa", -1.0)) == 0.0 and int(j_reset.get("susut", -1)) == 0
			and int(j_total.get("susut", -1)) == 100,
		"Jetpack: timer reset bila tidak terbang; 100 durability = 1800 s (30 minit) terbang")
	var peta_astro: Dictionary = (load("res://scene/astro/AstroAngkasaState.gd") as Script).get_script_constant_map()
	_semak(is_equal_approx(float(peta_astro.get("MASA_JET_DURA", 0.0)), 18.0),
		"Jetpack: AstroAngkasaState.MASA_JET_DURA = 18.0 s")

	# Penanda overlay/bar dipasang tanpa ubah saiz slot.
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(40, 40)
	slot.size = Vector2(40, 40)
	add_child(slot)
	DurRef.pasang_penanda(slot, {"id": "item_0044", "durability": 0})
	_semak(slot.get_node_or_null("PenandaDurability") != null and slot.custom_minimum_size == Vector2(40, 40), "Penanda durability dipasang, saiz slot kekal")

	print("HASIL DURABILITY: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
