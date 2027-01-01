extends Node2D

## Ujian headless Fabricator, Kitchen dan Smelter neutral dalam The Gate:
## - Bukan perabot pemain (tiada Furniture/SaveComponent/PowerGrid), sentiasa
##   bertenaga, tiada demolish, penempatan tidak bertindih.
## - Fabricator: Repair/Scrap seperti biasa; Craft hanya Basic EVA Blaster/Steel Pickaxe/Steel Drill.
## - Kitchen: Craft hanya Cooked Fish.
## - Smelter: Craft hanya Steel, Water + Oxygen dan Oxyfuel, nilai resipi sama
##   dengan Smelter pemain.
## - SP guna logik stesen; MP (`-- --mod=mp`) state dikongsi di server sebenar.
## - Fabricator/Kitchen pemain masih ada resipi penuh dan kumpulan Furniture.

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const FABRICATOR_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const KITCHEN_SCENE := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const RepairStrukturRef := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const DATA_DIR := "/tmp/ss_stesen_neutral_mp_test"
const PORT := 8885
const PORT_ENET := 8884
const URL := "ws://127.0.0.1:8885"
const STEEL := "item_0009"
const FILLET := "item_0005"
const WATER := "item_0010"
const OXYGEN_CAN := "item_0011"
const METEORITE_ICE := "item_0002"
const BIO_OIL := "item_0006"
const OXYFUEL := "item_0046"
const GUN := "item_0043"
const PICKAXE := "item_0044"
const DRILL := "item_0045"
const COOKED_FISH := "item_0034"
const IRON := "item_0001"

var lulus: bool = true
var mp_mode: bool = false
var _simpan_inv: Array = []
var _sd_inv: Variant = null
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _level: Node = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if not mp_mode:
		var inv = get_node_or_null("/root/InventoryManager")
		if inv != null:
			_simpan_inv = inv.senarai_barang.duplicate(true)
		if FileAccess.file_exists("user://pemain_inventori.json"):
			_sd_inv = FileAccess.get_file_as_bytes("user://pemain_inventori.json")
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


func _item(id: String, nama: String, q: int = 1, dura: int = -1, ikon: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": ikon,
		"scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
	return d


func _item_server(id: String, nama: String, q: int = 1, dura: int = -1) -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
	return d


func _set_inv(senarai: Array) -> void:
	var inv = get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()


func _jumlah(senarai: Array, id: String) -> int:
	var n: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _jumlah_inv(id: String) -> int:
	return _jumlah(get_node("/root/InventoryManager").senarai_barang, id)


func _jumlah_out(nod: Node, id: String) -> int:
	return _jumlah(nod.get("inventori_perabot"), id)


func _dura_inv(id: String) -> Array:
	var hasil: Array = []
	for e in get_node("/root/InventoryManager").senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("durability", 100)))
	return hasil


func _kad_visible_count(nod: Node) -> int:
	var bekas := nod.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	if bekas == null:
		return 0
	var n: int = 0
	for anak in bekas.get_children():
		if anak is Control and str(anak.name).begins_with("Kad") and (anak as Control).visible:
			n += 1
	return n


func _nama_resipi(nod: Node) -> Array:
	var nama: Array = []
	for r in nod.get("senarai_resipi"):
		nama.append(str(r.get("nama", "")))
	return nama


func _posisi_bertindih(lvl: Node, nod: Node2D) -> int:
	var space: PhysicsDirectSpaceState2D = lvl.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	var bentuk := RectangleShape2D.new()
	bentuk.size = Vector2(22.0, 18.0)
	q.shape = bentuk
	q.transform = Transform2D(0.0, nod.global_position + Vector2(0.0, -8.0))
	q.exclude = [nod.get_rid()]
	var kena := 0
	for h in space.intersect_shape(q, 32):
		var c = h.get("collider")
		if c != null and c != nod:
			kena += 1
	return kena


func _dalam_dinding(nod: Node2D, ysc: Node) -> bool:
	var gate := ysc.get_node_or_null("GateWalls")
	if gate == null:
		return false
	for anak in gate.get_children():
		if anak is CollisionPolygon2D:
			var poly := PackedVector2Array()
			for p in (anak as CollisionPolygon2D).polygon:
				poly.append(gate.global_position + p)
			for corner in [Vector2(-11, -17), Vector2(11, -17), Vector2(-11, 1), Vector2(11, 1)]:
				if Geometry2D.is_point_in_polygon(nod.global_position + corner, poly):
					return false
	return true


const BILIK_MIN_X := -64.0
const BILIK_MAX_X := 65.0
const BILIK_MIN_Y := -49.0
const BILIK_MAX_Y := 57.0


func _kumpul_badan(nod: Node, acc: Array) -> void:
	if nod is Area2D:
		return
	if nod is CollisionShape2D:
		var cs := nod as CollisionShape2D
		if not cs.disabled and cs.shape != null:
			var r: Rect2 = cs.shape.get_rect()
			for sudut in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var wp: Vector2 = cs.global_transform * sudut
				if wp.x < acc[0].x: acc[0].x = wp.x
				if wp.y < acc[0].y: acc[0].y = wp.y
				if wp.x > acc[1].x: acc[1].x = wp.x
				if wp.y > acc[1].y: acc[1].y = wp.y
				acc[2] = true
	for anak in nod.get_children():
		_kumpul_badan(anak, acc)


## Rect badan fizikal (CollisionShape2D bukan Area2D trigger) dalam koordinat dunia.
func _rect_badan(nod: Node) -> Rect2:
	var acc: Array = [Vector2(INF, INF), Vector2(-INF, -INF), false]
	_kumpul_badan(nod, acc)
	if not bool(acc[2]):
		return Rect2()
	return Rect2(acc[0], acc[1] - acc[0])


