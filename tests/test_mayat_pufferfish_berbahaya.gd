extends Node2D

## Ujian regresi mayat Puffer Fish berbahaya (SP + logik server MP):
## - MayatPutterFish: 3 ketukan, 3 Cosmic Scale (100% Cosmic Scale setiap
##   ketukan), racun 1 setiap ketukan sama dengan bite_damage Puffer Fish hidup.
## - SP: setiap ketukan dalam kawasan harvest cedera pemain melalui
##   HealthComponent (HP -1, durability suit/helmet/jetpack -5, popup damage),
##   beri +1 Cosmic Scale, kemudian mayat hilang selepas ketukan ke-3.
## - Mayat lain (Husk) tidak beracun.
## - Server MP: _lombong_mayat kira racun dan hasil; setiap ketukan hantar
##   kesan kerosakan + drop Cosmic Scale; client tidak kira sendiri.
## - Puffer Fish hidup yang mati tetap menghasilkan MayatPutterFish tepat 3.

const MAYAT := preload("res://scene/Mob/MayatPutterFish.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const PUTTER := preload("res://scene/Mob/PutterFish/PutterFish.tscn")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ID_COSMIC := "item_0007"
const ID_SUIT := "item_0038"
const ID_HELMET := "item_0039"
const ID_BACKPACK := "item_0042"
const ID_PICKAXE := "item_0044"
const EMAIL := "mayat.puffer@shootingstar.test"

class WsUji extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _sudah_hilang(nod) -> bool:
	return not is_instance_valid(nod) or (nod as Node).is_queued_for_deletion() \
		or not (nod as Node).is_inside_tree()


func _kosong_inv() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("senarai_barang", [])


func _bil_item(id: String) -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	var n: int = 0
	for e in inv.get("senarai_barang"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _bil_damage_number() -> int:
	var n: int = 0
	for anak in get_tree().root.find_children("*", "", true, false):
		if anak.is_queued_for_deletion():
			continue
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("DamageNumber.gd"):
			n += 1
	return n


func _cari_mayat_puffer() -> Node2D:
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m is Node2D and is_instance_valid(m) and (m as Node).get_parent() == self:
			if str((m as Node).scene_file_path).ends_with("MayatPutterFish.tscn"):
				return m as Node2D
	return null


func _jalan() -> void:
	await _uji_scene_dan_hidup()
	await _uji_sp()
	await _uji_server_mp()
	print("MOD=%s LULUS=%s" % ["SP+MP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _uji_scene_dan_hidup() -> void:
	var contoh: Node2D = MAYAT.instantiate()
	_semak(int(contoh.get("jumlah_harvest")) == 3 and int(contoh.get("had_harvest")) == 3,
		"1a: MayatPutterFish jumlah_harvest 3 dan had_harvest 3")
	_semak(is_equal_approx(float(contoh.get("sela_harvest")), 1.0),
		"1b: MayatPutterFish sela_harvest kekal 1.0")
	var hidup: Node2D = PUTTER.instantiate()
	var bite: int = int(hidup.get_node("AttackComponent").get("bite_damage"))
	_semak(int(contoh.get("racun_ketuk")) == bite and bite == 1,
		"1c: racun_ketuk %d sama dengan bite_damage Puffer Fish hidup %d (1)"
		% [int(contoh.get("racun_ketuk")), bite])
	var drop: Node = contoh.get_node_or_null("DropComponent")
	var senarai = drop.get("drop_scenes") if drop != null else null
	var peratus = drop.get("drop_percentages") if drop != null else null
	_semak(typeof(senarai) == TYPE_ARRAY and (senarai as Array).size() == 1
			and (senarai[0] as PackedScene).resource_path.ends_with("0007CosmicScale.tscn")
			and typeof(peratus) == TYPE_ARRAY and (peratus as Array).size() == 1
			and is_equal_approx(float(peratus[0]), 100.0),
		"1d: MayatPutterFish drop 100% Cosmic Scale sahaja")
	contoh.free()
	hidup.free()

	# Puffer Fish hidup mati -> MayatPutterFish (max_hp menulis 5, had 3 kekal).
	var puffer: Node2D = PUTTER.instantiate()
	add_child(puffer)
	puffer.set_physics_process(false)
	puffer.set_process(false)
	await _tunggu_proses(2)
	var hc_fish = puffer.get_node("HealthComponent")
	hc_fish.call("tinggal_mayat")
	await _tunggu_proses(1)
	var mayat_hidup := _cari_mayat_puffer()
	_semak(mayat_hidup != null and int(mayat_hidup.call("baki_harvest")) == 3
			and int(mayat_hidup.get("jumlah_harvest")) == 3
			and int(mayat_hidup.get("racun_ketuk")) == bite,
		"1e: Puffer Fish hidup mati -> mayat 3 ketukan, racun %d" % bite)
	if mayat_hidup != null:
		mayat_hidup.queue_free()
	puffer.queue_free()
	await _tunggu_proses(2)


func _konfig_astro(astro: Node2D) -> Node:
	astro.set_meta("local", true)
	EquipSenjataRef.set_slot_items(astro, {"right_hand": ID_PICKAXE})
	EquipAuroraRef.set_slot_items(astro,
		{"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK})
	for slot in ["body", "head", "backpack"]:
		EquipAuroraRef.set_dura(astro, str(slot), 100)
	var hc = astro.get_node("HealthComponent")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	return hc


func _uji_sp() -> void:
	_kosong_inv()
	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu_proses(4)
	var hc = _konfig_astro(astro)
	var sm = astro.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu_proses(2)
	var spr_base := astro.get_node_or_null("SpriteBase") as Sprite2D
	if spr_base != null:
		spr_base.rotation = 0.0
	var bentuk := (astro.get_node("CollisionShape2D") as CollisionShape2D).shape as CapsuleShape2D
	var jejari: float = bentuk.radius if bentuk != null else 4.0735
	var pos_mayat := Vector2(0.0, 2000.0)
	var mayat: Node2D = MAYAT.instantiate()
	mayat.set_process(false)
	mayat.set("masa_muncul", 0.0)
	mayat.set("sela_harvest", 1.0)
	add_child(mayat)
	mayat.global_position = pos_mayat
	await _tunggu_proses(1)
	var jumlah_damage_sebelum := _bil_damage_number()
	astro.global_position = pos_mayat + Vector2(0.0, -(14.0 + jejari + 6.0))
	await get_tree().physics_frame
	await get_tree().physics_frame

	var jangka_hp := [9, 8, 7]
	var jangka_baki := [2, 1, 0]
	for i in 3:
		var delta: float = 0.01 if i == 0 else 1.0
		mayat.call("_process", delta)
		var gear_ok := true
		for slot in ["body", "head", "backpack"]:
			if EquipAuroraRef.dura_slot(astro, str(slot)) != 100 - 5 * (i + 1):
				gear_ok = false
		_semak(int(hc.get("hp")) == int(jangka_hp[i])
				and _bil_item(ID_COSMIC) == i + 1
				and int(mayat.call("baki_harvest")) == int(jangka_baki[i])
				and gear_ok,
			"SP%d: ketukan %d -> HP %d, +%d Cosmic Scale, suit/helmet/jetpack %d, baki %d"
			% [i + 1, i + 1, int(jangka_hp[i]), i + 1,
				100 - 5 * (i + 1), int(jangka_baki[i])])
		_semak(_bil_damage_number() > jumlah_damage_sebelum,
			"SP%d: popup DamageNumber dipaparkan untuk setiap ketukan" % (i + 1))
		jumlah_damage_sebelum = _bil_damage_number()
		await _tunggu_proses(1)
	_semak(_bil_item(ID_COSMIC) == 3,
		"SP4: jumlah keseluruhan hasil 3 Cosmic Scale selepas 3 ketukan")
	_semak(_sudah_hilang(mayat),
		"SP5: mayat Puffer Fish hilang selepas ketukan ke-3")
	_semak(int(hc.get("hp")) == 7 and _bil_item(ID_COSMIC) == 3,
		"SP6: tiada damage lanjutan dan tiada hasil tambahan selepas mayat hilang")
	await _tunggu_proses(2)
	_semak(_sudah_hilang(mayat), "SP7: mayat kekal hilang selepas diproses")

	# Mayat lain tidak berubah: MayatHusk tidak beracun.
	var pos_husk := Vector2(0.0, 3000.0)
	var husk: Node2D = MAYAT_HUSK.instantiate()
	husk.set_process(false)
	husk.set("masa_muncul", 0.0)
	add_child(husk)
	husk.global_position = pos_husk
	await _tunggu_proses(1)
	astro.global_position = pos_husk + Vector2(0.0, -(12.0 + jejari + 6.0))
	if spr_base != null:
		spr_base.rotation = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	husk.call("_process", 0.01)
	_semak(int(husk.call("baki_harvest")) == 2 and int(hc.get("hp")) == 7,
		"SP8: MayatHusk kekal tidak beracun (HP %d, baki %d)"
		% [int(hc.get("hp")), int(husk.call("baki_harvest"))])
	husk.queue_free()
	astro.queue_free()
	await _tunggu_proses(2)


func _uji_server_mp() -> void:
	var srv = load("res://server/server_dunia.gd").new()
	srv.name = "ServerUjiPuffer"
	add_child(srv)
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiPuffer"
	add_child(dunia)
	srv.set("_dunia", dunia)

	var mayat: Node2D = MAYAT.instantiate()
	mayat.set_process(false)
	mayat.set("masa_muncul", 0.0)
	dunia.add_child(mayat)
	mayat.global_position = Vector2.ZERO
	await _tunggu_proses(1)
	var id_mayat: int = int(srv.call("_pastikan_id_mayat", mayat))

	var ws := WsUji.new()
	var klien := {
		"jenis_sambungan": "ws", "ws": ws, "enet_id": 0,
		"pos": Vector2.ZERO, "pos_dihantar": true, "lokasi": Vector2.ZERO,
		"nama": "UjiPuffer", "state": "base", "rot": 0.0, "rot_visual": 0.0,
		"bergerak": false, "siap": true, "putus": false, "putus_masa": 0,
		"email": EMAIL, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {}, "vital_masa": 0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "jantina": "lelaki", "kepala": 87,
		"aurora": EquipAuroraRef.mask_dari_items(
			{"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK}),
		"peralatan": {"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK},
		"peralatan_dura": {"body": 100, "head": 100, "backpack": 100},
		"tool_weapon": {"right_hand": ID_PICKAXE},
		"tool_weapon_dura": {"right_hand": 100},
		"equip_rev": 0,
		"mayat_id": 0, "mayat_masa": 0.0, "sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {EMAIL: []})
	srv.set("_vital_klien", {EMAIL: srv.call("_vital_lalai")})
	srv.set("_lokasi_klien", {})
	srv.set("_proksi_pemain", {})

	var jangka_hp := [9, 8, 7]
	for i in 3:
		# Simulasi sela_harvest sudah berlalu untuk ketukan seterusnya.
		if i > 0:
			srv._klien[1]["mayat_masa"] = -100.0
		srv.call("_lombong_mayat", 1, id_mayat)
		var kd: Dictionary = srv._klien[1]
		var pd = kd.get("peralatan_dura", {})
		var gear_ok: bool = typeof(pd) == TYPE_DICTIONARY \
			and int(pd.get("body", -1)) == 100 - 5 * (i + 1) \
			and int(pd.get("head", -1)) == 100 - 5 * (i + 1) \
			and int(pd.get("backpack", -1)) == 100 - 5 * (i + 1)
		var inv: Array = srv._inventori_klien.get(EMAIL, [])
		var cosmic: int = 0
		for e in inv:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_COSMIC:
				cosmic += int(e.get("kuantiti", 0))
		_semak(int(srv._vital_klien[EMAIL].get("hp", -1)) == int(jangka_hp[i])
				and cosmic == i + 1 and int(mayat.call("baki_harvest")) == 2 - i
				and gear_ok,
			"MP%d: server ketukan %d -> HP %d, +%d Cosmic Scale, gear %d, baki %d"
			% [i + 1, i + 1, int(jangka_hp[i]), i + 1,
				100 - 5 * (i + 1), int(mayat.call("baki_harvest"))])

	_semak(int(mayat.call("baki_harvest")) == 0 and mayat.is_queued_for_deletion(),
		"MP4: server mayat habis dan dibuang selepas 3 ketukan")
	var mesej_kerosakan := 0
	var mesej_drop_cosmic := 0
	var mesej_harvest := 0
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("kesan", "")) == "kerosakan":
			mesej_kerosakan += 1
		if str(m.get("type", "")) == "drop" \
				and str((m.get("item", {}) as Dictionary).get("id", "")) == ID_COSMIC:
			mesej_drop_cosmic += 1
		if str(m.get("kesan", "")) == "mayat_harvest":
			mesej_harvest += 1
	_semak(mesej_kerosakan == 3 and mesej_drop_cosmic == 3 and mesej_harvest == 3,
		"MP5: klien terima 3 kesan kerosakan, 3 drop Cosmic Scale, 3 kesan harvest (dapat %d/%d/%d)"
		% [mesej_kerosakan, mesej_drop_cosmic, mesej_harvest])
	srv.call("_lombong_mayat", 1, id_mayat)
	_semak(int(srv._vital_klien[EMAIL].get("hp", -1)) == 7
			and mesej_kerosakan == 3 and mesej_drop_cosmic == 3,
		"MP6: permintaan ke-4 selepas mayat hilang tiada damage/hasil tambahan")

	srv.queue_free()
	dunia.queue_free()
	await _tunggu_proses(2)