func _dalam_kawasan_lantai_bilik(titik: Vector2, ysc: Node) -> bool:
	var gate := ysc.get_node_or_null("GateWalls") as Node2D
	if gate == null:
		return false
	var l: Vector2 = titik - gate.global_position
	if l.x < BILIK_MIN_X or l.x > BILIK_MAX_X or l.y < BILIK_MIN_Y or l.y > BILIK_MAX_Y:
		return false
	for anak in gate.get_children():
		if anak is CollisionPolygon2D:
			if Geometry2D.is_point_in_polygon(l, (anak as CollisionPolygon2D).polygon):
				return false
	return true


func _badan_dalam_bilik(nod: Node, ysc: Node) -> bool:
	var r := _rect_badan(nod)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	var c := r.get_center()
	var titik: Array = [
		r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y),
		c, Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), Vector2(c.x, r.position.y), Vector2(c.x, r.end.y),
	]
	for t in titik:
		if not _dalam_kawasan_lantai_bilik(t, ysc):
			return false
	return true


func _ada_pertindihan_rect(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)


func _rect_trigger(nod: Node) -> Array:
	var hasil: Array = []
	for area in nod.find_children("*", "Area2D", true, false):
		for cs in area.get_children():
			if cs is CollisionShape2D and not (cs as CollisionShape2D).disabled and (cs as CollisionShape2D).shape is RectangleShape2D:
				var r: Rect2 = ((cs as CollisionShape2D).shape as RectangleShape2D).get_rect()
				var gs: Vector2 = (cs as CollisionShape2D).global_scale
				var ctr: Vector2 = (cs as CollisionShape2D).global_position
				var w := Rect2(ctr - r.size * gs * 0.5, r.size * gs)
				hasil.append(w)
	return hasil


func _inverter_tiada_pertindihan(nod: Node, lvl: Node, ysc: Node) -> bool:
	var r := _rect_badan(nod)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	# Badan perabot neutral lain mesti tidak bertindih.
	for nama in ["Doorway", "ChargingStationNeutral", "SmelterNeutral", "FabricatorNeutral", "KitchenNeutral", "PowerInverterNeutral"]:
		var lain := ysc.get_node_or_null(nama)
		if lain == null or lain == nod:
			continue
		if _ada_pertindihan_rect(r, _rect_badan(lain)):
			return false
		for tr in _rect_trigger(lain):
			if _ada_pertindihan_rect(r, tr):
				return false
	# Tidak bertindih pad spawn (diameter 18 px).
	var pad := lvl.get_node_or_null("PlatformSpawn") as Node2D
	if pad != null:
		var dekat := Vector2(clampf(pad.global_position.x, r.position.x, r.end.x), clampf(pad.global_position.y, r.position.y, r.end.y))
		if dekat.distance_to(pad.global_position) < 9.0:
			return false
	# Tidak bertindih tangga tengah bawah (bukaan dinding bawah x -14.7..18.7).
	var gate := ysc.get_node_or_null("GateWalls") as Node2D
	if gate != null:
		var tangga := Rect2(gate.global_position + Vector2(-14.7, 44.0), Vector2(33.4, 12.7))
		if _ada_pertindihan_rect(r, tangga):
			return false
	return true


func _dekat_dinding_bilik(nod: Node, ysc: Node, maks: float = 6.0) -> bool:
	var gate := ysc.get_node_or_null("GateWalls") as Node2D
	var r := _rect_badan(nod)
	if gate == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	var c := r.get_center()
	var calon: Array = [
		Vector2(c.x, r.end.y + maks), Vector2(c.x, r.position.y - maks),
		Vector2(r.position.x - maks, c.y), Vector2(r.end.x + maks, c.y),
	]
	for t in calon:
		var l: Vector2 = t - gate.global_position
		for anak in gate.get_children():
			if anak is CollisionPolygon2D and Geometry2D.is_point_in_polygon(l, (anak as CollisionPolygon2D).polygon):
				return true
	return false


func _ada_body_fizik(lvl: Node, titik: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = lvl.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.position = titik
	q.collide_with_areas = false
	q.collide_with_bodies = true
	for h in space.intersect_point(q, 16):
		var c = h.get("collider")
		if c == null or not is_instance_valid(c):
			continue
		if c is CharacterBody2D or (c is Node and (c as Node).is_in_group("Player")):
			continue
		return true
	return false


func _tengah_lapang(lvl: Node, ysc: Node) -> bool:
	var tengah := Rect2(132.0, 190.0, 18.0, 86.0)
	for nama in ["ChargingStationNeutral", "SmelterNeutral", "FabricatorNeutral", "KitchenNeutral", "PowerInverterNeutral"]:
		var n := ysc.get_node_or_null(nama)
		if n != null and _ada_pertindihan_rect(_rect_badan(n), tengah):
			return false
	for y in range(196, 273, 4):
		for x in [137.0, 141.0, 145.0]:
			if _ada_body_fizik(lvl, Vector2(x, float(y))):
				return false
	return true


func _boleh_didekati_pemain(lvl: Node, nod: Node) -> bool:
	var r := _rect_badan(nod)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	var kiri := int(floor(r.position.x - 24.0))
	var kanan := int(ceil(r.end.x + 24.0))
	var atas := int(floor(r.position.y - 24.0))
	var bawah := int(ceil(r.end.y + 24.0))
	for y in range(atas, bawah + 1, 3):
		for x in range(kiri, kanan + 1, 3):
			var t := Vector2(float(x), float(y))
			var rujuk := Vector2(clampf(t.x, r.position.x, r.end.x), clampf(t.y, r.position.y, r.end.y))
			if t.distance_to(rujuk) <= 24.0 and _dalam_kawasan_lantai_bilik(t, lvl.get_node("Y_Sort_Container")) and not _ada_body_fizik(lvl, t):
				return true
	return false


func _laluan_inverter_sah(lvl: Node, ysc: Node, nod: Node) -> bool:
	return nod != null and _badan_dalam_bilik(nod, ysc) and _inverter_tiada_pertindihan(nod, lvl, ysc) \
		and _dekat_dinding_bilik(nod, ysc) and _tengah_lapang(lvl, ysc) and _boleh_didekati_pemain(lvl, nod)


func _uji_sp() -> void:
	PowerGridRef.reset()
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	await get_tree().process_frame
	await get_tree().physics_frame
	var ysc: Node = _level.get_node_or_null("Y_Sort_Container")
	var fab: Node = ysc.get_node_or_null("FabricatorNeutral") if ysc != null else null
	var kitchen: Node = ysc.get_node_or_null("KitchenNeutral") if ysc != null else null
	var smelter: Node = ysc.get_node_or_null("SmelterNeutral") if ysc != null else null
	var inv: Node = ysc.get_node_or_null("PowerInverterNeutral") if ysc != null else null
	var cas: Node = ysc.get_node_or_null("ChargingStationNeutral") if ysc != null else null
	_semak(fab != null and kitchen != null and smelter != null and inv != null and cas != null,
		"SP1: FabricatorNeutral, KitchenNeutral, SmelterNeutral, ChargingStationNeutral dan PowerInverterNeutral ada bawah Y_Sort_Container")

	# Penempatan: dalam The Gate, tiada pertindihan dinding/pintu/perabot lain.
	if fab != null and kitchen != null:
		_semak(fab is Node2D and kitchen is Node2D
				and _posisi_bertindih(_level, fab) == 0 and _posisi_bertindih(_level, kitchen) == 0,
			"SP2: penempatan FabricatorNeutral dan KitchenNeutral lapang, tiada pertindihan collision")
		_semak(_dalam_dinding(fab, ysc) and _dalam_dinding(kitchen, ysc),
			"SP3: kedua-dua stesen berada dalam ruang dalam The Gate, bukan dalam dinding")
		var semua_dalam: bool = true
		var diluar: Array = []
		for nama in ["ChargingStationNeutral", "KitchenNeutral", "SmelterNeutral", "FabricatorNeutral", "PowerInverterNeutral"]:
			var n := ysc.get_node_or_null(nama)
			if n == null or not _badan_dalam_bilik(n, ysc):
				semua_dalam = false
				diluar.append(nama)
		_semak(semua_dalam,
			"SP3a: semua perabot neutral dalam bilik Gate berada dalam kawasan lantai dalam dinding (%s)" % str(diluar))
	if inv != null and inv is Node2D:
		var pos_inv: Vector2 = (inv as Node2D).global_position
		_semak(_badan_dalam_bilik(inv, ysc),
			"SP3b: PowerInverterNeutral di (%.0f, %.0f) berada dalam kawasan lantai bilik Gate" % [pos_inv.x, pos_inv.y])
		_semak(_inverter_tiada_pertindihan(inv, _level, ysc),
			"SP3c: PowerInverterNeutral tiada pertindihan dinding, perabot lain, trigger, pad atau tangga")
		_semak(_dekat_dinding_bilik(inv, ysc),
			"SP3d: PowerInverterNeutral rapat ke dinding/sudut bilik Gate")
		_semak(_tengah_lapang(_level, ysc),
			"SP3e: ruang tengah dari doorway ke pad dan tangga lapang")
		_semak(_boleh_didekati_pemain(_level, inv),
			"SP3f: PowerInverterNeutral boleh didekati pemain dari lantai bilik")
		# Regresi: posisi lama (100,334) di luar pagar dinding mesti ditolak.
		var pos_asal: Vector2 = (inv as Node2D).global_position
		(inv as Node2D).global_position = Vector2(100, 334)
		await get_tree().process_frame
		await get_tree().physics_frame
		_semak(not _badan_dalam_bilik(inv, ysc) and not _laluan_inverter_sah(_level, ysc, inv),
			"SP3g: semakan menolak posisi lama PowerInverterNeutral (100,334) di luar dinding")
		(inv as Node2D).global_position = pos_asal
		await get_tree().process_frame
		await get_tree().physics_frame
		_semak(_laluan_inverter_sah(_level, ysc, inv),
			"SP3h: PowerInverterNeutral lulus semua semakan penempatan sebenar")
		var jarak: float = (fab as Node2D).global_position.distance_to((kitchen as Node2D).global_position)
		_semak(jarak > 30.0, "SP4: jarak antara kedua stesen %.1f px (>30)" % jarak)
		var state_level: SceneState = LEVEL_SCENE.get_state()
		var ada_nod: bool = false
		for i in state_level.get_node_count():
			var nm := str(state_level.get_node_name(i))
			if nm == "FabricatorNeutral" or nm == "KitchenNeutral":
				for p in state_level.get_node_property_count(i):
					if str(state_level.get_node_property_name(i, p)) == "position":
						ada_nod = true
		_semak(ada_nod, "SP5: kedua nod wujud dalam level_3.tscn untuk editor (kedudukan boleh diadjust)")

	# Ciri neutral.
	for pasangan in [["FabricatorNeutral", fab], ["KitchenNeutral", kitchen], ["SmelterNeutral", smelter]]:
		var nama: String = str(pasangan[0])
		var n = pasangan[1]
		if n == null:
			continue
		_semak(n.is_in_group("PerabotNeutral") and not n.is_in_group("Furniture")
				and n.get_node_or_null("SaveComponent") == null,
			"%s: kumpulan PerabotNeutral, tiada Furniture/SaveComponent" % nama)
		_semak(bool(n.get("has_power")), "%s: has_power true tanpa power" % nama)
		n.call("set_power_status", false, null)
		_semak(bool(n.get("has_power")), "%s: set_power_status(false) kekal bertenaga" % nama)
		var db: Button = n.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
		_semak(db != null and not db.visible, "%s: butang Demolish tersembunyi" % nama)
		n.call("_roboh_sekarang")
		_semak(is_instance_valid(n) and not n.is_queued_for_deletion(), "%s: tidak boleh dirobohkan" % nama)
	_semak(int(PowerGridRef.get_stats().get("perabot_berdaftar", -1)) == 0,
		"SP6: tiada stesen neutral didaftarkan dalam PowerGrid")

	# Fabricator neutral: resipi Craft terhad, kad, Repair/Scrap penuh.
	if fab != null:
		var nama_fab := _nama_resipi(fab)
		_semak(nama_fab == ["Basic EVA Blaster", "Steel Pickaxe", "Steel Drill"], "SP7: resipi Craft Fabricator neutral hanya Basic EVA Blaster/Steel Pickaxe/Steel Drill (%s)" % str(nama_fab))
		var kos_ok: bool = true
		var output_ok: bool = true
		var output_id := [GUN, PICKAXE, DRILL]
		for i in (fab.get("senarai_resipi") as Array).size():
			var r: Dictionary = fab.get("senarai_resipi")[i]
			var b: Array = r.get("bahan", [])
			if b.size() != 1 or str(b[0].get("id", "")) != STEEL or int(b[0].get("kuantiti", 0)) != 1:
				kos_ok = false
			var k: Array = r.get("keluaran", [])
			if k.size() != 1 or str(k[0].get("id", "")) != str(output_id[i]):
				output_ok = false
		_semak(kos_ok and output_ok, "SP8: kos 1 Steel dan output Basic EVA Blaster/Steel Pickaxe/Steel Drill sepadan resipi sedia ada")
		_semak((fab.get("kad_ui") as Array).size() == 3 and _kad_visible_count(fab) == 3,
			"SP9: Fabricator neutral papar 3 kad Craft sahaja (%d/%d)" % [(fab.get("kad_ui") as Array).size(), _kad_visible_count(fab)])
		_semak(fab.call("_boleh_repair_scrap") and fab.get("_panel_durasi") != null
				and fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/ButangRepair") != null
				and fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/ButangScrap") != null,
			"SP10: Fabricator neutral ada butang dan panel Repair/Scrap di baris aksi")

		# Craft setiap tiga resipi.
		for i in 3:
			_set_inv([_item(STEEL, "Steel", 1)])
			var out_arr: Array = fab.get("inventori_perabot")
			out_arr.clear()
			fab.call("_kemas_kini_hasil")
			fab.set("resipi_semasa", i)
			fab.set("kuantiti_pilihan", 1)
			fab.call("_mula_craft")
			if bool(fab.get("sedang_lebur")):
				fab.call("_selesai_unit")
			_semak(_jumlah_out(fab, str(output_id[i])) == 1 and _jumlah_inv(STEEL) == 0,
				"SP11.%d: Fabricator neutral craft %s guna 1 Steel" % [i, str(output_id[i])])
			(fab.get("inventori_perabot") as Array).clear()
			fab.call("_kemas_kini_hasil")
			fab.set("sedang_lebur", false)
			fab.set("masa_berlalu", 0.0)

		# Resipi lain ditolak walaupun dipanggil terus.
		_set_inv([_item(STEEL, "Steel", 2), _item("item_0001", "Basic Iron Ore", 9)])
		fab.set("resipi_semasa", 0)
		fab.call("_on_craft_baris", 3)
		fab.call("_on_craft_baris", 9)
		_semak(not bool(fab.get("sedang_lebur")) and _jumlah_out(fab, GUN) == 0
				and _jumlah_inv(STEEL) == 2,
			"SP12: indeks resipi lain tidak boleh dicraft pada Fabricator neutral")

		# Repair & Scrap penuh seperti Fabricator biasa.
		_set_inv([_item(PICKAXE, "Pickaxe", 1, 50), _item(STEEL, "Steel", 10)])
		(fab.get("inventori_perabot") as Array).clear()
		fab.call("_kemas_kini_ui")
		fab.call("_tukar_mod_perabot", "repair")
		var idx_r: int = -1
		for i in (fab.get("_senarai_dur") as Array).size():
			var e: Dictionary = fab.get("_senarai_dur")[i]
			if str(e.get("id", "")) == PICKAXE and str(e.get("mod", "")) == "repair":
				idx_r = i
				break
		_semak(idx_r >= 0, "SP13: Fabricator neutral senaraikan Pickaxe untuk Repair")
		if idx_r >= 0:
			fab.call("_mula_dur", idx_r)
			fab.set("_dur_proses", {"mod": "repair",
				"kunci": str((fab.get("_dur_proses") as Dictionary).get("kunci", "")),
				"masa": 99.0, "entri": (fab.get("_dur_proses") as Dictionary).get("entri", {})})
			fab.call("_proses_dur", 0.0)
			var dura: Array = _dura_inv(PICKAXE)
			_semak(dura == [100] and _jumlah_inv(STEEL) == 9,
				"SP14: Repair Fabricator neutral pulihkan Pickaxe 50->100 dan guna 1 Steel (%s, steel=%d)" % [str(dura), _jumlah_inv(STEEL)])

		_set_inv([_item("drone_ringan", "Mk I Combat Drone", 1, 100)])
		(fab.get("inventori_perabot") as Array).clear()
		fab.call("_kemas_kini_ui")
		fab.call("_tukar_mod_perabot", "scrap")
		var idx_s: int = -1
		for i in (fab.get("_senarai_dur") as Array).size():
			var e2: Dictionary = fab.get("_senarai_dur")[i]
			if str(e2.get("id", "")) == "drone_ringan" and str(e2.get("mod", "")) == "scrap":
				idx_s = i
				break
		_semak(idx_s >= 0, "SP15: Fabricator neutral senaraikan Mk I Combat Drone untuk Scrap")
		if idx_s >= 0:
			fab.call("_mula_dur", idx_s)
			fab.set("_dur_proses", {"mod": "scrap",
				"kunci": str((fab.get("_dur_proses") as Dictionary).get("kunci", "")),
				"masa": 99.0, "entri": (fab.get("_dur_proses") as Dictionary).get("entri", {})})
			fab.call("_proses_dur", 0.0)
			_semak(_jumlah_out(fab, IRON) == 5 and _jumlah_inv("drone_ringan") == 0,
				"SP16: Scrap Fabricator neutral buang drone dan masuk 5 Basic Iron Ore ke output (iron=%d)" % _jumlah_out(fab, IRON))

	# Kitchen neutral.
	if kitchen != null:
		var nama_kit := _nama_resipi(kitchen)
		_semak(nama_kit == ["Cooked Fish"], "SP17: resipi Kitchen neutral hanya Cooked Fish (%s)" % str(nama_kit))
		var r_k: Dictionary = kitchen.get("senarai_resipi")[0]
		var b_k: Array = r_k.get("bahan", [])
		var k_k: Array = r_k.get("keluaran", [])
		_semak(b_k.size() == 1 and str(b_k[0].get("id", "")) == FILLET and int(b_k[0].get("kuantiti", 0)) == 1
				and k_k.size() == 1 and str(k_k[0].get("id", "")) == COOKED_FISH,
			"SP18: resipi Cooked Fish guna 1 Space Fish Fillet")
		_semak((kitchen.get("kad_ui") as Array).size() == 1 and _kad_visible_count(kitchen) == 1,
			"SP19: Kitchen neutral papar 1 kad Craft sahaja (%d/%d)" % [(kitchen.get("kad_ui") as Array).size(), _kad_visible_count(kitchen)])
		_set_inv([_item(FILLET, "Space Fish Fillet", 1)])
		(kitchen.get("inventori_perabot") as Array).clear()
		kitchen.call("_kemas_kini_hasil")
		kitchen.set("resipi_semasa", 0)
		kitchen.set("kuantiti_pilihan", 1)
		kitchen.call("_mula_craft")
		if bool(kitchen.get("sedang_lebur")):
			kitchen.call("_selesai_unit")
		_semak(_jumlah_out(kitchen, COOKED_FISH) == 1 and _jumlah_inv(FILLET) == 0,
			"SP20: Kitchen neutral craft Cooked Fish daripada 1 Fillet guna logik Smelter")
		(kitchen.get("inventori_perabot") as Array).clear()
		kitchen.call("_kemas_kini_hasil")
		kitchen.set("sedang_lebur", false)
		kitchen.call("_on_craft_baris", 1)
		_semak(not bool(kitchen.get("sedang_lebur")), "SP21: Kitchen neutral tiada resipi lain untuk dicraft")

	# Smelter neutral: resipi Steel dan Water + Oxygen sahaja, nilai sama dengan pemain.
	if smelter != null:
		var nama_sm := _nama_resipi(smelter)
		_semak(nama_sm == ["Steel", "Water + Oxygen", "Oxyfuel"],
			"SP24: resipi Smelter neutral hanya Steel, Water + Oxygen dan Oxyfuel (%s)" % str(nama_sm))
		var r_s: Array = smelter.get("senarai_resipi")
		var steel_ok: bool = r_s.size() == 3 \
				and (r_s[0].get("bahan", []) as Array).size() == 2 \
				and str(r_s[0]["bahan"][0].get("id", "")) == IRON and int(r_s[0]["bahan"][0].get("kuantiti", 0)) == 3 \
				and str(r_s[0]["bahan"][1].get("id", "")) == METEORITE_ICE and int(r_s[0]["bahan"][1].get("kuantiti", 0)) == 1 \
				and (r_s[0].get("keluaran", []) as Array).size() == 1 \
				and str(r_s[0]["keluaran"][0].get("id", "")) == STEEL and int(r_s[0]["keluaran"][0].get("kuantiti", 0)) == 1
		var air_ok: bool = r_s.size() == 3 \
				and (r_s[1].get("bahan", []) as Array).size() == 1 \
				and str(r_s[1]["bahan"][0].get("id", "")) == METEORITE_ICE and int(r_s[1]["bahan"][0].get("kuantiti", 0)) == 2 \
				and (r_s[1].get("keluaran", []) as Array).size() == 2 \
				and str(r_s[1]["keluaran"][0].get("id", "")) == WATER and int(r_s[1]["keluaran"][0].get("kuantiti", 0)) == 1 \
				and str(r_s[1]["keluaran"][1].get("id", "")) == OXYGEN_CAN and int(r_s[1]["keluaran"][1].get("kuantiti", 0)) == 1
		var oxyfuel_ok: bool = r_s.size() == 3 \
				and (r_s[2].get("bahan", []) as Array).size() == 3 \
				and str(r_s[2]["bahan"][0].get("id", "")) == BIO_OIL and int(r_s[2]["bahan"][0].get("kuantiti", 0)) == 1 \
				and str(r_s[2]["bahan"][1].get("id", "")) == METEORITE_ICE and int(r_s[2]["bahan"][1].get("kuantiti", 0)) == 1 \
				and str(r_s[2]["bahan"][2].get("id", "")) == OXYGEN_CAN and int(r_s[2]["bahan"][2].get("kuantiti", 0)) == 1 \
				and (r_s[2].get("keluaran", []) as Array).size() == 1 \
				and str(r_s[2]["keluaran"][0].get("id", "")) == OXYFUEL and int(r_s[2]["keluaran"][0].get("kuantiti", 0)) == 1
		_semak(steel_ok and air_ok and oxyfuel_ok, "SP25: kos dan output Steel, Water + Oxygen serta Oxyfuel sepadan resipi Smelter pemain")
		var kad_air: Control = smelter.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadAir") as Control
		var kad_oxy: Control = smelter.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadOxyfuel") as Control
		_semak((smelter.get("kad_ui") as Array).size() == 3 and _kad_visible_count(smelter) == 3
				and kad_air != null and kad_air.visible and kad_oxy != null and kad_oxy.visible,
			"SP26: Smelter neutral papar 3 kad Craft termasuk KadAir dan KadOxyfuel (%d/%d)" % [(smelter.get("kad_ui") as Array).size(), _kad_visible_count(smelter)])
		# Craft Steel: 3 ore + 1 ice -> 1 Steel.
		_set_inv([_item(IRON, "Basic Iron Ore", 3), _item(METEORITE_ICE, "Meteorite Ice", 3)])
		(smelter.get("inventori_perabot") as Array).clear()
		smelter.call("_kemas_kini_hasil")
		smelter.set("resipi_semasa", 0)
		smelter.set("kuantiti_pilihan", 1)
		smelter.call("_mula_craft")
		if bool(smelter.get("sedang_lebur")):
			smelter.call("_selesai_unit")
		_semak(_jumlah_out(smelter, STEEL) == 1 and _jumlah_inv(IRON) == 0
				and _jumlah_inv(METEORITE_ICE) == 2,
			"SP27: Smelter neutral craft Steel guna 3 ore + 1 ice (ore=%d, ice=%d)" % [_jumlah_inv(IRON), _jumlah_inv(METEORITE_ICE)])
		(smelter.get("inventori_perabot") as Array).clear()
		smelter.call("_kemas_kini_hasil")
		smelter.set("sedang_lebur", false)
		smelter.set("masa_berlalu", 0.0)
		# Craft Water + Oxygen: 2 ice -> 1 Water + 1 Oxygen Can.
		smelter.set("resipi_semasa", 1)
		smelter.set("kuantiti_pilihan", 1)
		smelter.call("_mula_craft")
		if bool(smelter.get("sedang_lebur")):
			smelter.call("_selesai_unit")
		_semak(_jumlah_out(smelter, WATER) == 1 and _jumlah_out(smelter, OXYGEN_CAN) == 1
				and _jumlah_inv(METEORITE_ICE) == 0,
			"SP28: Smelter neutral craft Water + Oxygen guna 2 ice (ice=%d)" % _jumlah_inv(METEORITE_ICE))
		(smelter.get("inventori_perabot") as Array).clear()
		smelter.call("_kemas_kini_hasil")
		smelter.set("sedang_lebur", false)
		smelter.set("masa_berlalu", 0.0)
		# Craft Oxyfuel: 1 Bio Oil + 1 Meteorite Ice + 1 Oxygen Can -> 1 Oxyfuel.
		_set_inv([_item(BIO_OIL, "Bioluminescent Oil", 1), _item(METEORITE_ICE, "Meteorite Ice", 1), _item(OXYGEN_CAN, "Oxygen Can", 1)])
		smelter.set("resipi_semasa", 2)
		smelter.set("kuantiti_pilihan", 1)
		smelter.call("_mula_craft")
		if bool(smelter.get("sedang_lebur")):
			smelter.call("_selesai_unit")
		_semak(_jumlah_out(smelter, OXYFUEL) == 1 and _jumlah_inv(BIO_OIL) == 0
				and _jumlah_inv(METEORITE_ICE) == 0 and _jumlah_inv(OXYGEN_CAN) == 0,
			"SP28b: Smelter neutral craft Oxyfuel guna Bio Oil + Meteorite Ice + Oxygen Can")
		(smelter.get("inventori_perabot") as Array).clear()
		smelter.call("_kemas_kini_hasil")
		smelter.set("sedang_lebur", false)
		smelter.set("masa_berlalu", 0.0)
		# Resipi indeks lain (Magnetic Shield/HP Pill) tidak wujud pada Smelter neutral.
		_set_inv([_item(STEEL, "Steel", 3), _item(METEORITE_ICE, "Meteorite Ice", 5)])
		smelter.call("_on_craft_baris", 3)
		smelter.call("_on_craft_baris", 4)
		_semak(not bool(smelter.get("sedang_lebur")) and _jumlah_out(smelter, WATER) == 0
				and _jumlah_inv(METEORITE_ICE) == 5,
			"SP29: indeks resipi lain tidak boleh dicraft pada Smelter neutral")

	# Fabricator/Kitchen pemain tidak terjejas.
	var fab_p := FABRICATOR_SCENE.instantiate() as Node2D
	fab_p.name = "FabPemainUji"
	add_child(fab_p)
	var kit_p := KITCHEN_SCENE.instantiate() as Node2D
	kit_p.name = "KitPemainUji"
	add_child(kit_p)
	await get_tree().process_frame
	_semak((fab_p.get("senarai_resipi") as Array).size() == 13 and fab_p.is_in_group("Furniture")
			and (kit_p.get("senarai_resipi") as Array).size() == 6 and kit_p.is_in_group("Furniture"),
		"SP22: Fabricator(pemain) 12 resipi dan Kitchen(pemain) 6 resipi kekal, dalam Furniture")
	var db_p: Button = fab_p.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
	_semak(db_p != null and db_p.visible, "SP23: butang Demolish Fabricator pemain kekal kelihatan")
	fab_p.queue_free()
	kit_p.queue_free()
	_level.queue_free()
	await _tunggu(80)


func _pulih_sp() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("_memulihkan", true)
		inv.set("senarai_barang", _simpan_inv)
		inv.set("_memulihkan", false)
	if _sd_inv == null:
		if FileAccess.file_exists("user://pemain_inventori.json"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pemain_inventori.json"))
	else:
		var f := FileAccess.open("user://pemain_inventori.json", FileAccess.WRITE)
		if f != null:
			f.store_buffer(_sd_inv)
			f.close()


# ==========================================================
# MP: server sebenar + klien sebenar.
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var senarai: Array = [
		_item_server(STEEL, "Steel", 10),
		_item_server(FILLET, "Space Fish Fillet", 2),
		_item_server(WATER, "Bottle of Water", 1),
		_item_server(PICKAXE, "Pickaxe", 1, 50),
		_item_server(IRON, "Basic Iron Ore", 3),
		_item_server(METEORITE_ICE, "Meteorite Ice", 4),
		_item_server(BIO_OIL, "Bioluminescent Oil", 1),
		_item_server(OXYGEN_CAN, "Oxygen Can", 1),
		_item_server("drone_ringan", "Mk I Combat Drone", 1, 100),
	]
	var data := {_email: senarai}
	var f := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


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


func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null


func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "Neutral")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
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
	var siap: bool = await _tunggu_syarat(9000, func():
		return _level != null and _pemain_mp() != null and _level.get_node_or_null("MultiplayerWorld") != null)
	return siap


func _ada_pickaxe_dura(dura: int) -> bool:
	return _dura_inv(PICKAXE).has(dura)


func _cari_duplikat_server_spawned(ysc: Node, pos_fab: Vector2, pos_kit: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		var ns: String = str(n.get("nama_stesen"))
		var p: Vector2 = (n as Node2D).global_position
		if (ns == "Fabricator" and p.distance_to(pos_fab) <= 8.0) \
				or (ns == "Kitchen" and p.distance_to(pos_kit) <= 8.0):
			return true
	return false


func _uji_mp() -> void:
	_email = "stesen.neutral.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	if _level == null:
		return
	var ysc: Node = _level.get_node_or_null("Y_Sort_Container")
	var fab: Node = ysc.get_node_or_null("FabricatorNeutral") if ysc != null else null
	var kitchen: Node = ysc.get_node_or_null("KitchenNeutral") if ysc != null else null
	var smelter: Node = ysc.get_node_or_null("SmelterNeutral") if ysc != null else null
	if fab == null or kitchen == null or smelter == null:
		_semak(false, "MP2: nod neutral ada dalam level klien")
		return
	var fpos: Vector2 = (fab as Node2D).global_position
	var kpos: Vector2 = (kitchen as Node2D).global_position
	var inv = get_node("/root/InventoryManager")
	var sync_ok: bool = await _tunggu_syarat(6000, func(): return bool(fab.get("_rangkaian_tersedia")) and bool(kitchen.get("_rangkaian_tersedia")) and bool(smelter.get("_rangkaian_tersedia")) and _jumlah_inv(STEEL) == 10 and _jumlah_inv(METEORITE_ICE) == 4)
	_semak(sync_ok, "MP2: state awal stesen neutral dan inventori disegerakkan dari server")
	_semak(not bool(fab.get_meta("server_spawned", false)) and not bool(kitchen.get_meta("server_spawned", false))
			and fab.is_in_group("PerabotNeutral") and kitchen.is_in_group("PerabotNeutral")
			and not _cari_duplikat_server_spawned(ysc, fpos, kpos),
		"MP3: klien tiada salinan tempatan server_spawned bagi stesen neutral")
	_semak(bool(fab.get("has_power")) and bool(kitchen.get("has_power")) and bool(smelter.get("has_power")),
		"MP4: ketiga-tiga stesen neutral bertenaga tanpa power")
	_semak(not bool(smelter.get_meta("server_spawned", false)) and smelter.is_in_group("PerabotNeutral")
			and _nama_resipi(smelter) == ["Steel", "Water + Oxygen", "Oxyfuel"],
		"MP4b: Smelter neutral klien tiada server_spawned dan hanya ada 3 resipi")

	# Resipi lain ditolak oleh server untuk Fabricator neutral.
	NetworkManager.send({"type": "fabricator_aksi", "aksi": "craft", "resipi": 0, "kuantiti": 1, "x": fpos.x, "y": fpos.y})
	NetworkManager.send({"type": "fabricator_aksi", "aksi": "craft", "resipi": 4, "kuantiti": 1, "x": fpos.x, "y": fpos.y})
	await _tunggu(700)
	_semak(_jumlah_inv(STEEL) == 10 and _jumlah_out(fab, GUN) == 0
			and (fab.get("inventori_perabot") as Array).is_empty()
			and not bool(fab.get("sedang_lebur")),
		"MP5: server tolak craft resipi bukan Basic EVA Blaster/Pickaxe/Drill pada Fabricator neutral")

	# Repair dan Scrap melalui server kongsi.
	NetworkManager.send({"type": "repair_item", "id": PICKAXE, "durability": 50,
		"sumber": "pemain", "slot": "", "jenis": "", "x": fpos.x, "y": fpos.y})
	var repair_ok: bool = await _tunggu_syarat(4000, func(): return _ada_pickaxe_dura(100) and _jumlah_inv(STEEL) == 9)
	_semak(repair_ok, "MP6: Repair di Fabricator neutral kongsi diproses server (Pickaxe 50->100, Steel 10->9)")
	NetworkManager.send({"type": "scrap_item", "id": "drone_ringan", "durability": 100,
		"sumber": "pemain", "slot": "", "jenis": "", "x": fpos.x, "y": fpos.y})
	var scrap_ok: bool = await _tunggu_syarat(4000, func(): return _jumlah_out(fab, IRON) == 5 and _jumlah_inv("drone_ringan") == 0)
	_semak(scrap_ok, "MP7: Scrap di Fabricator neutral masuk output kongsi dan disiar ke klien")

	# Craft tiga resipi sah melalui server; state dikongsi ke nod klien.
	var pasangan_resipi := [[9, GUN, 8], [10, PICKAXE, 7], [11, DRILL, 6]]
	for p in pasangan_resipi:
		var resipi_server: int = int(p[0])
		var keluaran: String = str(p[1])
		var steel_jangka: int = int(p[2])
		NetworkManager.send({"type": "fabricator_aksi", "aksi": "craft", "resipi": resipi_server,
			"kuantiti": 1, "x": fpos.x, "y": fpos.y})
		var siap: bool = await _tunggu_syarat(5000, func(): return _jumlah_out(fab, keluaran) == 1 and not bool(fab.get("sedang_lebur")) and _jumlah_inv(STEEL) == steel_jangka)
		_semak(siap, "MP8: Fabricator neutral craft %s (resipi server %d) dan state/output dikongsi" % [keluaran, resipi_server])
		await _tunggu(120)

	# Kitchen neutral: resipi lain ditolak, Cooked Fish sahaja diterima.
	NetworkManager.send({"type": "kitchen_aksi", "aksi": "craft", "resipi": 0,
		"kuantiti": 1, "x": kpos.x, "y": kpos.y})
	NetworkManager.send({"type": "kitchen_aksi", "aksi": "craft", "resipi": 1,
		"kuantiti": 1, "x": kpos.x, "y": kpos.y})
	await _tunggu(700)
	_semak(_jumlah_inv(FILLET) == 2 and _jumlah_inv(WATER) == 1
			and (kitchen.get("inventori_perabot") as Array).is_empty()
			and not bool(kitchen.get("sedang_lebur")),
		"MP9: server tolak craft lain pada Kitchen neutral (Fillet/Water kekal)")
	NetworkManager.send({"type": "kitchen_aksi", "aksi": "craft", "resipi": 4,
		"kuantiti": 1, "x": kpos.x, "y": kpos.y})
	var kitchen_ok: bool = await _tunggu_syarat(5000, func(): return _jumlah_out(kitchen, COOKED_FISH) == 1 and not bool(kitchen.get("sedang_lebur")) and _jumlah_inv(FILLET) == 1 and _jumlah_inv(WATER) == 1)
	_semak(kitchen_ok, "MP10: Kitchen neutral craft Cooked Fish (resipi server 4) dan output dikongsi")

	# Smelter neutral: resipi 3/4 ditolak; Steel, Water + Oxygen dan Oxyfuel dikongsi server.
	NetworkManager.send({"type": "smelter_aksi", "aksi": "craft", "resipi": 3, "kuantiti": 1})
	NetworkManager.send({"type": "smelter_aksi", "aksi": "craft", "resipi": 4, "kuantiti": 1})
	await _tunggu(700)
	_semak(_jumlah_inv(METEORITE_ICE) == 4 and _jumlah_inv(IRON) == 3
			and _jumlah_inv(BIO_OIL) == 1 and _jumlah_inv(OXYGEN_CAN) == 1
			and (smelter.get("inventori_perabot") as Array).is_empty()
			and not bool(smelter.get("sedang_lebur")),
		"MP12: server tolak craft resipi selain Steel/Water + Oxygen/Oxyfuel pada Smelter neutral")
	NetworkManager.send({"type": "smelter_aksi", "aksi": "craft", "resipi": 0, "kuantiti": 1})
	var smelter_steel_ok: bool = await _tunggu_syarat(6000, func(): return _jumlah_out(smelter, STEEL) == 1 and not bool(smelter.get("sedang_lebur")) and _jumlah_inv(STEEL) == 6 and _jumlah_inv(IRON) == 0 and _jumlah_inv(METEORITE_ICE) == 3)
	_semak(smelter_steel_ok, "MP13: Smelter neutral craft Steel (resipi server 0) dan state/output dikongsi")
	await _tunggu(150)
	NetworkManager.send({"type": "smelter_aksi", "aksi": "craft", "resipi": 1, "kuantiti": 1})
	var smelter_air_ok: bool = await _tunggu_syarat(6000, func(): return _jumlah_out(smelter, WATER) == 1 and _jumlah_out(smelter, OXYGEN_CAN) == 1 and not bool(smelter.get("sedang_lebur")) and _jumlah_inv(METEORITE_ICE) == 1 and _jumlah_inv(WATER) == 1 and int(smelter.get("_resipi_server")) == 1)
	_semak(smelter_air_ok, "MP14: Smelter neutral craft Water + Oxygen (resipi server 1) dan output dikongsi")
	await _tunggu(150)
	NetworkManager.send({"type": "smelter_aksi", "aksi": "craft", "resipi": 2, "kuantiti": 1})
	var smelter_oxyfuel_ok: bool = await _tunggu_syarat(6000, func(): return _jumlah_out(smelter, OXYFUEL) == 1 and not bool(smelter.get("sedang_lebur")) and _jumlah_inv(METEORITE_ICE) == 0 and _jumlah_inv(BIO_OIL) == 0 and _jumlah_inv(OXYGEN_CAN) == 0 and int(smelter.get("_resipi_server")) == 2)
	_semak(smelter_oxyfuel_ok, "MP14b: Smelter neutral craft Oxyfuel (resipi server 2) dan output dikongsi")
	var fail_ok: bool = false
	var laluan_sm := _dir_data() + "/smelter_base.json"
	if FileAccess.file_exists(laluan_sm):
		var f_sm := FileAccess.open(laluan_sm, FileAccess.READ)
		if f_sm != null:
			var data_sm = JSON.parse_string(f_sm.get_as_text())
			f_sm.close()
			if typeof(data_sm) == TYPE_DICTIONARY:
				var hasil_sm: Array = data_sm.get("hasil", [])
				var ada_air := false
				var ada_oksigen := false
				var ada_oxyfuel := false
				for e in hasil_sm:
					if typeof(e) == TYPE_DICTIONARY and int(e.get("kuantiti", 0)) >= 1:
						if str(e.get("id", "")) == WATER:
							ada_air = true
						elif str(e.get("id", "")) == OXYGEN_CAN:
							ada_oksigen = true
						elif str(e.get("id", "")) == OXYFUEL:
							ada_oxyfuel = true
				fail_ok = int(data_sm.get("resipi", -1)) == 2 and ada_air and ada_oksigen and ada_oxyfuel
	_semak(fail_ok, "MP15: state Smelter neutral kekal dalam fail server (resipi 2, Water + Oxygen + Oxyfuel)")

	# Demolish ditolak: stesen neutral kekal.
	NetworkManager.send({"type": "fabricator_demolish", "x": fpos.x, "y": fpos.y})
	NetworkManager.send({"type": "kitchen_demolish", "x": kpos.x, "y": kpos.y})
	await _tunggu(700)
	_semak(is_instance_valid(fab) and not fab.is_queued_for_deletion()
			and is_instance_valid(kitchen) and not kitchen.is_queued_for_deletion(),
		"MP11: server tidak membenarkan demolish stesen neutral")
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(200)


func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
		_pulih_sp()
	_semak(lulus, "semua ujian stesen neutral lulus")
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
